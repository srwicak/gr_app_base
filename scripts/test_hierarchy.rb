# frozen_string_literal: true

# Script untuk testing hierarchy statistics dan dashboard
# Run: rails runner scripts/test_hierarchy.rb

puts '=' * 80
puts 'Testing Hierarchy Statistics & Dashboard'
puts '=' * 80

# 1. Buat struktur hierarchy untuk testing
puts "\n1. Creating test hierarchy..."

dpp = PartyUnit.find_or_create_by!(name: 'DPP Nasional', unit_type: :dpp) do |u|
  u.status = :draft
end

# Ambil region Jakarta untuk testing
jakarta = Region.find_by(code: '31') || Region.where('name ILIKE ?', '%jakarta%').first
unless jakarta
  puts '❌ Region Jakarta tidak ditemukan. Membuat region test...'
  jakarta = Region.create!(
    code: '31',
    name: 'DKI JAKARTA',
    level: :province,
    latitude: -6.2088,
    longitude: 106.8456
  )
  puts '  ✓ Region Jakarta created'
end

# Buat DPW Jakarta
dpw_jakarta = dpp.children.find_or_create_by!(name: 'DPW DKI Jakarta', unit_type: :dpw) do |u|
  u.region = jakarta
  u.status = :draft
end

# Buat DPD Jakarta Pusat
dpd_jakpus = dpw_jakarta.children.find_or_create_by!(name: 'DPD Jakarta Pusat', unit_type: :dpd) do |u|
  u.region_code = '3171'
  u.status = :draft
end

# Buat beberapa DPC di Jakarta Pusat
3.times do |i|
  dpc = dpd_jakpus.children.find_or_create_by!(
    name: "DPC Kecamatan Test #{i + 1}",
    unit_type: :dpc
  ) do |u|
    u.status = :draft
  end

  # Tambah members untuk DPC
  4.times do |j|
    dpc.members.find_or_create_by!(
      full_name: "Member #{i + 1}-#{j + 1}",
      nik_encrypted: "3171#{i.to_s.rjust(2, '0')}#{j.to_s.rjust(8, '0')}1234",
      phone_encrypted: "081234567#{i}#{j}0",
      address_encrypted: "Jl. Test No. #{j + 1}",
      birth_date: Date.today - (20 + j).years,
      gender: j.even? ? :male : :female,
      position: 'Anggota'
    )
  end

  # Tambah dokumen untuk DPC
  3.times do |k|
    dpc.documents.find_or_create_by!(
      document_type: Document.document_types.keys.sample,
      title: "Dokumen Test #{k + 1}",
      status: :approved
    )
  end

  puts "  ✓ Created DPC: #{dpc.name} with 4 members and 3 documents"
end

# 2. Buat admin user untuk testing
puts "\n2. Creating test admin user..."
admin = User.find_or_initialize_by(user_id: 'ADM00001')
if admin.new_record?
  admin.assign_attributes(
    full_name: 'Admin Test',
    role: :admin,
    party_unit: dpp,
    password: 'password123',
    password_confirmation: 'password123'
  )
  admin.save!
  puts '  ✓ Created admin user:'
  puts "    User ID: #{admin.user_id}"
  puts '    Password: password123'
  puts '    (Note: In production, password akan di-generate random)'
else
  puts "  ✓ Admin user already exists: #{admin.user_id}"
end

# 3. Test Hierarchy Statistics
puts "\n3. Testing Hierarchy Statistics Service..."
puts '-' * 80

[dpp, dpw_jakarta, dpd_jakpus].each do |unit|
  service = HierarchyStatisticsService.new(unit)
  stats = service.calculate_statistics

  puts "\n#{unit.name} (#{unit.unit_type.upcase})"
  puts "  Status: #{stats[:is_successful] ? '✓ SUKSES' : '○ Belum Lengkap'}"
  puts "  Threshold: #{stats[:success_threshold].to_i}%"
  puts "  Completion: #{stats[:completion_percentage].round(1)}%"
  puts "  Children: #{stats[:complete_children]}/#{stats[:total_children]} complete"
  puts "  Members: #{stats[:member_stats][:total]} total, #{stats[:member_stats][:female]} perempuan"
  puts "  Documents: #{stats[:document_stats][:approved]}/#{stats[:document_stats][:required]} approved"
end

# Test DPC
dpc = dpd_jakpus.children.first
service = HierarchyStatisticsService.new(dpc)
stats = service.calculate_statistics

puts "\n#{dpc.name} (#{dpc.unit_type.upcase})"
puts "  Status: #{stats[:is_successful] ? '✓ LENGKAP' : '○ Belum Lengkap'}"
puts "  Members: #{stats[:member_stats][:total]} total, #{stats[:member_stats][:female]} perempuan"
puts "  Quota Met: #{stats[:member_stats][:quota_met] ? '✓' : '✗'}"
puts "  Documents: #{stats[:document_stats][:approved]}/#{stats[:document_stats][:required]} approved"
puts "  Complete: #{stats[:document_stats][:complete] ? '✓' : '✗'}"

# 4. Summary
puts "\n" + '=' * 80
puts 'Test Data Creation Complete!'
puts '=' * 80
puts "\nYou can now:"
puts '1. Login with:'
puts "   User ID: #{admin.user_id}"
puts '   Password: password123'
puts "\n2. Test dashboard hierarchy at: http://localhost:3000/dashboard"
puts "\n3. Test drill-down navigation"
puts "\n4. Test change password at: http://localhost:3000/profile/password/edit"
puts '=' * 80
