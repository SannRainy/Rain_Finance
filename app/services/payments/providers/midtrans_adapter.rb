require "net/http"
require "json"
require "digest"
require "base64"

module Payments
  module Providers
    class MidtransAdapter < BaseAdapter
      SANDBOX_SNAP_URL = "https://app.sandbox.midtrans.com/snap/v1/transactions".freeze
      PRODUCTION_SNAP_URL = "https://app.midtrans.com/snap/v1/transactions".freeze
      SANDBOX_API_URL = "https://api.sandbox.midtrans.com/v2".freeze
      PRODUCTION_API_URL = "https://api.midtrans.com/v2".freeze

      def initialize(server_key: ENV["MIDTRANS_SERVER_KEY"], is_production: ENV["MIDTRANS_IS_PRODUCTION"] == "true")
        @server_key = server_key
        @is_production = is_production
      end

      def provider_name
        "midtrans"
      end

      def verify_signature?(payload)
        return false if @server_key.blank?

        order_id = payload["order_id"].to_s
        status_code = payload["status_code"].to_s
        gross_amount = payload["gross_amount"].to_s
        signature_key = payload["signature_key"].to_s

        return false if [ order_id, status_code, gross_amount, signature_key ].any?(&:blank?)

        expected = Digest::SHA512.hexdigest("#{order_id}#{status_code}#{gross_amount}#{@server_key}")
        ActiveSupport::SecurityUtils.secure_compare(expected, signature_key)
      end

      def event_id_for(payload)
        [
          payload["order_id"],
          payload["transaction_id"],
          payload["transaction_status"],
          payload["fraud_status"].to_s
        ].join(":")
      end

      def create_payment_link(attempt:, invoice:)
        raise GatewayError, "MIDTRANS_SERVER_KEY is not configured" if @server_key.blank?

        body = {
          transaction_details: {
            order_id: attempt.order_id,
            gross_amount: attempt.amount
          },
          customer_details: {
            first_name: invoice.client.name,
            email: invoice.client.email,
            phone: invoice.client.phone
          }.compact,
          expiry: {
            unit: "hour",
            duration: 24
          }
        }

        response = http_post_json(snap_url, body)
        {
          payment_url: response["redirect_url"],
          token: response["token"],
          expires_at: 24.hours.from_now
        }
      end

      def fetch_status(order_id:)
        raise GatewayError, "MIDTRANS_SERVER_KEY is not configured" if @server_key.blank?

        url = "#{api_base_url}/#{URI.encode_www_form_component(order_id)}/status"
        response = http_get_json(url)
        normalize_status_response(response)
      end

      private
        def snap_url
          @is_production ? PRODUCTION_SNAP_URL : SANDBOX_SNAP_URL
        end

        def api_base_url
          @is_production ? PRODUCTION_API_URL : SANDBOX_API_URL
        end

        def auth_header
          "Basic #{Base64.strict_encode64("#{@server_key}:")}"
        end

        def http_post_json(url, payload)
          uri = URI.parse(url)
          request = Net::HTTP::Post.new(uri)
          request["Authorization"] = auth_header
          request["Content-Type"] = "application/json"
          request["Accept"] = "application/json"
          request.body = JSON.generate(payload)

          execute_request(uri, request)
        end

        def http_get_json(url)
          uri = URI.parse(url)
          request = Net::HTTP::Get.new(uri)
          request["Authorization"] = auth_header
          request["Accept"] = "application/json"

          execute_request(uri, request)
        end

        def execute_request(uri, request)
          http = Net::HTTP.new(uri.host, uri.port)
          http.use_ssl = uri.scheme == "https"
          http.open_timeout = 5
          http.read_timeout = 10

          response = http.request(request)
          parsed = JSON.parse(response.body)

          unless response.is_a?(Net::HTTPSuccess)
            message = Array(parsed["error_messages"]).join(", ").presence || parsed["status_message"].presence || "HTTP #{response.code}"
            raise GatewayError, "Midtrans error: #{message}"
          end

          parsed
        rescue JSON::ParserError, SocketError, Timeout::Error, Errno::ECONNRESET => e
          raise GatewayError, "Midtrans request failed: #{e.message}"
        end

        def normalize_status_response(payload)
          {
            order_id: payload["order_id"].to_s,
            transaction_id: payload["transaction_id"].to_s,
            status: map_transaction_status(payload["transaction_status"], payload["fraud_status"]),
            gross_amount: parse_gross_amount(payload["gross_amount"]),
            currency: payload["currency"].presence || "IDR",
            paid_at: parse_time(payload["settlement_time"] || payload["transaction_time"]),
            raw: payload
          }
        end

        def map_transaction_status(tx_status, fraud_status)
          case tx_status.to_s
          when "settlement" then "settlement"
          when "capture"
            case fraud_status.to_s
            when "challenge" then "pending"
            when "deny" then "deny"
            else "capture"
            end
          when "pending" then "pending"
          when "deny" then "deny"
          when "cancel" then "cancel"
          when "expire" then "expire"
          when "refund", "partial_refund" then "refund"
          else "failed"
          end
        end

        def parse_gross_amount(raw)
          BigDecimal(raw.to_s).round(0, :half_up).to_i
        rescue ArgumentError, TypeError
          0
        end

        def parse_time(raw)
          return nil if raw.blank?

          Time.zone.parse(raw.to_s)
        rescue ArgumentError
          nil
        end
    end
  end
end
