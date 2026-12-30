module Payments
  class ProcessWebhookService
    Result = Struct.new(:success?, :data, :error, keyword_init: true)

    def self.call(webhook_event_id)
      new(webhook_event_id).call
    end

    def initialize(webhook_event_id)
      @webhook_event_id = webhook_event_id
    end

    def call
      event = WebhookEvent.find_by(id: @webhook_event_id)
      return Result.new(success?: false, data: nil, error: "Webhook event not found") unless event
      return Result.new(success?: true, data: event, error: nil) if event.finalized?

      adapter = Payments::Providers.for(event.provider)
      order_id = adapter.order_id_for(event.payload)
      attempt = PaymentAttempt.find_by(provider: event.provider, order_id: order_id)

      unless attempt
        event.update!(status: :ignored, error_message: "Unknown order_id: #{order_id}", processed_at: Time.current)
        return Result.new(success?: true, data: event, error: nil)
      end

      event.update!(account_id: attempt.account_id) if event.account_id.nil?

      # Confirm actual status directly with the gateway (Midtrans signature excludes transaction_status)
      gateway_status = adapter.fetch_status(order_id: order_id)
      transaction_id = gateway_status[:transaction_id].presence || event.payload["transaction_id"].to_s

      if transaction_id.blank?
        event.update!(status: :failed, error_message: "Missing transaction_id from gateway status")
        return Result.new(success?: false, data: event, error: "Missing transaction_id")
      end

      invoice = attempt.invoice
      payment = nil

      ActiveRecord::Base.transaction do
        invoice.lock!
        attempt.lock!
        event.lock!

        return Result.new(success?: true, data: event, error: nil) if event.finalized?

        payment = find_or_initialize_payment(event.provider, transaction_id, invoice, attempt, gateway_status)
        previous_status = payment.persisted? ? payment.status : nil
        target_status = gateway_status[:status].to_s

        if payment.new_record? || payment.can_transition_to?(target_status)
          payment.status = target_status
          payment.amount = gateway_status[:gross_amount] if gateway_status[:gross_amount].positive?
          payment.paid_at ||= gateway_status[:paid_at] || Time.current if payment.confirmed?
        end

        payment.metadata = (payment.metadata || {}).merge("gateway_status" => gateway_status[:raw])

        if invoice.void? && payment.confirmed?
          payment.needs_review = true
          payment.save!
          payment.record_audit!(
            action: "payment.needs_review_after_void",
            actor: nil,
            account: invoice.account,
            changes_data: {
              invoice_number: invoice.display_number,
              order_id: order_id,
              provider_transaction_id: transaction_id,
              amount: payment.amount,
              status: payment.status
            }
          )
        else
          payment.save!
          update_attempt_status!(attempt, payment)
          recompute_invoice_payment_state!(invoice)

          payment.record_audit!(
            action: previous_status ? "payment.status_updated" : "payment.recorded",
            actor: nil,
            account: invoice.account,
            changes_data: {
              invoice_number: invoice.display_number,
              order_id: order_id,
              provider_transaction_id: transaction_id,
              amount: payment.amount,
              status: previous_status ? [ previous_status, payment.status ] : payment.status
            }
          )
        end

        event.update!(
          account_id: invoice.account_id,
          payment_id: payment.id,
          status: :processed,
          error_message: nil,
          processed_at: Time.current
        )
      end

      broadcast_dashboard_update(invoice.account)

      Result.new(success?: true, data: payment, error: nil)
    rescue Payments::Providers::GatewayError, Payments::Providers::UnknownProviderError => e
      event&.update(status: :failed, error_message: e.message)
      Result.new(success?: false, data: event, error: e.message)
    end

    private
      def find_or_initialize_payment(provider, transaction_id, invoice, attempt, gateway_status)
        Payment.find_by(provider: provider, provider_transaction_id: transaction_id) ||
          Payment.new(
            account: invoice.account,
            invoice: invoice,
            payment_attempt: attempt,
            provider: provider,
            provider_transaction_id: transaction_id,
            amount: gateway_status[:gross_amount],
            currency: gateway_status[:currency].presence || invoice.currency,
            status: "pending"
          )
      end

      def update_attempt_status!(attempt, payment)
        return if attempt.paid?

        if payment.confirmed?
          attempt.update!(status: :paid)
        elsif payment.expire?
          attempt.update!(status: :expired)
        elsif payment.cancel?
          attempt.update!(status: :cancelled)
        elsif payment.deny? || payment.failed?
          attempt.update!(status: :failed)
        end
      end

      def recompute_invoice_payment_state!(invoice)
        return if invoice.void?

        confirmed_total = invoice.payments.confirmed.where(needs_review: false).sum(:amount)
        attrs = { paid_amount: confirmed_total }

        if confirmed_total >= invoice.total_amount && invoice.total_amount.positive?
          attrs[:status] = "paid"
          attrs[:paid_at] = invoice.paid_at || Time.current
        elsif confirmed_total.positive?
          # Overdue invoices partially paid remain overdue until paid in full (Architecture.md §5.1)
          attrs[:status] = invoice.overdue? ? "overdue" : "partially_paid"
        end

        invoice.update!(attrs)
      end

      def broadcast_dashboard_update(account)
        metrics = Dashboard::MetricsQuery.call(account: account)
        stream = [ account, :dashboard ]

        Turbo::StreamsChannel.broadcast_replace_to(
          stream,
          target: "dashboard_kpis",
          partial: "dashboard/kpis",
          locals: { metrics: metrics, account: account }
        )
        Turbo::StreamsChannel.broadcast_replace_to(
          stream,
          target: "dashboard_recent_invoices",
          partial: "dashboard/recent_invoices",
          locals: { recent_invoices: metrics.recent_invoices }
        )
        Turbo::StreamsChannel.broadcast_replace_to(
          stream,
          target: "dashboard_recent_payments",
          partial: "dashboard/recent_payments",
          locals: { recent_payments: metrics.recent_payments }
        )
      rescue StandardError => e
        Rails.logger.error("[Payments::ProcessWebhookService] Failed to broadcast dashboard update for account=#{account.id}: #{e.class}: #{e.message}")
      end
  end
end
