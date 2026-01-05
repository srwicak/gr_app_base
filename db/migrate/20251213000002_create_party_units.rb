# frozen_string_literal: true

class CreatePartyUnits < ActiveRecord::Migration[8.0]
  def change
    create_table :party_units do |t|
      t.string :name, null: false, comment: "Nama unit partai"
      t.integer :unit_type, null: false, index: true, comment: "0=DPP, 1=DPW, 2=DPD, 3=DPC"
      t.string :region_code, index: true, comment: "Kode wilayah untuk link ke regions"
      t.references :region, foreign_key: true, comment: "Foreign key ke regions"
      t.bigint :parent_id, index: true, comment: "Parent unit (self-referential)"
      t.string :ancestry, index: true, comment: "Ancestry path for hierarchy"
      t.integer :ancestry_depth, default: 0, null: false, comment: "Cached depth"
      t.integer :status, default: 0, null: false, index: true, comment: "0=draft, 1=submitted, 2=verified, 3=rejected"
      t.integer :target_member_count, comment: "Target jumlah anggota"

      t.timestamps
    end

    add_foreign_key :party_units, :party_units, column: :parent_id, on_delete: :restrict
    add_index :party_units, [:unit_type, :status]
    add_index :party_units, [:region_code, :unit_type]
  end
end
