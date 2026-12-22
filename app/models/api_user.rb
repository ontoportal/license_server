# A BioPortal (or AgroPortal) account, as the license server keeps it in the
# session and uses it for emails. Built from the API's JSON by BioportalApi.
class ApiUser
  attr_accessor :username, :email, :first_name, :last_name, :roles, :apikey

  def self.from_api(json)
    new(
      username: json['username'],
      email: json['email'],
      first_name: json['firstName'],
      last_name: json['lastName'],
      roles: Array(json['role']),
      apikey: json['apikey']
    )
  end

  def initialize(username: nil, email: nil, first_name: nil, last_name: nil, roles: [], apikey: nil)
    @username = username
    @email = email
    @first_name = first_name
    @last_name = last_name
    @roles = roles
    @apikey = apikey
  end

  def admin?
    roles.include?('ADMINISTRATOR')
  end
end
