class ClientPolicy < ApplicationPolicy
  def index?
    member?
  end

  def show?
    member? && same_account?
  end

  def create?
    finance_or_owner?
  end

  def update?
    finance_or_owner? && same_account?
  end

  def destroy?
    finance_or_owner? && same_account?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless membership

      scope.where(account_id: membership.account_id)
    end
  end
end
