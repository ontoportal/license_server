module ApplicationHelper
  def current_user_admin?
    session[:user] && session[:user].admin?
  end

  def logged_in?
    !session[:user].nil?
  end

  # nil if there is no such user; raises BioportalApi::Unavailable if the API
  # cannot tell.
  def find_user_by_bp_username(bp_username)
    return nil if bp_username.blank?
    BioportalApi.find_user(bp_username)
  end
end
