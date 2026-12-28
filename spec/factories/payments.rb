FactoryBot.define do
  factory :payment do
    invoice { association :invoice, :issued }
    account { invoice.account }
    payment_attempt { association :payment_attempt, invoice: invoice, account: account }
    provider { "midtrans" }
    sequence(:provider_transaction_id) { |n| "tx-midtrans-#{n}" }
    status { :pending }
    amount { invoice.total_amount }
    currency { invoice.currency }
  end
end
