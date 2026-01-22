# frozen_string_literal: true

# db/seeds.rb - Clean Hierarchy Version

puts '🌱 Starting Seeding Process (Clean Hierarchy)...'
puts ''

# 1. Import Data Wilayah (Jika belum ada)
if Region.count.zero?
  puts '   📍 Importing Regions (this might take a while)...'
  RegionImportService.call
else
  puts '   ℹ️  Regions already exist. Skipping import.'
end

# 1.5 Update Koordinat Provinsi untuk Peta
puts ''
puts '   🗺️  Updating Province Coordinates...'
provinces_coords = {
  '11' => [4.6951, 96.7494],    # Aceh
  '12' => [2.1121, 99.1987],    # Sumatera Utara
  '13' => [-0.7392, 100.8014],  # Sumatera Barat
  '14' => [0.2933, 101.7068],   # Riau
  '15' => [-1.6186, 103.6238],  # Jambi
  '16' => [-3.3194, 104.9145],  # Sumatera Selatan
  '17' => [-3.7928, 102.2608],  # Bengkulu
  '18' => [-4.5586, 105.4068],  # Lampung
  '19' => [-2.7410, 106.4406],  # Kepulauan Bangka Belitung
  '21' => [3.9456, 108.1428],   # Kepulauan Riau
  '31' => [-6.2088, 106.8456],  # DKI Jakarta
  '32' => [-7.0909, 107.6689],  # Jawa Barat
  '33' => [-7.1510, 110.1403],  # Jawa Tengah
  '34' => [-7.8753, 110.4262],  # DI Yogyakarta
  '35' => [-7.5361, 112.2384],  # Jawa Timur
  '36' => [-6.4058, 106.0640],  # Banten
  '51' => [-8.4095, 115.1889],  # Bali
  '52' => [-8.6529, 117.3616],  # Nusa Tenggara Barat
  '53' => [-8.6574, 121.0794],  # Nusa Tenggara Timur
  '61' => [-0.2788, 111.4753],  # Kalimantan Barat
  '62' => [-1.6815, 113.3824],  # Kalimantan Tengah
  '63' => [-3.0926, 115.2838],  # Kalimantan Selatan
  '64' => [0.5387, 116.4194],   # Kalimantan Timur
  '65' => [3.0731, 116.0414],   # Kalimantan Utara
  '71' => [0.6247, 123.9750],   # Sulawesi Utara
  '72' => [-1.4300, 121.4456],  # Sulawesi Tengah
  '73' => [-3.6688, 119.9741],  # Sulawesi Selatan
  '74' => [-4.1449, 122.1746],  # Sulawesi Tenggara
  '75' => [0.6999, 122.4467],   # Gorontalo
  '76' => [-2.8441, 119.2321],  # Sulawesi Barat
  '81' => [-3.2385, 130.1453],  # Maluku
  '82' => [1.5701, 127.8088],   # Maluku Utara
  '91' => [-4.2699, 138.0804],  # Papua
  '92' => [-1.3361, 132.5700],  # Papua Barat
  '93' => [-6.7320, 139.7540],  # Papua Selatan
  '94' => [-3.8430, 138.2140],  # Papua Tengah
  '95' => [-4.0530, 139.5440],  # Papua Pegunungan
  '96' => [-0.6010, 132.8870]   # Papua Barat Daya
}

provinces_coords.each do |code, (lat, lng)|
  Region.find_by(code: code, region_type: :province)&.update(latitude: lat, longitude: lng)
end
puts '   ✅ Province coordinates updated.'

# 2. Buat Unit DPP (Pusat)
puts ''
puts '   🏛️  Ensuring DPP exists...'
dpp = PartyUnit.find_or_create_by!(unit_type: :dpp) do |u|
  u.name = 'DPP PUSAT'
  u.region_code = '00'
  u.status = :verified
end

# 3. Buat Unit DPW, DPD, dan DPC (Kosong Tanpa Statistik Dummy)
puts ''
puts '   🗺️  Creating Party Units Hierarchy (Clean)...'

# Get ALL provinces
all_provinces = Region.where(region_type: :province).order(:code)
puts "   Found #{all_provinces.count} provinces in database"

all_provinces.each_with_index do |province, index|
  # Create DPW
  dpw = PartyUnit.find_or_create_by!(unit_type: :dpw, region: province) do |u|
    u.name = "DPW #{province.name}"
    u.region_code = province.code
    u.parent = dpp
    u.status = :draft
  end
  dpw.update!(parent: dpp) if dpw.parent.nil?

  # DPD (kabupaten/kota)
  regencies = Region.where(region_type: :regency, parent: province)
  regencies.each do |regency|
    dpd = PartyUnit.find_or_create_by!(unit_type: :dpd, region: regency) do |u|
      u.name = "DPD #{regency.name}"
      u.region_code = regency.code
      u.parent = dpw
      u.status = :draft
    end
    dpd.update!(parent: dpw) if dpd.parent.nil?

    # DPC (Kecamatan)
    districts = Region.where(region_type: :district, parent: regency)
    districts.each do |district|
      dpc = PartyUnit.find_or_create_by!(unit_type: :dpc, region: district) do |u|
        u.name = "DPC #{district.name}"
        u.region_code = district.code
        u.parent = dpd
        u.status = :draft
      end
      dpc.update!(parent: dpd) if dpc.parent.nil?
    end
  end

  # Show progress for each province
  puts "   ✓ #{province.name} units created (#{index + 1}/#{all_provinces.count})"
end

# 4. Buat akun Super Admin
puts ''
puts '   👥 Creating Super Admin Account...'
super_admin = User.find_or_initialize_by(user_id: 'superadmin')
if super_admin.new_record?
  super_admin.assign_attributes(
    full_name: 'Super Admin',
    role: :super_admin,
    party_unit: dpp,
    email: 'admin@gr.id',
    password: 'Password123!',
    password_confirmation: 'Password123!'
  )
  super_admin.save!
  puts '   ✅ Super Admin created successfully!'
  puts '      User ID  : superadmin'
  puts '      Password : Password123!'
else
  super_admin.update!(party_unit: dpp) if super_admin.party_unit.nil?
  puts '   ℹ️  Super Admin already exists.'
end

puts ''
puts '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
puts '🌱 SEEDING COMPLETED!'
puts '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
puts '📊 Final Summary:'
puts "   - DPW Units: #{PartyUnit.where(unit_type: :dpw).count}"
puts "   - DPD Units: #{PartyUnit.where(unit_type: :dpd).count}"
puts "   - DPC Units: #{PartyUnit.where(unit_type: :dpc).count}"
puts "   - Total Users: #{User.count}"
puts '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

# =begin
# OLD SEEDS (Commented out)
# (Kode versi statistik dummy sebelumnya tersimpan di sini)
# =end
