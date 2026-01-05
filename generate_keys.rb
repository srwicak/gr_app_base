require 'securerandom'

keys = {
  'ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY' => SecureRandom.hex(16),
  'ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY' => SecureRandom.hex(16),
  'ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT' => SecureRandom.hex(16)
}

File.open('.env', 'a') do |f|
  f.puts "\n# Active Record Encryption Keys"
  keys.each do |key, value|
    f.puts "#{key}=#{value}"
  end
end
