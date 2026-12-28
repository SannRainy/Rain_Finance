class AccountSwitchesController < ApplicationController
  def create
    account = Current.user.accounts.find(params[:account_id])
    authorize account, :switch?

    session[:account_id] = account.id
    redirect_to root_path, notice: "Switched to #{account.name}."
  end
end
