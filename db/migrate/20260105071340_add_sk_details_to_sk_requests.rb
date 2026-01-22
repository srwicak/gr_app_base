class AddSkDetailsToSkRequests < ActiveRecord::Migration[8.0]
  def change
    add_column :sk_requests, :sk_number, :string
    add_column :sk_requests, :sk_date, :date
  end
end
