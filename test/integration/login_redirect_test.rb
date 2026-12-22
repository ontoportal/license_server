require 'test_helper'
require 'minitest/mock'

# After login, the user goes back to the page that asked for it, but only if
# that page is on this server. The API login is stubbed.
class LoginRedirectTest < ActionDispatch::IntegrationTest
  def user(admin: false)
    LinkedData::Client::Models::User.new(values: {
      username: 'jdoe', apikey: 'fake', role: admin ? ['ADMINISTRATOR'] : ['LIBRARIAN'],
      firstName: 'Jane', lastName: 'Doe', email: 'jdoe@example.org'
    })
  end

  def log_in(as: user)
    # A lambda: the client's models answer respond_to?(:call), so stub would call them.
    LinkedData::Client::Models::User.stub(:authenticate, ->(*) { as }) do
      post '/login', params: { user: { username: 'jdoe', password: 'x' } }
    end
  end

  test 'the session cookie is HttpOnly and SameSite=Lax' do
    get '/login'
    cookie = Array(response.headers['Set-Cookie']).join("\n")
    assert_match(/_session_id=/, cookie)
    assert_match(/;\s*httponly/i, cookie)
    assert_match(/;\s*samesite=lax/i, cookie)
  end

  test 'goes back to the page that asked for the login' do
    get '/licenses/new'
    assert_redirected_to %r{\Ahttp://www.example.com/login\?redirect=}
    follow_redirect!
    log_in
    assert_redirected_to 'http://www.example.com/licenses/new'
  end

  test 'ignores a redirect to another site' do
    ['https://evil.example/x', '//evil.example/x'].each do |target|
      reset!
      get '/login', params: { redirect: target }
      log_in
      assert_redirected_to '/licenses', "redirect=#{target}"
    end
  end

  test 'ignores a referer from another site' do
    get '/login', headers: { 'Referer' => 'https://bioportal.example.org/admin' }
    log_in
    assert_redirected_to '/licenses'
  end

  test 'login_as does not follow a referer from another site' do
    log_in(as: user(admin: true))
    LinkedData::Client::HTTP.stub(:get, ->(*) { user }) do
      get '/login_as/jdoe', headers: { 'Referer' => 'https://evil.example/x' }
    end
    assert_redirected_to '/'
  end
end
