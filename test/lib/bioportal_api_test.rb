require 'test_helper'

# The two BioPortal API calls, against a fake API (WebMock). The replies have the
# shape of the real API's (checked against AgroPortal).
class BioportalApiTest < ActiveSupport::TestCase
  AUTH_URL = "#{$BP_REST_URL}/users/authenticate".freeze

  def user_json(**extra)
    { '@id' => "#{$BP_REST_URL}/users/jdoe", 'username' => 'jdoe', 'email' => 'jdoe@example.org',
      'firstName' => 'Jane', 'lastName' => 'Doe', 'role' => ['LIBRARIAN'] }.merge(extra.stringify_keys)
  end

  test 'authenticate posts the credentials as JSON with the API key' do
    stub = stub_request(:post, AUTH_URL)
           .with(body: { user: 'jdoe', password: 'secret', include: 'all' }.to_json,
                 headers: { 'Authorization' => "apikey token=#{$API_KEY}",
                            'Content-Type' => 'application/json', 'Accept' => 'application/json' })
           .to_return(status: 200, body: user_json(apikey: 'user-key', role: ['ADMINISTRATOR']).to_json)

    user, error = BioportalApi.authenticate('jdoe', 'secret')
    assert_requested stub
    assert_nil error
    assert_equal ['jdoe', 'jdoe@example.org', 'Jane', 'Doe', 'user-key'],
                 [user.username, user.email, user.first_name, user.last_name, user.apikey]
    assert user.admin?
  end

  test 'authenticate returns the API message for wrong credentials' do
    stub_request(:post, AUTH_URL)
      .to_return(status: 401, body: { errors: ['Username/password combination invalid'], status: 401 }.to_json)
    assert_equal [nil, 'Username/password combination invalid'], BioportalApi.authenticate('jdoe', 'wrong')
  end

  test 'authenticate does not log in a reply without an API key' do
    stub_request(:post, AUTH_URL).to_return(status: 200, body: user_json.to_json)
    user, error = BioportalApi.authenticate('jdoe', 'secret')
    assert_nil user
    assert_equal 'Invalid username/password combination', error
  end

  test 'authenticate says when the API is down or unreachable' do
    stub_request(:post, AUTH_URL).to_return(status: 502, body: '<html>Bad Gateway</html>')
    assert_match(/not responding/, BioportalApi.authenticate('jdoe', 'secret').last)

    stub_request(:post, AUTH_URL).to_timeout
    assert_match(/not responding/, BioportalApi.authenticate('jdoe', 'secret').last)
  end

  test 'find_user returns the user, or nil if there is none' do
    stub_request(:get, "#{$BP_REST_URL}/users/jdoe").to_return(status: 200, body: user_json.to_json)
    stub_request(:get, "#{$BP_REST_URL}/users/nobody").to_return(status: 404, body: { errors: ['not found'] }.to_json)

    assert_equal 'jdoe@example.org', BioportalApi.find_user('jdoe').email
    assert_nil BioportalApi.find_user('nobody')
  end

  test 'find_user raises when the API cannot tell whether the user exists' do
    url = "#{$BP_REST_URL}/users/jdoe"
    unusable = {
      'network error' => ->(s) { s.to_raise(SocketError) },
      'timeout' => ->(s) { s.to_timeout },
      '502' => ->(s) { s.to_return(status: 502, body: '<html>Bad Gateway</html>') },
      'refused API key' => ->(s) { s.to_return(status: 401, body: { errors: ['Invalid API key'] }.to_json) },
      '200 without a user' => ->(s) { s.to_return(status: 200, body: '<html>Maintenance</html>') }
    }
    unusable.each do |name, reply|
      reply.call(stub_request(:get, url))
      assert_raises(BioportalApi::Unavailable, name) { BioportalApi.find_user('jdoe') }
    end
  end

  test 'find_user escapes the username in the URL' do
    stub = stub_request(:get, "#{$BP_REST_URL}/users/a%20b%2Fc").to_return(status: 404, body: '{}')
    BioportalApi.find_user('a b/c')
    assert_requested stub
  end

  test 'a user survives the session store (Marshal)' do
    user = ApiUser.from_api(user_json(apikey: 'user-key', role: ['ADMINISTRATOR']))
    copy = Marshal.load(Marshal.dump(user))
    assert_equal ['jdoe', 'user-key', true], [copy.username, copy.apikey, copy.admin?]
  end
end
