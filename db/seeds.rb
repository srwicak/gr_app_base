# frozen_string_literal: true

# db/seeds.rb

puts '🌱 Starting Seeding Process...'

# 1. Import Data Wilayah (Jika belum ada)
if Region.count.zero?
  puts '   Importing Regions (this might take a while)...'
  RegionImportService.call
else
  puts '   Regions already exist. Skipping import.'
end

# 2. Buat Unit DPP (Pusat)
puts '   Ensuring DPP exists...'
dpp = PartyUnit.find_or_create_by!(unit_type: :dpp) do |u|
  u.name = 'DPP PUSAT'
  u.region_code = '00'
  u.status = :verified
end

# Ensure DPP has statistic
dpp.statistic

# 3. Buat Unit DPW untuk SEMUA 38 Provinsi
puts '   Creating DPW for all 38 provinces...'

# Data koordinat aktual provinsi Indonesia
PROVINCE_COORDINATES = {
  '11' => { lat: 4.6951, lng: 96.7494 },   # Aceh
  '12' => { lat: 2.1154, lng: 99.5451 },   # Sumatera Utara
  '13' => { lat: -0.7399, lng: 100.8000 }, # Sumatera Barat
  '14' => { lat: 0.2933, lng: 101.7068 },  # Riau
  '15' => { lat: -1.6101, lng: 103.6131 }, # Jambi
  '16' => { lat: -3.3194, lng: 103.9144 }, # Sumatera Selatan
  '17' => { lat: -3.7897, lng: 102.2609 }, # Bengkulu
  '18' => { lat: -4.5586, lng: 105.4068 }, # Lampung
  '19' => { lat: -2.7541, lng: 106.4405 }, # Bangka Belitung
  '21' => { lat: -0.2189, lng: 104.4376 }, # Kepulauan Riau
  '31' => { lat: -6.2088, lng: 106.8456 }, # DKI Jakarta
  '32' => { lat: -6.9175, lng: 107.6191 }, # Jawa Barat
  '33' => { lat: -7.1510, lng: 110.1403 }, # Jawa Tengah
  '34' => { lat: -7.7972, lng: 110.3688 }, # DI Yogyakarta
  '35' => { lat: -7.5361, lng: 112.2384 }, # Jawa Timur
  '36' => { lat: -6.4058, lng: 106.0640 }, # Banten
  '51' => { lat: -8.4095, lng: 115.1889 }, # Bali
  '52' => { lat: -8.6529, lng: 117.3616 }, # Nusa Tenggara Barat
  '53' => { lat: -8.6574, lng: 121.0794 }, # Nusa Tenggara Timur
  '61' => { lat: -0.0263, lng: 109.3425 }, # Kalimantan Barat
  '62' => { lat: -1.6815, lng: 113.3824 }, # Kalimantan Tengah
  '63' => { lat: -3.0926, lng: 115.2838 }, # Kalimantan Selatan
  '64' => { lat: 0.5387, lng: 116.4194 },  # Kalimantan Timur
  '65' => { lat: 3.0730, lng: 116.0413 },  # Kalimantan Utara
  '71' => { lat: 0.6247, lng: 123.9750 },  # Sulawesi Utara
  '72' => { lat: -0.8999, lng: 119.8707 }, # Sulawesi Tengah
  '73' => { lat: -5.1477, lng: 119.4327 }, # Sulawesi Selatan
  '74' => { lat: -4.1448, lng: 122.1748 }, # Sulawesi Tenggara
  '75' => { lat: 0.5435, lng: 123.0568 },  # Gorontalo
  '76' => { lat: -2.8440, lng: 119.2321 }, # Sulawesi Barat
  '81' => { lat: -3.2385, lng: 130.1453 }, # Maluku
  '82' => { lat: 1.5709, lng: 127.8088 },  # Maluku Utara
  '91' => { lat: -2.5337, lng: 140.7181 }, # Papua
  '92' => { lat: -1.3362, lng: 133.1747 }, # Papua Barat
  '93' => { lat: -4.2699, lng: 138.0804 }, # Papua Selatan
  '94' => { lat: -3.5820, lng: 135.9345 }, # Papua Tengah
  '95' => { lat: -2.0902, lng: 138.7313 }, # Papua Pegunungan
  '96' => { lat: -0.8615, lng: 134.0620 }  # Papua Barat Daya
}.freeze

# Get ALL provinces
all_provinces = Region.where(region_type: :province).order(:code)

puts "   Found #{all_provinces.count} provinces in database"

all_provinces.each_with_index do |province, index|
  # Set real coordinates if available, otherwise use random
  coords = PROVINCE_COORDINATES[province.code]
  if coords
    province.update!(latitude: coords[:lat], longitude: coords[:lng])
  elsif province.latitude.nil? || province.longitude.nil?
    province.update!(
      latitude: rand(-8.0..4.0),
      longitude: rand(100.0..135.0)
    )
  end

  dpw = PartyUnit.find_or_create_by!(unit_type: :dpw, region: province) do |u|
    u.name = "DPW #{province.name}"
    u.region_code = province.code
    u.parent = dpp
    # Distribute statuses: ~50% verified, ~30% submitted, ~20% draft
    u.status = case rand(10)
               when 0..4 then :verified
               when 5..7 then :submitted
               else :draft
               end
    u.target_member_count = 50
  end

  # Ensure parent relationship is set if it was created before
  dpw.update!(parent: dpp) if dpw.parent.nil?

  # Generate realistic statistics
  is_successful = rand(100) < 60 # 60% chance of being successful
  if is_successful
    dpw.statistic.update!(
      total_members: rand(50..200),
      total_women: rand(20..60),
      total_documents: 10,
      completed_documents: rand(8..10),
      readiness_percentage: rand(80.0..100.0)
    )
  else
    dpw.statistic.update!(
      total_members: rand(10..80),
      total_women: rand(3..25),
      total_documents: 10,
      completed_documents: rand(2..7),
      readiness_percentage: rand(20.0..79.0)
    )
  end

  # Create ALL DPD (kabupaten/kota) for each DPW
  regencies = Region.where(region_type: :regency, parent: province)

  puts "     Creating #{regencies.count} DPDs for #{province.name}..."

  regencies.each do |regency|
    # Set coordinates near province if missing
    if regency.latitude.nil? || regency.longitude.nil?
      regency.update!(
        latitude: (province.latitude || 0) + rand(-0.5..0.5),
        longitude: (province.longitude || 0) + rand(-0.5..0.5)
      )
    end

    dpd = PartyUnit.find_or_create_by!(unit_type: :dpd, region: regency) do |u|
      u.name = "DPD #{regency.name}"
      u.region_code = regency.code
      u.parent = dpw
      u.status = %i[verified submitted draft].sample
      u.target_member_count = 25
    end

    dpd.update!(parent: dpw) if dpd.parent.nil?

    dpd.statistic.update!(
      total_members: rand(5..100),
      total_women: rand(1..30),
      total_documents: 5,
      completed_documents: rand(0..5),
      readiness_percentage: rand(10.0..100.0)
    )

    # Create DPC (Kecamatan) for each DPD
    districts = Region.where(region_type: :district, parent: regency)

    # Batch create DPCs to speed up
    districts.each do |district|
      dpc = PartyUnit.find_or_create_by!(unit_type: :dpc, region: district) do |u|
        u.name = "DPC #{district.name}"
        u.region_code = district.code
        u.parent = dpd
        u.status = %i[verified submitted draft].sample
        u.target_member_count = 10
      end

      dpc.update!(parent: dpd) if dpc.parent.nil?

      # Simplified stats for DPC to save time
      dpc.statistic.update!(
        total_members: rand(1..50),
        total_women: rand(0..15),
        readiness_percentage: rand(0.0..100.0)
      )
    end
  end

  # Show progress
  puts "   ✓ #{province.name} (#{index + 1}/#{all_provinces.count})"
end

puts "   ✅ Created #{PartyUnit.where(unit_type: :dpw).count} DPW units"
puts "   ✅ Created #{PartyUnit.where(unit_type: :dpd).count} DPD units"
puts "   ✅ Created #{PartyUnit.where(unit_type: :dpc).count} DPC units"

# 4. Buat User Admin dengan User ID
puts '   Creating Admin User with User ID...'
admin = User.find_or_initialize_by(user_id: 'ADM00001')
if admin.new_record?
  admin.full_name = 'Super Admin'
  admin.role = :admin
  admin.party_unit = dpp
  admin.email = 'admin@partai.id' # Optional
  # Password akan di-generate otomatis oleh callback
  admin.save!
  puts '   ✅ Admin user created!'
  puts '   ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
  puts "   👤 User ID: #{admin.user_id}"
  puts "   🔑 Password: #{admin.generated_password}"
  puts '   ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
  puts '   ⚠️  SIMPAN PASSWORD INI! Password di-generate random dan hanya muncul sekali.'
else
  puts '   ℹ️  Admin user already exists.'
  puts "   👤 User ID: #{admin.user_id}"
end

puts ''
puts '🌱 Seeding Completed Successfully!'
puts ''
puts '📊 Summary:'
puts "   - Provinces (Regions): #{Region.where(region_type: :province).count}"
puts "   - DPW Units: #{PartyUnit.where(unit_type: :dpw).count}"
puts "   - DPD Units: #{PartyUnit.where(unit_type: :dpd).count}"
puts "   - Total Users: #{User.count}"
puts ''
