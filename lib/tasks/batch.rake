require "#{Rails.root}/app/helpers/application_helper"
require 'csv'
require 'activerecord-import'

include ApplicationHelper

namespace :batch do
  desc "Rake job for batch operations"

  task send_licence_to_expire_notifications: :environment do
    today = Date.today.strftime('%Y-%m-%d')
    cutoff_date = (Date.today + $LICENCE_TO_EXPIRE_NUM_DAYS_ADVANCE).strftime('%Y-%m-%d')
    licenses = License.latest_licenses(License.approval_statuses[:approved], "expiration_reminder_sent = false", "valid_date >= '#{today}'", "valid_date <= '#{cutoff_date}'")

    not_checked = []

    licenses.each do |license|
      begin
        mail_user = find_user_by_bp_username(license.bp_username)
      rescue BioportalApi::Unavailable
        # Leave expiration_reminder_sent as it is: the next run tries again.
        not_checked << license.id
        next
      end
      NotifierMailer.with(user: mail_user, license: license).license_to_expire.deliver_now if mail_user
      license.expiration_reminder_sent = true
      license.save
    end

    if not_checked.any?
      abort "Reminders not sent, the BioPortal API is not responding (license IDs: #{not_checked.join(', ')}). The next run will try again."
    end
  end

  task import_initial_data: :environment do
    items = []
    CSV.open('data/ncbo_virtual_appliance_data.csv', 'r:bom|utf-8', headers: true) { |csv| csv.each { |row| items << row.to_h } }
    License.import(items)
  end
end
