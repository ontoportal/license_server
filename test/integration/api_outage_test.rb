require 'test_helper'
require 'minitest/mock'

# The admin pages when the BioPortal API is down: the messages must not say that
# the user does not exist, and must say what was saved.
class ApiOutageTest < ActionDispatch::IntegrationTest
  setup do
    admin = ApiUser.new(username: 'admin', apikey: 'fake', roles: ['ADMINISTRATOR'], email: 'admin@example.org')
    BioportalApi.stub(:authenticate, [admin, nil]) do
      post '/login', params: { user: { username: 'admin', password: 'x' } }
    end
    stub_request(:get, %r{\A#{Regexp.escape($BP_REST_URL)}/users/}).to_timeout
  end

  test 'approving saves the approval and says the user was not notified' do
    license = licenses(:approved) # it has a key already: no private key needed
    license.update!(approval_status: 'pending')

    assert_no_emails { post "/licenses/#{license.id}/approve" }
    assert license.reload.approved?
    follow_redirect!
    assert_select '#error_message', /has been approved, but the user has not been notified.*approve it again later/m
  end

  test 'disapproving saves it and says the user was not notified' do
    license = licenses(:pending)
    assert_no_emails { post "/licenses/#{license.id}/disapprove" }
    assert license.reload.disapproved?
    follow_redirect!
    assert_select '#error_message', /has been disapproved, but the user has not been notified/
  end

  test 'a license is not saved when its user cannot be checked' do
    attributes = licenses(:pending).attributes.slice('first_name', 'last_name', 'organization', 'appliance_id',
                                                     'license_purpose_id', 'project_info', 'reason')
    assert_no_difference 'License.count' do
      post '/licenses', params: { license: attributes.merge(bp_username: 'jdoe', approval_status: 'pending') }
    end
    assert_select '.error-msg', /has not been saved: the BioPortal service is not responding/
    assert_no_match(/not a valid BioPortal user/, response.body)
  end

  test 'login_as says that the service is not responding' do
    get '/login_as/jdoe'
    assert_redirected_to '/licenses'
    follow_redirect!
    assert_select '#error_message', /not responding/
  end
end
