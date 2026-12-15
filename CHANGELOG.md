# Changelog

All notable changes to this project will be documented in this file.

## [2026.12.15.110917] - 2026-12-15

### Added

- `ActiveRecord::RecordNotUnique` raised by a tool answers an error result with `action_model_context.errors.record_not_unique`, and `ActiveRecord::RangeError` and `ActiveModel::RangeError` with `action_model_context.errors.out_of_range`
- The gem ships its error messages in English and French, loaded before the app's `config/locales`, so that a key of the app wins

### Changed

- `action_model_context.errors.record_not_found` has no `default:` any more: the message comes from the gem's translations, "Not found." in English and "Introuvable." in French

## [2026.12.15.102053] - 2026-12-15

### Added

- `mcp_tools`, a private hook of `ActionModelContext::Server` like `mcp_context`: the tool classes a request lists and may call, the concrete subclasses of `ApplicationTool` by default; a tool left out is unknown to the client
- `read_only!` and `writes!(destructive: false)` on tools, which declare the annotations of a tool that reaches only the app's own data
- `ActiveRecord::RecordNotFound` and `ActiveRecord::RecordInvalid` raised by a tool answer an error result: the first with `action_model_context.errors.record_not_found` ("Not found." by default), the second with the record's `errors.full_messages.to_sentence`; a `rescue_from` of the app for the same class wins

## [2026.11.02.161253] - 2026-11-02

First release.

### Added

- Tools, resources, resource templates and prompts as plain Ruby classes under `app/mcp/`, served by the `ActionModelContext::Server` controller concern over the SDK's Streamable HTTP transport, stateless with JSON responses
- `argument` on tools takes `required:`, `null:` and any JSON Schema 2020-12 keyword, in snake_case or camelCase; `arguments_from` declares the arguments from a JSON Schema `properties` hash
- Titles and descriptions of primitives and their arguments read from I18n in the current locale, with Rails fallbacks
- `rescue_from` on primitives; unhandled failures are reported through `Rails.error`
- OAuth through `config.action_model_context.oauth`: the RFC 9728 Protected Resource Metadata document, served under the app's path prefix, bearer token checks with `token_verifier`, and 401 and 403 challenges that point to the document
- Generators for the install, tools, resources and prompts, with their RSpec or Minitest tests
- `ActionModelContext::TestHelper#call_tool`
