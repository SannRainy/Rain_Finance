require "rails_helper"

RSpec.describe ClientPolicy do
  let(:account) { create(:account) }
  let(:other_account) { create(:account) }
  let(:client) { create(:client, account: account) }
  let(:other_client) { create(:client, account: other_account) }

  let(:owner) { create(:membership, :owner, account: account) }
  let(:finance) { create(:membership, :finance, account: account) }
  let(:staff) { create(:membership, account: account, role: :staff) }

  it "allows owner and finance to manage clients in their account" do
    [ owner, finance ].each do |membership|
      policy = described_class.new(membership, client)
      expect(policy.index?).to be(true)
      expect(policy.show?).to be(true)
      expect(policy.create?).to be(true)
      expect(policy.update?).to be(true)
      expect(policy.destroy?).to be(true)
    end
  end

  it "allows staff to read clients but not mutate them" do
    policy = described_class.new(staff, client)
    expect(policy.index?).to be(true)
    expect(policy.show?).to be(true)
    expect(policy.create?).to be(false)
    expect(policy.update?).to be(false)
    expect(policy.destroy?).to be(false)
  end

  it "denies access to clients from another account" do
    [ owner, finance, staff ].each do |membership|
      policy = described_class.new(membership, other_client)
      expect(policy.show?).to be(false)
      expect(policy.update?).to be(false)
      expect(policy.destroy?).to be(false)
    end
  end

  it "scopes clients strictly to the membership account" do
    client
    other_client

    expect(described_class::Scope.new(owner, Client).resolve).to contain_exactly(client)
  end
end
