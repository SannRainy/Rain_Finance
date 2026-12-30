class CreateInvoiceReminders < ActiveRecord::Migration[8.1]
  def change
    create_table :invoice_reminders do |t|
      t.references :account, null: false, foreign_key: true
      t.references :invoice, null: false, foreign_key: true
      t.string :reminder_type, null: false
      t.date :sent_on, null: false
      t.datetime :sent_at, null: false
      t.string :recipient_email, null: false

      t.timestamps
    end

    add_index :invoice_reminders, %i[invoice_id reminder_type], unique: true
    add_index :invoice_reminders, %i[account_id invoice_id]
    add_check_constraint :invoice_reminders,
      "reminder_type IN ('before_due_3d', 'due_today', 'overdue_3d', 'overdue_7d')",
      name: "invoice_reminders_type_check"
  end
end
