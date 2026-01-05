# frozen_string_literal: true

# Service to send WhatsApp notifications to DPP when SK is requested
# Usage:
#   SkNotificationService.notify_sk_requested(party_unit)

class SkNotificationService
  attr_reader :party_unit, :sk_request, :errors

  def initialize(party_unit, sk_request = nil)
    @party_unit = party_unit
    @sk_request = sk_request
    @errors = []
  end

  # Class method for convenience
  def self.notify_sk_requested(party_unit, sk_request)
    new(party_unit, sk_request).notify_sk_requested
  end

  # Notify DPP that a unit has requested SK
  def notify_sk_requested
    dpp_users = find_dpp_users

    if dpp_users.empty?
      @errors << 'No DPP users found with WhatsApp numbers'
      return false
    end

    success_count = 0
    dpp_users.each do |user|
      next unless user.whatsapp_number.present?

      message = generate_sk_request_message(user)
      url = generate_whatsapp_url(user, message)

      # In production, this would actually send the notification
      # For now, we'll just generate the URL that can be opened
      Rails.logger.info("SK Request notification URL for #{user.full_name}: #{url}")

      success_count += 1
    end

    success_count.positive?
  end

  # Notify unit that their SK has been approved
  def self.notify_sk_approved(party_unit)
    new(party_unit).notify_sk_approved
  end

  def notify_sk_approved
    unit_users = party_unit.users.where.not(whatsapp_number: nil)

    if unit_users.empty?
      @errors << 'No users found for this unit with WhatsApp numbers'
      return false
    end

    unit_users.each do |user|
      message = generate_sk_approved_message(user)
      url = generate_whatsapp_url(user, message)

      Rails.logger.info("SK Approved notification URL for #{user.full_name}: #{url}")
    end

    true
  end

  private

  def find_dpp_users
    # Find DPP unit
    dpp = PartyUnit.find_by(unit_type: :dpp)
    return [] unless dpp

    # Get users with appropriate roles
    dpp.users.where(role: %i[super_admin ketua_umum admin])
  end

  def generate_sk_request_message(dpp_user)
    app_host = ENV.fetch('APP_HOST', 'localhost:3000')
    download_url = Rails.application.routes.url_helpers.download_blank_sk_party_unit_url(
      party_unit,
      host: app_host
    )

    <<~MESSAGE
      [Gerakan Rakyat - Notifikasi SK]

      Kepada Yth. #{dpp_user.full_name}

      Unit #{party_unit.name} telah mengajukan pembuatan Surat Keputusan (SK).

      Detail:
      - Unit: #{party_unit.name}
      - Tipe: #{party_unit.unit_type.upcase}
      - Wilayah: #{party_unit.region&.name || '-'}
      - Diminta oleh: #{sk_request&.requested_by&.full_name || 'System'}
      - Tanggal: #{sk_request&.created_at&.strftime('%d %B %Y %H:%M') || Time.current.strftime('%d %B %Y %H:%M')}

      Silakan login ke sistem untuk:
      1. Download SK kosong (belum ditandatangani)
      2. Print dan tanda tangan basah
      3. Scan dan upload kembali

      Link Download SK: #{download_url}

      Terima kasih.
    MESSAGE
  end

  def generate_sk_approved_message(user)
    <<~MESSAGE
      [Gerakan Rakyat - SK Disetujui]

      Kepada Yth. #{user.full_name}

      Surat Keputusan (SK) untuk #{party_unit.name} telah disetujui dan ditandatangani oleh DPP.

      Anda dapat mengunduh SK resmi melalui dashboard unit.

      Terima kasih.
    MESSAGE
  end

  def generate_whatsapp_url(user, message)
    phone_number = normalize_phone_number(user.whatsapp_number)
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
end
