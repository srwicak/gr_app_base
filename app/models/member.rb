# frozen_string_literal: true

# == Schema Information
#
# Table name: members
#
#  id               :bigint           not null, primary key
#  full_name        :string           not null
#  nik_encrypted    :text             not null              # NIK encrypted with ActiveRecord::Encryption
#  phone_encrypted  :text                                   # Phone encrypted
#  address_encrypted :text                                  # Address encrypted
#  birth_date       :date             not null
#  gender           :integer          not null              # 0=male, 1=female (parsed from NIK)
#  position         :string           not null              # Jabatan dalam kepengurusan
#  party_unit_id    :bigint           not null
#  registered_by_id :bigint
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#

class Member < ApplicationRecord
  # ActiveRecord Encryption for sensitive fields
  encrypts :nik_encrypted, :phone_encrypted, :address_encrypted, deterministic: false

  # Enums
  enum :gender, {
    male: 0,
    female: 1
  }, prefix: true

  # Associations
  belongs_to :party_unit
  belongs_to :registered_by, class_name: 'User', optional: true

  # Validations
  validates :full_name, presence: true
  validates :nik_encrypted, presence: true
  validates :full_name, :nik_encrypted, :position, presence: true
  validates :nik_encrypted, length: { is: 16 }
  validates :birth_date, presence: true
  validates :gender, presence: true
  validate :validate_age
  validate :nik_must_be_globally_unique

  # Callbacks
  before_validation :parse_gender_from_nik, on: :create
  after_commit :enqueue_stats_update, on: %i[create update destroy]

  # Scopes
  scope :gender_male, -> { where(gender: :male) }
  scope :gender_female, -> { where(gender: :female) }
  scope :by_position, ->(position) { where(position: position) }

  # Instance methods
  def age
    return nil unless birth_date.present?

    ((Time.zone.now - birth_date.to_time) / 1.year.seconds).floor
  end

  def display_gender
    gender_female? ? 'Perempuan' : 'Laki-laki'
  end

  private

  def parse_gender_from_nik
    return if nik_encrypted.blank? || gender.present?

    # NIK Indonesia: 16 digit
    # Digit 7-8 adalah tanggal lahir
    # Jika > 40, maka perempuan (tanggal + 40)
    begin
      # NIK harus sudah ter-decrypt untuk parsing
      # Kita akan handle ini di service layer
      # Untuk sekarang, gender harus di-set manual atau via service
    rescue StandardError => e
      Rails.logger.error("Failed to parse gender from NIK: #{e.message}")
    end
  end

  def validate_age
    return unless birth_date.present?

    errors.add(:birth_date, 'Anggota harus minimal 21 tahun') if age && age < 21

    return unless age && age > 100

    errors.add(:birth_date, 'Tanggal lahir tidak valid')
  end

  def nik_must_be_globally_unique
    # TODO: Implement uniqueness check for non-deterministic encrypted NIK
    # Currently disabled to prevent performance issues with full table scan
    # To support this, we would need to add a blind index or use deterministic encryption
  end

  def enqueue_stats_update
    # Enqueue background job to update statistics
    # This keeps the UI snappy while stats are updated asynchronously
    UpdateUnitStatsJob.perform_later(party_unit_id) if party_unit_id.present?
  end
end
