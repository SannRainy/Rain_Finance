FactoryBot.define do
  factory :membership do
    account
    user
    role { :staff }

    trait :owner do
      role { :owner }
    end

    trait :finance do
      role { :finance }
    end
  end
end
