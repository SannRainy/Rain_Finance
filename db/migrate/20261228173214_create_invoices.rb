class CreateInvoices < ActiveRecord::Migration[8.1]
  def change
    create_table :invoices do |t|
      t.references :account, null: false, foreign_key: true
      t.references :client, null: false, foreign_key: true
      t.string :invoice_number
      t.string :status, null: false, default: "draft"
      t.string :currency, null: false, default: "IDR"
      t.bigint :subtotal_amount, null: false, default: 0
      t.bigint :discount_amount, null: false, default: 0
      t.integer :tax_rate_bps, null: false, default: 0
      t.bigint :tax_amount, null: false, default: 0
      t.bigint :total_amount, null: false, default: 0
      t.bigint :paid_amount, null: false, default: 0
      t.date :issue_date
      t.date :due_date
      t.text :notes
      t.datetime :issued_at
      t.datetime :paid_at
      t.datetime :voided_at

      t.timestamps
    end

    add_index :invoices, %i[account_id invoice_number], unique: true, where: "invoice_number IS NOT NULL"
    add_index :invoices, %i[account_id status due_date]
    add_check_constraint :invoices,
      "status IN ('draft', 'issued', 'partially_paid', 'paid', 'overdue', 'void')",
      name: "invoices_status_check"
    add_check_constraint :invoices, "subtotal_amount >= 0 AND discount_amount >= 0 AND tax_amount >= 0 AND total_amount >= 0 AND paid_amount >= 0",
      name: "invoices_amounts_non_negative_check"
    add_check_constraint :invoices, "tax_rate_bps >= 0 AND tax_rate_bps <= 10000",
      name: "invoices_tax_rate_bps_check"
  end
end
