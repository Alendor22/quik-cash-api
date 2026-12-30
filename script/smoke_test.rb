# End-to-end smoke test of the API against a real database.
# Run with: RAILS_ENV=test bin/rails runner script/smoke_test.rb
#
# Signs Clerk-style RS256 session tokens with a throwaway key and seeds the
# JWKS cache with it, so no network access to Clerk is needed.
require 'jwt'
require 'openssl'
require 'json'
require 'digest'

ISSUER = 'https://clerk.example.test'
JWKS_URL = 'https://clerk.example.test/.well-known/jwks.json'
ORIGIN = 'https://quickcash.alendor.dev'
ENV['CLERK_ISSUER'] = ISSUER
ENV['CLERK_JWKS_URL'] = JWKS_URL
ENV['CLERK_ALLOWED_ORIGINS'] = ORIGIN
ENV['TOKEN_SECRET'] ||= 'smoke-test-token-secret'

key = OpenSSL::PKey::RSA.generate(2048)
jwk = JWT::JWK.new(key, kid: 'smoke-key', use: 'sig', alg: 'RS256')
Rails.cache = ActiveSupport::Cache::MemoryStore.new
Rails.cache.write("clerk_jwks:#{Digest::SHA256.hexdigest(JWKS_URL)}",
                  JWT::JWK::Set.new(keys: [jwk.export]), expires_in: 1.hour)

def clerk_token(key, sub:, email:, iss: ISSUER, azp: ORIGIN, exp: 5.minutes.from_now)
  payload = { sub: sub, email: email, iss: iss, azp: azp, exp: exp.to_i, iat: Time.now.to_i, sts: 'active' }
  JWT.encode(payload, key, 'RS256', kid: 'smoke-key')
end

$failures = []
def request(method, path, token: nil, body: nil)
  env = {
    method: method,
    'HTTP_HOST' => 'localhost',
    'HTTP_ORIGIN' => ORIGIN,
    'CONTENT_TYPE' => 'application/json',
    'HTTP_ACCEPT' => 'application/json'
  }
  env['HTTP_AUTHORIZATION'] = "Bearer #{token}" if token
  env[:input] = body.to_json if body
  status, headers, rack_body = Rails.application.call(Rack::MockRequest.env_for(path, env))
  text = +''
  rack_body.each { |part| text << part }
  rack_body.close if rack_body.respond_to?(:close)
  json = (JSON.parse(text) rescue text)
  [status, json, headers]
end

def check(name, ok, detail = nil)
  if ok
    puts "PASS #{name}"
  else
    puts "FAIL #{name} #{detail}"
    $failures << name
  end
end

ActiveRecord::Base.transaction do
  seller = clerk_token(key, sub: 'user_smoke_seller', email: 'seller@example.test')
  buyer = clerk_token(key, sub: 'user_smoke_buyer', email: 'buyer@example.test')

  status, body = request('GET', '/api/v1/listings')
  check 'GET /listings returns 200 []', status == 200 && body == [], [status, body].inspect

  status, = request('GET', '/api/v1/persist')
  check 'persist without token is 401', status == 401, status

  status, body = request('GET', '/api/v1/persist', token: seller)
  check 'persist with Clerk token returns the user', status == 200 && body['username'] == 'seller@example.test', [status, body].inspect
  check 'persist hides password_digest', status == 200 && !body.key?('password_digest'), body.inspect
  seller_id = body.is_a?(Hash) ? body['id'] : nil

  status, body = request('GET', '/api/v1/persist', token: seller)
  check 'persist is idempotent (same user)', status == 200 && body['id'] == seller_id, [status, body].inspect

  bad_iss = clerk_token(key, sub: 'user_smoke_seller', email: 'x', iss: 'https://evil.example')
  status, = request('GET', '/api/v1/persist', token: bad_iss)
  check 'token with wrong issuer is 401', status == 401, status

  bad_azp = clerk_token(key, sub: 'user_smoke_seller', email: 'x', azp: 'https://evil.example')
  status, = request('GET', '/api/v1/persist', token: bad_azp)
  check 'token from another origin is 401', status == 401, status

  expired = clerk_token(key, sub: 'user_smoke_seller', email: 'x', exp: 1.minute.ago)
  status, = request('GET', '/api/v1/persist', token: expired)
  check 'expired token is 401', status == 401, status

  other_key = OpenSSL::PKey::RSA.generate(2048)
  forged = clerk_token(other_key, sub: 'user_smoke_seller', email: 'x')
  status, = request('GET', '/api/v1/persist', token: forged)
  check 'token signed with another key is 401', status == 401, status

  listing = { listing: { item_name: '911', description: 'Porsche', price: 5000 } }
  status, = request('POST', '/api/v1/listings', body: listing)
  check 'create listing without token is 401', status == 401, status

  status, body = request('POST', '/api/v1/listings', token: seller, body: listing)
  check 'create listing with Clerk token is 201', status == 201 && body['seller_id'] == seller_id, [status, body].inspect
  listing_id = body.is_a?(Hash) ? body['id'] : nil

  status, body = request('POST', '/api/v1/listings', token: seller, body: { listing: { item_name: '' } })
  check 'invalid listing is 422', status == 422, [status, body].inspect

  status, body = request('GET', '/api/v1/listings')
  check 'listing appears in index', status == 200 && body.is_a?(Array) && body.any? { |l| l['id'] == listing_id }, [status, body].inspect

  status, body = request('GET', "/api/v1/listings/#{listing_id}")
  check 'show listing includes seller', status == 200 && body.dig('seller', 'id') == seller_id, [status, body].inspect

  status, body = request('PATCH', "/api/v1/listings/#{listing_id}", token: buyer, body: { listing: { sold: true } })
  check 'another user can buy the listing', status == 200 && body['sold'] == true && body['buyer_id'].present?, [status, body].inspect

  status, = request('DELETE', "/api/v1/listings/#{listing_id}", token: buyer)
  check 'buyer cannot delete the listing', status == 403, status

  status, = request('DELETE', "/api/v1/listings/#{listing_id}", token: seller)
  check 'seller can delete the listing', status == 204, status

  status, body = request('POST', '/api/v1/users', body: { username: 'legacy_user', password: 'pw-123456' })
  check 'legacy sign-up returns a token', status == 200 && body['token'].present?, [status, body].inspect
  legacy_token = body.is_a?(Hash) ? body['token'] : nil

  status, body = request('GET', '/api/v1/persist', token: legacy_token)
  check 'legacy HS256 token persists', status == 200 && body['username'] == 'legacy_user', [status, body].inspect

  raise ActiveRecord::Rollback
end

if $failures.any?
  abort "#{$failures.size} smoke check(s) failed: #{$failures.join(', ')}"
end
puts "All smoke checks passed on Rails #{Rails.version}"
