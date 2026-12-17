require 'test_helper'

# The five emails the server sends. In the test environment Rails keeps them
# in ActionMailer::Base.deliveries: nothing leaves the machine.
class NotifierMailerTest < ActionMailer::TestCase
  User = Struct.new(:email)

  setup do
    @user = User.new('pat@example.org')
  end

  # Both parts must say the same thing: some clients only show the text part.
  def assert_in_both_parts(email, text)
    assert_includes email.text_part.body.decoded, text
    assert_includes email.html_part.body.decoded, ERB::Util.html_escape(text)
  end

  test 'license_request_submitted goes to the user' do
    license = licenses(:pending)
    email = NotifierMailer.with(user: @user, license: license).license_request_submitted

    assert_emails(1) { email.deliver_now }
    assert_equal ['pat@example.org'], email.to
    assert_equal "License Request Received - Appliance ID: #{license.appliance_id}", email.subject
    assert_in_both_parts email, 'Dear Pat,'
    assert_in_both_parts email, 'https://license.example.org/'
  end

  test 'license_request_submitted_admin goes to the admins with the request details' do
    license = licenses(:pending)
    email = NotifierMailer.with(license: license).license_request_submitted_admin

    assert_emails(1) { email.deliver_now }
    assert_equal ['admin@example.org'], email.to
    assert_equal "License Request Submitted - ID: #{license.id}, Appliance ID: #{license.appliance_id}", email.subject
    assert_in_both_parts email, 'https://data.portal.example.org/users/example_user'
    assert_in_both_parts email, 'Non-Profit Research - Individual'
    assert_in_both_parts email, "https://license.example.org/licenses/#{license.id}"
  end

  test 'license_request_approved carries the license key and its end date' do
    license = licenses(:approved)
    email = NotifierMailer.with(user: @user, license: license).license_request_approved

    assert_emails(1) { email.deliver_now }
    assert_equal ['pat@example.org'], email.to
    assert_equal "License Request Approved - Appliance ID: #{license.appliance_id}", email.subject
    assert_in_both_parts email, license.license_key
    assert_in_both_parts email, 'Monday, January 31, 2028'
  end

  test 'license_request_approved keeps a real license key intact' do
    # Real keys are two Base64 blocks with line breaks, '+', '/' and '='.
    license = licenses(:approved)
    key = OpenSSL::PKey::RSA.new(2048)
    license.license_key = EncryptionUtil.encrypt(key.to_pem, "#{license.appliance_id};Example Organization;2028-01-31")
    email = NotifierMailer.with(user: @user, license: license).license_request_approved

    assert_includes email.text_part.body.decoded, license.license_key
    assert_includes email.html_part.body.decoded, license.license_key
  end

  test 'license_request_disapproved goes to the user with the support address' do
    license = licenses(:pending)
    email = NotifierMailer.with(user: @user, license: license).license_request_disapproved

    assert_emails(1) { email.deliver_now }
    assert_equal ['pat@example.org'], email.to
    assert_equal "License Request Needs Additional Info - Appliance ID: #{license.appliance_id}", email.subject
    assert_in_both_parts email, 'support@example.org'
    assert_in_both_parts email, "License Application ID: #{license.id}"
  end

  test 'license_to_expire goes to the user with the end date' do
    license = licenses(:approved)
    email = NotifierMailer.with(user: @user, license: license).license_to_expire

    assert_emails(1) { email.deliver_now }
    assert_equal ['pat@example.org'], email.to
    assert_equal "License Expires Soon - Appliance ID: #{license.appliance_id}", email.subject
    assert_in_both_parts email, 'Monday, January 31, 2028'
    assert_in_both_parts email, 'https://license.example.org/'
  end
end
