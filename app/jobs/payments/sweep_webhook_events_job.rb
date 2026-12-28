module Payments
  class SweepWebhookEventsJob < ApplicationJob
    queue_as :payments

    def perform(older_than: 1.minute)
      WebhookEvent.unprocessed.where(created_at: ..older_than.ago).find_each do |event|
        Payments::ProcessWebhookJob.perform_later(event.id)
      end
    end
  end
end
