# frozen_string_literal: true

class CreateUsers < ActiveRecord::Migration[8.0]
  def change
    create_table :users do |t|
      # Devise authentication
      t.string :email, null: false, index: { unique: true }
      t.string :encrypted_password, null: false

      # User information
      t.string :full_name, null: false
      t.text :nik_encrypted, comment: 'NIK encrypted with ActiveRecord::Encryption'
      t.text :phone_encrypted, comment: 'Phone encrypted'
      t.text :address_encrypted, comment: 'Address encrypted'
      t.integer :role, default: 0, null: false, index: true, comment: '0=admin, 1=manager, 2=staff'

      # Party unit association
      t.references :party_unit, foreign_key: true, comment: 'Unit partai'

      # Devise recoverable
      t.string :reset_password_token, index: { unique: true }
      t.datetime :reset_password_sent_at

      # Devise rememberable
      t.datetime :remember_created_at

      # Devise trackable
      t.integer :sign_in_count, default: 0, null: false
      t.datetime :current_sign_in_at
      t.datetime :last_sign_in_at
      t.string :current_sign_in_ip
      t.string :last_sign_in_ip

      # Devise lockable
      t.integer :failed_attempts, default: 0, null: false
      t.string :unlock_token, index: { unique: true }
      t.datetime :locked_at

      # Devise timeoutable (handled by config)
      t.timestamps
    end
  end
end
