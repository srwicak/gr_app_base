class AddSkNumberingToPartyUnits < ActiveRecord::Migration[8.0]
  def change
    add_column :party_units, :sk_prefix, :string
    add_column :party_units, :sk_last_number, :integer, default: 0
  end
end
