require "rails_helper"

RSpec.describe Membership, type: :model do
  subject { build(:membership) }

  it { is_expected.to belong_to(:account) }
  it { is_expected.to belong_to(:user) }
  it { is_expected.to validate_uniqueness_of(:user_id).scoped_to(:account_id) }

  it "defines owner, finance, and staff roles" do
    expect(Membership.roles).to eq(
      "owner" => "owner",
      "finance" => "finance",
      "staff" => "staff"
    )
  end

  it "rejects invalid roles" do
    membership = build(:membership, role: "admin")
    expect(membership).not_to be_valid
  end

  it "scopes records by account using TenantScoped" do
    account_a = create(:account)
    account_b = create(:account)
    membership_a = create(:membership, account: account_a)
    membership_b = create(:membership, account: account_b)

    expect(Membership.for_account(account_a)).to contain_exactly(membership_a)
    expect(Membership.for_account(account_a)).not_to include(membership_b)
  end

  it "assigns Current.account on create when not explicitly specified" do
    account = create(:account)
    user = create(:user)

    Current.set(account: account) do
      membership = described_class.create!(user: user, role: :owner)
      expect(membership.account).to eq(account)
    end
  end

  it "does not override an explicit account with Current.account" do
    current_account = create(:account)
    explicit_account = create(:account)
    user = create(:user)

    Current.set(account: current_account) do
      membership = described_class.create!(account: explicit_account, user: user, role: :staff)
      expect(membership.account).to eq(explicit_account)
    end
  end
end
