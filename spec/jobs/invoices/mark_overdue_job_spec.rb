require "rails_helper"

RSpec.describe Invoices::MarkOverdueJob, type: :job do
  let(:account) { create(:account) }
  let(:today) { Date.new(2026, 12, 30) }

  def create_issued_invoice(due_date:, status: "issued", paid_amount: 0)
    invoice = create(:invoice, :issued, account: account, issue_date: due_date - 10.days, due_date: due_date)
    invoice.update_columns(status: status, paid_amount: paid_amount)
    invoice
  end

  it "marks issued and partially_paid invoices past due_date as overdue and is idempotent" do
    overdue_issued = create_issued_invoice(due_date: today - 1.day, status: "issued")
    overdue_partial = create_issued_invoice(due_date: today - 5.days, status: "partially_paid", paid_amount: 100_000)
    due_today = create_issued_invoice(due_date: today, status: "issued")
    already_paid = create_issued_invoice(due_date: today - 3.days, status: "paid", paid_amount: 1_110_000)
    draft_old = create(:invoice, :with_item, account: account, issue_date: today - 10.days, due_date: today - 2.days)

    expect do
      described_class.perform_now(as_of: today)
    end.to change(account.audit_logs.where(action: "invoice.marked_overdue"), :count).by(2)

    expect(overdue_issued.reload).to be_overdue
    expect(overdue_partial.reload).to be_overdue
    expect(due_today.reload).to be_issued
    expect(already_paid.reload).to be_paid
    expect(draft_old.reload).to be_draft

    # Running a second time on the same day must not duplicate changes or audit logs
    expect do
      count = described_class.perform_now(as_of: today)
      expect(count).to eq(0)
    end.not_to change(account.audit_logs.where(action: "invoice.marked_overdue"), :count)
  end
end
