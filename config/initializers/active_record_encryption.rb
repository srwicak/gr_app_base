# frozen_string_literal: true

# Configuration for Active Record Encryption
# Required for encrypted fields (NIK, Phone, Address) in Member and User models

Rails.application.configure do
  # In production, these should be set via Environment Variables or Credentials
  # For development/test, we fallback to static keys if not present

  config.active_record.encryption.primary_key = ENV.fetch('ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY') do
    'development_primary_key_must_be_at_least_32_bytes_long!!!!!'
  end

  config.active_record.encryption.deterministic_key = ENV.fetch('ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY') do
    'development_deterministic_key_must_be_at_least_32_bytes!!!!!'
  end

  config.active_record.encryption.key_derivation_salt = ENV.fetch('ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT') do
    'development_salt_must_be_at_least_32_bytes_long_too!!!!!!!!!'
  end
end
