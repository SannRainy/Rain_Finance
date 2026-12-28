require "rails_helper"

RSpec.describe Payments::Providers::MidtransAdapter do
  let(:server_key) { "SB-Mid-server-test-key" }
  let(:adapter) { described_class.new(server_key: server_key) }

  def build_signature(order_id:, status_code:, gross_amount:, key: server_key)
    Digest::SHA512.hexdigest("#{order_id}#{status_code}#{gross_amount}#{key}")
  end

  it "verifies a valid SHA-512 signature" do
    payload = {
      "order_id" => "RF-100",
      "status_code" => "200",
      "gross_amount" => "100000.00",
      "signature_key" => build_signature(order_id: "RF-100", status_code: "200", gross_amount: "100000.00")
    }

    expect(adapter.verify_signature?(payload)).to be(true)
  end

  it "rejects an invalid signature or blank server key" do
    payload = {
      "order_id" => "RF-100",
      "status_code" => "200",
      "gross_amount" => "100000.00",
      "signature_key" => "forged"
    }

    expect(adapter.verify_signature?(payload)).to be(false)
    expect(described_class.new(server_key: nil).verify_signature?(payload)).to be(false)
  end

  it "builds deterministic event_id from order_id, transaction_id, transaction_status, and fraud_status" do
    payload = {
      "order_id" => "RF-100",
      "transaction_id" => "tx-99",
      "transaction_status" => "capture",
      "fraud_status" => "accept"
    }

    expect(adapter.event_id_for(payload)).to eq("RF-100:tx-99:capture:accept")
  end
end
