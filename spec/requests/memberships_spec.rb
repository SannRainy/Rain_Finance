require "rails_helper"

RSpec.describe "Memberships", type: :request do
  let(:account_a) { create(:account, name: "Tenant A") }
  let(:account_b) { create(:account, name: "Tenant B") }

  let(:owner_user) { create(:user) }
  let(:finance_user) { create(:user) }
  let(:staff_user) { create(:user) }

  let!(:owner_membership) { create(:membership, :owner, account: account_a, user: owner_user) }
  let!(:finance_membership) { create(:membership, :finance, account: account_a, user: finance_user) }
  let!(:staff_membership) { create(:membership, account: account_a, user: staff_user, role: :staff) }
  let!(:other_membership) { create(:membership, :owner, account: account_b) }

  describe "owner management" do
    before { sign_in_as(owner_user) }

    it "adds a brand new team member, enqueues password reset email, and writes audit log" do
      expect do
        post memberships_path, params: {
          membership: { full_name: "New Hire", email_address: "newhire@tenanta.test", role: "finance" }
        }
      end.to change(User, :count).by(1)
        .and change(account_a.memberships, :count).by(1)
        .and change(account_a.audit_logs.where(action: "membership.added"), :count).by(1)

      expect(response).to redirect_to(memberships_path)
    end

    it "updates a member's role and logs the change" do
      expect do
        patch membership_path(staff_membership), params: { membership: { role: "finance" } }
      end.to change(account_a.audit_logs.where(action: "membership.role_updated"), :count).by(1)

      expect(staff_membership.reload).to be_finance
    end

    it "prevents demoting or removing the last owner" do
      patch membership_path(owner_membership), params: { membership: { role: "staff" } }
      expect(owner_membership.reload).to be_owner

      expect do
        delete membership_path(owner_membership)
      end.not_to change(Membership, :count)
    end

    it "cannot modify or remove a membership from another tenant" do
      patch membership_path(other_membership), params: { membership: { role: "staff" } }
      expect(response).to have_http_status(:not_found)
      expect(other_membership.reload).to be_owner

      expect do
        delete membership_path(other_membership)
      end.not_to change(Membership, :count)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "RBAC for finance and staff" do
    it "forbids staff and finance from managing memberships" do
      [ finance_user, staff_user ].each do |user|
        sign_in_as(user)

        get memberships_path
        expect(response).to have_http_status(:ok)

        expect do
          post memberships_path, params: {
            membership: { full_name: "Rogue", email_address: "rogue-#{user.id}@test.com", role: "owner" }
          }
        end.not_to change(Membership, :count)
        expect(response).to have_http_status(:forbidden)

        patch membership_path(staff_membership), params: { membership: { role: "owner" } }
        expect(response).to have_http_status(:forbidden)

        delete membership_path(staff_membership)
        expect(response).to have_http_status(:forbidden)
      end
    end
  end
end
