module Webhooks
  class PaymentsController < ApplicationController
    skip_forgery_protection
    allow_unauthenticated_access
    skip_before_action :set_tenant_context
    skip_after_action :verify_authorized
    skip_after_action :verify_policy_scoped

    def create
      provider_name = params[:provider].to_s.downcase
      adapter = Payments::Providers.for(provider_name)
      payload = parse_payload

      unless adapter.verify_signature?(payload)
        render json: { error: "Invalid signature" }, status: :unauthorized
        return
      end

      event_id = adapter.event_id_for(payload)
      event_type = adapter.event_type_for(payload)

      event = persist_event(provider_name, event_id, event_type, payload)

      unless event.finalized?
        enqueue_safely(event.id)
      end

      render json: { status: "ok", event_id: event.event_id }, status: :ok
    rescue Payments::Providers::UnknownProviderError
      render json: { error: "Unknown provider" }, status: :not_found
    rescue JSON::ParserError
      render json: { error: "Invalid JSON payload" }, status: :bad_request
    end

    private
      def parse_payload
        raw = request.raw_post
        return {} if raw.blank?

        parsed = JSON.parse(raw)
        parsed.is_a?(Hash) ? parsed : {}
      end

      def persist_event(provider_name, event_id, event_type, payload)
        WebhookEvent.create!(
          provider: provider_name,
          event_id: event_id,
          event_type: event_type,
          status: :pending,
          payload: payload
        )
      rescue ActiveRecord::RecordNotUnique
        WebhookEvent.find_by!(provider: provider_name, event_id: event_id)
      rescue ActiveRecord::RecordInvalid => e
        existing = WebhookEvent.find_by(provider: provider_name, event_id: event_id)
        return existing if existing

        raise e
      end

      def enqueue_safely(event_id)
        Payments::ProcessWebhookJob.perform_later(event_id)
      rescue StandardError => e
        Rails.logger.error("[Webhooks::PaymentsController] Failed to enqueue webhook_event=#{event_id}: #{e.class}: #{e.message}")
      end
  end
end
