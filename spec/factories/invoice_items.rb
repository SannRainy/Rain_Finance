FactoryBot.define do
  factory :invoice_item do
    invoice
    account { invoice.account }
    description { "Consulting services" }
    quantity { 2 }
    unit_price { 500_000 }
  end
end
