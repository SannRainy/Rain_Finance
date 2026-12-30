class InvoiceMailer < ApplicationMailer
  helper InvoicesHelper

  SUBJECT_PREFIXES = {
    "before_due_3d" => "Upcoming payment due in 3 days",
    "due_today" => "Payment due today",
    "overdue_3d" => "Overdue invoice reminder (3 days past due)",
    "overdue_7d" => "Overdue invoice reminder (7 days past due)"
  }.freeze

  def due_reminder(invoice, reminder_type)
    @invoice = invoice
    @account = invoice.account
    @client = invoice.client
    @reminder_type = reminder_type.to_s

    prefix = SUBJECT_PREFIXES.fetch(@reminder_type, "Invoice payment reminder")
    mail(
      to: @client.email,
      subject: "#{prefix}: #{@invoice.display_number} from #{@account.name}"
    )
  end
end
