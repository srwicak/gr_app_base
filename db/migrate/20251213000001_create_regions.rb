# frozen_string_literal: true

class CreateRegions < ActiveRecord::Migration[8.0]
  def change
    create_table :regions do |t|
      t.string :code, null: false, index: { unique: true }, comment: "Kode wilayah Kemendagri"
      t.string :name, null: false, comment: "Nama wilayah"
      t.integer :region_type, null: false, index: true, comment: "0=Provinsi, 1=Kab/Kota, 2=Kecamatan"
      t.bigint :parent_id, index: true, comment: "Parent region (self-referential)"
      t.decimal :latitude, precision: 10, scale: 8, comment: "Koordinat latitude untuk peta"
      t.decimal :longitude, precision: 11, scale: 8, comment: "Koordinat longitude untuk peta"

      t.timestamps
    end

    add_foreign_key :regions, :regions, column: :parent_id, on_delete: :cascade
    add_index :regions, [:region_type, :parent_id]
  end
end
