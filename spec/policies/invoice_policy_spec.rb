require "rails_helper"

RSpec.describe InvoicePolicy do
  let(:account) { create(:account) }
  let(:other_account) { create(:account) }

  let(:owner) { create(:membership, :owner, account: account) }
  let(:finance) { create(:membership, :finance, account: account) }
  let(:staff) { create(:membership, account: account, role: :staff) }

  let(:draft_invoice) { create(:invoice, :with_item, account: account) }
  let(:issued_invoice) { create(:invoice, :issued, account: account) }
  let(:foreign_invoice) { create(:invoice, :with_item, account: other_account) }

  it "allows staff to create and edit drafts but forbids issuing, voiding, or deleting" do
    policy = described_class.new(staff, draft_invoice)
    expect(policy.index?).to be(true)
    expect(policy.show?).to be(true)
    expect(policy.create?).to be(true)
    expect(policy.update?).to be(true)
    expect(policy.issue?).to be(false)
    expect(policy.void?).to be(false)
    expect(policy.destroy?).to be(false)
  end

  it "allows owner and finance to issue and void unpaid invoices" do
    [ owner, finance ].each do |membership|
      draft_policy = described_class.new(membership, draft_invoice)
      expect(draft_policy.issue?).to be(true)
      expect(draft_policy.destroy?).to be(true)

      issued_policy = described_class.new(membership, issued_invoice)
      expect(issued_policy.update?).to be(false)
      expect(issued_policy.destroy?).to be(false)
      expect(issued_policy.void?).to be(true)
    end
  end

  it "denies cross-tenant access for all roles" do
    [ owner, finance, staff ].each do |membership|
      policy = described_class.new(membership, foreign_invoice)
      expect(policy.show?).to be(false)
      expect(policy.update?).to be(false)
      expect(policy.issue?).to be(false)
      expect(policy.void?).to be(false)
      expect(policy.download_pdf?).to be(false)
    end
  end
end
