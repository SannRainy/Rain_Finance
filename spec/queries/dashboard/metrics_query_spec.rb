require "rails_helper"

RSpec.describe Dashboard::MetricsQuery do
  let(:account) { create(:account) }
  let(:other_account) { create(:account) }
  let(:now) { Time.zone.local(2026, 12, 30, 12, 0, 0) }

  it "aggregates tenant KPIs accurately in one SQL invoice query and excludes other tenants" do
    # Draft invoice (should count in draft_count only)
    create(:invoice, :with_item, account: account)

    # Issued invoice (unpaid)
    issued = create(:invoice, :issued, account: account)

    # Overdue invoice (partially paid)
    overdue = create(:invoice, :issued, account: account, issue_date: Date.new(2026, 11, 1), due_date: Date.new(2026, 11, 15))
    overdue.update_columns(status: "overdue", paid_amount: 200_000)

    # Payment settled this month (should count in collected_this_month)
    create(:payment, account: account, invoice: overdue, status: :settlement, amount: 200_000, paid_at: now - 2.days)

    # Payment flagged needs_review (must NOT count in collected_this_month)
    create(:payment, account: account, invoice: overdue, status: :settlement, amount: 999_000, paid_at: now - 1.day, needs_review: true)

    # Payment from last month (must NOT count in collected_this_month)
    create(:payment, account: account, invoice: overdue, status: :settlement, amount: 500_000, paid_at: now - 2.months)

    # Other tenant invoice (must NOT leak into account KPIs)
    create(:invoice, :issued, account: other_account)

    query_count = 0
    counter = lambda { |_name, _start, _finish, _id, payload|
      query_count += 1 unless payload[:name] == "SCHEMA"
    }

    result = nil
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
      result = described_class.call(account: account, reference_time: now)
    end

    expected_outstanding = issued.total_amount + (overdue.total_amount - 200_000)
    expect(result.outstanding_amount).to eq(expected_outstanding)
    expect(result.collected_this_month).to eq(200_000)
    expect(result.overdue_count).to eq(1)
    expect(result.draft_count).to eq(1)
    expect(result.recent_invoices.size).to eq(3)
    expect(query_count).to be <= 5
  end
end
