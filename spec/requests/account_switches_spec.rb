require "rails_helper"

RSpec.describe "AccountSwitches", type: :request do
  let(:user) { create(:user) }
  let(:account_a) { create(:account, name: "Workspace Alpha") }
  let(:account_b) { create(:account, name: "Workspace Beta") }
  let(:foreign_account) { create(:account, name: "Foreign Workspace") }

  before do
    create(:membership, :owner, user: user, account: account_a)
    create(:membership, :finance, user: user, account: account_b)
    sign_in_as(user)
  end

  it "switches between workspaces the user belongs to" do
    post account_switch_path, params: { account_id: account_b.id }

    expect(response).to redirect_to(root_path)
    follow_redirect!
    expect(response.body).to include("Workspace Beta")
    expect(response.body).to include("Finance")
  end

  it "returns 404 when attempting to switch to an account the user does not belong to" do
    post account_switch_path, params: { account_id: foreign_account.id }
    expect(response).to have_http_status(:not_found)
  end
end
