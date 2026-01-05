class AddHierarchyStatsToUnitStatistics < ActiveRecord::Migration[8.0]
  def change
    add_column :unit_statistics, :total_children, :integer, default: 0, null: false
    add_column :unit_statistics, :complete_children, :integer, default: 0, null: false
    add_column :unit_statistics, :is_successful, :boolean, default: false, null: false
  end
end
