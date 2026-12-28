require "rails_helper"

RSpec.describe Client, type: :model do
  subject { build(:client) }

  it { is_expected.to belong_to(:account) }
  it { is_expected.to validate_presence_of(:name) }

  it "normalizes email to lowercase" do
    client = create(:client, email: "  Billing@Example.COM ")
    expect(client.email).to eq("billing@example.com")
  end

  it "filters by name or email safely with search scope" do
    account = create(:account)
    alpha = create(:client, account: account, name: "PT Alpha", email: "ap@alpha.test")
    create(:client, account: account, name: "CV Beta", email: "hi@beta.test")

    expect(account.clients.search("alpha")).to contain_exactly(alpha)
    expect(account.clients.search("ap@alpha")).to contain_exactly(alpha)
    expect(account.clients.search("%")).to be_empty
  end
end
