require 'openssl'
require 'base64'
require 'uuid'

class LicensesController < ApplicationController
  NOT_NOTIFIED = 'the user has not been notified: the BioPortal service is not responding.'.freeze

  layout 'main'
  before_action :check_access
  before_action :check_license_exists
  before_action :check_for_cancel, :only => [:create, :update]
  before_action :init_license_purposes
  before_action :init_max_ids, :only => [:index, :show]

  def index
    render_licenses
    render action: :index
  end

  def new
    @license = License.new

    unless helpers.current_user_admin?
      @license.first_name = session[:user].first_name.to_s.strip.presence
      @license.last_name = session[:user].last_name.to_s.strip.presence
    end
  end

  def edit
    @license = License.find(params[:id])

    # for non-admins allow editing only in "pending" state
    if helpers.current_user_admin? || @license.approval_status == License.approval_statuses[:pending]
      render action: :edit
    else
      render action: :show
    end
  end

  def show
    @license = License.find_by(id: params[:id])
    @license.latest = (@license.id == @max_ids[@license.appliance_id])
    render action: :show
  end

  def approve
    error = approve_license(params[:id])

    if error.empty?
      flash[:success] = "License with ID: #{params[:id]} has been approved. The user has been notified."
    else
      flash[:error] = error
    end
    redirect_to licenses_path
  end

  def disapprove
    license = License.find(params[:id])
    license.approval_status = License.approval_statuses[:disapproved]
    license.valid_date = nil
    license.license_key = nil
    license.save
    success = "License with ID: #{license.id} has been disapproved"
    mail_user, unavailable = find_user_to_email(license)

    if unavailable
      flash[:error] = "#{success}, but #{NOT_NOTIFIED} To send the email, disapprove it again later."
    elsif mail_user
      # notify user of application disapproved
      NotifierMailer.with(user: mail_user, license: license).license_request_disapproved.deliver_now
      flash[:success] = "#{success}. The user has been notified. Please contact them at #{mail_user.email} with additional detail."
    else
      flash[:error] = "#{success}, but the user #{license.bp_username} no longer exists in our system."
    end
    redirect_to licenses_path
  end

  def renew
    license = License.find(params[:id])
    license.id = nil
    @license = license
    render action: :new
  end

  def create
    save_license_from_params

    if @errors[:error]
      render action: :new
    else
      success = "New #{license_id_msg(@license)} has been successfully created."
      error = ''
      # @bp_user: found by validate
      mail_user = helpers.current_user_admin? ? @bp_user : session[:user]
      # notify user of application received, but only if it's not yet approved,
      # which can happen when an admin creates an application for someone else
      NotifierMailer.with(user: mail_user, license: @license).license_request_submitted.deliver_now unless @license.approval_status == License.approval_statuses[:approved]
      # notify admin of application received unless admin herself is the one
      # creating the request for someone else
      NotifierMailer.with(license: @license).license_request_submitted_admin.deliver_now unless helpers.current_user_admin?

      if @license.approval_status == License.approval_statuses[:approved]
        params[:id] = @license.id
        error = approve_license(@license.id)
        success << ' A license key has been generated and emailed to the user.' if error.empty?
      end
      flash[:success] = success unless success.empty?
      flash[:error] = error unless error.empty?
      redirect_to licenses_path
    end
  end

  def update
    save_license_from_params

    if @errors[:error]
      render action: :edit
    else
      flash[:success] = "#{license_id_msg(@license)} has been successfully updated."
      redirect_to licenses_path
    end
  end

  def destroy
    license = License.find(params[:id])
    license.destroy!
    flash[:success] = "License with ID: #{params[:id]} has been deleted."
    redirect_to licenses_path
  end

  private

  def render_licenses
    lic_arr = nil
    lic_hash = {}

    if helpers.current_user_admin?
      lic_arr = License.order('approval_status DESC, id DESC')
    else
      lic_arr = License.order('approval_status DESC, id DESC').where(bp_username: session[:user].username)
    end

    lic_arr.each do |lic|
      color = lic.appliance_id[0..5]
      lic.row_color = color == $LEGACY_APPLIANCE_ID[0..5] ? '' : color.paint.spin(30).opacity(0.1).to_rgb
      lic.latest = (lic.id == @max_ids[lic.appliance_id])

      if lic_hash[lic.appliance_id]
        lic_hash[lic.appliance_id] << lic
      else
        lic_hash[lic.appliance_id] = [lic]
      end
    end

    @licenses = lic_hash.values.flatten
  end

  def approve_license(id)
    error = ''
    license = License.find(id)
    license.approval_status = License.approval_statuses[:approved]

    # generate valid date and license key only the first time
    if license.valid_date.nil? || license.license_key.nil?
      valid_date = Date.today + $LICENSE_VALIDITY_MONTHS.months
      license.valid_date = valid_date
      private_key = File.read($PRIVATE_KEY_FILE)
      raw_data = "#{license.appliance_id};#{license.organization};#{valid_date}"
      lic_key = EncryptionUtil.encrypt(private_key, raw_data)
      license.license_key = lic_key
    end
    license.save
    mail_user, unavailable = find_user_to_email(license)

    if unavailable
      error = "License with ID: #{license.id} has been approved, but #{NOT_NOTIFIED} To send the email, approve it again later."
    elsif mail_user
      # notify user of application approved
      NotifierMailer.with(user: mail_user, license: license).license_request_approved.deliver_now
    else
      error = "License with ID: #{license.id} has been approved, but the user #{license.bp_username} no longer exists in our system."
    end
    error
  end

  # [user, unavailable]: the license's user, or nil if there is none or the API
  # cannot tell (unavailable is then true).
  def find_user_to_email(license)
    [helpers.find_user_by_bp_username(license.bp_username), false]
  rescue BioportalApi::Unavailable
    [nil, true]
  end

  def save_license_from_params()
    params[:license].permit!

    if params[:id]
      @license = License.find(params[:id])
    else
      @license = License.new
    end

    params[:license][:bp_username] ||= session[:user].username
    @license.assign_attributes(params[:license])
    @errors = validate(params[:license])

    unless @errors[:error]
      if @license.valid?
        @license.save
      else
        @errors = response_errors(@license.errors)
      end
    end
  end

  def check_access()
    if helpers.logged_in?
      if !helpers.current_user_admin? && params[:id]
        license = License.find_by(id: params[:id])
        render file: 'public/403.html', status: :forbidden if license.nil? || license.bp_username != session[:user].username
      end
    else
      redirect_to controller: 'login', action: 'index', redirect: request.url
    end
  end

  def check_license_exists()
    if helpers.current_user_admin? && params[:id]
      license = @license || License.find_by(id: params[:id])
      render file: 'public/404.html', status: :not_found if license.nil?
    end
  end

  def check_for_cancel()
    if params[:cancel] == "Cancel"
      redirect_to licenses_path
    end
  end

  def init_license_purposes()
    @license_purposes = LicensePurpose.all.order(:sort_order)
  end

  def init_max_ids()
    if helpers.current_user_admin?
      max_id_sql = "SELECT appliance_id, MAX(id) FROM licenses GROUP BY appliance_id"
    else
      max_id_sql = "SELECT appliance_id, MAX(id) FROM licenses WHERE bp_username = '#{session[:user].username}' GROUP BY appliance_id"
    end

    max_ids_raw = License.connection.select_all(max_id_sql)
    @max_ids = max_ids_raw.rows.to_h
  end

  def validate(params)
    errors = {}
    err_hash = OpenStruct.new
    re = Regexp.new("^#{$LEGACY_APPLIANCE_ID}-[0-9a-z]+$").freeze
    uid_valid = re.match?(params[:appliance_id]) || UUID.validate(params[:appliance_id])

    unless uid_valid
      error = OpenStruct.new appliance_id_invalid: "#{params[:appliance_id]} is not a valid Appliance ID"
      err_hash[:license_appliance_id] = error
    end

    begin
      @bp_user = helpers.find_user_by_bp_username(params[:bp_username])

      unless @bp_user
        error = OpenStruct.new username_invalid: "#{params[:bp_username]} is not a valid BioPortal user"
        err_hash[:license_bp_username] = error
      end
    rescue BioportalApi::Unavailable
      error = OpenStruct.new username_not_checked: "The license has not been saved: the BioPortal service is not responding. Please try again later."
      err_hash[:license_bp_username] = error
    end

    errors[:error] = err_hash unless err_hash.to_h.empty?
    errors
  end

  def license_id_msg(license)
    msg = "License"

    if helpers.current_user_admin?
      msg << " with ID: #{license.id}"
    else
      msg << " for Appliance ID: #{license.appliance_id}"
    end
    msg
  end

end
