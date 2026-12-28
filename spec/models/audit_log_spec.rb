require "rails_helper"

RSpec.describe AuditLog, type: :model do
  subject { build(:audit_log) }

  it { is_expected.to belong_to(:account) }
  it { is_expected.to belong_to(:actor).class_name("User").optional }
  it { is_expected.to belong_to(:auditable) }
  it { is_expected.to validate_presence_of(:action) }

  it "is append-only (rejects updates and destroys)" do
    log = create(:audit_log)

    expect { log.update!(action: "tampered") }.to raise_error(ActiveRecord::ReadOnlyRecord)
    expect { log.destroy! }.to raise_error(ActiveRecord::ReadOnlyRecord)
  end
end
