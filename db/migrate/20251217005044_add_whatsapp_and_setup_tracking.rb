class AddWhatsappAndSetupTracking < ActiveRecord::Migration[8.0]
  def change
    # Add whatsapp_number to users
    add_column :users, :whatsapp_number, :string
    add_index :users, :whatsapp_number

    # Add setup tracking to party_units
    add_column :party_units, :setup_completed_at, :datetime,
               comment: 'Timestamp when initial user setup was completed'
    add_column :party_units, :setup_completed_by_id, :bigint,
               comment: 'User who completed the setup'
    add_column :party_units, :last_setup_attempt_at, :datetime,
               comment: 'Last time setup was attempted (for tracking retries)'

    add_foreign_key :party_units, :users, column: :setup_completed_by_id
    add_index :party_units, :setup_completed_at
  end
end
