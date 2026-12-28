require "rails_helper"

RSpec.describe Invoices::IssueService do
  include ActiveJob::TestHelper

  let(:account) { create(:account) }
  let(:actor) { create(:user) }

  it "assigns sequential invoice numbers per tenant, logs audit, and enqueues PDF job" do
    first_invoice = create(:invoice, :with_item, account: account)
    second_invoice = create(:invoice, :with_item, account: account)
    other_account_invoice = create(:invoice, :with_item, account: create(:account))

    year = Date.current.year

    expect do
      result = described_class.call(invoice: first_invoice, actor: actor)
      expect(result).to be_success
    end.to have_enqueued_job(Invoices::GeneratePdfJob).with(account.id, first_invoice.id).on_queue("pdf")
      .and change(account.audit_logs.where(action: "invoice.issued"), :count).by(1)

    described_class.call(invoice: second_invoice, actor: actor, enqueue_pdf: false)
    described_class.call(invoice: other_account_invoice, actor: actor, enqueue_pdf: false)

    expect(first_invoice.reload.invoice_number).to eq("INV-#{year}-0001")
    expect(second_invoice.reload.invoice_number).to eq("INV-#{year}-0002")
    expect(other_account_invoice.reload.invoice_number).to eq("INV-#{year}-0001")
    expect(first_invoice).to be_issued
    expect(first_invoice.issued_at).to be_present
  end

  it "rejects issuing an invoice without line items" do
    invoice = create(:invoice, account: account)

    result = described_class.call(invoice: invoice, actor: actor)
    expect(result).not_to be_success
    expect(invoice.reload).to be_draft
  end

  it "rejects issuing an already issued invoice" do
    invoice = create(:invoice, :issued, account: account)

    result = described_class.call(invoice: invoice, actor: actor)
    expect(result).not_to be_success
  end
end
