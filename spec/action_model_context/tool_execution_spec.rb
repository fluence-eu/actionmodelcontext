require 'rails_helper'

RSpec.describe ActionModelContext::Tool, 'execution' do
  let(:reported) { [] }
  let(:context) { { user: 'ada' } }
  let(:arguments) { {} }
  let(:tool_class) { EchoTool }
  let(:response) { call(**arguments) }
  let(:result) { response[:result] }

  def call(**args)
    server = MCP::Server.new(
      tools: [tool_class.to_mcp(context:)],
      configuration: MCP::Configuration.new(exception_reporter: ->(e, _) { reported << e }),
    )
    server.handle({ jsonrpc: '2.0', id: 1, method: 'tools/call', params: { name: tool_class.tool_name, arguments: args } })
  end

  it 'returns text for a String' do
    expect(call(message: 'hi', times: 2)[:result][:content]).to eq([{ type: 'text', text: 'hihi' }])
  end

  it 'ignores arguments outside the schema' do
    expect(call(message: 'hi', bogus: 1)[:result][:content].first[:text]).to eq('hi')
  end

  it 'lets call defaults apply when an optional argument is absent' do
    expect(call(message: 'hi')[:result][:content].first[:text]).to eq('hi')
  end

  context 'with a null: true argument' do
    let(:tool_class) { stub_const('DueTool', Class.new(described_class) { argument :due_on, :string, null: true; def call(due_on: 'none') = due_on.inspect }) }

    it('accepts null') { expect(call(due_on: nil)[:result]).to include(isError: false, content: [{ type: 'text', text: 'nil' }]) }
  end

  context 'when a base overrides invoke' do
    let(:tool_class) do
      base = Class.new(described_class) do
        rescue_from(ArgumentError) { |error| raise ActionModelContext::Error, error.message }

        private def invoke(arguments)
          raise ArgumentError, 'secret is refused' if arguments.key?(:secret)

          super.upcase
        end
      end
      stub_const('ShoutTool', Class.new(base) { argument :message, :string; def call(message:) = message })
    end

    it('transforms the value of call') { expect(call(message: 'hi')[:result][:content]).to eq([{ type: 'text', text: 'HI' }]) }

    it 'sees the arguments outside the schema, under rescue_from' do
      expect(call(message: 'hi', secret: 1)[:result]).to include(isError: true, content: [{ type: 'text', text: 'secret is refused' }])
    end
  end

  context 'with a Hash result' do
    let(:tool_class) { WhoAmITool }

    it 'fills structuredContent and JSON text' do
      expect(result[:structuredContent]).to eq(user: 'ada')
      expect(JSON.parse(result[:content].first[:text])).to eq('user' => 'ada')
    end
  end

  context 'with an Array result' do
    let(:tool_class) { stub_const('ListTool', Class.new(described_class) { def call = [1, 2] }) }

    it 'returns JSON text only' do
      expect(result).not_to have_key(:structuredContent)
      expect(result[:content]).to eq([{ type: 'text', text: '[1,2]' }])
    end
  end

  context 'with a Response result' do
    let(:tool_class) do
      stub_const('RawTool', Class.new(described_class) { def call = MCP::Tool::Response.new([{ type: 'text', text: 'raw' }]) })
    end

    it('passes it through') { expect(result[:content]).to eq([{ type: 'text', text: 'raw' }]) }
  end

  context 'when rescue_from maps to ActionModelContext::Error' do
    let(:tool_class) { WhoAmITool }
    let(:context) { {} }

    it 'returns isError with the message' do
      expect(result).to include(isError: true, content: [{ type: 'text', text: 'Unknown user' }])
    end
  end

  context 'when a rescue_from handler returns' do
    let(:tool_class) do
      stub_const('FallbackTool', Class.new(described_class) do
        rescue_from(KeyError) { 'Anonymous' }
        def call = context.fetch(:missing)
      end)
    end

    it("converts its value like call's") { expect(result).to include(isError: false, content: [{ type: 'text', text: 'Anonymous' }]) }
  end

  context 'when only the cause has a rescue_from handler' do
    let(:tool_class) do
      stub_const('WrappingTool', Class.new(described_class) do
        rescue_from(KeyError) { |error| "Rescued #{error.key}" }
        def call
          context.fetch(:missing)
        rescue KeyError
          raise 'wrapped'
        end
      end)
    end

    it('hands the cause to that handler') { expect(result).to include(content: [{ type: 'text', text: 'Rescued missing' }]) }
  end

  context 'when call raises ActionModelContext::Error directly' do
    let(:tool_class) do
      stub_const('DeniedTool', Class.new(described_class) { def call = raise(ActionModelContext::Error, 'Denied') })
    end

    it 'returns isError with the message' do
      expect(result).to include(isError: true, content: [{ type: 'text', text: 'Denied' }])
    end
  end

  context 'when call raises a record error' do
    let(:invalid_record) { Struct.new(:errors).new(Struct.new(:full_messages).new(['Name is blank', 'Amount is negative'])) }
    let(:tool_class) do
      stub_const('ActiveRecord::RecordNotFound', Class.new(StandardError))
      stub_const('ActiveRecord::RecordInvalid', Class.new(StandardError) { attr_accessor :record })
      stub_const('ActiveRecord::RecordNotUnique', Class.new(StandardError))
      stub_const('ActiveRecord::RangeError', Class.new(StandardError))
      stub_const('ActiveModel::RangeError', Class.new(StandardError))
      stub_const('SaveTool', Class.new(described_class) do
        argument :error, :string

        def call(error:) = raise(error.constantize.new.tap { |raised| raised.record = context[:record] if raised.respond_to?(:record=) })
      end)
    end
    let(:context) { { record: invalid_record } }

    def message_for(error) = call(error:)[:result].then { |result| [result[:isError], result[:content].sole[:text]] }

    it 'answers a missing, invalid, duplicate or out-of-range record' do
      errors = %w[ActiveRecord::RecordNotFound ActiveRecord::RecordInvalid ActiveRecord::RecordNotUnique
                  ActiveRecord::RangeError ActiveModel::RangeError]
      expect(errors.map { |error| message_for(error) }).to eq(
        [[true, 'Not found.'], [true, 'Name is blank and Amount is negative'],
         [true, 'A record with these values already exists.'], [true, 'Numeric value out of range.'],
         [true, 'Numeric value out of range.']],
      )
    end

    it 'ships the French messages' do
      I18n.with_locale(:fr) do
        expect(%w[ActiveRecord::RecordNotFound ActiveRecord::RecordNotUnique].map { |error| message_for(error) }).to eq(
          [[true, 'Introuvable.'], [true, 'Un enregistrement avec ces valeurs existe déjà.']],
        )
      end
    end

    it "lets the app's translation win" do
      I18n.with_locale(:fr) { expect(message_for('ActiveModel::RangeError')).to eq([true, 'Hors bornes.']) }
    end

    it "lets the app's own rescue_from win" do
      tool = stub_const('LookupTool', Class.new(tool_class) { rescue_from('ActiveRecord::RecordNotFound') { 'Nothing yet' } })
      expect(tool.new(context:).call_mcp(error: 'ActiveRecord::RecordNotFound').content.sole[:text]).to eq('Nothing yet')
    end
  end

  context 'when call raises another exception' do
    let(:tool_class) { FailingTool }

    it 'masks it as a JSON-RPC internal error' do
      expect(response[:error][:message]).not_to include('secret internals')
    end
  end

  context 'with an unsupported return type' do
    let(:tool_class) { stub_const('BadTool', Class.new(described_class) { def call = Object.new }) }

    it 'reports a TypeError' do
      response
      expect(reported.first).to be_a(TypeError).and have_attributes(message: /BadTool#call or its rescue_from handler must return/)
    end
  end

  it 'raises NotImplementedError from the base call' do
    expect { described_class.new(context:).call }.to raise_error(NotImplementedError)
  end
end
