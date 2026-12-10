# Be sure to restart your server when you modify this file.

# Avoid CORS issues when API is called from the frontend app.
# Handle Cross-Origin Resource Sharing (CORS) in order to accept cross-origin AJAX requests.

# Read more: https://github.com/cyu/rack-cors

Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allow do
    # Set CORS_ORIGINS to comma-separated deployed frontend origins,
    # e.g. https://quickcash.alendor.dev,http://localhost:3000
    origins(*ENV.fetch('CORS_ORIGINS', 'http://localhost:3000').split(',').map(&:strip).reject(&:empty?))

    resource '*',
      headers: :any,
      methods: [:get, :post, :put, :patch, :delete, :options, :head]
  end
end
