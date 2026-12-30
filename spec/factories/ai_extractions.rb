FactoryBot.define do
  factory :ai_extraction do
    account
    association :uploaded_by, factory: :user
    status { :pending }

    after(:build) do |extraction|
      unless extraction.document.attached?
        extraction.document.attach(
          io: StringIO.new("\x89PNG\r\n\x1a\nfake-png-bytes"),
          filename: "po-sample.png",
          content_type: "image/png"
        )
      end
    end

    trait :completed do
      status { :completed }
      confidence_score { 0.92 }
      extracted_payload do
        {
          "client_name" => "PT Order Klien",
          "currency" => "IDR",
          "issue_date" => "2026-12-30",
          "due_date" => "2027-01-13",
          "notes" => "Net 14 days",
          "items" => [
            { "description" => "Website redesign", "quantity" => "1", "unit_price" => 5_000_000 },
            { "description" => "Hosting setup", "quantity" => "2", "unit_price" => 250_000 }
          ]
        }
      end
    end
  end
end
