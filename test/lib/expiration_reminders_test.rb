require 'test_helper'
require 'rake'

# rake batch:send_licence_to_expire_notifications, run daily by cron. A reminder
# is sent once per license: it must not be marked as sent when the API is down.
class ExpirationRemindersTest < ActionMailer::TestCase
  TASK = 'batch:send_licence_to_expire_notifications'.freeze

  setup do
    unless Rake::Task.task_defined?(TASK)
      Rake::Task.define_task(:environment)
      load Rails.root.join('lib/tasks/batch.rake')
    end
    License.delete_all
    @first = expiring('jdoe')
    @second = expiring('asmith')
  end

  def expiring(username)
    License.create!(bp_username: username, first_name: 'Jane', last_name: 'Doe', organization: 'Example',
                    appliance_id: SecureRandom.uuid, approval_status: 'approved', license_key: 'not-a-real-key',
                    valid_date: Date.today + 5, license_purpose: license_purposes(:education))
  end

  def stub_user(username, **reply)
    reply = { status: 200, body: { username: username, email: "#{username}@example.org" }.to_json } if reply.empty?
    stub_request(:get, "#{$BP_REST_URL}/users/#{username}").to_return(**reply)
  end

  def run_task
    Rake::Task[TASK].reenable
    Rake::Task[TASK].invoke
  end

  def recipients
    ActionMailer::Base.deliveries.flat_map(&:to)
  end

  test 'sends each reminder once' do
    stub_user('jdoe')
    stub_user('asmith')
    2.times { run_task }
    assert_equal %w[jdoe@example.org asmith@example.org], recipients
  end

  test 'a reminder that could not be sent is sent by the next run' do
    stub_user('jdoe', status: 502, body: '')
    stub_user('asmith')

    _, err = capture_io { assert_raises(SystemExit) { run_task } }
    assert_match(/not responding \(license IDs: #{@first.id}\)/, err)
    assert_equal %w[asmith@example.org], recipients
    assert_equal [false, true], [@first, @second].map { |l| l.reload.expiration_reminder_sent }

    stub_user('jdoe')
    run_task
    assert_equal %w[asmith@example.org jdoe@example.org], recipients
    assert @first.reload.expiration_reminder_sent
  end

  test 'a user who no longer exists does not stop the task' do
    stub_user('jdoe', status: 404, body: '{}')
    stub_user('asmith')
    run_task
    assert_equal %w[asmith@example.org], recipients
    assert @first.reload.expiration_reminder_sent
  end
end
