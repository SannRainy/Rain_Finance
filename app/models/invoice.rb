class Invoice < ApplicationRecord
  include TenantScoped
  include Auditable

  STATUSES = {
    draft: "draft",
    issued: "issued",
    partially_paid: "partially_paid",
    paid: "paid",
    overdue: "overdue",
    void: "void"
  }.freeze

  IMMUTABLE_STATUSES = %w[issued partially_paid paid overdue void].freeze
  FINANCIAL_ATTRIBUTES = %w[client_id currency subtotal_amount discount_amount tax_rate_bps tax_amount total_amount].freeze

  belongs_to :client
  has_many :invoice_items, dependent: :destroy
  has_many :payment_attempts, dependent: :destroy
  has_many :payments, dependent: :destroy
  has_many :invoice_reminders, dependent: :destroy
  has_one_attached :pdf

  accepts_nested_attributes_for :invoice_items, allow_destroy: true,
    reject_if: ->(attrs) { attrs["description"].blank? && attrs["unit_price"].blank? }

  enum :status, STATUSES, validate: true

  normalizes :currency, with: ->(currency) { currency.strip.upcase }

  validates :currency, presence: true, length: { is: 3 }
  validates :discount_amount, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :tax_rate_bps, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 10_000 }
  validates :paid_amount, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :invoice_number, uniqueness: { scope: :account_id }, allow_nil: true
  validate :client_belongs_to_same_account
  validate :due_date_not_before_issue_date
  validate :discount_not_exceeding_subtotal
  validate :financial_fields_immutable_after_issue, on: :update

  before_validation :assign_currency_from_account, on: :create
  before_validation :sync_invoice_item_accounts
  before_validation :recalculate_totals, if: :draft?
  before_destroy :prevent_destroy_unless_draft

  def remaining_amount
    [ total_amount - paid_amount, 0 ].max
  end

  def tax_rate_percent
    (BigDecimal(tax_rate_bps.to_s) / 100).to_s("F").sub(/\.0+\z/, "")
  end

  def editable?
    draft?
  end

  def immutable?
    IMMUTABLE_STATUSES.include?(status)
  end

  def voidable?
    (draft? || issued? || overdue?) && paid_amount.zero?
  end

  def payable?
    (issued? || partially_paid? || overdue?) && remaining_amount.positive?
  end

  def pdf_available?
    pdf.attached?
  end

  def display_number
    invoice_number.presence || "Draft ##{id}"
  end

  private
    def assign_currency_from_account
      self.currency = account.default_currency if currency.blank? && account.present?
    end

    def sync_invoice_item_accounts
      invoice_items.each do |item|
        item.account ||= account
      end
    end

    def recalculate_totals
      active_items = invoice_items.reject(&:marked_for_destruction?)
      totals = Invoices::TotalsCalculator.call(
        items: active_items,
        discount_amount: discount_amount,
        tax_rate_bps: tax_rate_bps
      )

      active_items.each_with_index do |item, index|
        item.line_total = totals[:line_totals][index]
      end

      self.subtotal_amount = totals[:subtotal_amount]
      self.tax_amount = totals[:tax_amount]
      self.total_amount = totals[:total_amount]
    end

    def client_belongs_to_same_account
      return unless client.present? && account.present?
      return if client.account_id == account_id

      errors.add(:client, "must belong to the same workspace")
    end

    def due_date_not_before_issue_date
      return unless issue_date.present? && due_date.present?
      return if due_date >= issue_date

      errors.add(:due_date, "must be on or after the issue date")
    end

    def discount_not_exceeding_subtotal
      return unless discount_amount.present? && subtotal_amount.present?
      return if discount_amount <= subtotal_amount

      errors.add(:discount_amount, "cannot exceed subtotal")
    end

    def financial_fields_immutable_after_issue
      return unless status_in_database.in?(IMMUTABLE_STATUSES)

      changed_locked = changed & FINANCIAL_ATTRIBUTES
      return if changed_locked.empty?

      errors.add(:base, "Issued, paid, overdue, or void invoices cannot modify amounts or line items")
    end

    def prevent_destroy_unless_draft
      return if draft?

      errors.add(:base, "Only draft invoices can be deleted")
      throw :abort
    end
end
