FactoryBot.define do
  factory :audit_log do
    account
    association :actor, factory: :user
    association :auditable, factory: :client
    action { "client.created" }
    changes_data { { name: "Client Corp" } }
    ip_address { "127.0.0.1" }
  end
end
