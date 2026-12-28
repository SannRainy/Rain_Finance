module Payments
  class ProcessWebhookJob < ApplicationJob
    queue_as :payments

    def perform(webhook_event_id)
      result = Payments::ProcessWebhookService.call(webhook_event_id)
      raise Payments::Providers::GatewayError, result.error if !result.success? && result.error != "Webhook event not found"
    end
  end
end
