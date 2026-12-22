# Be sure to restart your server when you modify this file.

# LicenseServer::Application.config.session_store :cookie_store, key: '_bioportal_web_ui_session'

# Use the database for sessions instead of the cookie-based default,
# which shouldn't be used to store highly confidential information
# (create the session table with "rails generate session_migration")
# same_site: Rack passes an empty same_site to the session cookie, and since
# Rails 7.1 that empty value wins over cookies_same_site_protection: set it here.
LicenseServer::Application.config.session_store ActionDispatch::Session::CacheStore, same_site: :lax
