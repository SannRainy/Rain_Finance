class CreatePaymentAttempts < ActiveRecord::Migration[8.1]
  def change
    create_table :payment_attempts do |t|
      t.references :account, null: false, foreign_key: true
      t.references :invoice, null: false, foreign_key: true
      t.string :provider, null: false, default: "midtrans"
      t.string :order_id, null: false
      t.string :status, null: false, default: "pending"
      t.bigint :amount, null: false
      t.string :payment_url
      t.datetime :expires_at
      t.jsonb :metadata, null: false, default: {}

      t.timestamps
    end

    add_index :payment_attempts, %i[provider order_id], unique: true
    add_index :payment_attempts, %i[account_id invoice_id]
    add_check_constraint :payment_attempts,
      "status IN ('pending', 'paid', 'expired', 'cancelled', 'failed')",
      name: "payment_attempts_status_check"
    add_check_constraint :payment_attempts, "amount > 0",
      name: "payment_attempts_amount_positive_check"
  end
end
