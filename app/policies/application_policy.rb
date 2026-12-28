class ApplicationPolicy
  attr_reader :membership, :record

  def initialize(membership, record)
    @membership = membership
    @record = record
  end

  def index?
    false
  end

  def show?
    false
  end

  def create?
    false
  end

  def new?
    create?
  end

  def update?
    false
  end

  def edit?
    update?
  end

  def destroy?
    false
  end

  private
    def owner?
      membership&.owner? || false
    end

    def finance_or_owner?
      membership.present? && (membership.owner? || membership.finance?)
    end

    def member?
      membership.present?
    end

    def same_account?
      return false unless membership.present? && record.respond_to?(:account_id)

      record.account_id == membership.account_id
    end

  class Scope
    def initialize(membership, scope)
      @membership = membership
      @scope = scope
    end

    def resolve
      raise NotImplementedError, "You must define #resolve in #{self.class}"
    end

    private
      attr_reader :membership, :scope
  end
end
