# frozen_string_literal: true

# Service to manage SK notification workflow
# - SK Request: Notify parent unit (DPP for DPW/DPD, DPW for DPC)
# - SK Upload: Notify requesting unit
# - SK Approval: Notify requesting unit
#
# Usage:
#   SkNotificationService.notify_sk_requested(party_unit, sk_request)
#   SkNotificationService.notify_sk_uploaded(party_unit, uploaded_by)
#   SkNotificationService.notify_sk_approved(party_unit, approved_by)

class SkNotificationService
  attr_reader :party_unit, :sk_request, :errors

  def initialize(party_unit, sk_request = nil)
    @party_unit = party_unit
    @sk_request = sk_request
    @errors = []
  end

  # Class methods for convenience
  def self.notify_sk_requested(party_unit, sk_request)
    new(party_unit, sk_request).notify_sk_requested
  end

  def self.notify_sk_uploaded(party_unit, uploaded_by)
    new(party_unit).notify_sk_uploaded(uploaded_by)
  end

  def self.notify_sk_approved(party_unit, approved_by)
    new(party_unit).notify_sk_approved(approved_by)
  end

  # Notify parent unit that a unit has requested SK
  # DPW/DPD → notify DPP
  # DPC → notify parent DPW
  def notify_sk_requested
    target_unit = determine_target_unit

    if target_unit.nil?
      @errors << 'Tidak dapat menemukan unit tujuan notifikasi'
      return false
    end

    target_users = find_target_users(target_unit)

    if target_users.empty?
      @errors << 'Tidak ada user yang dapat menerima notifikasi'
      return false
    end

    success_count = 0
    requested_by = sk_request&.requested_by

    target_users.each do |user|
      # Create in-app notification
      notification = create_notification(
        user: user,
        notification_type: Notification::TYPES[:sk_request],
        title: 'Permintaan SK Baru',
        message: generate_sk_request_message(short: true),
        action_url: Rails.application.routes.url_helpers.dashboard_unit_path(party_unit),
        actor: requested_by
      )

      # Send WhatsApp notification if available
      send_whatsapp_notification(user, generate_sk_request_message) if user.whatsapp_number.present?

      success_count += 1 if notification.persisted?
    end

    success_count.positive?
  end

  # Notify requesting unit that SK has been uploaded
  def notify_sk_uploaded(uploaded_by)
    unit_users = party_unit.users

    if unit_users.empty?
      @errors << 'Tidak ada user di unit ini'
      return false
    end

    success_count = 0

    unit_users.each do |user|
      notification = create_notification(
        user: user,
        notification_type: Notification::TYPES[:sk_uploaded],
        title: 'SK Telah Ditandatangani',
        message: "Surat Keputusan untuk #{party_unit.name} telah ditandatangani. Silakan download dari dashboard.",
        action_url: Rails.application.routes.url_helpers.dashboard_unit_path(party_unit),
        actor: uploaded_by
      )

      send_whatsapp_notification(user, generate_sk_uploaded_message) if user.whatsapp_number.present?

      success_count += 1 if notification.persisted?
    end

    success_count.positive?
  end

  # Notify requesting unit that SK has been approved
  def notify_sk_approved(approved_by)
    unit_users = party_unit.users

    unit_users.each do |user|
      create_notification(
        user: user,
        notification_type: Notification::TYPES[:sk_approved],
        title: 'SK Disetujui',
        message: "Surat Keputusan untuk #{party_unit.name} telah disetujui dan resmi berlaku.",
        action_url: Rails.application.routes.url_helpers.dashboard_unit_path(party_unit),
        actor: approved_by
      )

      send_whatsapp_notification(user, generate_sk_approved_message) if user.whatsapp_number.present?
    end

    true
  end

  private

  # Determine which unit should receive the SK notification
  def determine_target_unit
    case party_unit.unit_type.to_sym
    when :dpw, :dpd
      # SK for DPW and DPD goes to DPP
      PartyUnit.find_by(unit_type: :dpp)
    when :dpc
      # SK for DPC goes to parent DPW
      party_unit.ancestors.find_by(unit_type: :dpw)
    else
      nil
    end
  end

  # Find users in target unit who can manage SK
  def find_target_users(target_unit)
    target_unit.users.where(role: %i[super_admin sekretariat_pusat admin])
  end

  def create_notification(user:, notification_type:, title:, message:, action_url:, actor: nil)
    notification = Notification.create!(
      user: user,
      party_unit: party_unit,
      actor: actor,
      notification_type: notification_type,
      title: title,
      message: message,
      action_url: action_url,
      metadata: {
        unit_type: party_unit.unit_type,
        region_name: party_unit.region&.name,
        sk_request_id: sk_request&.id
      }
    )

    # Broadcast via ActionCable
    broadcast_to_user(user)

    notification
  rescue ActiveRecord::RecordInvalid => e
    @errors << "Failed to create notification: #{e.message}"
    Notification.new # Return empty notification
  end

  def broadcast_to_user(user)
    ActionCable.server.broadcast(
      "notifications_#{user.id}",
      {
        type: 'new_notification',
        count: user.notifications.unread.count,
        title: 'Notifikasi Baru'
      }
    )
  rescue StandardError => e
    Rails.logger.warn("Failed to broadcast notification: #{e.message}")
  end

  def generate_sk_request_message(short: false)
    if short
      "#{party_unit.name} mengajukan pembuatan SK. Silakan download, tanda tangan basah, dan upload kembali."
    else
      <<~MESSAGE
        [Gerakan Rakyat - Notifikasi SK]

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

        Terima kasih.
      MESSAGE
    end
  end

  def generate_sk_uploaded_message
    <<~MESSAGE
      [Gerakan Rakyat - SK Ditandatangani]

      Surat Keputusan (SK) untuk #{party_unit.name} telah ditandatangani dan diupload.

      Anda dapat mengunduh SK resmi melalui dashboard unit.

      Terima kasih.
    MESSAGE
  end

  def generate_sk_approved_message
    <<~MESSAGE
      [Gerakan Rakyat - SK Disetujui]

      Surat Keputusan (SK) untuk #{party_unit.name} telah disetujui dan resmi berlaku.

      Anda dapat mengunduh SK melalui dashboard unit.

      Terima kasih.
    MESSAGE
  end

  def send_whatsapp_notification(user, message)
    return unless user.whatsapp_number.present?

    phone_number = normalize_phone_number(user.whatsapp_number)
    encoded_message = CGI.escape(message)
    url = "https://wa.me/#{phone_number}?text=#{encoded_message}"

    Rails.logger.info("SK WhatsApp notification URL for #{user.full_name}: #{url}")

    # In production, this could trigger an actual WhatsApp Business API call
    # For now, we just log the URL
  end

  def normalize_phone_number(number)
    clean_number = number.gsub(/\D/, '')
    clean_number = "62#{clean_number[1..]}" if clean_number.start_with?('0')
    clean_number = "62#{clean_number}" unless clean_number.start_with?('62')
    clean_number
  end
end
