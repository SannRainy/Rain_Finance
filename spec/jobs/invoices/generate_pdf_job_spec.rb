require "rails_helper"

RSpec.describe Invoices::GeneratePdfJob, type: :job do
  it "generates a PDF and attaches it to the invoice without Current.account" do
    account = create(:account, name: "PT PDF Test")
    invoice = create(:invoice, :issued, account: account)

    expect(Current.account).to be_nil

    described_class.perform_now(account.id, invoice.id)

    invoice.reload
    expect(invoice.pdf).to be_attached
    expect(invoice.pdf.content_type).to eq("application/pdf")
    expect(invoice.pdf.download).to start_with("%PDF")
  end

  it "safely ignores mismatched account_id and invoice_id" do
    other_account = create(:account)
    invoice = create(:invoice, :issued)

    expect do
      described_class.perform_now(other_account.id, invoice.id)
    end.not_to raise_error

    expect(invoice.reload.pdf).not_to be_attached
  end
end
