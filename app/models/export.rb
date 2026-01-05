# frozen_string_literal: true

# == Schema Information
#
# Table name: exports
#
#  id              :bigint           not null, primary key
#  party_unit_id   :bigint           not null
#  requested_by_id :bigint           not null
#  status          :integer          default("pending")
#  export_type     :string           not null
#  file_count      :integer          default(0)
#  file_size       :bigint           default(0)
#  error_message   :text
#  expires_at      :datetime
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#

class Export < ApplicationRecord
  # Enums
  enum :status, {
    pending: 0,
    processing: 1,
    completed: 2,
    failed: 3
  }, prefix: true

  # Associations
  belongs_to :party_unit
  belongs_to :requested_by, class_name: 'User'

  # ActiveStorage attachment
  has_one_attached :file

  # Validations
  validates :export_type, presence: true
  validates :status, presence: true

  # Scopes
  scope :recent, -> { order(created_at: :desc) }
  scope :active, -> { where(status: %i[pending processing]) }
  scope :ready, -> { where(status: :completed).where('expires_at > ?', Time.current) }

  # Callbacks
  after_create :set_expiration
  after_update :log_completion

  # Instance methods
  def expired?
    expires_at.present? && expires_at < Time.current
  end

  def ready_for_download?
    status_completed? && file.attached? && !expired?
  end

  def file_size_human
    return '0 B' if file_size.zero?

    units = %w[B KB MB GB]
    size = file_size.to_f
    unit_index = 0

    while size >= 1024 && unit_index < units.length - 1
      size /= 1024.0
      unit_index += 1
    end

    "#{size.round(2)} #{units[unit_index]}"
  end

  def mark_as_processing!
    update!(status: :processing)
  end

  def mark_as_completed!(count:, size:)
    update!(
      status: :completed,
      file_count: count,
      file_size: size
    )
  end

  def mark_as_failed!(error)
    update!(
      status: :failed,
      error_message: error.to_s
    )
  end

  private

  def set_expiration
    # Expire after 24 hours
    self.expires_at = 24.hours.from_now if expires_at.nil?
    save if changed?
  end

  def log_completion
    return unless saved_change_to_status? && status_completed?

    AuditLog.create!(
      user: requested_by,
      action: 'export_completed',
      resource_type: 'Export',
      resource_id: id,
      change_data: {
        export_type: export_type,
        file_count: file_count,
        file_size: file_size
      }
    )
  end
end
