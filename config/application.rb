require_relative 'boot'

# Only the frameworks the app uses: no Active Storage, no Action Cable.
require 'rails'
require 'active_model/railtie'
require 'active_job/railtie'
require 'active_record/railtie'
require 'action_controller/railtie'
require 'action_mailer/railtie'
require 'action_view/railtie'
require 'sprockets/railtie'
require 'rails/test_unit/railtie'

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module LicenseServer
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.0
    # Keep <input type="submit"> in button_to (the 7.0 default renders <button>):
    # the .button styles and the pages were made with it.
    config.action_view.button_to_generates_button_tag = false

    # Rails 7.2 no longer reads config/secrets.yml, where the servers keep
    # secret_key_base (see MIGRATION.md). Read it here; SECRET_KEY_BASE wins.
    secrets_file = File.expand_path('secrets.yml', __dir__)
    if ENV['SECRET_KEY_BASE'].to_s.empty? && File.exist?(secrets_file)
      secrets = YAML.safe_load(ERB.new(File.read(secrets_file)).result, aliases: true) || {}
      key = secrets.dig(Rails.env, 'secret_key_base')
      config.secret_key_base = key if key.present?
    end
    config.eager_load_paths << Rails.root.join('lib/util')

    # Settings in config/environments/* take precedence over those specified here.
    # Application configuration should go into files in config/initializers
    # -- all .rb files in that directory are automatically loaded.
  end
end
