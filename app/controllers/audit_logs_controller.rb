class AuditLogsController < ApplicationController
  def index
    authorize AuditLog, :index?
    @audit_logs = policy_scope(AuditLog).includes(:actor).recent
    @audit_logs = @audit_logs.where(action: params[:action_filter]) if params[:action_filter].present?
    @available_actions = policy_scope(AuditLog).distinct.order(:action).pluck(:action)
  end
end
