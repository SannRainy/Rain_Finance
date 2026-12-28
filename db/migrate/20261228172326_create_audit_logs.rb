class CreateAuditLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :audit_logs do |t|
      t.references :account, null: false, foreign_key: true
      t.references :actor, foreign_key: { to_table: :users }
      t.string :action, null: false
      t.string :auditable_type, null: false
      t.bigint :auditable_id, null: false
      t.jsonb :changes_data, null: false, default: {}
      t.string :ip_address
      t.datetime :created_at, null: false
    end

    add_index :audit_logs, %i[account_id created_at], order: { created_at: :desc }
    add_index :audit_logs, %i[auditable_type auditable_id]
  end
end
