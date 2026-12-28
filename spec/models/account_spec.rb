require "rails_helper"

RSpec.describe Account, type: :model do
  subject { build(:account) }

  it { is_expected.to have_many(:memberships).dependent(:destroy) }
  it { is_expected.to have_many(:users).through(:memberships) }

  it { is_expected.to validate_presence_of(:name) }
  it { is_expected.to validate_presence_of(:default_currency) }
  it { is_expected.to validate_length_of(:default_currency).is_equal_to(3) }

  it "generates a unique slug from name" do
    first = create(:account, name: "PT Sinar Abadi")
    second = create(:account, name: "PT Sinar Abadi")

    expect(first.slug).to eq("pt-sinar-abadi")
    expect(second.slug).to start_with("pt-sinar-abadi-")
    expect(second.slug).not_to eq(first.slug)
  end

  it "normalizes default_currency to uppercase" do
    account = create(:account, default_currency: " usd ")
    expect(account.default_currency).to eq("USD")
  end
end
