require "rails_helper"

RSpec.describe "Dashboard & Tenant Context Isolation", type: :request do
  describe "GET /" do
    it "redirects unauthenticated visitors to sign in" do
      get root_path
      expect(response).to redirect_to(new_session_path)
    end

    it "shows only the signed-in user's own workspace" do
      account_a = create(:account, name: "Tenant Alpha Corp")
      account_b = create(:account, name: "Tenant Beta Secret")
      user_a = create(:user)
      create(:membership, :owner, user: user_a, account: account_a)
      create(:membership, :owner, account: account_b)

      sign_in_as(user_a)
      get root_path, params: { account_id: account_b.id }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Tenant Alpha Corp")
      expect(response.body).not_to include("Tenant Beta Secret")
    end
  end

  describe "GET /up" do
    it "returns 200 without authentication" do
      get rails_health_check_path
      expect(response).to have_http_status(:ok)
    end
  end
end
