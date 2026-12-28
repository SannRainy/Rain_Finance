require "rails_helper"

RSpec.describe "Sessions", type: :request do
  let(:user) { create(:user, password: "password123", password_confirmation: "password123") }
  let!(:membership) { create(:membership, :owner, user: user) }

  describe "GET /session/new" do
    it "renders the sign in page with a link to create a workspace" do
      get new_session_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("RainFinance")
      expect(response.body).to include(signup_path)
    end
  end

  describe "POST /session" do
    it "authenticates valid credentials and redirects to root" do
      post session_path, params: { email_address: user.email_address, password: "password123" }
      expect(response).to redirect_to(root_url)
    end

    it "rejects invalid credentials" do
      post session_path, params: { email_address: user.email_address, password: "wrong" }
      expect(response).to redirect_to(new_session_path)
    end
  end

  describe "DELETE /session" do
    it "signs the user out" do
      sign_in_as(user)
      delete session_path

      expect(response).to redirect_to(new_session_path)
      get root_path
      expect(response).to redirect_to(new_session_path)
    end
  end
end
