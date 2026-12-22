ENV['BUNDLE_GEMFILE'] ||= File.expand_path('../Gemfile', __dir__)

require 'bundler/setup' # Set up gems listed in the Gemfile.
# Rails 7.0 uses Logger without requiring it, and concurrent-ruby >= 1.3.5 no
# longer loads it. Remove after the move to Rails 7.1 or later.
require 'logger'
