# frozen_string_literal: true

class CreateUnitStatistics < ActiveRecord::Migration[8.0]
  def change
    create_table :unit_statistics do |t|
      t.references :party_unit, null: false, foreign_key: true, index: { unique: true }, comment: "Unit partai"
      t.integer :total_members, default: 0, null: false, comment: "Count members"
      t.integer :total_women, default: 0, null: false, comment: "Count women"
      t.integer :total_documents, default: 0, null: false, comment: "Count documents"
      t.integer :completed_documents, default: 0, null: false, comment: "Count approved docs"
      t.decimal :readiness_percentage, precision: 5, scale: 2, default: 0.0, null: false, comment: "Calculated %"
      t.datetime :calculated_at, comment: "Last calculation timestamp"

      t.timestamps
    end

    add_index :unit_statistics, :readiness_percentage
    add_index :unit_statistics, :calculated_at
  end
end
