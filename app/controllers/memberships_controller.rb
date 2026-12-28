class MembershipsController < ApplicationController
  before_action :set_membership, only: %i[ update destroy ]

  def index
    authorize Membership, :index?
    @memberships = policy_scope(Membership).includes(:user).order(:created_at)
  end

  def create
    authorize Membership, :create?

    result = Memberships::InviteService.call(
      account: Current.account,
      actor: Current.user,
      email_address: invite_params[:email_address],
      full_name: invite_params[:full_name],
      role: requested_role,
      ip_address: request.remote_ip
    )

    if result.success?
      redirect_to memberships_path, notice: "Team member added."
    else
      redirect_to memberships_path, alert: result.error
    end
  end

  def update
    authorize @membership, :update?

    new_role = requested_role
    unless new_role
      redirect_to memberships_path, alert: "Role must be owner, finance, or staff."
      return
    end

    updated = false

    ActiveRecord::Base.transaction do
      if @membership.owner? && new_role != "owner" && last_owner?
        redirect_to memberships_path, alert: "Cannot change the role of the last owner."
        return
      end

      old_role = @membership.role
      if @membership.update(role: new_role)
        @membership.record_audit!(
          action: "membership.role_updated",
          actor: Current.user,
          account: Current.account,
          changes_data: { role: [ old_role, @membership.role ] },
          ip_address: request.remote_ip
        )
        updated = true
      end
    end

    if updated
      redirect_to memberships_path, notice: "Member role updated."
    else
      redirect_to memberships_path, alert: @membership.errors.full_messages.to_sentence
    end
  end

  def destroy
    authorize @membership, :destroy?

    ActiveRecord::Base.transaction do
      if @membership.owner? && last_owner?
        redirect_to memberships_path, alert: "Cannot remove the last owner."
        return
      end

      @membership.record_audit!(
        action: "membership.removed",
        actor: Current.user,
        account: Current.account,
        changes_data: { email_address: @membership.user.email_address, role: @membership.role },
        ip_address: request.remote_ip
      )
      @membership.destroy!
    end

    redirect_to memberships_path, notice: "Member removed.", status: :see_other
  end

  private
    def set_membership
      @membership = policy_scope(Membership).find(params[:id])
    end

    def invite_params
      params.require(:membership).permit(:email_address, :full_name)
    end

    def requested_role
      candidate = params.dig(:membership, :role).to_s
      Membership::ROLES.value?(candidate) ? candidate : nil
    end

    def last_owner?
      Current.account.lock!
      Current.account.memberships.where(role: :owner).count <= 1
    end
end
