class DashboardController < ApplicationController
  def show
    @account = Current.account
    @membership = Current.membership
    authorize @account, :show?
  end
end
