class CreateSkRequests < ActiveRecord::Migration[8.0]
  def change
    create_table :sk_requests, id: :bigint do |t|
      t.references :party_unit, null: false, foreign_key: true, type: :bigint
      t.references :requested_by, null: false, foreign_key: { to_table: :users }, type: :bigint
      t.integer :status, default: 0, null: false, comment: '0=pending, 1=downloaded, 2=uploaded, 3=approved'
      t.datetime :downloaded_at, comment: 'When DPP downloaded blank SK'
      t.datetime :uploaded_at, comment: 'When DPP uploaded signed SK'
      t.datetime :approved_at, comment: 'When SK was approved'
      t.text :notes, comment: 'Notes from DPP or admin'

      t.timestamps
    end

    add_index :sk_requests, :status
    add_index :sk_requests, %i[party_unit_id status]
  end
end
