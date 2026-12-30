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
    base = "inline-flex items-center gap-1.5 rounded-md border px-2 py-0.5 text-xs font-medium whitespace-nowrap"

    case status.to_s
    when "paid", "completed", "confirmed"
      "#{base} border-status-paid/20 bg-status-paid-bg text-status-paid dark:border-status-paid-dark/30 dark:bg-status-paid-dark-bg dark:text-status-paid-dark"
    when "issued", "partially_paid", "pending", "processing"
      "#{base} border-status-issued/20 bg-status-issued-bg text-status-issued dark:border-status-issued-dark/30 dark:bg-status-issued-dark-bg dark:text-status-issued-dark"
    when "overdue", "failed"
      "#{base} border-status-overdue/20 bg-status-overdue-bg text-status-overdue dark:border-status-overdue-dark/30 dark:bg-status-overdue-dark-bg dark:text-status-overdue-dark"
    else
      "#{base} border-status-draft/20 bg-status-draft-bg text-status-draft dark:border-status-draft-dark/30 dark:bg-status-draft-dark-bg dark:text-status-draft-dark"
    end
  end

  def invoice_status_label(status)
    status.to_s.tr("_", " ").capitalize
  end

  def status_badge(label:, status:, needs_review: false)
    classes = needs_review ? payment_status_badge_classes(status, needs_review: true) : invoice_status_badge_classes(status)
    dot_path = status_icon_svg(status, needs_review: needs_review)

    content_tag(:span, class: classes) do
      safe_join([ dot_path, content_tag(:span, label) ])
    end
  end

  def status_icon_svg(status, needs_review: false)
    return tag.svg(tag.path(d: "M12 9v4M12 17h.01M10.3 3.9 2.4 18a1.9 1.9 0 0 0 1.7 2.8h15.8a1.9 1.9 0 0 0 1.7-2.8L13.7 3.9a1.9 1.9 0 0 0-3.4 0Z"), class: "h-3 w-3 shrink-0", viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", "stroke-width": "2", "stroke-linecap": "round", "stroke-linejoin": "round", "aria-hidden": "true") if needs_review

    case status.to_s
    when "paid", "settlement", "capture", "completed", "confirmed"
      tag.svg(tag.path(d: "m5 12 4.5 4.5L19 7"), class: "h-3 w-3 shrink-0", viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", "stroke-width": "2.2", "stroke-linecap": "round", "stroke-linejoin": "round", "aria-hidden": "true")
    when "overdue", "deny", "failed", "expired", "expire"
      tag.svg(safe_join([ tag.circle(cx: "12", cy: "12", r: "9"), tag.path(d: "M12 8v4M12 16h.01") ]), class: "h-3 w-3 shrink-0", viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", "stroke-width": "2", "stroke-linecap": "round", "aria-hidden": "true")
    when "issued", "partially_paid", "pending", "processing"
      tag.svg(safe_join([ tag.circle(cx: "12", cy: "12", r: "9"), tag.path(d: "M12 7v5l3 2") ]), class: "h-3 w-3 shrink-0", viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", "stroke-width": "2", "stroke-linecap": "round", "stroke-linejoin": "round", "aria-hidden": "true")
    else
      tag.svg(tag.circle(cx: "12", cy: "12", r: "4"), class: "h-2.5 w-2.5 shrink-0", viewBox: "0 0 24 24", fill: "currentColor", "aria-hidden": "true")
    end
  end

  def payment_status_badge_classes(status, needs_review: false)
    base = "inline-flex items-center gap-1.5 rounded-md border px-2 py-0.5 text-xs font-medium capitalize whitespace-nowrap"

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
