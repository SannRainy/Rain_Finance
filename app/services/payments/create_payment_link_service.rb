module Payments
  class CreatePaymentLinkService
    Result = Struct.new(:success?, :data, :error, keyword_init: true)

    def self.call(**params)
      new(**params).call
    end

    def initialize(invoice:, actor:, provider: "midtrans", amount: nil, ip_address: nil)
      @invoice = invoice
      @account = invoice.account
      @actor = actor
      @provider = provider.to_s
      @amount = amount
      @ip_address = ip_address
    end

    def call
      unless @invoice.payable?
        return Result.new(success?: false, data: nil, error: "Payment links can only be generated for unpaid issued or overdue invoices.")
      end

      requested_amount = @amount.present? ? @amount.to_i : @invoice.remaining_amount
      if requested_amount <= 0 || requested_amount > @invoice.remaining_amount
        return Result.new(success?: false, data: nil, error: "Payment amount must be between 1 and #{@invoice.remaining_amount}.")
      end

      order_id = "RF-#{@invoice.id}-#{SecureRandom.hex(6).upcase}"
      attempt = @invoice.payment_attempts.create!(
        account: @account,
        provider: @provider,
        order_id: order_id,
        amount: requested_amount,
        status: :pending
      )

      adapter = Payments::Providers.for(@provider)
      response = adapter.create_payment_link(attempt: attempt, invoice: @invoice)

      attempt.update!(
        payment_url: response[:payment_url],
        expires_at: response[:expires_at],
        metadata: { token: response[:token] }.compact
      )

      attempt.record_audit!(
        action: "payment_attempt.created",
        actor: @actor,
        account: @account,
        changes_data: {
          invoice_number: @invoice.display_number,
          order_id: attempt.order_id,
          amount: attempt.amount,
          provider: attempt.provider
        },
        ip_address: @ip_address
      )

      Result.new(success?: true, data: attempt, error: nil)
    rescue Payments::Providers::GatewayError, Payments::Providers::UnknownProviderError => e
      attempt&.update(status: :failed, metadata: { error: e.message })
      Result.new(success?: false, data: nil, error: e.message)
    rescue ActiveRecord::RecordInvalid => e
      Result.new(success?: false, data: nil, error: e.record.errors.full_messages.to_sentence)
    end
  end
end
