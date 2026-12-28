FactoryBot.define do
  factory :account do
    sequence(:name) { |n| "Workspace #{n}" }
    default_currency { "IDR" }
  end
end
