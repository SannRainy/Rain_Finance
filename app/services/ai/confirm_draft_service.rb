module Ai
  class ConfirmDraftService
    Result = Struct.new(:success?, :data, :error, keyword_init: true)

    def self.call(**params)
      new(**params).call
    end

    def initialize(extraction:, actor:, client_id: nil, new_client_name: nil, issue_date: nil, due_date: nil, notes: nil, items: [], ip_address: nil)
      @extraction = extraction
      @account = extraction.account
      @actor = actor
      @client_id = client_id
      @new_client_name = new_client_name.to_s.strip
      @issue_date = issue_date
      @due_date = due_date
      @notes = notes
      @items = Array(items)
      @ip_address = ip_address
    end

    def call
      invoice = nil

      ActiveRecord::Base.transaction do
        @extraction.lock!

        unless @extraction.reviewable?
          return Result.new(success?: false, data: nil, error: "Only completed extractions can be converted to a draft invoice.")
        end

        client = resolve_client!
        return Result.new(success?: false, data: nil, error: "Select an existing client or enter a new client name.") unless client

        sanitized_items = @items.filter_map do |item|
          description = item[:description].to_s.strip
          next if description.blank?

          {
            account: @account,
            description: description,
            quantity: item[:quantity].presence || 1,
            unit_price: item[:unit_price].to_i
          }
        end

        if sanitized_items.empty?
          return Result.new(success?: false, data: nil, error: "Include at least one line item.")
        end

        # Human-in-the-loop rule (Agent.md §3.5): ALWAYS create status: :draft, NEVER issue or email.
        invoice = @account.invoices.build(
          client: client,
          status: :draft,
          currency: @extraction.extracted_currency,
          issue_date: parse_date(@issue_date) || @extraction.extracted_issue_date,
          due_date: parse_date(@due_date) || @extraction.extracted_due_date,
          notes: @notes.presence
        )
        sanitized_items.each { |attrs| invoice.invoice_items.build(attrs) }
        invoice.save!

        @extraction.update!(status: :confirmed, invoice: invoice)

        @extraction.record_audit!(
          action: "ai_extraction.confirmed",
          actor: @actor,
          account: @account,
          changes_data: {
            invoice_id: invoice.id,
            client_name: client.name,
            total_amount: invoice.total_amount,
            status: "draft"
          },
          ip_address: @ip_address
        )
      end

      Result.new(success?: true, data: invoice, error: nil)
    rescue ActiveRecord::RecordInvalid => e
      Result.new(success?: false, data: nil, error: e.record.errors.full_messages.to_sentence)
    end

    private
      def resolve_client!
        if @client_id.present?
          @account.clients.find_by(id: @client_id)
        elsif @new_client_name.present?
          @account.clients.find_or_create_by!(name: @new_client_name)
        end
      end

      def parse_date(raw)
        return nil if raw.blank?

        Date.iso8601(raw.to_s)
      rescue ArgumentError
        nil
      end
  end
end
