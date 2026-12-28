class CreatePayments < ActiveRecord::Migration[8.1]
  def change
    create_table :payments do |t|
      t.references :account, null: false, foreign_key: true
      t.references :invoice, null: false, foreign_key: true
      t.references :payment_attempt, foreign_key: true
      t.boolean :needs_review, null: false, default: false
      t.string :provider, null: false
      t.string :provider_transaction_id, null: false
      t.string :status, null: false, default: "pending"
      t.bigint :amount, null: false
      t.string :currency, null: false, default: "IDR"
      t.datetime :paid_at
      t.jsonb :metadata, null: false, default: {}

      t.timestamps
    end

    add_index :payments, %i[provider provider_transaction_id], unique: true
    add_index :payments, %i[account_id invoice_id]
    add_check_constraint :payments,
      "status IN ('pending', 'settlement', 'capture', 'deny', 'cancel', 'expire', 'refund', 'failed')",
      name: "payments_status_check"
    add_check_constraint :payments, "amount >= 0",
      name: "payments_amount_non_negative_check"
  end
end
