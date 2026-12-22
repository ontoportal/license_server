require 'test_helper'
require 'minitest/mock'

# After login, the user goes back to the page that asked for it, but only if
# that page is on this server. The API login is stubbed.
class LoginRedirectTest < ActionDispatch::IntegrationTest
  def user(admin: false)
    ApiUser.new(username: 'jdoe', apikey: 'fake', roles: admin ? ['ADMINISTRATOR'] : ['LIBRARIAN'],
                first_name: 'Jane', last_name: 'Doe', email: 'jdoe@example.org')
  end

  def log_in(as: user)
    BioportalApi.stub(:authenticate, [as, nil]) do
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
    BioportalApi.stub(:find_user, user) do
      get '/login_as/jdoe', headers: { 'Referer' => 'https://evil.example/x' }
    end
    assert_redirected_to '/'
  end
end
