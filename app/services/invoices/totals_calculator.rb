module Invoices
  class TotalsCalculator
    def self.call(items:, discount_amount: 0, tax_rate_bps: 0)
      new(items: items, discount_amount: discount_amount, tax_rate_bps: tax_rate_bps).call
    end

    def self.calculate_line_total(quantity:, unit_price:)
      qty = BigDecimal(quantity.to_s)
      price = BigDecimal(unit_price.to_s)
      (qty * price).round(0, :half_up).to_i
    rescue ArgumentError, TypeError
      0
    end

    def initialize(items:, discount_amount: 0, tax_rate_bps: 0)
      @items = Array(items)
      @discount_amount = [ discount_amount.to_i, 0 ].max
      @tax_rate_bps = tax_rate_bps.to_i.clamp(0, 10_000)
    end

    def call
      line_totals = @items.map do |item|
        self.class.calculate_line_total(
          quantity: item.respond_to?(:quantity) ? item.quantity : item[:quantity],
          unit_price: item.respond_to?(:unit_price) ? item.unit_price : item[:unit_price]
        )
      end

      subtotal = line_totals.sum
      discount = [ @discount_amount, subtotal ].min
      taxable_amount = subtotal - discount
      tax_amount = ((BigDecimal(taxable_amount.to_s) * BigDecimal(@tax_rate_bps.to_s)) / 10_000).round(0, :half_up).to_i
      total_amount = taxable_amount + tax_amount

      {
        line_totals: line_totals,
        subtotal_amount: subtotal,
        discount_amount: discount,
        tax_amount: tax_amount,
        total_amount: total_amount
      }
    end
  end
end
