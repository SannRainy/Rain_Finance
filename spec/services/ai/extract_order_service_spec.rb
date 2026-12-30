require "rails_helper"

RSpec.describe Ai::ExtractOrderService do
  let(:extraction) { create(:ai_extraction) }

  def stub_client_returning(response_text)
    Class.new do
      define_method(:extract) { |**| response_text }
    end.new
  end

  it "parses valid JSON, sanitizes integer prices, and marks completed" do
    raw = <<~JSON
      ```json
      {
        "client_name": "  PT Sinar Abadi ",
        "currency": "idr",
        "issue_date": "2026-12-30",
        "due_date": "2027-01-15",
        "notes": "Urgent PO #42",
        "confidence_score": 0.91,
        "items": [
          { "description": "Server setup", "quantity": "2", "unit_price": "1500000.4" },
          { "description": "Support", "quantity": 1, "unit_price": 500000 }
        ]
      }
      ```
    JSON

    result = described_class.call(extraction, client: stub_client_returning(raw))

    expect(result).to be_success
    extraction.reload
    expect(extraction).to be_completed
    expect(extraction.confidence_percent).to eq(91)
    expect(extraction.extracted_client_name).to eq("PT Sinar Abadi")
    expect(extraction.extracted_currency).to eq("IDR")
    expect(extraction.extracted_items.first["unit_price"]).to eq(1_500_000)
  end

  it "marks failed when AI returns invalid JSON" do
    result = described_class.call(extraction, client: stub_client_returning("not valid json {{{"))

    expect(result).not_to be_success
    expect(extraction.reload).to be_failed
    expect(extraction.error_message).to include("parse")
  end

  it "marks failed when confidence score is below minimum threshold" do
    raw = {
      "client_name" => "Blurry Corp",
      "currency" => "IDR",
      "confidence_score" => 0.25,
      "items" => [ { "description" => "Item", "quantity" => 1, "unit_price" => 10_000 } ]
    }.to_json

    result = described_class.call(extraction, client: stub_client_returning(raw))

    expect(result).not_to be_success
    expect(extraction.reload).to be_failed
    expect(extraction.error_message).to include("confidence")
  end

  it "marks failed gracefully when the AI API times out" do
    timeout_client = Class.new do
      def extract(**)
        raise Net::ReadTimeout, "execution expired"
      end
    end.new

    result = described_class.call(extraction, client: timeout_client)

    expect(result).not_to be_success
    expect(extraction.reload).to be_failed
    expect(extraction.error_message).to include("timed out")
  end
end
