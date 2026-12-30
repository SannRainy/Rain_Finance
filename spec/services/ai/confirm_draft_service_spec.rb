require "rails_helper"

RSpec.describe Ai::ConfirmDraftService do
  let(:account) { create(:account) }
  let(:actor) { create(:user) }
  let(:extraction) { create(:ai_extraction, :completed, account: account) }

  it "creates a DRAFT invoice (never issued) and writes an audit log" do
    expect do
      result = described_class.call(
        extraction: extraction,
        actor: actor,
        new_client_name: "PT Order Klien",
        issue_date: "2026-12-30",
        due_date: "2027-01-13",
        notes: "From PO",
        items: [
          { description: "Website redesign", quantity: "1", unit_price: "5000000" }
        ]
      )
      expect(result).to be_success
      expect(result.data).to be_draft
      expect(result.data.invoice_number).to be_nil
      expect(result.data.total_amount).to eq(5_000_000)
    end.to change(account.invoices, :count).by(1)
      .and change(account.clients, :count).by(1)
      .and change(account.audit_logs.where(action: "ai_extraction.confirmed"), :count).by(1)

    expect(extraction.reload).to be_confirmed
  end

  it "refuses to confirm an already confirmed extraction" do
    described_class.call(
      extraction: extraction,
      actor: actor,
      new_client_name: "PT Order Klien",
      items: [ { description: "Item", quantity: 1, unit_price: 100_000 } ]
    )

    second = described_class.call(
      extraction: extraction,
      actor: actor,
      new_client_name: "PT Order Klien",
      items: [ { description: "Item", quantity: 1, unit_price: 100_000 } ]
    )

    expect(second).not_to be_success
  end
end
