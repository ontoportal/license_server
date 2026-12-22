require 'test_helper'
require 'minitest/mock'

# The test environment turns forgery protection off (config/environments/test.rb);
# these tests turn it on to check that forms need the token from their page.
class ForgeryProtectionTest < ActionDispatch::IntegrationTest
  setup do
    @protection_was = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
  end

  def log_in_as_admin
    admin = LinkedData::Client::Models::User.new(values: {
      username: 'admin', apikey: 'fake', role: ['ADMINISTRATOR'],
      firstName: 'Ada', lastName: 'Admin', email: 'admin@example.org'
    })
    get '/login'
    token = css_select('#login_form input[name="authenticity_token"]').first['value']
    # A lambda: the client's models answer respond_to?(:call), so stub would call them.
    LinkedData::Client::Models::User.stub(:authenticate, ->(*) { admin }) do
      post '/login', params: { authenticity_token: token, user: { username: 'admin', password: 'x' } }
    end
    assert_redirected_to '/licenses'
  end

  teardown do
    ActionController::Base.allow_forgery_protection = @protection_was
  end

  test 'pages carry the CSRF token in a meta tag and in the login form' do
    get '/login'
    assert_response :success
    assert_select 'meta[name="csrf-token"]', 1
    assert_select '#login_form input[name="authenticity_token"]', 1
  end

  test 'a login posted with the token from the form reaches the API' do
    get '/login'
    token = css_select('#login_form input[name="authenticity_token"]').first['value']
    reply = OpenStruct.new(errors: ['Invalid credentials'], error: nil)

    LinkedData::Client::Models::User.stub(:authenticate, reply) do
      post '/login', params: { authenticity_token: token, user: { username: 'jdoe', password: 'wrong' } }
    end
    assert_response :success
    assert_includes response.body, 'Invalid credentials'
  end

  test 'a login posted without a valid token goes back to the login page' do
    fail_auth = ->(*) { flunk 'the API should not be called' }
    LinkedData::Client::Models::User.stub(:authenticate, fail_auth) do
      post '/login', params: { authenticity_token: 'forged', user: { username: 'jdoe', password: 'x' } }
    end
    assert_redirected_to '/login'
  end

  test 'an admin approval posted without a token changes nothing' do
    log_in_as_admin
    license = licenses(:pending)
    assert_no_emails do
      post "/licenses/#{license.id}/approve"
    end
    assert_redirected_to '/login'
    assert_equal 'pending', license.reload.approval_status
    assert_nil license.license_key
  end

  test 'an admin deletion posted with the token from the page goes through' do
    log_in_as_admin
    license = licenses(:pending)
    get "/licenses/#{license.id}"
    token = css_select('meta[name="csrf-token"]').first['content']
    delete "/licenses/#{license.id}", params: { authenticity_token: token }
    assert_redirected_to '/licenses'
    assert_nil License.find_by(id: license.id)
  end

  test 'an approval posted without a token by a visitor changes nothing' do
    license = licenses(:pending)
    assert_no_emails do
      post "/licenses/#{license.id}/approve"
    end
    assert_redirected_to '/login'
    assert_equal 'pending', license.reload.approval_status
    assert_nil license.license_key
  end
end
