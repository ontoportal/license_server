ENV['RAILS_ENV'] ||= 'test'
require File.expand_path('../../config/environment', __FILE__)
require 'rails/test_help'
# No real HTTP from the tests: API calls must be stubbed.
require 'webmock/minitest'

# On a server these come from config/license_server_config_<env>.rb, which is
# not in Git and which the test environment does not load. Fake values only.
$ADMIN_EMAIL = 'admin@example.org'
$SUPPORT_EMAIL = 'support@example.org'
$EMAIL_SENDER = 'noreply@example.org'
$BP_REST_URL = 'https://data.portal.example.org'
$API_KEY = 'test-api-key'
# Values from config/license_server_config.rb.sample, for the pages.
$ORG_SITE = 'OntoPortal Appliance License Server'
$LICENSE_VALIDITY_MONTHS = 12
$LEGACY_APPLIANCE_ID = 'legacy-appliance-id'
$LICENCE_TO_EXPIRE_NUM_DAYS_ADVANCE = 15
ActionMailer::Base.default_url_options = { host: 'license.example.org', protocol: 'https' }
ActionMailer::Base.default_options = { from: $EMAIL_SENDER }

class ActiveSupport::TestCase
  # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
  fixtures :all

  # Add more helper methods to be used by all tests here...
end
