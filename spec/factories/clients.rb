FactoryBot.define do
  factory :client do
    account
    sequence(:name) { |n| "Client #{n} Corp" }
    email { Faker::Internet.email }
    phone { "+62 812 3456 7890" }
    billing_address { "Jl. Sudirman No. 1, Jakarta" }
  end
end
