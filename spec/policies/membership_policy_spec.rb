require "rails_helper"

RSpec.describe MembershipPolicy do
  let(:account) { create(:account) }
  let(:other_account) { create(:account) }
  let(:owner) { create(:membership, :owner, account: account) }
  let(:finance) { create(:membership, :finance, account: account) }
  let(:staff) { create(:membership, account: account, role: :staff) }
  let(:other_membership) { create(:membership, :owner, account: other_account) }

  it "allows only owner to create, update, and destroy memberships in their account" do
    owner_policy = described_class.new(owner, staff)
    expect(owner_policy.index?).to be(true)
    expect(owner_policy.create?).to be(true)
    expect(owner_policy.update?).to be(true)
    expect(owner_policy.destroy?).to be(true)

    [ finance, staff ].each do |membership|
      policy = described_class.new(membership, staff)
      expect(policy.index?).to be(true)
      expect(policy.create?).to be(false)
      expect(policy.update?).to be(false)
      expect(policy.destroy?).to be(false)
    end
  end

  it "denies owner from managing memberships of another account" do
    policy = described_class.new(owner, other_membership)
    expect(policy.show?).to be(false)
    expect(policy.update?).to be(false)
    expect(policy.destroy?).to be(false)
  end
end
