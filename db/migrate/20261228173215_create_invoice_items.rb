class CreateInvoiceItems < ActiveRecord::Migration[8.1]
  def change
    create_table :invoice_items do |t|
      t.references :account, null: false, foreign_key: true
      t.references :invoice, null: false, foreign_key: true
      t.string :description, null: false
      t.decimal :quantity, precision: 12, scale: 2, null: false, default: 1
      t.bigint :unit_price, null: false, default: 0
      t.bigint :line_total, null: false, default: 0

      t.timestamps
    end

    add_index :invoice_items, %i[account_id invoice_id]
    add_check_constraint :invoice_items, "quantity > 0 AND unit_price >= 0 AND line_total >= 0",
      name: "invoice_items_values_check"
  end
end
