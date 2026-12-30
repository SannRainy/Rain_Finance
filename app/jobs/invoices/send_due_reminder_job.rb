module Invoices
  class SendDueReminderJob < ApplicationJob
    queue_as :mailers

    def perform(as_of: Date.current)
      target_date = as_of.is_a?(String) ? Date.parse(as_of) : as_of

      sent_count = 0

      InvoiceReminder::REMINDER_OFFSETS.each do |day_offset, reminder_type|
        target_due_date = target_date - day_offset.days

        Invoice.includes(:account, :client)
          .where(status: %w[issued partially_paid overdue])
          .where(due_date: target_due_date)
          .where("paid_amount < total_amount")
          .find_each do |invoice|
            sent_count += 1 if dispatch_reminder(invoice, reminder_type, target_date)
          end
      end

      sent_count
    end

    private
      def dispatch_reminder(invoice, reminder_type, sent_on)
        recipient = invoice.client&.email.to_s.strip
        return false if recipient.blank?
        return false if invoice.invoice_reminders.exists?(reminder_type: reminder_type)

        claimed = claim_reminder(invoice, reminder_type, sent_on, recipient)
        return false unless claimed

        InvoiceMailer.due_reminder(invoice, reminder_type).deliver_later
        true
      end

      def claim_reminder(invoice, reminder_type, sent_on, recipient)
        ActiveRecord::Base.transaction do
          invoice.invoice_reminders.create!(
            account: invoice.account,
            reminder_type: reminder_type,
            sent_on: sent_on,
            sent_at: Time.current,
            recipient_email: recipient
          )
          invoice.record_audit!(
            action: "invoice.reminder_sent",
            actor: nil,
            account: invoice.account,
            changes_data: {
              invoice_number: invoice.display_number,
              reminder_type: reminder_type,
              recipient_email: recipient
            }
          )
        end
        true
      rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
        false
      end
  end
end
