class LoginController < ApplicationController
  layout 'main'

  def index
    if helpers.logged_in?
      redirect_to licenses_path
    else
      # Sets the redirect properties
      if params[:redirect]
        # Get the original, encoded redirect
        uri = URI.parse(request.url)
        orig_params = Hash[uri.query.split("&").map {|e| e.split("=",2)}].symbolize_keys
        session[:redirect] = orig_params[:redirect]
      else
        session[:redirect] = request.referer
      end
    end
  end

  # logs in a user
  def create
    @errors = validate(params[:user])

    if @errors[:error]
      render action: 'index'
    else
      logged_in_user = LinkedData::Client::Models::User.authenticate(params[:user][:username], params[:user][:password])

      if logged_in_user&.apikey && !logged_in_user.errors && !logged_in_user.error
        login(logged_in_user)
        # Back to the page that asked for the login, if it is on this server.
        # url_from returns nil for another host, so the login cannot send users
        # to another site (and raise_on_open_redirects does not raise).
        redirect = url_from(CGI.unescape(session.delete(:redirect).to_s))
        redirect_to redirect || licenses_path
      else
        error_msg = "Invalid username/password combination"

        if logged_in_user.errors
          error_msg = logged_in_user.errors[0]
        elsif logged_in_user.error
          error_msg = logged_in_user.error
        end
        error = OpenStruct.new login_invalid: error_msg
        dummy_error = OpenStruct.new password_invalid: ""
        @errors = Hash[:error, OpenStruct.new(user_username: error, user_password: dummy_error)]
        render action: 'index'
      end
    end
  end

  # Login as the provided username (only for admin users)
  def login_as
    unless helpers.current_user_admin?
      redirect_to "/"
      return
    end

    bp_username = params[:login_as]
    new_user = helpers.find_user_by_bp_username(bp_username)

    if new_user
      session[:admin_user] = session[:user]
      session[:user] = new_user
      session[:user].apikey = session[:admin_user].apikey
    end

    redirect_back_or_to '/'
  end

  # logs out a user
  def destroy
    session[:user] = nil
    flash[:notice] = "Logged out"
    redirect_to root_path
  end

  private

  def login(user)
    return unless user
    session[:user] = user
    session[:user][:admin] = user.admin?
  end

  def validate(params)
    errors = {}
    err_hash = OpenStruct.new

    if params[:username].nil? || params[:username].length < 1
      error = OpenStruct.new username_invalid: "Please enter a valid username"
      err_hash[:user_username] = error
    end

    if params[:password].nil? || params[:password].length < 1
      error = OpenStruct.new password_invalid: "Please enter a password"
      err_hash[:user_password] = error
    end

    errors[:error] = err_hash unless err_hash.to_h.empty?
    errors
  end
end
