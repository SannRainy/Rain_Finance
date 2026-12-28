require "rails_helper"

RSpec.describe Invoices::VoidService do
  let(:account) { create(:account) }
  let(:actor) { create(:user) }

  it "voids an unpaid issued invoice and writes an audit log" do
    invoice = create(:invoice, :issued, account: account)

    expect do
      result = described_class.call(invoice: invoice, actor: actor)
      expect(result).to be_success
    end.to change(account.audit_logs.where(action: "invoice.voided"), :count).by(1)

    expect(invoice.reload).to be_void
    expect(invoice.voided_at).to be_present
  end

  it "refuses to void an invoice with recorded payments" do
    invoice = create(:invoice, :issued, account: account)
    invoice.update_columns(paid_amount: 100_000, status: "partially_paid")

    result = described_class.call(invoice: invoice, actor: actor)
    expect(result).not_to be_success
    expect(invoice.reload.status).to eq("partially_paid")
  end

  it "refuses to void an already void invoice" do
    invoice = create(:invoice, :issued, account: account)
    described_class.call(invoice: invoice, actor: actor)

    result = described_class.call(invoice: invoice, actor: actor)
    expect(result).not_to be_success
  end
end
