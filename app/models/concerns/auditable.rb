module Auditable
  extend ActiveSupport::Concern

  included do
    has_many :audit_logs, as: :auditable
  end

  def record_audit!(action:, actor: Current.user, account: self.account, changes_data: {}, ip_address: nil)
    AuditLog.create!(
      account: account,
      actor: actor,
      action: action,
      auditable: self,
      changes_data: changes_data,
      ip_address: ip_address
    )
  end
end
