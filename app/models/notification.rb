# frozen_string_literal: true

# == Schema Information
#
# Table name: notifications
#
#  id                :bigint           not null, primary key
#  user_id           :bigint           not null              # Target user
#  party_unit_id     :bigint                                 # Related party unit
#  actor_id          :bigint                                 # User who triggered
#  notification_type :string           not null              # sk_request, sk_uploaded, etc
#  title             :string           not null
#  message           :text
#  action_url        :string                                 # URL to navigate
#  metadata          :jsonb                                  # Additional data
#  read_at           :datetime                               # When read
#  dismissed_at      :datetime                               # When dismissed
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#

class Notification < ApplicationRecord
  # Notification Types
  TYPES = {
    sk_request: 'sk_request',           # Unit requested SK
    sk_downloaded: 'sk_downloaded',     # DPP downloaded blank SK
    sk_uploaded: 'sk_uploaded',         # DPP uploaded signed SK
    sk_approved: 'sk_approved',         # SK was approved
    document_validated: 'document_validated',
    member_registered: 'member_registered',
    unit_submitted: 'unit_submitted',
    general: 'general'
  }.freeze

  # Associations
  belongs_to :user
  belongs_to :party_unit, optional: true
  belongs_to :actor, class_name: 'User', optional: true

  # Validations
  validates :notification_type, presence: true, inclusion: { in: TYPES.values }
  validates :title, presence: true

  # Scopes
  scope :unread, -> { where(read_at: nil) }
  scope :read, -> { where.not(read_at: nil) }
  scope :not_dismissed, -> { where(dismissed_at: nil) }
  scope :recent, -> { order(created_at: :desc) }
  scope :by_type, ->(type) { where(notification_type: type) }
  scope :for_user, ->(user) { where(user: user) }

  # Check if notification is read
  def read?
    read_at.present?
  end

  # Check if notification is dismissed
  def dismissed?
    dismissed_at.present?
  end

  # Mark as read
  def mark_as_read!
    update!(read_at: Time.current) unless read?
  end

  # Mark as dismissed
  def dismiss!
    update!(dismissed_at: Time.current) unless dismissed?
  end

  # Class methods for creating specific notifications

  # Notify DPP when a unit requests SK
  def self.notify_sk_requested(party_unit:, requested_by:)
    # Find DPP unit
    dpp = PartyUnit.find_by(unit_type: :dpp)
    return unless dpp

    # Find parent unit for notification routing
    target_unit = determine_sk_target_unit(party_unit)
    return unless target_unit

    # Notify all admins in target unit
    target_unit.users.where(role: %i[super_admin sekretariat_pusat admin]).find_each do |user|
      create!(
        user: user,
        party_unit: party_unit,
        actor: requested_by,
        notification_type: TYPES[:sk_request],
        title: 'Permintaan SK Baru',
        message: "#{party_unit.name} mengajukan pembuatan Surat Keputusan (SK). Silakan download, tanda tangan, dan upload kembali.",
        action_url: Rails.application.routes.url_helpers.dashboard_unit_path(party_unit),
        metadata: {
          unit_type: party_unit.unit_type,
          region_name: party_unit.region&.name
        }
      )

      # Broadcast via ActionCable if available
      broadcast_to_user(user)
    end
  end

  # Notify unit when SK has been uploaded/signed
  def self.notify_sk_uploaded(party_unit:, uploaded_by:)
    # Notify all users in the requesting unit
    party_unit.users.find_each do |user|
      create!(
        user: user,
        party_unit: party_unit,
        actor: uploaded_by,
        notification_type: TYPES[:sk_uploaded],
        title: 'SK Telah Ditandatangani',
        message: "Surat Keputusan untuk #{party_unit.name} telah ditandatangani dan diupload. SK dapat didownload dari dashboard.",
        action_url: Rails.application.routes.url_helpers.dashboard_unit_path(party_unit),
        metadata: {
          uploaded_at: Time.current.iso8601
        }
      )

      broadcast_to_user(user)
    end
  end

  # Notify when SK is approved
  def self.notify_sk_approved(party_unit:, approved_by:)
    party_unit.users.find_each do |user|
      create!(
        user: user,
        party_unit: party_unit,
        actor: approved_by,
        notification_type: TYPES[:sk_approved],
        title: 'SK Disetujui',
        message: "Surat Keputusan untuk #{party_unit.name} telah disetujui dan resmi berlaku.",
        action_url: Rails.application.routes.url_helpers.dashboard_unit_path(party_unit),
        metadata: {
          approved_at: Time.current.iso8601
        }
      )

      broadcast_to_user(user)
    end
  end

  private_class_method def self.determine_sk_target_unit(party_unit)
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

  private_class_method def self.broadcast_to_user(user)
    # Broadcast via ActionCable if the channel exists
    if defined?(NotificationsChannel)
      ActionCable.server.broadcast(
        "notifications_#{user.id}",
        {
          type: 'new_notification',
          count: user.notifications.unread.count
        }
      )
    end
  rescue StandardError => e
    Rails.logger.warn("Failed to broadcast notification: #{e.message}")
  end
end
