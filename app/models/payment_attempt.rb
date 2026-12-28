class PaymentAttempt < ApplicationRecord
  include TenantScoped
  include Auditable

  STATUSES = {
    pending: "pending",
    paid: "paid",
    expired: "expired",
    cancelled: "cancelled",
    failed: "failed"
  }.freeze

  belongs_to :invoice
  has_many :payments, dependent: :nullify

  enum :status, STATUSES, validate: true

  validates :provider, presence: true
  validates :order_id, presence: true, uniqueness: { scope: :provider }
  validates :amount, numericality: { only_integer: true, greater_than: 0 }
  validate :invoice_belongs_to_same_account

  before_validation :assign_account_from_invoice

  scope :active, -> { where(status: :pending) }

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
