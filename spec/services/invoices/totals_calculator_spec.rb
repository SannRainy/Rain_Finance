require "rails_helper"

RSpec.describe Invoices::TotalsCalculator do
  it "calculates subtotal, discount, PPN 11% tax, and total using integer math" do
    items = [
      { quantity: "2", unit_price: 500_000 },
      { quantity: "1.5", unit_price: 200_000 }
    ]

    result = described_class.call(items: items, discount_amount: 100_000, tax_rate_bps: 1100)

    expect(result[:line_totals]).to eq([ 1_000_000, 300_000 ])
    expect(result[:subtotal_amount]).to eq(1_300_000)
    expect(result[:discount_amount]).to eq(100_000)
    expect(result[:tax_amount]).to eq(132_000)
    expect(result[:total_amount]).to eq(1_332_000)
  end

  it "rounds half up without floating point drift" do
    result = described_class.call(
      items: [ { quantity: "3", unit_price: 333 } ],
      discount_amount: 0,
      tax_rate_bps: 1100
    )

    expect(result[:subtotal_amount]).to eq(999)
    # 999 * 11% = 109.89 -> 110
    expect(result[:tax_amount]).to eq(110)
    expect(result[:total_amount]).to eq(1_109)
  end

  it "clamps discount to subtotal so taxable amount is never negative" do
    result = described_class.call(
      items: [ { quantity: "1", unit_price: 100_000 } ],
      discount_amount: 250_000,
      tax_rate_bps: 1100
    )

    expect(result[:discount_amount]).to eq(100_000)
    expect(result[:tax_amount]).to eq(0)
    expect(result[:total_amount]).to eq(0)
  end
end
