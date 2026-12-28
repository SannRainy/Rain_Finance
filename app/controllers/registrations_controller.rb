class RegistrationsController < ApplicationController
  allow_unauthenticated_access only: %i[ new create ]
  skip_after_action :verify_authorized
  skip_after_action :verify_policy_scoped
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_registration_path, alert: "Try again later." }

  def new
    @user = User.new
    @account = Account.new
  end

  def create
    result = Accounts::RegisterService.call(**registration_params.to_h.symbolize_keys)

    if result.success?
      start_new_session_for(result.data[:user])
      session[:account_id] = result.data[:account].id
      redirect_to root_path, notice: "Workspace created."
    else
      @user = result.data[:user]
      @account = result.data[:account]
      flash.now[:alert] = result.error
      render :new, status: :unprocessable_content
    end
  end

  private
    def registration_params
      params.require(:registration).permit(
        :full_name,
        :email_address,
        :password,
        :password_confirmation,
        :account_name,
        :default_currency
      )
    end
end
