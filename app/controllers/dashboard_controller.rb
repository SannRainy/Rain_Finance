class DashboardController < ApplicationController
  def show
    @account = Current.account
    @membership = Current.membership
  end
end
