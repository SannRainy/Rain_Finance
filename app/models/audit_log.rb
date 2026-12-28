class AuditLog < ApplicationRecord
  include TenantScoped

  belongs_to :actor, class_name: "User", optional: true
  belongs_to :auditable, polymorphic: true

  validates :action, presence: true
  validates :auditable_type, presence: true
  validates :auditable_id, presence: true

  before_update { raise ActiveRecord::ReadOnlyRecord, "Audit logs are append-only" }
  before_destroy { raise ActiveRecord::ReadOnlyRecord, "Audit logs are append-only" }

  scope :recent, -> { order(created_at: :desc, id: :desc) }
end
