require "rails_helper"

RSpec.describe Accounts::RegisterService do
  let(:valid_params) do
    {
      full_name: "Budi Santoso",
      email_address: "budi@sinar.example",
      password: "password123",
      password_confirmation: "password123",
      account_name: "PT Sinar Jaya"
    }
  end

  it "creates a user, account, and owner membership atomically" do
    result = described_class.call(**valid_params)

    expect(result).to be_success
    expect(result.error).to be_nil
    expect(result.data[:user]).to be_persisted
    expect(result.data[:account]).to be_persisted
    expect(result.data[:account].default_currency).to eq("IDR")
    expect(result.data[:membership]).to be_owner
  end

  it "rolls back everything when account creation fails" do
    expect do
      result = described_class.call(**valid_params, account_name: "")
      expect(result).not_to be_success
      expect(result.error).to be_present
    end.not_to change(User, :count)

    expect(Account.count).to eq(0)
    expect(Membership.count).to eq(0)
  end

  it "returns failure when email is already registered" do
    create(:user, email_address: "budi@sinar.example")

    expect do
      result = described_class.call(**valid_params)
      expect(result).not_to be_success
    end.not_to change(Account, :count)
  end
end
