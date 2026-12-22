require 'test_helper'

# find_user_by_bp_username finds the user to notify by email. The API is faked
# with WebMock: these tests check the request and how replies are read.
class ApplicationHelperTest < ActionView::TestCase
  test 'requests the user under $BP_REST_URL and returns the user' do
    stub = stub_request(:get, "#{$BP_REST_URL}/users/jdoe")
           .with(headers: { 'Authorization' => "apikey token=#{$API_KEY}" })
           .to_return(status: 200, body: { username: 'jdoe', email: 'jdoe@example.org', role: ['LIBRARIAN'] }.to_json)

    user = find_user_by_bp_username('jdoe')
    assert_requested stub
    assert_equal 'jdoe@example.org', user.email
    assert_not user.admin?
  end

  test 'returns nil when the API answers with errors' do
    stub_request(:get, "#{$BP_REST_URL}/users/nobody")
      .to_return(status: 404, body: { errors: ['Cannot find user with username `nobody`'], status: 404 }.to_json)
    assert_nil find_user_by_bp_username('nobody')
  end

  test 'returns nil without calling the API for a blank username' do
    # WebMock raises on any request that is not stubbed.
    assert_nil find_user_by_bp_username('')
    assert_nil find_user_by_bp_username(nil)
  end
end
