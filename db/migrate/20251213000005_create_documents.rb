# frozen_string_literal: true

class CreateDocuments < ActiveRecord::Migration[8.0]
  def change
    create_table :documents do |t|
      t.string :name, null: false
      t.string :category, null: false, index: true, comment: "sk_kepengurusan, domisili, rekening"
      t.integer :document_type, null: false, comment: "Custom enum per tingkatan"
      t.integer :status, default: 0, null: false, index: true, comment: "0=pending, 1=approved, 2=rejected"
      t.date :valid_until, comment: "Masa berlaku dokumen"
      
      t.references :party_unit, null: false, foreign_key: true, comment: "Unit pemilik"
      t.references :uploaded_by, foreign_key: { to_table: :users }, comment: "User uploader"

      t.timestamps
    end

    add_index :documents, [:party_unit_id, :category]
    add_index :documents, [:party_unit_id, :status]
    add_index :documents, :valid_until
  end
end
