# frozen_string_literal: true

# Service to generate WhatsApp deep links with pre-filled messages
# Creates web.whatsapp.com URLs for sending credentials to users

class WhatsappMessageService
  attr_reader :user, :password, :errors

  def initialize(user, password = nil)
    @user = user
    @password = password # Generated password to send
    @errors = []
  end

  # Class method for convenience
  def self.call(user, password = nil)
    new(user, password).call
  end

  # Generate WhatsApp URL with pre-filled message
  def call
    return nil unless valid?

    generate_whatsapp_url
  end

  # Generate the message text only (without URL)
  def message_text
    return nil unless valid?

    generate_message
  end

  private

  def valid?
    if user.nil?
      @errors << 'User is required'
      return false
    end

    if user.whatsapp_number.blank?
      @errors << 'User must have a WhatsApp number'
      return false
    end

    true
  end

  def generate_whatsapp_url
    phone_number = normalize_phone_number(user.whatsapp_number)
    message = generate_message
    encoded_message = CGI.escape(message)

    "https://wa.me/#{phone_number}?text=#{encoded_message}"
  end

  def normalize_phone_number(number)
    # Remove all non-numeric characters
    clean_number = number.gsub(/\D/, '')

    # If starts with 0, replace with 62 (Indonesia)
    clean_number = "62#{clean_number[1..]}" if clean_number.start_with?('0')

    # If doesn't start with country code, add 62
    clean_number = "62#{clean_number}" unless clean_number.start_with?('62')

    clean_number
  end

  def generate_message
    org_name = 'Gerakan Rakyat'
    login_url = Rails.application.routes.url_helpers.new_user_session_url(host: ENV.fetch('APP_HOST', 'localhost:3000'))

    # Use explicitly passed password, or temp_password from DB, or placeholder
    password_text = password || user.try(:temp_password) || '[Hubungi administrator untuk reset password]'
    password_text = '[Hubungi administrator untuk reset password]' if password_text.blank?

    message = <<~MESSAGE
      Selamat datang di #{org_name}!

      Akun Anda telah dibuat dengan informasi berikut:

      User ID: *#{user.user_id}*
      Password: *#{password_text}*
      Unit: #{user.party_unit&.name || 'Tidak ada unit'}

      Link Login: #{login_url}

      PENTING:
      - Segera login dan ganti password Anda
      - Jangan bagikan kredensial ini kepada orang lain
      - Simpan informasi ini dengan aman

      Untuk bantuan, hubungi administrator Anda.

      Terima kasih!
    MESSAGE

    message.strip
  end
end
