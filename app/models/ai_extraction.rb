class AiExtraction < ApplicationRecord
  include TenantScoped
  include Auditable

  ALLOWED_CONTENT_TYPES = %w[
    image/jpeg
    image/png
    image/webp
    application/pdf
  ].freeze
  MAX_FILE_SIZE = 5.megabytes
  MIN_CONFIDENCE = BigDecimal("0.5")

  STATUSES = {
    pending: "pending",
    processing: "processing",
    completed: "completed",
    confirmed: "confirmed",
    failed: "failed"
  }.freeze

  belongs_to :uploaded_by, class_name: "User"
  belongs_to :invoice, optional: true
  has_one_attached :document

  enum :status, STATUSES, validate: true

  validate :validate_document_attachment
  validate :invoice_belongs_to_same_account

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  def reviewable?
    completed?
  end

  def extracted_items
    Array(extracted_payload["items"])
  end

  def extracted_client_name
    extracted_payload["client_name"].to_s
  end

  def extracted_currency
    extracted_payload["currency"].presence || account.default_currency
  end

  def extracted_issue_date
    parse_safe_date(extracted_payload["issue_date"]) || Date.current
  end

  def extracted_due_date
    parse_safe_date(extracted_payload["due_date"]) || (extracted_issue_date + 14.days)
  end

  def extracted_notes
    extracted_payload["notes"].to_s
  end

  def confidence_percent
    return nil unless confidence_score

    (BigDecimal(confidence_score.to_s) * 100).round(0).to_i
  end

  private
    def parse_safe_date(raw)
      return nil if raw.blank?

      Date.iso8601(raw.to_s)
    rescue ArgumentError
      nil
    end

    def validate_document_attachment
      unless document.attached?
        errors.add(:document, "must be uploaded")
        return
      end

      unless ALLOWED_CONTENT_TYPES.include?(document.blob.content_type)
        errors.add(:document, "must be a JPEG, PNG, WEBP image, or PDF")
      end

      if document.blob.byte_size > MAX_FILE_SIZE
        errors.add(:document, "must be 5 MB or smaller")
      end
    end

    def invoice_belongs_to_same_account
      return unless invoice.present? && account.present?
      return if invoice.account_id == account_id

      errors.add(:invoice, "must belong to the same workspace")
    end
end
