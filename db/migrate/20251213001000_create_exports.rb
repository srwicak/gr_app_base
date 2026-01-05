# frozen_string_literal: true

class CreateExports < ActiveRecord::Migration[8.0]
  def change
    create_table :exports do |t|
      t.references :party_unit, null: false, foreign_key: true
      t.references :requested_by, null: false, foreign_key: { to_table: :users }
      t.integer :status, default: 0, null: false  # 0=pending, 1=processing, 2=completed, 3=failed
      t.string :export_type, null: false          # 'documents', 'members', etc.
      t.integer :file_count, default: 0
      t.bigint :file_size, default: 0             # in bytes
      t.text :error_message
      t.datetime :expires_at
      t.timestamps
    end

    add_index :exports, :status
    add_index :exports, :created_at
    add_index :exports, :expires_at
  end
end
