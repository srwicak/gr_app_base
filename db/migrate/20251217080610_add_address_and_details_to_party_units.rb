class AddAddressAndDetailsToPartyUnits < ActiveRecord::Migration[8.0]
  def change
    add_column :party_units, :address, :text
    add_column :party_units, :kp_name, :string
    add_column :party_units, :sekjen_name, :string
  end
end
