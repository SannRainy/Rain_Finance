require "rails_helper"

RSpec.describe User, type: :model do
  subject { build(:user) }

  it { is_expected.to have_many(:sessions).dependent(:destroy) }
  it { is_expected.to have_many(:memberships).dependent(:destroy) }
  it { is_expected.to have_many(:accounts).through(:memberships) }

  it { is_expected.to validate_presence_of(:full_name) }
  it { is_expected.to validate_presence_of(:email_address) }
  it { is_expected.to validate_uniqueness_of(:email_address).case_insensitive }

  it "normalizes email_address and full_name" do
    user = create(:user, email_address: "  OWNER@Example.COM ", full_name: "  Satya Wijaya  ")

    expect(user.email_address).to eq("owner@example.com")
    expect(user.full_name).to eq("Satya Wijaya")
  end
end
