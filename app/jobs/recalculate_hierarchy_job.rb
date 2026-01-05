class RecalculateHierarchyJob < ApplicationJob
  queue_as :default

  def perform(party_unit_id)
    unit = PartyUnit.find_by(id: party_unit_id)
    return unless unit

    # Ensure statistic record exists
    stat = unit.statistic || unit.create_statistic!

    # Calculate stats based on children current state
    stat.recalculate_hierarchy!

    # Propagate to parent (Bubble up)
    return unless unit.parent_id

    # We add a small delay to allow batch updates from siblings to likely complete
    # reducing number of parent recalculations
    RecalculateHierarchyJob.set(wait: 5.seconds).perform_later(unit.parent_id)
  end
end
