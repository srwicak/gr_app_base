# frozen_string_literal: true

class CreateNotifications < ActiveRecord::Migration[8.0]
  def change
    create_table :notifications do |t|
      t.references :user, null: false, foreign_key: true, comment: 'Target user'
      t.references :party_unit, foreign_key: true, comment: 'Related party unit'
      t.references :actor, foreign_key: { to_table: :users }, comment: 'User who triggered the notification'

      t.string :notification_type, null: false, comment: 'sk_request, sk_uploaded, sk_approved, etc'
      t.string :title, null: false
      t.text :message
      t.string :action_url, comment: 'URL to navigate when clicked'
      t.jsonb :metadata, default: {}, comment: 'Additional data for the notification'

      t.datetime :read_at, comment: 'When notification was read'
      t.datetime :dismissed_at, comment: 'When notification was dismissed'

      t.timestamps
    end

    add_index :notifications, :notification_type
    add_index :notifications, :read_at
    add_index :notifications, %i[user_id read_at]
    add_index :notifications, :created_at
  end
end
