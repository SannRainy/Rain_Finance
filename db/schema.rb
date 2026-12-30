# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_30_173703) do
  create_table "accounts", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.string "default_currency", default: "IDR", null: false
    t.string "tax_id"
    t.json "settings", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "invoice_sequence", default: 0, null: false
    t.index ["slug"], name: "index_accounts_on_slug", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "ai_extractions", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "uploaded_by_id", null: false
    t.integer "invoice_id"
    t.string "status", default: "pending", null: false
    t.json "extracted_payload", default: {}, null: false
    t.decimal "confidence_score", precision: 5, scale: 4
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "created_at"], name: "index_ai_extractions_on_account_id_and_created_at", order: { created_at: :desc }
    t.index ["account_id", "status"], name: "index_ai_extractions_on_account_id_and_status"
    t.index ["account_id"], name: "index_ai_extractions_on_account_id"
    t.index ["invoice_id"], name: "index_ai_extractions_on_invoice_id"
    t.index ["uploaded_by_id"], name: "index_ai_extractions_on_uploaded_by_id"
    t.check_constraint "status IN ('pending', 'processing', 'completed', 'confirmed', 'failed')", name: "ai_extractions_status_check"
  end

  create_table "audit_logs", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "actor_id"
    t.string "action", null: false
    t.string "auditable_type", null: false
    t.bigint "auditable_id", null: false
    t.json "changes_data", default: {}, null: false
    t.string "ip_address"
    t.datetime "created_at", null: false
    t.index ["account_id", "created_at"], name: "index_audit_logs_on_account_id_and_created_at", order: { created_at: :desc }
    t.index ["account_id"], name: "index_audit_logs_on_account_id"
    t.index ["actor_id"], name: "index_audit_logs_on_actor_id"
    t.index ["auditable_type", "auditable_id"], name: "index_audit_logs_on_auditable_type_and_auditable_id"
  end

  create_table "clients", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "name", null: false
    t.string "email"
    t.string "phone"
    t.text "billing_address"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "name"], name: "index_clients_on_account_id_and_name"
    t.index ["account_id"], name: "index_clients_on_account_id"
  end

  create_table "invoice_items", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "invoice_id", null: false
    t.string "description", null: false
    t.decimal "quantity", precision: 12, scale: 2, default: "1.0", null: false
    t.bigint "unit_price", default: 0, null: false
    t.bigint "line_total", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "invoice_id"], name: "index_invoice_items_on_account_id_and_invoice_id"
    t.index ["account_id"], name: "index_invoice_items_on_account_id"
    t.index ["invoice_id"], name: "index_invoice_items_on_invoice_id"
    t.check_constraint "quantity > 0 AND unit_price >= 0 AND line_total >= 0", name: "invoice_items_values_check"
  end

  create_table "invoice_reminders", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "invoice_id", null: false
    t.string "reminder_type", null: false
    t.date "sent_on", null: false
    t.datetime "sent_at", null: false
    t.string "recipient_email", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "invoice_id"], name: "index_invoice_reminders_on_account_id_and_invoice_id"
    t.index ["account_id"], name: "index_invoice_reminders_on_account_id"
    t.index ["invoice_id", "reminder_type"], name: "index_invoice_reminders_on_invoice_id_and_reminder_type", unique: true
    t.index ["invoice_id"], name: "index_invoice_reminders_on_invoice_id"
    t.check_constraint "reminder_type IN ('before_due_3d', 'due_today', 'overdue_3d', 'overdue_7d')", name: "invoice_reminders_type_check"
  end

  create_table "invoices", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "client_id", null: false
    t.string "invoice_number"
    t.string "status", default: "draft", null: false
    t.string "currency", default: "IDR", null: false
    t.bigint "subtotal_amount", default: 0, null: false
    t.bigint "discount_amount", default: 0, null: false
    t.integer "tax_rate_bps", default: 0, null: false
    t.bigint "tax_amount", default: 0, null: false
    t.bigint "total_amount", default: 0, null: false
    t.bigint "paid_amount", default: 0, null: false
    t.date "issue_date"
    t.date "due_date"
    t.text "notes"
    t.datetime "issued_at"
    t.datetime "paid_at"
    t.datetime "voided_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "invoice_number"], name: "index_invoices_on_account_id_and_invoice_number", unique: true, where: "invoice_number IS NOT NULL"
    t.index ["account_id", "status", "due_date"], name: "index_invoices_on_account_id_and_status_and_due_date"
    t.index ["account_id"], name: "index_invoices_on_account_id"
    t.index ["client_id"], name: "index_invoices_on_client_id"
    t.check_constraint "status IN ('draft', 'issued', 'partially_paid', 'paid', 'overdue', 'void')", name: "invoices_status_check"
    t.check_constraint "subtotal_amount >= 0 AND discount_amount >= 0 AND tax_amount >= 0 AND total_amount >= 0 AND paid_amount >= 0", name: "invoices_amounts_non_negative_check"
    t.check_constraint "tax_rate_bps >= 0 AND tax_rate_bps <= 10000", name: "invoices_tax_rate_bps_check"
  end

  create_table "memberships", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "user_id", null: false
    t.string "role", default: "staff", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "user_id"], name: "index_memberships_on_account_id_and_user_id", unique: true
    t.index ["account_id"], name: "index_memberships_on_account_id"
    t.index ["user_id"], name: "index_memberships_on_user_id"
    t.check_constraint "role IN ('owner', 'finance', 'staff')", name: "memberships_role_check"
  end

  create_table "payment_attempts", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "invoice_id", null: false
    t.string "provider", default: "midtrans", null: false
    t.string "order_id", null: false
    t.string "status", default: "pending", null: false
    t.bigint "amount", null: false
    t.string "payment_url"
    t.datetime "expires_at"
    t.json "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "invoice_id"], name: "index_payment_attempts_on_account_id_and_invoice_id"
    t.index ["account_id"], name: "index_payment_attempts_on_account_id"
    t.index ["invoice_id"], name: "index_payment_attempts_on_invoice_id"
    t.index ["provider", "order_id"], name: "index_payment_attempts_on_provider_and_order_id", unique: true
    t.check_constraint "amount > 0", name: "payment_attempts_amount_positive_check"
    t.check_constraint "status IN ('pending', 'paid', 'expired', 'cancelled', 'failed')", name: "payment_attempts_status_check"
  end

  create_table "payments", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "invoice_id", null: false
    t.integer "payment_attempt_id"
    t.boolean "needs_review", default: false, null: false
    t.string "provider", null: false
    t.string "provider_transaction_id", null: false
    t.string "status", default: "pending", null: false
    t.bigint "amount", null: false
    t.string "currency", default: "IDR", null: false
    t.datetime "paid_at"
    t.json "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "invoice_id"], name: "index_payments_on_account_id_and_invoice_id"
    t.index ["account_id"], name: "index_payments_on_account_id"
    t.index ["invoice_id"], name: "index_payments_on_invoice_id"
    t.index ["payment_attempt_id"], name: "index_payments_on_payment_attempt_id"
    t.index ["provider", "provider_transaction_id"], name: "index_payments_on_provider_and_provider_transaction_id", unique: true
    t.check_constraint "amount >= 0", name: "payments_amount_non_negative_check"
    t.check_constraint "status IN ('pending', 'settlement', 'capture', 'deny', 'cancel', 'expire', 'refund', 'failed')", name: "payments_status_check"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "full_name", default: "", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  create_table "webhook_events", force: :cascade do |t|
    t.integer "account_id"
    t.integer "payment_id"
    t.string "provider", null: false
    t.string "event_id", null: false
    t.string "event_type"
    t.string "status", default: "pending", null: false
    t.json "payload", default: {}, null: false
    t.text "error_message"
    t.datetime "processed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_webhook_events_on_account_id"
    t.index ["payment_id"], name: "index_webhook_events_on_payment_id"
    t.index ["provider", "event_id"], name: "index_webhook_events_on_provider_and_event_id", unique: true
    t.index ["status", "created_at"], name: "index_webhook_events_on_status_and_created_at"
    t.check_constraint "status IN ('pending', 'processed', 'ignored', 'failed')", name: "webhook_events_status_check"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "ai_extractions", "accounts"
  add_foreign_key "ai_extractions", "invoices"
  add_foreign_key "ai_extractions", "users", column: "uploaded_by_id"
  add_foreign_key "audit_logs", "accounts"
  add_foreign_key "audit_logs", "users", column: "actor_id"
  add_foreign_key "clients", "accounts"
  add_foreign_key "invoice_items", "accounts"
  add_foreign_key "invoice_items", "invoices"
  add_foreign_key "invoice_reminders", "accounts"
  add_foreign_key "invoice_reminders", "invoices"
  add_foreign_key "invoices", "accounts"
  add_foreign_key "invoices", "clients"
  add_foreign_key "memberships", "accounts"
  add_foreign_key "memberships", "users"
  add_foreign_key "payment_attempts", "accounts"
  add_foreign_key "payment_attempts", "invoices"
  add_foreign_key "payments", "accounts"
  add_foreign_key "payments", "invoices"
  add_foreign_key "payments", "payment_attempts"
  add_foreign_key "sessions", "users"
  add_foreign_key "webhook_events", "accounts"
  add_foreign_key "webhook_events", "payments"
end
