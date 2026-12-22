source 'https://rubygems.org'

git_source(:github) do |repo_name|
  repo_name = "#{repo_name}/#{repo_name}" unless repo_name.include?("/")
  "https://github.com/#{repo_name}.git"
end


# Bundle edge Rails instead: gem 'rails', github: 'rails/rails'
# Only the parts of Rails the app uses. The 'rails' gem would also bring
# Active Storage and Action Cable, which it does not use (and their alerts).
rails_version = '~> 8.0.3'
gem 'actionmailer', rails_version
gem 'actionpack', rails_version
gem 'actionview', rails_version
gem 'activemodel', rails_version
gem 'activerecord', rails_version
gem 'activesupport', rails_version
gem 'railties', rails_version
gem 'sprockets-rails'
# Use mysql as the database for Active Record

# Faraday 1 is kept for now. Since v2.2.0 the client declares faraday-excon and
# faraday-multipart, so Faraday 2 should work: to try as a separate step.
gem 'faraday', '~> 1.10'

gem 'mysql2', '>= 0.3.18', '< 0.6.0'
# gem "mysql2", "~> 0.4.0"
# Use Puma as the app server
gem 'puma', '~> 7.2'
# Use SCSS for stylesheets
gem 'sass-rails', '~> 5.0'
# Use Uglifier as compressor for JavaScript assets
gem 'uglifier', '>= 1.3.0'
# See https://github.com/rails/execjs#readme for more supported runtimes
# gem 'therubyracer', platforms: :ruby

gem 'pry'
gem 'jquery-rails'
gem 'jquery-ui-rails'
gem 'bootstrap', '~> 4.1.0'
gem 'rest-client'
gem 'multi_json'
# No longer default gems from Ruby 3.4 (csv) or 3.5 (ostruct). The app uses
# OpenStruct, and lib/tasks/batch.rake loads csv for every rake task.
gem 'csv'
gem 'ostruct'
gem 'haml'
gem 'dalli'
# MemCacheStore (Rails 7.2.2.1 and 8.0.3) passes its options as a hash, which
# connection_pool 3 no longer accepts. Drop once Rails is a version that supports it.
gem 'connection_pool', '~> 2.5'
gem 'uuid'
gem 'chroma'
gem 'ruby-xxHash'
gem 'fugit'

gem 'activerecord-import', require: false
gem 'whenever', group: :deployment, require: false

# Turbolinks makes navigating your web application faster. Read more: https://github.com/turbolinks/turbolinks
gem 'turbolinks', '~> 5'
# Use Redis adapter to run Action Cable in production
# gem 'redis', '~> 4.0'
# Use ActiveModel has_secure_password
# gem 'bcrypt', '~> 3.1.7'

# Each client version requires one Rails version (activesupport):
# v2.0.2 -> 5.2, v2.0.3 -> 6.0, v2.2.0 -> 6.1, v2.5.x -> 7.0, v2.7.x -> 7.2, v2.9.x -> 8.0
gem 'ontologies_api_client', github: 'ncbo/ontologies_api_ruby_client', tag: 'v2.9.3'


group :development, :test do
  # Rails 8.0.3 predates minitest 6; 5.25+ no longer needs mutex_m (Ruby 3.4).
  gem 'minitest', '~> 5.25'
  # Call 'byebug' anywhere in the code to stop execution and get a debugger console
  gem 'byebug', platforms: [:mri, :mingw, :x64_mingw]
  # Adds support for Capybara system testing and selenium driver
  gem 'capybara', '>= 2.15'
  gem 'selenium-webdriver'
end

# deployment group for jenkins/capistrano deployments
group :deployment, :development do
  # capistrano deployment
  gem 'bcrypt_pbkdf', '>= 1.0', '< 2.0', require: false # https://github.com/miloserdow/capistrano-deploy/issues/42
  gem 'capistrano', '~> 3.17', require: false
  gem 'capistrano-rbenv', require: false
  gem 'capistrano-passenger', require: false
  gem 'capistrano-rails', '~> 1.4', require: false
  gem 'capistrano-rails-db', require: false
  gem 'ed25519', '>= 1.2', '< 2.0', require: false # https://github.com/miloserdow/capistrano-deploy/issues/42
end

group :development do
  # Access an IRB console on exception pages or by using <%= console %> anywhere in the code.
  gem 'listen', '~> 3.3'
  gem 'web-console', '>= 3.3.0'
  # security checks
  gem 'brakeman', require: false
  gem 'rubocop', require: false
end

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem 'tzinfo-data', platforms: [:mingw, :mswin, :x64_mingw, :jruby]
