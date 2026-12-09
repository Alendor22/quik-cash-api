# Boot check: the API must answer a CORS preflight from the deployed frontend.
# Run with: bin/rails runner script/check_cors.rb
origin = ENV.fetch('CORS_CHECK_ORIGIN', 'https://quickcash.alendor.dev')
env = Rack::MockRequest.env_for(
  '/api/v1/persist',
  method: 'OPTIONS',
  'HTTP_ORIGIN' => origin,
  'HTTP_ACCESS_CONTROL_REQUEST_METHOD' => 'GET',
  'HTTP_ACCESS_CONTROL_REQUEST_HEADERS' => 'authorization'
)
_status, headers, _body = Rails.application.call(env)
allowed = headers['Access-Control-Allow-Origin'] || headers['access-control-allow-origin']
abort "CORS preflight from #{origin} was not allowed (got #{allowed.inspect})" unless allowed == origin
puts "CORS preflight OK for #{origin}"
