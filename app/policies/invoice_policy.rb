class InvoicePolicy < ApplicationPolicy
  def index?
    member?
  end

  def show?
    member? && same_account?
  end

  def create?
    member?
  end

  def update?
    member? && same_account? && record.draft?
  end

  def destroy?
    finance_or_owner? && same_account? && record.draft?
  end

  def issue?
    finance_or_owner? && same_account? && record.draft?
  end

  def void?
    finance_or_owner? && same_account? && record.voidable?
  end

  def generate_pdf?
    member? && same_account?
  end

  def download_pdf?
    member? && same_account?
  end

  def create_payment_link?
    finance_or_owner? && same_account? && record.payable?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless membership

      scope.where(account_id: membership.account_id)
    end
  end
end
