require "net/http"
require "json"
require "base64"

module Ai
  class ExtractOrderService
    class ExtractionError < StandardError; end

    Result = Struct.new(:success?, :data, :error, keyword_init: true)

    SYSTEM_PROMPT = <<~PROMPT.freeze
      You extract structured customer purchase order or chat order details into strict JSON.
      Return ONLY a JSON object with this exact shape:
      {
        "client_name": "string",
        "currency": "IDR",
        "issue_date": "YYYY-MM-DD or null",
        "due_date": "YYYY-MM-DD or null",
        "notes": "string or null",
        "confidence_score": 0.0,
        "items": [
          { "description": "string", "quantity": 1, "unit_price": 0 }
        ]
      }
      unit_price must be a non-negative integer in the currency's smallest whole unit (IDR rupiah).
      Do not include markdown fences or extra text.
    PROMPT

    def self.call(extraction, client: nil)
      new(extraction, client: client).call
    end

    def self.default_client
      if ENV["GEMINI_API_KEY"].present?
        GeminiVisionClient.new(api_key: ENV["GEMINI_API_KEY"])
      elsif ENV["OPENAI_API_KEY"].present?
        OpenAiVisionClient.new(api_key: ENV["OPENAI_API_KEY"])
      else
        raise ExtractionError, "AI extraction is not configured. Set GEMINI_API_KEY or OPENAI_API_KEY."
      end
    end

    def initialize(extraction, client: nil)
      @extraction = extraction
      @client = client
    end

    def call
      @extraction.update!(status: :processing, error_message: nil)

      bytes = @extraction.document.download
      content_type = @extraction.document.blob.content_type
      vision_client = @client || self.class.default_client

      raw_json = vision_client.extract(bytes: bytes, content_type: content_type, prompt: SYSTEM_PROMPT)
      parsed = parse_and_validate!(raw_json)

      if parsed[:confidence_score] < AiExtraction::MIN_CONFIDENCE
        fail_extraction!("Extraction confidence was too low to draft safely. Please upload a clearer document or create the draft manually.")
        return Result.new(success?: false, data: @extraction, error: @extraction.error_message)
      end

      @extraction.update!(
        status: :completed,
        extracted_payload: parsed[:payload],
        confidence_score: parsed[:confidence_score],
        error_message: nil
      )

      Result.new(success?: true, data: @extraction, error: nil)
    rescue ExtractionError => e
      fail_extraction!(e.message)
      Result.new(success?: false, data: @extraction, error: e.message)
    rescue Timeout::Error, Net::OpenTimeout, Net::ReadTimeout
      message = "The AI service timed out. Try uploading again in a moment."
      fail_extraction!(message)
      Result.new(success?: false, data: @extraction, error: message)
    rescue StandardError => e
      Rails.logger.error("[Ai::ExtractOrderService] extraction=#{@extraction.id} #{e.class}: #{e.message}")
      message = "Unable to read order details from this file. Check that it is legible and try again."
      fail_extraction!(message)
      Result.new(success?: false, data: @extraction, error: message)
    end

    private
      def fail_extraction!(message)
        @extraction.update!(status: :failed, error_message: message)
      end

      def parse_and_validate!(raw_json)
        cleaned = raw_json.to_s.strip.gsub(/\A```(?:json)?\s*|\s*```\z/, "")
        data = JSON.parse(cleaned)
        raise ExtractionError, "AI response was not a valid JSON object." unless data.is_a?(Hash)

        items = sanitize_items!(data["items"])
        confidence = parse_confidence(data["confidence_score"])

        payload = {
          "client_name" => data["client_name"].to_s.strip,
          "currency" => sanitize_currency(data["currency"]),
          "issue_date" => sanitize_date(data["issue_date"]),
          "due_date" => sanitize_date(data["due_date"]),
          "notes" => data["notes"].to_s.strip.presence,
          "items" => items
        }

        { payload: payload, confidence_score: confidence }
      rescue JSON::ParserError
        raise ExtractionError, "Could not parse structured order data from the AI response."
      end

      def sanitize_items!(raw_items)
        unless raw_items.is_a?(Array) && raw_items.any?
          raise ExtractionError, "No order line items were detected in this document."
        end

        items = raw_items.filter_map do |entry|
          next unless entry.is_a?(Hash)

          description = entry["description"].to_s.strip
          next if description.blank?

          quantity = parse_positive_decimal(entry["quantity"])
          unit_price = parse_non_negative_integer(entry["unit_price"])
          next unless quantity && unit_price

          {
            "description" => description,
            "quantity" => quantity.to_s("F").sub(/\.0+\z/, ""),
            "unit_price" => unit_price
          }
        end

        raise ExtractionError, "No valid line items could be extracted from this document." if items.empty?

        items
      end

      def sanitize_currency(raw)
        code = raw.to_s.strip.upcase
        code.match?(/\A[A-Z]{3}\z/) ? code : @extraction.account.default_currency
      end

      def sanitize_date(raw)
        return nil if raw.blank?

        Date.iso8601(raw.to_s.strip).to_s
      rescue ArgumentError
        nil
      end

      def parse_confidence(raw)
        value = BigDecimal(raw.to_s)
        value.clamp(BigDecimal("0"), BigDecimal("1")).round(4)
      rescue ArgumentError, TypeError
        BigDecimal("0")
      end

      def parse_positive_decimal(raw)
        value = BigDecimal(raw.to_s.gsub(/[^\d.\-]/, ""))
        value.positive? ? value.round(2, :half_up) : nil
      rescue ArgumentError, TypeError
        nil
      end

      def parse_non_negative_integer(raw)
        value = BigDecimal(raw.to_s.gsub(/[^\d.\-]/, ""))
        value >= 0 ? value.round(0, :half_up).to_i : nil
      rescue ArgumentError, TypeError
        nil
      end

    class GeminiVisionClient
      def initialize(api_key:, model: ENV.fetch("GEMINI_MODEL", "gemini-2.0-flash"))
        @api_key = api_key
        @model = model
      end

      def extract(bytes:, content_type:, prompt:)
        uri = URI.parse("https://generativelanguage.googleapis.com/v1beta/models/#{@model}:generateContent")
        request = Net::HTTP::Post.new(uri)
        request["Content-Type"] = "application/json"
        request["x-goog-api-key"] = @api_key
        request.body = JSON.generate(
          contents: [
            {
              parts: [
                { text: prompt },
                { inline_data: { mime_type: content_type, data: Base64.strict_encode64(bytes) } }
              ]
            }
          ],
          generationConfig: { responseMimeType: "application/json" }
        )

        body = perform_json_request(uri, request)
        body.dig("candidates", 0, "content", "parts", 0, "text").to_s
      end

      private
        def perform_json_request(uri, request)
          http = Net::HTTP.new(uri.host, uri.port)
          http.use_ssl = true
          http.open_timeout = 10
          http.read_timeout = 30
          response = http.request(request)
          raise ExtractionError, "AI service returned HTTP #{response.code}." unless response.is_a?(Net::HTTPSuccess)

          JSON.parse(response.body)
        end
    end

    class OpenAiVisionClient
      def initialize(api_key:, model: ENV.fetch("OPENAI_MODEL", "gpt-4o-mini"))
        @api_key = api_key
        @model = model
      end

      def extract(bytes:, content_type:, prompt:)
        uri = URI.parse("https://api.openai.com/v1/chat/completions")
        request = Net::HTTP::Post.new(uri)
        request["Authorization"] = "Bearer #{@api_key}"
        request["Content-Type"] = "application/json"
        encoded = "data:#{content_type};base64,#{Base64.strict_encode64(bytes)}"
        request.body = JSON.generate(
          model: @model,
          response_format: { type: "json_object" },
          messages: [
            {
              role: "user",
              content: [
                { type: "text", text: prompt },
                { type: "image_url", image_url: { url: encoded } }
              ]
            }
          ]
        )

        http = Net::HTTP.new(uri.host, uri.port)
        http.use_ssl = true
        http.open_timeout = 10
        http.read_timeout = 30
        response = http.request(request)
        raise ExtractionError, "AI service returned HTTP #{response.code}." unless response.is_a?(Net::HTTPSuccess)

        body = JSON.parse(response.body)
        body.dig("choices", 0, "message", "content").to_s
      end
    end
  end
end
