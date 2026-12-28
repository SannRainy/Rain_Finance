class AccountPolicy < ApplicationPolicy
  def show?
    member? && record.id == membership.account_id
  end

  def update?
    owner? && record.id == membership.account_id
  end

  def switch?
    member? && membership.user.memberships.exists?(account_id: record.id)
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless membership

      membership.user.accounts
    end
  end
end
