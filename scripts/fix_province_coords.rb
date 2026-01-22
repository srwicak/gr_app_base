# frozen_string_literal: true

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

puts "Updating coordinates for #{provinces_coords.size} provinces..."

updated_count = 0
provinces_coords.each do |code, (lat, lng)|
  region = Region.find_by(code: code, region_type: :province)
  if region
    region.update!(latitude: lat, longitude: lng)
    updated_count += 1
  else
    puts "⚠️  Province with code #{code} not found."
  end
end

puts "✅ Successfully updated #{updated_count} provinces."
