# frozen_string_literal: true

# == Schema Information
#
# Table name: audit_logs
#
#  id            :bigint           not null, primary key
#  action        :string           not null              # create, update, delete, download
#  resource_type :string           not null              # Model name
#  resource_id   :bigint                                 # Resource ID
#  change_data   :jsonb            default({})           # Data changes (diff)
#  user_id       :bigint
#  ip_address    :string
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#

class AuditLog < ApplicationRecord
  # Associations
  belongs_to :user, optional: true

  # Validations
  validates :action, presence: true
  validates :resource_type, presence: true

  # Scopes
  scope :recent, -> { order(created_at: :desc) }
  scope :by_action, ->(action) { where(action: action) }
  scope :by_resource, ->(type, id) { where(resource_type: type, resource_id: id) }
  scope :by_user, ->(user_id) { where(user_id: user_id) }
  scope :today, -> { where('created_at >= ?', Date.current.beginning_of_day) }
  scope :this_week, -> { where('created_at >= ?', 1.week.ago) }
  scope :this_month, -> { where('created_at >= ?', 1.month.ago) }

  # Class methods
  def self.log_action(action:, resource_type:, resource_id:, user:, change_data: {}, ip_address: nil)
    create!(
      action: action,
      resource_type: resource_type,
      resource_id: resource_id,
      user: user,
      change_data: change_data,
      ip_address: ip_address
    )
  rescue StandardError => e
    Rails.logger.error("Failed to create audit log: #{e.message}")
  end

  # Instance methods
  def resource
    return nil unless resource_type.present? && resource_id.present?

    begin
      resource_type.constantize.find_by(id: resource_id)
    rescue NameError, ActiveRecord::RecordNotFound
      nil
    end
  end

  def display_action
    {
      'create' => 'Dibuat',
      'update' => 'Diubah',
      'delete' => 'Dihapus',
      'download' => 'Diunduh',
      'approve' => 'Disetujui',
      'reject' => 'Ditolak'
    }[action] || action.titleize
  end

  def summary
    actor = user&.full_name || 'System'
    "#{actor} #{display_action} #{resource_type} ##{resource_id}"
  end
end
