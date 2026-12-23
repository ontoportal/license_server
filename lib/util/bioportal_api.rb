require 'net/http'
require 'json'

# The two calls the license server makes to the BioPortal (or AgroPortal) API,
# at $BP_REST_URL with the server's $API_KEY. They replace ontologies_api_client,
# which pinned an exact Rails version for these two calls.
module BioportalApi
  TIMEOUT = 60 # seconds, as ontologies_api_client used
  NETWORK_ERRORS = [Net::OpenTimeout, Net::ReadTimeout, SocketError, SystemCallError,
                    OpenSSL::SSL::SSLError, EOFError].freeze

  # The API gave no usable answer, so nothing can be said about the user.
  class Unavailable < StandardError; end

  module_function

  # Checks a username and password. Returns [ApiUser, nil] on success, or
  # [nil, message] with the API's error message.
  def authenticate(username, password)
    status, body = request(Net::HTTP::Post, '/users/authenticate',
                           { user: username, password: password, include: 'all' })
    if status == 200 && body.is_a?(Hash) && body['apikey'].present?
      [ApiUser.from_api(body), nil]
    elsif status.zero? || status >= 500
      [nil, 'The BioPortal service is not responding. Please try again later.']
    else
      [nil, error_message(body) || 'Invalid username/password combination']
    end
  end

  # The user with this username, or nil if the API says there is none (404).
  # Raises Unavailable for anything else (network error, 5xx, refused API key…):
  # an outage must not be taken for a user who no longer exists.
  def find_user(username)
    status, body = request(Net::HTTP::Get, "/users/#{ERB::Util.url_encode(username)}")
    return ApiUser.from_api(body) if status == 200 && body.is_a?(Hash) && body['username']

    message = "BioportalApi.find_user(#{username}): HTTP #{status} #{error_message(body)}".strip
    Rails.logger.warn message
    raise Unavailable, message unless status == 404

    nil
  end

  # [HTTP status, parsed JSON body]; status 0 when the API cannot be reached.
  def request(method, path, payload = nil)
    uri = URI("#{$BP_REST_URL.to_s.chomp('/')}#{path}")
    req = method.new(uri)
    req['Accept'] = 'application/json'
    req['Authorization'] = "apikey token=#{$API_KEY}"
    if payload
      req['Content-Type'] = 'application/json'
      req.body = payload.to_json
    end
    res = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https',
                          open_timeout: TIMEOUT, read_timeout: TIMEOUT) do |http|
      http.request(req)
    end
    [res.code.to_i, parse(res.body)]
  rescue *NETWORK_ERRORS => e
    Rails.logger.error "BioportalApi #{method::METHOD} #{path}: #{e.class}: #{e.message}"
    [0, nil]
  end

  def parse(body)
    body.present? ? JSON.parse(body) : nil
  rescue JSON::ParserError
    nil
  end

  def error_message(body)
    return nil unless body.is_a?(Hash)
    Array(body['errors']).first.presence || body['error'].presence
  end
end
