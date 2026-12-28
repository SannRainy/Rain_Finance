require "rails_helper"

RSpec.describe "PaymentAttempts", type: :request do
  let(:account_a) { create(:account) }
  let(:account_b) { create(:account) }
  let(:finance_user) { create(:user) }
  let(:staff_user) { create(:user) }
  let!(:finance_membership) { create(:membership, :finance, account: account_a, user: finance_user) }
  let!(:staff_membership) { create(:membership, account: account_a, user: staff_user, role: :staff) }

  let(:invoice_a) { create(:invoice, :issued, account: account_a) }
  let(:invoice_b) { create(:invoice, :issued, account: account_b) }

  let(:fake_adapter) do
    Class.new(Payments::Providers::BaseAdapter) do
      def provider_name = "midtrans"

      def create_payment_link(attempt:, invoice:)
        {
          payment_url: "https://app.sandbox.midtrans.com/snap/v2/vtweb/#{attempt.order_id}",
          token: "snap-token-123",
          expires_at: 24.hours.from_now
        }
      end
    end.new
  end

  before { Payments::Providers.register("midtrans", fake_adapter) }
  after { Payments::Providers.reset! }

  it "allows finance to generate a payment link for an issued invoice" do
    sign_in_as(finance_user)

    expect do
      post invoice_payment_attempts_path(invoice_a)
    end.to change(invoice_a.payment_attempts, :count).by(1)
      .and change(account_a.audit_logs.where(action: "payment_attempt.created"), :count).by(1)

    expect(response).to redirect_to(invoice_path(invoice_a))
    expect(invoice_a.payment_attempts.last.payment_url).to include("https://app.sandbox.midtrans.com")
  end

  it "forbids staff from generating payment links" do
    sign_in_as(staff_user)

    expect do
      post invoice_payment_attempts_path(invoice_a)
    end.not_to change(PaymentAttempt, :count)

    expect(response).to have_http_status(:forbidden)
  end

  it "returns 404 when attempting to generate a payment link for another tenant's invoice" do
    sign_in_as(finance_user)

    post invoice_payment_attempts_path(invoice_b)
    expect(response).to have_http_status(:not_found)
  end
end
