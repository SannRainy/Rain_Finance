require "rails_helper"

RSpec.describe Invoice, type: :model do
  let(:account) { create(:account) }
  let(:other_account) { create(:account) }

  it "recalculates totals on save while draft" do
    invoice = build(:invoice, account: account, discount_amount: 100_000, tax_rate_bps: 1100)
    invoice.invoice_items.build(description: "Design", quantity: 2, unit_price: 500_000)
    invoice.save!

    expect(invoice.subtotal_amount).to eq(1_000_000)
    expect(invoice.tax_amount).to eq(99_000)
    expect(invoice.total_amount).to eq(999_000)
  end

  it "rejects associating a client from another account" do
    foreign_client = create(:client, account: other_account)
    invoice = build(:invoice, account: account, client: foreign_client)

    expect(invoice).not_to be_valid
    expect(invoice.errors[:client]).to include("must belong to the same workspace")
  end

  it "locks financial fields and line items once issued" do
    invoice = create(:invoice, :issued, account: account)
    item = invoice.invoice_items.first

    invoice.discount_amount = 50_000
    expect(invoice).not_to be_valid
    expect(invoice.errors[:base]).to be_present

    expect do
      invoice.invoice_items.create!(account: account, description: "Injected item", quantity: 1, unit_price: 10_000)
    end.to raise_error(ActiveRecord::RecordInvalid)

    expect(item.update(unit_price: 999)).to be(false)
    expect { item.destroy! }.to raise_error(ActiveRecord::RecordNotDestroyed)
    expect { invoice.destroy! }.to raise_error(ActiveRecord::RecordNotDestroyed)
  end
end
