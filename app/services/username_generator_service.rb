# frozen_string_literal: true

# Service to generate usernames based on party unit and region code pattern
# Format: [UNIT_TYPE]-[REGION_CODE]-[SEQUENCE]
# Examples:
#   DPW Jawa Barat: DPW-32-00001, DPW-32-00002
#   DPD Bandung: DPD-3273-00001
#   DPC Kecamatan: DPC-327301-00001

class UsernameGeneratorService
  attr_reader :party_unit, :errors

  def initialize(party_unit)
    @party_unit = party_unit
    @errors = []
  end

  # Class method for convenience
  def self.call(party_unit)
    new(party_unit).call
  end

  def call
    return nil unless valid?

    generate_username
  end

  private

  def valid?
    if party_unit.nil?
      @errors << 'Party unit is required'
      return false
    end

    if party_unit.region.nil? && !party_unit.unit_type_dpp?
      @errors << 'Party unit must have a region (except for DPP)'
      return false
    end

    true
  end

  def generate_username
    # Format: [UNIT_TYPE]-[REGION_CODE]-[SEQUENCE]
    unit_prefix = party_unit.unit_type.upcase # DPP, DPW, DPD, DPC
    region_code = extract_region_code
    sequence = next_sequence_number(unit_prefix, region_code)

    "#{unit_prefix}-#{region_code}-#{sequence}"
  end

  def extract_region_code
    # DPP doesn't have region, use special code
    return '00' if party_unit.unit_type_dpp?

    # Get region code from party_unit's region
    # For DPW (province): use province code (e.g., "32" for Jabar)
    # For DPD (regency): use regency code (e.g., "3273" for Bandung)
    # For DPC (district): use district code (e.g., "327301" for district)

    region = party_unit.region
    return '00' unless region

    case party_unit.unit_type.to_sym
    when :dpw
      # Province level - use first 2 digits
      region.code.first(2)
    when :dpd
      # Regency level - use 4 digits
      region.code.first(4)
    when :dpc
      # District level - use 6 digits
      region.code.first(6)
    else
      region.code
    end
  end

  def next_sequence_number(unit_prefix, region_code)
    # Find the last user with the same prefix and region code
    pattern = "#{unit_prefix}-#{region_code}-%"
    last_user = User.where('user_id LIKE ?', pattern)
                    .order(user_id: :desc)
                    .first

    if last_user
      # Extract sequence number from last user_id
      # Format: DPW-32-00123 -> extract 00123 -> increment to 00124
      last_sequence = last_user.user_id.split('-').last.to_i
      (last_sequence + 1).to_s.rjust(5, '0')
    else
      # First user with this combination
      '00001'
    end
  end
end
