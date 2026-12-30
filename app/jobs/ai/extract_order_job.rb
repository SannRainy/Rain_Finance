module Ai
  class ExtractOrderJob < ApplicationJob
    queue_as :default

    def perform(account_id, ai_extraction_id)
      account = Account.find_by(id: account_id)
      return unless account

      extraction = account.ai_extractions.find_by(id: ai_extraction_id)
      return unless extraction
      return if extraction.confirmed? || extraction.completed?

      Ai::ExtractOrderService.call(extraction)
      broadcast_update(account, extraction)
    end

    private
      def broadcast_update(account, extraction)
        stream = [ account, :ai_extractions ]

        Turbo::StreamsChannel.broadcast_replace_to(
          stream,
          target: "ai_extraction_#{extraction.id}",
          partial: "ai_extractions/row",
          locals: { extraction: extraction }
        )
        Turbo::StreamsChannel.broadcast_replace_to(
          stream,
          target: "ai_extraction_detail_#{extraction.id}",
          partial: "ai_extractions/detail",
          locals: { extraction: extraction, clients: account.clients.order(:name) }
        )
      rescue StandardError => e
        Rails.logger.error("[Ai::ExtractOrderJob] Failed to broadcast extraction=#{extraction.id}: #{e.class}: #{e.message}")
      end
  end
end
