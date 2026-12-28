require "rails_helper"

RSpec.describe "AuditLogs", type: :request do
  let(:account_a) { create(:account, name: "Tenant A") }
  let(:account_b) { create(:account, name: "Tenant B") }

  let(:owner_user) { create(:user) }
  let(:finance_user) { create(:user) }
  let(:staff_user) { create(:user) }

  before do
    create(:membership, :owner, account: account_a, user: owner_user)
    create(:membership, :finance, account: account_a, user: finance_user)
    create(:membership, account: account_a, user: staff_user, role: :staff)
  end

  let!(:log_a) { create(:audit_log, account: account_a, action: "client.created") }
  let!(:log_b) { create(:audit_log, account: account_b, action: "membership.role_updated") }

  it "allows owner and finance to view only their tenant's audit logs" do
    [ owner_user, finance_user ].each do |user|
      sign_in_as(user)
      get audit_logs_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("client.created")
      expect(response.body).not_to include("membership.role_updated")
    end
  end

  it "forbids staff from viewing audit logs" do
    sign_in_as(staff_user)
    get audit_logs_path

    expect(response).to have_http_status(:forbidden)
  end
end
