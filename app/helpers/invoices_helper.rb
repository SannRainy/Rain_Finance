module InvoicesHelper
  def format_money(amount, currency = "IDR")
    integer_amount = amount.to_i
    sign = integer_amount.negative? ? "-" : ""
    formatted = integer_amount.abs.to_s.reverse.gsub(/(\d{3})(?=\d)/, '\\1,').reverse

    if currency.to_s.upcase == "IDR"
      "#{sign}Rp #{formatted}"
    else
      "#{sign}#{currency.to_s.upcase} #{formatted}"
    end
  end

  def invoice_status_badge_classes(status)
    base = "inline-flex items-center rounded-md border px-2 py-0.5 text-xs font-medium capitalize"

    case status.to_s
    when "paid"
      "#{base} border-status-paid/20 bg-status-paid-bg text-status-paid dark:border-status-paid-dark/30 dark:bg-status-paid-dark-bg dark:text-status-paid-dark"
    when "issued", "partially_paid"
      "#{base} border-status-issued/20 bg-status-issued-bg text-status-issued dark:border-status-issued-dark/30 dark:bg-status-issued-dark-bg dark:text-status-issued-dark"
    when "overdue"
      "#{base} border-status-overdue/20 bg-status-overdue-bg text-status-overdue dark:border-status-overdue-dark/30 dark:bg-status-overdue-dark-bg dark:text-status-overdue-dark"
    else
      "#{base} border-status-draft/20 bg-status-draft-bg text-status-draft dark:border-status-draft-dark/30 dark:bg-status-draft-dark-bg dark:text-status-draft-dark"
    end
  end

  def invoice_status_label(status)
    status.to_s.tr("_", " ").capitalize
  end

  def payment_status_badge_classes(status, needs_review: false)
    base = "inline-flex items-center rounded-md border px-2 py-0.5 text-xs font-medium capitalize"

    if needs_review
      return "#{base} border-status-review/25 bg-status-review-bg text-status-review dark:border-status-review-dark/30 dark:bg-status-review-dark-bg dark:text-status-review-dark"
    end

    case status.to_s
    when "settlement", "capture", "paid"
      "#{base} border-status-paid/20 bg-status-paid-bg text-status-paid dark:border-status-paid-dark/30 dark:bg-status-paid-dark-bg dark:text-status-paid-dark"
    when "pending"
      "#{base} border-status-issued/20 bg-status-issued-bg text-status-issued dark:border-status-issued-dark/30 dark:bg-status-issued-dark-bg dark:text-status-issued-dark"
    when "deny", "failed", "expired", "expire"
      "#{base} border-status-overdue/20 bg-status-overdue-bg text-status-overdue dark:border-status-overdue-dark/30 dark:bg-status-overdue-dark-bg dark:text-status-overdue-dark"
    else
      "#{base} border-status-draft/20 bg-status-draft-bg text-status-draft dark:border-status-draft-dark/30 dark:bg-status-draft-dark-bg dark:text-status-draft-dark"
    end
  end
end
