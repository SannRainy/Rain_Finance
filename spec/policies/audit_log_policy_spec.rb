require "rails_helper"

RSpec.describe AuditLogPolicy do
  let(:account) { create(:account) }
  let(:other_account) { create(:account) }
  let(:log) { create(:audit_log, account: account) }
  let(:other_log) { create(:audit_log, account: other_account) }

  let(:owner) { create(:membership, :owner, account: account) }
  let(:finance) { create(:membership, :finance, account: account) }
  let(:staff) { create(:membership, account: account, role: :staff) }

  it "allows owner and finance to view audit logs in their account" do
    [ owner, finance ].each do |membership|
      policy = described_class.new(membership, log)
      expect(policy.index?).to be(true)
      expect(policy.show?).to be(true)
      expect(described_class::Scope.new(membership, AuditLog).resolve).to contain_exactly(log)
    end
  end

  it "denies staff from viewing audit logs" do
    policy = described_class.new(staff, log)
    expect(policy.index?).to be(false)
    expect(policy.show?).to be(false)
    expect(described_class::Scope.new(staff, AuditLog).resolve).to be_empty
  end

  it "denies cross-tenant audit log access" do
    expect(described_class.new(owner, other_log).show?).to be(false)
  end
end
