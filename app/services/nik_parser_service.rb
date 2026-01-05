# frozen_string_literal: true

# Service to parse Indonesian NIK (Nomor Induk Kependudukan)
# NIK Format: 16 digits
# Structure:
#   - Digits 1-2: Province code
#   - Digits 3-4: Regency/City code
#   - Digits 5-6: District code
#   - Digits 7-12: Birth date (DDMMYY)
#     * If DD > 40, then Female (DD = actual_day + 40)
#   - Digits 13-16: Serial number
#
# Usage:
#   result = NikParserService.new("3273011234560001").call
#   result[:is_valid]    # => true/false
#   result[:birth_date]  # => Date object
#   result[:gender]      # => 0 (male) or 1 (female)
#   result[:region_code] # => "327301"

class NikParserService
  VALID_NIK_LENGTH = 16

  attr_reader :nik, :errors

  def initialize(nik)
    @nik = nik.to_s.strip
    @errors = []
  end

  # Class method for convenience
  def self.call(nik)
    new(nik).call
  end

  # Main execution method
  def call
    return invalid_result('NIK cannot be blank') if nik.blank?
    return invalid_result("NIK must be #{VALID_NIK_LENGTH} digits") unless valid_length?
    return invalid_result('NIK must contain only numbers') unless numeric?

    {
      is_valid: true,
      birth_date: parse_birth_date,
      gender: parse_gender,
      gender_name: parse_gender == 1 ? 'female' : 'male',
      region_code: parse_region_code,
      province_code: parse_province_code,
      regency_code: parse_regency_code,
      district_code: parse_district_code,
      raw_nik: nik
    }
  rescue StandardError => e
    @errors << e.message
    invalid_result(e.message)
  end

  private

  def valid_length?
    nik.length == VALID_NIK_LENGTH
  end

  def numeric?
    nik.match?(/^\d+$/)
  end

  def parse_province_code
    nik[0..1]
  end

  def parse_regency_code
    nik[0..3]
  end

  def parse_district_code
    nik[0..5]
  end

  def parse_region_code
    parse_district_code
  end

  def parse_birth_date
    # Digits 7-12 represent DDMMYY
    day = nik[6..7].to_i
    month = nik[8..9].to_i
    year = nik[10..11].to_i

    # If day > 40, it means female (day = actual_day + 40)
    actual_day = day > 40 ? day - 40 : day

    # Determine full year (assume 1900s if year > current_year_2_digit, else 2000s)
    current_year_2_digit = Date.current.year % 100
    full_year = year > current_year_2_digit ? 1900 + year : 2000 + year

    # Validate date components
    raise ArgumentError, "Invalid day in NIK: #{actual_day}" unless (1..31).cover?(actual_day)
    raise ArgumentError, "Invalid month in NIK: #{month}" unless (1..12).cover?(month)

    # Create date object
    Date.new(full_year, month, actual_day)
  rescue Date::Error => e
    raise ArgumentError, "Invalid date in NIK: #{e.message}"
  end

  def parse_gender
    # Digit 7-8 (day of birth)
    # If > 40, then female
    day = nik[6..7].to_i
    day > 40 ? 1 : 0 # 1 = female, 0 = male
  end

  def invalid_result(error_message)
    @errors << error_message
    {
      is_valid: false,
      birth_date: nil,
      gender: nil,
      gender_name: nil,
      region_code: nil,
      province_code: nil,
      regency_code: nil,
      district_code: nil,
      errors: @errors,
      raw_nik: nik
    }
  end
end
