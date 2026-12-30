source 'https://rubygems.org'
git_source(:github) { |repo| "https://github.com/#{repo}.git" }

ruby '3.1.7'

# Bundle edge Rails instead: gem 'rails', github: 'rails/rails'
gem 'dotenv-rails', '~> 2.1', '>= 2.1.1'
# Only the Rails frameworks this API uses (no Active Storage, Action Cable,
# Action Mailer, Action Mailbox or Action Text), so their gems stay out of the bundle.
rails_version = '~> 7.2.2'
gem 'activesupport', rails_version
gem 'activemodel', rails_version
gem 'activerecord', rails_version
gem 'activejob', rails_version
gem 'actionpack', rails_version
gem 'actionview', rails_version
gem 'railties', rails_version
# prism 2.x (pulled in by irb) needs Ruby 3.3; stay on 1.x while on Ruby 3.1.
gem 'prism', '< 2'
gem 'nokogiri', '>= 1.16.8'
# Use postgresql as the database for Active Record
gem 'pg', '>= 0.18', '< 2.0'
# Use Puma as the app server
gem 'puma', '~> 6.5'
# Build JSON APIs with ease. Read more: https://github.com/rails/jbuilder
# gem 'jbuilder', '~> 2.7'
# Use Active Model has_secure_password
gem 'bcrypt', '~> 3.1.7'
gem 'jwt', '~> 2.10'

# Reduces boot times through caching; required in config/boot.rb
gem 'bootsnap', '>= 1.18', require: false

# Use Rack CORS for handling Cross-Origin Resource Sharing (CORS), making cross-origin AJAX possible
gem 'rack-cors'
gem "rack", ">= 2.2.3"

group :development, :test do
  # Call 'byebug' anywhere in the code to stop execution and get a debugger console
  gem 'byebug', platforms: [:mri, :mingw, :x64_mingw]
  gem 'pry'
end

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
# gem 'tzinfo-data', platforms: [:mingw, :mswin, :x64_mingw, :jruby]
gem 'active_model_serializers', '~> 0.10.15'

