module Invoices
  class GeneratePdfJob < ApplicationJob
    queue_as :pdf

    def perform(account_id, invoice_id)
      account = Account.find_by(id: account_id)
      return unless account

      invoice = account.invoices.includes(:client, :invoice_items).find_by(id: invoice_id)
      return unless invoice

      pdf_bytes = Invoices::PdfGenerator.call(invoice)
      filename = "#{invoice.display_number.parameterize}.pdf"

      invoice.pdf.attach(
        io: StringIO.new(pdf_bytes),
        filename: filename,
        content_type: "application/pdf"
      )
    end
  end
end
