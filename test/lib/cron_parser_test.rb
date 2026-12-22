require 'test_helper'

# config/schedule.rb builds the cron line of the expiry reminders with
# CronParser: it keeps the hours and days of $LICENSE_TO_EXPIRE_NOTIFICATION_CRON
# and replaces the minutes. These tests pin that behaviour across fugit versions.
class CronParserTest < ActiveSupport::TestCase
  test 'replaces the minutes and keeps the rest of the expression' do
    {
      '30 10 * * *' => '17 10 * * *',
      '0 8 * * 1' => '17 8 * * 1',
      '15 6 1 * *' => '17 6 1 * *'
    }.each do |expr, expected|
      cron = CronParser::Cron.parse(expr)
      cron.minutes = ['17']
      assert_equal expected, cron.to_cron_s
    end
  end

  test 'derives a minute from a seed' do
    10.times do
      minute = CronParser::Cron.minutes_from_string(SecureRandom.uuid)
      assert_includes 0..59, minute
    end
    assert_equal CronParser::Cron.minutes_from_string('seed'), CronParser::Cron.minutes_from_string('seed')
  end
end
