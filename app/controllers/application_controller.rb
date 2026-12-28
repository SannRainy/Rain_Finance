class ApplicationController < ActionController::Base
  include Authentication
  include TenantContext
  include Pundit::Authorization

  after_action :verify_authorized, unless: -> { action_name == "index" }
  after_action :verify_policy_scoped, if: -> { action_name == "index" }

  rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  private
    def pundit_user
      Current.membership
    end

    def user_not_authorized
      respond_to do |format|
        format.html { render "shared/forbidden", status: :forbidden }
        format.json { render json: { error: { code: "forbidden", message: "You are not authorized to perform this action." } }, status: :forbidden }
        format.any { head :forbidden }
      end
    end
end
