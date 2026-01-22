class AddKepengurusanFilledByToPartyUnits < ActiveRecord::Migration[8.0]
  def change
    add_reference :party_units, :kepengurusan_filled_by, null: true, foreign_key: { to_table: :party_units }
  end
end
