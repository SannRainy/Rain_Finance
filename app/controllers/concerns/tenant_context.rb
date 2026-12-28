module TenantContext
  extend ActiveSupport::Concern

  included do
    before_action :set_tenant_context
  end

  private
    def set_tenant_context
      return unless Current.user

      membership = resolve_current_membership
      unless membership
        Current.membership = nil
        Current.account = nil
        return
      end

      session[:account_id] = membership.account_id
      Current.membership = membership
      Current.account = membership.account
    end

    def resolve_current_membership
      memberships = Current.user.memberships.includes(:account)

      if session[:account_id].present?
        selected = memberships.find_by(account_id: session[:account_id])
        return selected if selected
      end

      memberships.order(:created_at).first
    end
end
