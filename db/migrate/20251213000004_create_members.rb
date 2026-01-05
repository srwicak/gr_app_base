# frozen_string_literal: true

class CreateMembers < ActiveRecord::Migration[8.0]
  def change
    create_table :members do |t|
      t.string :full_name, null: false
      t.text :nik_encrypted, null: false, comment: "NIK encrypted with ActiveRecord::Encryption"
      t.text :phone_encrypted, comment: "Phone encrypted"
      t.text :address_encrypted, comment: "Address encrypted"
      t.date :birth_date, null: false
      t.integer :gender, null: false, index: true, comment: "0=male, 1=female (parsed from NIK)"
      t.string :position, null: false, comment: "Jabatan dalam kepengurusan"
      
      t.references :party_unit, null: false, foreign_key: true, comment: "Unit partai"
      t.references :registered_by, foreign_key: { to_table: :users }, comment: "User yang mendaftarkan"

      t.timestamps
    end

    add_index :members, [:party_unit_id, :gender]
    add_index :members, :created_at
  end
end
