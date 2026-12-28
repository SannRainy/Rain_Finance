class CreateWebhookEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :webhook_events do |t|
      # Nullable per Agent.md §3.1: tenant may not be known until order_id is resolved
      t.references :account, foreign_key: true
      t.references :payment, foreign_key: true
      t.string :provider, null: false
      t.string :event_id, null: false
      t.string :event_type
      t.string :status, null: false, default: "pending"
      t.jsonb :payload, null: false, default: {}
      t.text :error_message
      t.datetime :processed_at

      t.timestamps
    end

    add_index :webhook_events, %i[provider event_id], unique: true
    add_index :webhook_events, %i[status created_at]
    add_check_constraint :webhook_events,
      "status IN ('pending', 'processed', 'ignored', 'failed')",
      name: "webhook_events_status_check"
  end
end
