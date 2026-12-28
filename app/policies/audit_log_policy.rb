class AuditLogPolicy < ApplicationPolicy
  def index?
    finance_or_owner?
  end

  def show?
    finance_or_owner? && same_account?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless membership && (membership.owner? || membership.finance?)

      scope.where(account_id: membership.account_id)
    end
  end
end
