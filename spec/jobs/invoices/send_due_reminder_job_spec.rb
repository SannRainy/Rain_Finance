require "rails_helper"

RSpec.describe Invoices::SendDueReminderJob, type: :job do
  include ActiveJob::TestHelper

  let(:account) { create(:account) }
  let(:today) { Date.new(2026, 12, 30) }

  def create_invoice_due(due_date:, email: "client@example.com", status: "issued", paid_amount: 0)
    client = create(:client, account: account, email: email)
    invoice = create(:invoice, :issued, account: account, client: client, issue_date: due_date - 14.days, due_date: due_date)
    invoice.update_columns(status: status, paid_amount: paid_amount)
    invoice
  end

  it "sends H-3, H-0, H+3, and H+7 reminders and does not duplicate when run twice" do
    inv_h_minus_3 = create_invoice_due(due_date: today + 3.days)
    inv_h_0 = create_invoice_due(due_date: today)
    inv_h_plus_3 = create_invoice_due(due_date: today - 3.days, status: "overdue")
    inv_h_plus_7 = create_invoice_due(due_date: today - 7.days, status: "overdue")
    _inv_paid = create_invoice_due(due_date: today, status: "paid", paid_amount: 1_110_000)
    _inv_no_email = create_invoice_due(due_date: today, email: nil)
    _inv_other_day = create_invoice_due(due_date: today + 5.days)

    expect do
      count = described_class.perform_now(as_of: today)
      expect(count).to eq(4)
    end.to have_enqueued_mail(InvoiceMailer, :due_reminder).exactly(4).times
      .and change(InvoiceReminder, :count).by(4)
      .and change(account.audit_logs.where(action: "invoice.reminder_sent"), :count).by(4)

    expect(inv_h_minus_3.invoice_reminders.pluck(:reminder_type)).to eq([ "before_due_3d" ])
    expect(inv_h_0.invoice_reminders.pluck(:reminder_type)).to eq([ "due_today" ])
    expect(inv_h_plus_3.invoice_reminders.pluck(:reminder_type)).to eq([ "overdue_3d" ])
    expect(inv_h_plus_7.invoice_reminders.pluck(:reminder_type)).to eq([ "overdue_7d" ])

    # Second run on the same day must enqueue 0 emails and create 0 extra records
    clear_enqueued_jobs
    expect do
      count = described_class.perform_now(as_of: today)
      expect(count).to eq(0)
    end.to change(InvoiceReminder, :count).by(0)
      .and change(account.audit_logs.where(action: "invoice.reminder_sent"), :count).by(0)

    expect(enqueued_jobs).to be_empty
  end
end
