require_relative 'boot'

require 'rails/all'

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module GrApp
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.0

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.

    # Set timezone
    config.time_zone = 'Jakarta'
    config.active_record.default_timezone = :local

    # Set locale
    config.i18n.default_locale = :id
    config.i18n.available_locales = %i[id en]

    # ActiveRecord Encryption
    config.active_record.encryption.support_unencrypted_data = true
    config.active_record.encryption.extend_queries = true

    # Configuration for Active Record Encryption
    # Required for encrypted fields (NIK, Phone, Address) in Member and User models
    # In production, these should be set via Environment Variables
    # For development/test, we fallback to static keys if not present
    config.active_record.encryption.primary_key = ENV['ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY'].presence || 'development_primary_key_must_be_at_least_32_bytes_long!!!!!'
    config.active_record.encryption.deterministic_key = ENV['ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY'].presence || 'development_deterministic_key_must_be_at_least_32_bytes!!!!!'
    config.active_record.encryption.key_derivation_salt = ENV['ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT'].presence || 'development_salt_must_be_at_least_32_bytes_long_too!!!!!!!!!'

    # ActiveJob configuration - Use SolidQueue
    config.active_job.queue_adapter = :solid_queue

    # ActiveSupport Cache - Use SolidCache with Redis
    config.cache_store = :solid_cache_store

    # Generator configuration
    config.generators do |g|
      g.orm :active_record, primary_key_type: :bigint
      g.test_framework :rspec,
                       fixtures: false,
                       view_specs: false,
                       helper_specs: false,
                       routing_specs: false,
                       request_specs: true
      g.fixture_replacement :factory_bot, dir: 'spec/factories'
      g.stylesheets false
      g.javascripts false
      g.helper false
    end

    # Active Storage
    config.active_storage.variant_processor = :vips

    # Middleware
    config.middleware.use Rack::Deflater

    # Logging
    config.log_level = :info
    config.log_tags = [:request_id]
  end
end
