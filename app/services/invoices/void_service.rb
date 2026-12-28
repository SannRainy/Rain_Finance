module Invoices
  class VoidService
    Result = Struct.new(:success?, :data, :error, keyword_init: true)

    def self.call(**params)
      new(**params).call
    end

    def initialize(invoice:, actor:, ip_address: nil)
      @invoice = invoice
      @account = invoice.account
      @actor = actor
      @ip_address = ip_address
    end

    def call
      ActiveRecord::Base.transaction do
        @invoice.lock!

        if @invoice.void?
          return Result.new(success?: false, data: @invoice, error: "Invoice is already void.")
        end

        if @invoice.paid_amount.positive? || @invoice.paid? || @invoice.partially_paid?
          return Result.new(success?: false, data: @invoice, error: "Invoices with recorded payments cannot be voided.")
        end

        previous_status = @invoice.status
        @invoice.update!(status: :void, voided_at: Time.current)
        @invoice.payment_attempts.active.update_all(status: "cancelled", updated_at: Time.current)

        @invoice.record_audit!(
          action: "invoice.voided",
          actor: @actor,
          account: @account,
          changes_data: {
            invoice_number: @invoice.display_number,
            status: [ previous_status, "void" ]
          },
          ip_address: @ip_address
        )
      end

      Result.new(success?: true, data: @invoice, error: nil)
    rescue ActiveRecord::RecordInvalid => e
      Result.new(success?: false, data: @invoice, error: e.record.errors.full_messages.to_sentence)
    end
  end
end
