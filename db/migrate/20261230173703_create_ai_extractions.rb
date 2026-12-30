class CreateAiExtractions < ActiveRecord::Migration[8.1]
  def change
    create_table :ai_extractions do |t|
      t.references :account, null: false, foreign_key: true
      t.references :uploaded_by, null: false, foreign_key: { to_table: :users }
      t.references :invoice, foreign_key: true
      t.string :status, null: false, default: "pending"
      t.json :extracted_payload, null: false, default: {}
      t.decimal :confidence_score, precision: 5, scale: 4
      t.text :error_message

      t.timestamps
    end

    add_index :ai_extractions, %i[account_id created_at], order: { created_at: :desc }
    add_index :ai_extractions, %i[account_id status]
    add_check_constraint :ai_extractions,
      "status IN ('pending', 'processing', 'completed', 'confirmed', 'failed')",
      name: "ai_extractions_status_check"
  end
end
