require "rails_helper"

RSpec.describe "Registrations", type: :request do
  describe "GET /signup" do
    it "renders the signup form" do
      get signup_path
      expect(response).to have_http_status(:ok)
    end
  end

  describe "POST /registration" do
    let(:valid_params) do
      {
        registration: {
          account_name: "CV Maju Bersama",
          full_name: "Rina Pratama",
          email_address: "rina@maju.example",
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end

    it "creates workspace, owner membership, signs user in, and redirects to dashboard" do
      expect do
        post registration_path, params: valid_params
      end.to change(User, :count).by(1)
        .and change(Account, :count).by(1)
        .and change(Membership, :count).by(1)

      expect(response).to redirect_to(root_path)
      follow_redirect!
      expect(response.body).to include("CV Maju Bersama")
      expect(response.body).to include("owner")
    end

    it "returns unprocessable entity when invalid" do
      post registration_path, params: {
        registration: valid_params[:registration].merge(password_confirmation: "wrong")
      }

      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
