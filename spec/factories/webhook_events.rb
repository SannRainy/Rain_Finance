FactoryBot.define do
  factory :webhook_event do
    provider { "midtrans" }
    sequence(:event_id) { |n| "RF-TEST-#{n}:tx-#{n}:settlement:" }
    event_type { "settlement" }
    status { :pending }
    payload { { "order_id" => "RF-TEST-1", "transaction_id" => "tx-1", "transaction_status" => "settlement" } }
  end
end
