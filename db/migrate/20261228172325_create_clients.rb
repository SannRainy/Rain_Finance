class CreateClients < ActiveRecord::Migration[8.1]
  def change
    create_table :clients do |t|
      t.references :account, null: false, foreign_key: true
      t.string :name, null: false
      t.string :email
      t.string :phone
      t.text :billing_address

      t.timestamps
    end

    add_index :clients, %i[account_id name]
  end
end
