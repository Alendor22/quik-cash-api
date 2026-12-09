require 'digest'
require 'json'
require 'net/http'
require 'openssl'
require 'securerandom'
require 'timeout'
require 'uri'

class ApplicationController < ActionController::API

  def secret
    ENV["TOKEN_SECRET"]
  end

  def render_unauthorized_response
    return if current_user

    render json: { error: "You must be logged in for that action." }, status: :unauthorized
  end

  def current_user
    return @current_user if defined?(@current_user)

    token = request.headers['Authorization'].to_s.split.last
    return @current_user = nil if token.blank?

    algorithm = JWT.decode(token, nil, false).last['alg']
    @current_user = case algorithm
                    when 'RS256'
                      clerk_user_from_token(token)
                    when 'HS256'
                      legacy_user_from_token(token)
                    else
                      nil
                    end
  rescue JWT::DecodeError, JWT::ExpiredSignature, JWT::ImmatureSignature, JWT::InvalidIssuerError,
         JWT::JWKError, URI::InvalidURIError, OpenSSL::SSL::SSLError, SocketError, Timeout::Error
    @current_user = nil
  end

  private

  def legacy_user_from_token(token)
    return nil if secret.blank?

    payload, = JWT.decode(token, secret, true, algorithms: ['HS256'])
    User.find_by(id: payload['user_id'])
  end

  def clerk_user_from_token(token)
    issuer = ENV['CLERK_ISSUER'].to_s
    jwks_url = ENV['CLERK_JWKS_URL'].to_s
    return nil if issuer.blank? || jwks_url.blank?

    uri = URI.parse(jwks_url)
    return nil unless uri.is_a?(URI::HTTPS)

    payload, = JWT.decode(
      token,
      nil,
      true,
      algorithms: ['RS256'],
      jwks: clerk_jwks_loader(jwks_url),
      verify_iss: true,
      iss: issuer,
      required_claims: %w[exp iss sub]
    )

    authorized_origins = ENV.fetch('CLERK_ALLOWED_ORIGINS', ENV.fetch('CORS_ORIGINS', '')).split(',').map(&:strip)
    return nil if payload['azp'].present? && !authorized_origins.include?(payload['azp'])
    return nil if payload['sts'] == 'pending'

    clerk_id = payload['sub'].to_s
    return nil if clerk_id.blank?

    user = User.find_or_initialize_by(clerk_id: clerk_id)
    if user.new_record?
      base_username = payload['email'].presence || payload['preferred_username'].presence || "qc_#{clerk_id.last(12)}"
      username = base_username
      suffix = 1
      while User.exists?(username: username)
        username = "#{base_username}_#{suffix}"
        suffix += 1
      end
      user.username = username
      user.password = SecureRandom.hex(32)
      user.save!
    end
    user
  end

  def clerk_jwks_loader(url)
    lambda do |options|
      cache_key = "clerk_jwks:#{Digest::SHA256.hexdigest(url)}"
      if options[:kid_not_found]
        # Limit forced refreshes so unknown key IDs cannot turn into a request flood.
        last_refresh = Rails.cache.read("#{cache_key}:last_forced_refresh").to_i
        if Time.now.to_i - last_refresh > 300
          Rails.cache.delete(cache_key)
          Rails.cache.write("#{cache_key}:last_forced_refresh", Time.now.to_i, expires_in: 5.minutes)
        end
      end

      Rails.cache.fetch(cache_key, expires_in: 1.hour) do
        jwks_uri = URI.parse(url)
        response = Net::HTTP.start(jwks_uri.host, jwks_uri.port, use_ssl: true, open_timeout: 5, read_timeout: 5) do |http|
          http.get(jwks_uri.request_uri)
        end
        raise JWT::JWKError, 'Unable to load Clerk signing keys' unless response.is_a?(Net::HTTPSuccess)

        keys = JWT::JWK::Set.new(JSON.parse(response.body))
        keys.select! { |key| key[:use].nil? || key[:use] == 'sig' }
        keys
      end
    end
  end
end
