# frozen_string_literal: true

# == Schema Information
#
# Table name: sk_requests
#
#  id              :bigint           not null, primary key
#  party_unit_id   :bigint           not null
#  requested_by_id :bigint           not null
#  status          :integer          default(0), not null
#  downloaded_at   :datetime
#  uploaded_at     :datetime
#  approved_at     :datetime
#  notes           :text
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#

class SkRequest < ApplicationRecord
  # Enums
  enum :status, {
    pending: 0,      # Request dibuat, menunggu DPP
    downloaded: 1,   # SK blank sudah didownload oleh DPP
    uploaded: 2,     # SK signed sudah diupload oleh DPP
    approved: 3      # SK sudah diapprove (final)
  }, prefix: true

  # Associations
  belongs_to :party_unit
  belongs_to :requested_by, class_name: 'User'
  has_one_attached :signed_sk # SK yang sudah ditandatangani

  # Validations
  validates :status, presence: true

  # Scopes
  scope :pending, -> { where(status: :pending) }
  scope :completed, -> { where(status: :approved) }
  scope :for_dpp, -> { joins(:party_unit).where.not(party_units: { unit_type: :dpp }) }

  # Instance Methods
  def mark_as_downloaded!
    update!(status: :downloaded, downloaded_at: Time.current)
  end

  def mark_as_uploaded!
    update!(status: :uploaded, uploaded_at: Time.current)
  end

  def mark_as_approved!
    update!(
      status: :approved,
      approved_at: Time.current
    )

    # Update party unit SK status
    party_unit.update!(sk_status: :sk_approved)
  end

  def can_upload_signed_sk?
    status_pending? || status_downloaded?
  end

  def can_approve?
    status_uploaded?
  end

  # Display helpers
  def status_badge_class
    case status.to_sym
    when :pending then 'warning'
    when :downloaded then 'info'
    when :uploaded then 'primary'
    when :approved then 'success'
    else 'secondary'
    end
  end
end
