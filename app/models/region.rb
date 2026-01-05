# frozen_string_literal: true

# == Schema Information
#
# Table name: regions
#
#  id          :bigint           not null, primary key
#  code        :string           not null              # Kode wilayah Kemendagri
#  name        :string           not null              # Nama wilayah
#  region_type :integer          not null              # 0=Provinsi, 1=Kab/Kota, 2=Kecamatan
#  parent_id   :bigint                                 # Parent region (self-referential)
#  latitude    :decimal(10, 8)                         # Koordinat latitude untuk peta
#  longitude   :decimal(11, 8)                         # Koordinat longitude untuk peta
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#

class Region < ApplicationRecord
  # Enums
  enum :region_type, {
    province: 0,    # Provinsi
    regency: 1,     # Kabupaten/Kota
    district: 2     # Kecamatan
  }, prefix: true

  # Associations
  belongs_to :parent, class_name: "Region", optional: true
  has_many :children, class_name: "Region", foreign_key: :parent_id, dependent: :destroy
  has_many :party_units, dependent: :restrict_with_error

  # Validations
  validates :code, presence: true, uniqueness: true
  validates :name, presence: true
  validates :region_type, presence: true
  validates :latitude, numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 }, allow_nil: true
  validates :longitude, numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 }, allow_nil: true
  
  # Scopes
  scope :provinces, -> { where(region_type: :province) }
  scope :regencies, -> { where(region_type: :regency) }
  scope :districts, -> { where(region_type: :district) }
  scope :with_coordinates, -> { where.not(latitude: nil, longitude: nil) }

  # Instance methods
  def province?
    region_type == "province"
  end

  def regency?
    region_type == "regency"
  end

  def district?
    region_type == "district"
  end

  def full_name
    return name if parent.nil?
    "#{name}, #{parent.name}"
  end
end
