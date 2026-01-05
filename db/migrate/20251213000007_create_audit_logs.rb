# frozen_string_literal: true

class CreateAuditLogs < ActiveRecord::Migration[8.0]
  def change
    create_table :audit_logs do |t|
      t.string :action, null: false, comment: "create, update, delete, download"
      t.string :resource_type, null: false, comment: "Model name"
      t.bigint :resource_id, comment: "Resource ID"
      t.jsonb :changes, default: {}, comment: "Data changes (diff)"
      t.references :user, foreign_key: true, comment: "User actor"
      t.string :ip_address, comment: "IP address"

      t.timestamps
    end

    add_index :audit_logs, [:resource_type, :resource_id]
    add_index :audit_logs, [:user_id, :created_at]
    add_index :audit_logs, :action
    add_index :audit_logs, :created_at
  end
end
