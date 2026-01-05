# frozen_string_literal: true

namespace :regions do
  desc 'Import Indonesian regional data (provinces, regencies, districts)'
  task import: :environment do
    puts "\n🌍 Starting Region Data Import...\n\n"

    service = RegionImportService.call

    if service.errors.any?
      puts "\n❌ Import completed with errors:"
      service.errors.each { |error| puts "   - #{error}" }
      exit 1
    else
      puts "\n✅ Import completed successfully!"
      puts "   Provinces: #{service.provinces_count}"
      puts "   Regencies: #{service.regencies_count}"
      puts "   Districts: #{service.districts_count}"
      puts "   Total:     #{service.provinces_count + service.regencies_count + service.districts_count}\n\n"
    end
  end

  desc 'Clear all region data'
  task clear: :environment do
    print '⚠️  This will delete ALL region data. Are you sure? (yes/no): '
    input = STDIN.gets.chomp

    if input.downcase == 'yes'
      count = Region.count
      Region.delete_all
      puts "✅ Deleted #{count} regions"
    else
      puts '❌ Cancelled'
    end
  end

  desc 'Show region statistics'
  task stats: :environment do
    puts "\n📊 Region Statistics"
    puts '=' * 50
    puts "Provinces: #{Region.provinces.count}"
    puts "Regencies: #{Region.regencies.count}"
    puts "Districts: #{Region.districts.count}"
    puts '-' * 50
    puts "Total: #{Region.count}"
    puts '=' * 50
    puts ''
  end
end
