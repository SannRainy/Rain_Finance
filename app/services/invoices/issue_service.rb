module Invoices
  class IssueService
    Result = Struct.new(:success?, :data, :error, keyword_init: true)

    def self.call(**params)
      new(**params).call
    end

    def initialize(invoice:, actor:, ip_address: nil, enqueue_pdf: true)
      @invoice = invoice
      @account = invoice.account
      @actor = actor
      @ip_address = ip_address
      @enqueue_pdf = enqueue_pdf
    end

    def call
      ActiveRecord::Base.transaction do
        @account.lock!
        @invoice.lock!

        unless @invoice.draft?
          return Result.new(success?: false, data: @invoice, error: "Only draft invoices can be issued.")
        end

        if @invoice.invoice_items.empty?
          return Result.new(success?: false, data: @invoice, error: "Add at least one line item before issuing.")
        end

        @invoice.issue_date ||= Date.current
        @invoice.due_date ||= @invoice.issue_date + 14.days

        if @invoice.due_date < @invoice.issue_date
          return Result.new(success?: false, data: @invoice, error: "Due date must be on or after the issue date.")
        end

        next_sequence = @account.invoice_sequence + 1
        @account.update!(invoice_sequence: next_sequence)

        invoice_number = format("INV-%d-%04d", @invoice.issue_date.year, next_sequence)
        totals = TotalsCalculator.call(
          items: @invoice.invoice_items,
          discount_amount: @invoice.discount_amount,
          tax_rate_bps: @invoice.tax_rate_bps
        )

        @invoice.assign_attributes(
          invoice_number: invoice_number,
          status: :issued,
          issued_at: Time.current,
          subtotal_amount: totals[:subtotal_amount],
          tax_amount: totals[:tax_amount],
          total_amount: totals[:total_amount]
        )
        @invoice.save!

        @invoice.record_audit!(
          action: "invoice.issued",
          actor: @actor,
          account: @account,
          changes_data: {
            invoice_number: @invoice.invoice_number,
            total_amount: @invoice.total_amount,
            currency: @invoice.currency
          },
          ip_address: @ip_address
        )
      end

      Invoices::GeneratePdfJob.perform_later(@account.id, @invoice.id) if @enqueue_pdf

      Result.new(success?: true, data: @invoice, error: nil)
    rescue ActiveRecord::RecordInvalid => e
      Result.new(success?: false, data: @invoice, error: e.record.errors.full_messages.to_sentence)
    end
  end
end
