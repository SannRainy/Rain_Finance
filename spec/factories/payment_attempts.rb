FactoryBot.define do
  factory :payment_attempt do
    invoice { association :invoice, :issued }
    account { invoice.account }
    provider { "midtrans" }
    sequence(:order_id) { |n| "RF-TEST-#{n}" }
    status { :pending }
    amount { invoice.remaining_amount.positive? ? invoice.remaining_amount : 100_000 }
    payment_url { "https://app.sandbox.midtrans.com/snap/v2/vtweb/mock-token" }
    expires_at { 24.hours.from_now }
  end
end
