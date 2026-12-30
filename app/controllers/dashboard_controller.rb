class DashboardController < ApplicationController
  def show
    @account = Current.account
    @membership = Current.membership
    authorize @account, :show?

    @metrics = Dashboard::MetricsQuery.call(account: @account)
  end
end
