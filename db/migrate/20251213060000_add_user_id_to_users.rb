# frozen_string_literal: true

class AddUserIdToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :user_id, :string
    add_index :users, :user_id, unique: true

    # Make email optional (nullable)
    change_column_null :users, :email, true
    change_column_default :users, :email, from: nil, to: nil
  end
end
