# frozen_string_literal: true

require 'open-uri'
require 'net/http'

# Service to import Indonesian regional data from GitHub repository
# Data source: https://github.com/cahyadsn/wilayah
# File: https://raw.githubusercontent.com/cahyadsn/wilayah/refs/heads/master/db/wilayah.sql
#
# Usage:
#   RegionImportService.new.call
#   # or
#   RegionImportService.call

class RegionImportService
  # GitHub raw URL for region data (SQL format)
  SQL_URL = 'https://raw.githubusercontent.com/cahyadsn/wilayah/refs/heads/master/db/wilayah.sql'

  attr_reader :provinces_count, :regencies_count, :districts_count, :errors

  def initialize
    @provinces_count = 0
    @regencies_count = 0
    @districts_count = 0
    @errors = []
    @region_cache = {} # Cache untuk lookup parent region
  end

  # Class method for convenience
  def self.call
    new.call
  end

  # Main execution method
  def call
    ActiveRecord::Base.transaction do
      clear_existing_data if Rails.env.development?
      download_and_import
      log_summary
    end

    self
  rescue StandardError => e
    @errors << "Import failed: #{e.message}"
    Rails.logger.error("Region import error: #{e.message}")
    Rails.logger.error(e.backtrace.join("\n"))
    raise ActiveRecord::Rollback
  end

  private

  def clear_existing_data
    Rails.logger.info('Clearing existing region data...')
    Region.delete_all
    @region_cache.clear
  end

  def download_and_import
    Rails.logger.info("Downloading region data from: #{SQL_URL}")

    uri = URI.parse(SQL_URL)
    response = Net::HTTP.get_response(uri)

    raise "Failed to download data: HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    sql_content = response.body
    Rails.logger.info("Downloaded #{sql_content.bytesize} bytes")

    parse_and_import_sql(sql_content)
  end

  def parse_and_import_sql(sql_content)
    Rails.logger.info('Parsing SQL and importing regions...')

    # Extract all INSERT VALUES from SQL
    # Format: ('kode','nama'),
    # We need to handle multi-line INSERT statements

    current_batch = []
    sql_content.each_line do |line|
      # Match lines like: ('11.01','Kabupaten Aceh Selatan'),
      next unless line =~ /\('([^']+)','([^']+)'\)/

      kode = ::Regexp.last_match(1)
      nama = ::Regexp.last_match(2)
      current_batch << { kode: kode, nama: nama }

      # Process in batches of 1000 for better performance
      if current_batch.size >= 1000
        import_batch(current_batch)
        current_batch = []
      end
    end

    # Import remaining records
    import_batch(current_batch) if current_batch.any?
  end

  def import_batch(batch)
    batch.each do |data|
      import_region(data[:kode], data[:nama])
    end
  end

  def import_region(kode, nama)
    # Determine region type based on kode format
    # Provinsi: XX (2 digits) -> e.g., '11'
    # Kabupaten/Kota: XX.YY (2.2 digits) -> e.g., '11.01'
    # Kecamatan: XX.YY.ZZ (2.2.2 digits) -> e.g., '11.01.01'
    # Kelurahan/Desa: XX.YY.ZZ.WWWW (longer) -> skip for now

    parts = kode.split('.')

    case parts.length
    when 1
      # Provinsi
      import_province(kode, nama)
    when 2
      # Kabupaten/Kota
      import_regency(kode, nama, parts)
    when 3
      # Kecamatan
      import_district(kode, nama, parts)
    else
      # Kelurahan/Desa - skip (tidak ada dalam model kita)
      # Rails.logger.debug("Skipping village/subdistrict: #{kode} - #{nama}")
    end
  end

  def import_province(kode, nama)
    region = Region.create!(
      code: kode,
      name: nama,
      region_type: :province
    )
    @region_cache[kode] = region
    @provinces_count += 1
    Rails.logger.debug("Created province: #{nama} (#{kode})")
  rescue ActiveRecord::RecordInvalid => e
    Rails.logger.warn("Failed to import province #{kode}: #{e.message}")
  end

  def import_regency(kode, nama, parts)
    # Parent adalah provinsi (2 digit pertama)
    province_code = parts[0]
    parent = @region_cache[province_code]

    unless parent
      Rails.logger.warn("Parent province not found for regency: #{kode}")
      return
    end

    # Convert kode format XX.YY to XXYY for our database
    db_code = kode.delete('.')

    region = Region.create!(
      code: db_code,
      name: nama,
      region_type: :regency,
      parent: parent
    )
    @region_cache[kode] = region
    @regencies_count += 1
  rescue ActiveRecord::RecordInvalid => e
    Rails.logger.warn("Failed to import regency #{kode}: #{e.message}")
  end

  def import_district(kode, nama, parts)
    # Parent adalah kabupaten/kota (format XX.YY)
    regency_code = "#{parts[0]}.#{parts[1]}"
    parent = @region_cache[regency_code]

    unless parent
      Rails.logger.warn("Parent regency not found for district: #{kode}")
      return
    end

    # Convert kode format XX.YY.ZZ to XXYYZZ for our database
    db_code = kode.delete('.')

    region = Region.create!(
      code: db_code,
      name: nama,
      region_type: :district,
      parent: parent
    )
    @region_cache[kode] = region
    @districts_count += 1
  rescue ActiveRecord::RecordInvalid => e
    Rails.logger.warn("Failed to import district #{kode}: #{e.message}")
  end

  def log_summary
    summary = <<~SUMMARY

      ========================================
      Region Import Summary
      ========================================
      Provinces: #{@provinces_count}
      Regencies: #{@regencies_count}
      Districts: #{@districts_count}
      Total:     #{@provinces_count + @regencies_count + @districts_count}
      ========================================

    SUMMARY

    Rails.logger.info(summary)
    puts summary
  end
end
