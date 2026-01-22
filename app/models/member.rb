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
  encrypts :nik_encrypted, deterministic: true
  encrypts :phone_encrypted, :address_encrypted, deterministic: false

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

  private

  def nik_must_be_globally_unique
    return if nik_encrypted.blank?

    # Since nik_encrypted is now deterministic, we can search directly
    duplicate = Member.where.not(id: id).find_by(nik_encrypted: nik_encrypted)
    return unless duplicate

    unit_name = duplicate.party_unit&.name || 'Unit lain'
    errors.add(:nik_encrypted, "sudah terdaftar di #{unit_name}")
  end

  # Callbacks
  before_validation :parse_gender_from_nik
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

  # Aliases for encrypted attributes to make them accessible via standard names
  alias_attribute :nik, :nik_encrypted
  alias_attribute :phone, :phone_encrypted
  alias_attribute :address, :address_encrypted

  def display_gender
    gender_female? ? 'Perempuan' : 'Laki-laki'
  end

  def parse_gender_from_nik
    return if nik_encrypted.blank? || nik_encrypted.length != 16

    # NIK Indonesia: 16 digit
    # Digit 7-8 adalah tanggal lahir (index 6..7)
    # Jika > 40, maka perempuan (tanggal + 40)
    begin
      day_raw = nik_encrypted[6..7].to_i
      self.gender = day_raw > 40 ? :female : :male

      # Also parse birth date if not present
      if birth_date.blank?
        day = day_raw > 40 ? day_raw - 40 : day_raw
        month = nik_encrypted[8..9].to_i
        year_short = nik_encrypted[10..11].to_i

        # Heuristic for year (assume age 21-100)
        current_year_short = Date.today.year % 100
        year = year_short > current_year_short ? 1900 + year_short : 2000 + year_short

        self.birth_date = begin
          Date.new(year, month, day)
        rescue StandardError
          nil
        end
      end
    rescue StandardError => e
      Rails.logger.error("Failed to parse gender/dob from NIK: #{e.message}")
    end
  end

  def validate_age
    return unless birth_date.present?

    errors.add(:birth_date, 'Anggota harus minimal 21 tahun') if age && age < 21

    return unless age && age > 100

    errors.add(:birth_date, 'Tanggal lahir tidak valid')
  end

  def enqueue_stats_update
    # Enqueue background job to update statistics
    # This keeps the UI snappy while stats are updated asynchronously
    UpdateUnitStatsJob.perform_later(party_unit_id) if party_unit_id.present?
  end
end
