class InvoiceItem < ApplicationRecord
  include TenantScoped

  belongs_to :invoice

  normalizes :description, with: ->(desc) { desc.strip }

  validates :description, presence: true
  validates :quantity, numericality: { greater_than: 0 }
  validates :unit_price, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :line_total, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :invoice_must_be_draft
  validate :invoice_belongs_to_same_account

  before_validation :assign_account_from_invoice
  before_validation :calculate_line_total
  before_destroy :ensure_invoice_is_draft

  private
    def assign_account_from_invoice
      self.account ||= invoice.account if invoice.present?
    end

    def calculate_line_total
      return unless quantity.present? && unit_price.present?

      self.line_total = Invoices::TotalsCalculator.calculate_line_total(
        quantity: quantity,
        unit_price: unit_price
      )
    end

    def invoice_must_be_draft
      return unless invoice.present?

      target_status = invoice.persisted? ? (invoice.status_in_database || invoice.status) : invoice.status
      return if target_status == "draft"

      errors.add(:base, "Cannot modify line items on a non-draft invoice")
    end

    def invoice_belongs_to_same_account
      return unless invoice.present? && account.present?
      return if invoice.account_id == account_id

      errors.add(:invoice, "must belong to the same workspace")
    end

    def ensure_invoice_is_draft
      return if invoice.blank? || invoice.draft?

      errors.add(:base, "Cannot delete line items from a non-draft invoice")
      throw :abort
    end
end
