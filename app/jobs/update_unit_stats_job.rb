# frozen_string_literal: true

# Background job to update UnitStatistics for a PartyUnit and its ancestors
# Triggered whenever members or documents change
#
# Usage:
#   UpdateUnitStatsJob.perform_later(party_unit_id)

class UpdateUnitStatsJob < ApplicationJob
  queue_as :default

  # Retry strategy
  retry_on ActiveRecord::RecordNotFound, wait: 5.seconds, attempts: 3
  retry_on ActiveRecord::Deadlocked, wait: 5.seconds, attempts: 5

  def perform(party_unit_id)
    party_unit = PartyUnit.find(party_unit_id)

    # Update stats for this unit
    update_stats_for_unit(party_unit)

    # Bubble up: Update all ancestor units
    party_unit.ancestors.each do |ancestor|
      update_stats_for_unit(ancestor)
    end

    Rails.logger.info("Updated stats for PartyUnit ##{party_unit_id} and #{party_unit.ancestors.count} ancestors")
  end

  private

  def update_stats_for_unit(unit)
    # Find or create statistic record
    stat = unit.statistic || unit.create_statistic!

    # Recalculate hierarchy statistics (includes members/docs and child completion)
    stat.recalculate_hierarchy!
  rescue StandardError => e
    Rails.logger.error("Failed to update stats for PartyUnit ##{unit.id}: #{e.message}")
    raise # Re-raise to trigger retry
  end
end
