require 'test_helper'
require 'minitest/mock'

# find_user_by_bp_username finds the user to notify by email. These tests stub
# the BioPortal API call: they check the URL requested and how replies are read.
class ApplicationHelperTest < ActionView::TestCase
  test 'requests the user URL under $BP_REST_URL and returns the user' do
    user = OpenStruct.new(username: 'jdoe', email: 'jdoe@example.org')
    requested = nil
    get = lambda do |url, *|
      requested = url
      user
    end

    LinkedData::Client::HTTP.stub(:get, get) do
      assert_same user, find_user_by_bp_username('jdoe')
    end
    assert_equal "#{$BP_REST_URL}/users/jdoe", requested
  end

  test 'returns nil when the API answers with errors' do
    reply = OpenStruct.new(errors: ['Not found'], status: 404)
    LinkedData::Client::HTTP.stub(:get, reply) do
      assert_nil find_user_by_bp_username('nobody')
    end
  end

  test 'returns nil without calling the API for a blank username' do
    fail_get = ->(*) { flunk 'the API should not be called' }
    LinkedData::Client::HTTP.stub(:get, fail_get) do
      assert_nil find_user_by_bp_username('')
      assert_nil find_user_by_bp_username(nil)
    end
  end
end
