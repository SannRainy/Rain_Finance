class AddInvoiceSequenceToAccounts < ActiveRecord::Migration[8.1]
  def change
    add_column :accounts, :invoice_sequence, :integer, null: false, default: 0
  end
end
