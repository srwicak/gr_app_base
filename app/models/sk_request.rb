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
  validates :sk_number, presence: true, if: :downloaded_or_approved?
  validates :sk_date, presence: true, if: :downloaded_or_approved?
  validates :sk_number, uniqueness: { allow_blank: true, message: 'sudah digunakan' }

  def downloaded_or_approved?
    status_downloaded? || status_approved? || status_uploaded?
  end

  # Scopes
  scope :pending, -> { where(status: :pending) }
  scope :completed, -> { where(status: :approved) }
  scope :active, -> { where(status: %i[pending downloaded uploaded]) }
  scope :history, -> { where(status: :approved) }

  # Filter requests that should be managed by the given authority unit
  scope :for_authority, lambda { |authority_unit|
    return none if authority_unit.nil?

    if authority_unit.unit_type_dpp?
      # DPP manages: DPW and DPD
      joins(:party_unit).where(party_units: { unit_type: %i[dpw dpd] })
    elsif authority_unit.unit_type_dpw?
      # DPW manages: DPC in their region
      # Only DPCs that are descendants of this DPW (checking ancestry or regional hierarchy)
      # Simpler: Join party_unit -> check if it's DPC AND child of this DPW
      # But ancestry is simpler: 'ancestry LIKE "id/%"'
      joins(:party_unit).where(party_units: { unit_type: :dpc })
                        .where('party_units.ancestry LIKE ? OR party_units.ancestry LIKE ?',
                               "#{authority_unit.id}/%", "%/#{authority_unit.id}/%")
    else
      none
    end
  }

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
    when :pending then 'yellow'
    when :downloaded then 'blue'
    when :uploaded then 'indigo'
    when :approved then 'green'
    else 'gray'
    end
  end

  # Suggest next SK number based on issuer's configuration
  # Uses issuer's sk_prefix if configured, otherwise generates a default
  def self.suggest_next_number(issuer_unit = nil)
    year = Time.current.year

    if issuer_unit&.sk_prefix.present?
      # Use configured prefix and next number
      next_num = (issuer_unit.sk_last_number || 0) + 1
      "#{issuer_unit.sk_prefix}#{next_num.to_s.rjust(3, '0')}"
    else
      # Fallback to default format
      prefix = if issuer_unit
                 "SK/#{issuer_unit.unit_type.upcase}/#{year}/"
               else
                 "SK/DPP/#{year}/"
               end

      # Count existing SKs for this year/issuer
      scope = where('sk_number LIKE ?', "#{prefix}%")
      next_num = scope.count + 1
      "#{prefix}#{next_num.to_s.rjust(3, '0')}"
    end
  end

  # Increment the issuer's last number after SK is generated
  def self.increment_issuer_number!(issuer_unit)
    return unless issuer_unit

    issuer_unit.increment!(:sk_last_number)
  end
end
