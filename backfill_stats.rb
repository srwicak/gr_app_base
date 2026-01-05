# Backfill Hierarchy Statistics
puts 'Starting backfill...'

puts "1. Calculating DPC stats (#{PartyUnit.where(unit_type: :dpc).count} units)..."
PartyUnit.where(unit_type: :dpc).find_each do |u|
  stat = u.statistic || u.create_statistic!
  stat.recalculate_hierarchy!
end

puts "2. Calculating DPD stats (#{PartyUnit.where(unit_type: :dpd).count} units)..."
PartyUnit.where(unit_type: :dpd).find_each do |u|
  stat = u.statistic || u.create_statistic!
  stat.recalculate_hierarchy!
end

puts "3. Calculating DPW stats (#{PartyUnit.where(unit_type: :dpw).count} units)..."
PartyUnit.where(unit_type: :dpw).find_each do |u|
  stat = u.statistic || u.create_statistic!
  stat.recalculate_hierarchy!
end

puts '4. Calculating DPP stats...'
PartyUnit.where(unit_type: :dpp).find_each do |u|
  stat = u.statistic || u.create_statistic!
  stat.recalculate_hierarchy!
end

puts '✅ Backfill complete!'
