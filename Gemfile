source 'https://rubygems.org'

gemspec

rails_version = ENV.fetch('RAILS_VERSION', '~> 8.1.0')
gem 'actionpack', rails_version
gem 'railties', rails_version
# activesupport 7.2.3 and 8.0.5.1 pass quirks_mode:, which json 3.0+ rejects.
gem 'json', '< 3' if rails_version.match?(/7\.2|8\.0/)

gem 'rake'
gem 'rspec-rails'

# Curated dev/CI tooling — pulls in rubocop-rails-omakase, rubocop-rspec,
# brakeman, bundler-audit, ruby_audit, reek, flog, flay, simplecov,
# undercover. All pins live in the meta-gem; bumping a tool here is
# `bundle update guardian-ci`.
# https://github.com/fluence-eu/guardian-ci
gem 'guardian-ci', require: false
