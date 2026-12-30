module Dashboard
  class MetricsQuery
    Result = Struct.new(
      :outstanding_amount,
      :collected_this_month,
      :overdue_count,
      :draft_count,
      :recent_invoices,
      :recent_payments,
      keyword_init: true
    )

    def self.call(account:, reference_time: Time.current)
      new(account: account, reference_time: reference_time).call
    end

    def initialize(account:, reference_time: Time.current)
      @account = account
      @reference_time = reference_time
    end

    def call
      invoice_row = fetch_invoice_aggregates
      month_range = @reference_time.beginning_of_month..@reference_time.end_of_month

      collected = @account.payments.confirmed
        .where(needs_review: false, paid_at: month_range)
        .sum(:amount)

      recent_invoices = @account.invoices
        .includes(:client)
        .order(updated_at: :desc, id: :desc)
        .limit(8)

      recent_payments = @account.payments
        .includes(invoice: :client)
        .order(created_at: :desc, id: :desc)
        .limit(8)

      Result.new(
        outstanding_amount: invoice_row.outstanding_amount.to_i,
        collected_this_month: collected.to_i,
        overdue_count: invoice_row.overdue_count.to_i,
        draft_count: invoice_row.draft_count.to_i,
        recent_invoices: recent_invoices,
        recent_payments: recent_payments
      )
    end

    private
      def fetch_invoice_aggregates
        @account.invoices.select(
          Arel.sql(
            "COALESCE(SUM(CASE WHEN status IN ('issued', 'partially_paid', 'overdue') THEN total_amount - paid_amount ELSE 0 END), 0) AS outstanding_amount, " \
            "COALESCE(COUNT(CASE WHEN status = 'overdue' THEN 1 END), 0) AS overdue_count, " \
            "COALESCE(COUNT(CASE WHEN status = 'draft' THEN 1 END), 0) AS draft_count"
          )
        ).take
      end
  end
end
