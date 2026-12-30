class InvoiceReminder < ApplicationRecord
  include TenantScoped

  REMINDER_TYPES = {
    before_due_3d: "before_due_3d",
    due_today: "due_today",
    overdue_3d: "overdue_3d",
    overdue_7d: "overdue_7d"
  }.freeze

  REMINDER_OFFSETS = {
    -3 => "before_due_3d",
    0 => "due_today",
    3 => "overdue_3d",
    7 => "overdue_7d"
  }.freeze

  belongs_to :invoice

  enum :reminder_type, REMINDER_TYPES, validate: true

  validates :reminder_type, presence: true, uniqueness: { scope: :invoice_id }
  validates :sent_on, presence: true
  validates :sent_at, presence: true
  validates :recipient_email, presence: true
  validate :invoice_belongs_to_same_account

  before_validation :assign_account_from_invoice

  private
    def assign_account_from_invoice
      self.account ||= invoice.account if invoice.present?
    end

    def invoice_belongs_to_same_account
      return unless invoice.present? && account.present?
      return if invoice.account_id == account_id

      errors.add(:invoice, "must belong to the same workspace")
    end
end
