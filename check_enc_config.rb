begin
  puts 'Checking Encryption Config...'
  config = Rails.application.config.active_record.encryption
  puts "Primary Key Present: #{config.primary_key.present?}"
  puts "Primary Key Value: #{config.primary_key}" if config.primary_key.present?
  puts "Deterministic Key Present: #{config.deterministic_key.present?}"
  puts "Key Derivation Salt Present: #{config.key_derivation_salt.present?}"
rescue StandardError => e
  puts "Error: #{e.message}"
end
