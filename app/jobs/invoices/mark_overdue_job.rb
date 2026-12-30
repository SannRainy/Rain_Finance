module Invoices
  class MarkOverdueJob < ApplicationJob
    queue_as :default

    def perform(as_of: Date.current)
      target_date = as_of.is_a?(String) ? Date.parse(as_of) : as_of

      candidates = Invoice.where(status: %w[issued partially_paid])
        .where("due_date IS NOT NULL AND due_date < ?", target_date)

      marked_count = 0

      candidates.find_each do |invoice|
        ActiveRecord::Base.transaction do
          invoice.lock!
          next unless invoice.issued? || invoice.partially_paid?
          next if invoice.due_date.nil? || invoice.due_date >= target_date

          previous_status = invoice.status
          invoice.update!(status: :overdue)
          invoice.record_audit!(
            action: "invoice.marked_overdue",
            actor: nil,
            account: invoice.account,
            changes_data: {
              invoice_number: invoice.display_number,
              status: [ previous_status, "overdue" ],
              due_date: invoice.due_date.to_s
            }
          )
          marked_count += 1
        end
      end

      marked_count
    end
  end
end
