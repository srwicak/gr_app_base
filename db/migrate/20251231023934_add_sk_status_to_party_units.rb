class AddSkStatusToPartyUnits < ActiveRecord::Migration[8.0]
  def change
    add_column :party_units, :sk_status, :integer, default: 0, null: false,
                                                   comment: '0=no_sk, 1=sk_requested, 2=sk_blank_generated, 3=sk_uploaded, 4=sk_approved'
    add_index :party_units, :sk_status
  end
end
