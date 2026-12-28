class Payment < ApplicationRecord
  include TenantScoped
  include Auditable

  STATUSES = {
    pending: "pending",
    settlement: "settlement",
    capture: "capture",
    deny: "deny",
    cancel: "cancel",
    expire: "expire",
    refund: "refund",
    failed: "failed"
  }.freeze

  CONFIRMED_STATUSES = %w[settlement capture].freeze
  TERMINAL_FAILED_STATUSES = %w[deny cancel expire failed].freeze
  FINAL_STATUSES = (CONFIRMED_STATUSES + TERMINAL_FAILED_STATUSES + [ "refund" ]).freeze

  belongs_to :invoice
  belongs_to :payment_attempt, optional: true
  has_many :webhook_events, dependent: :nullify

  enum :status, STATUSES, validate: true

  validates :provider, presence: true
  validates :provider_transaction_id, presence: true, uniqueness: { scope: :provider }
  validates :amount, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :currency, presence: true, length: { is: 3 }
  validate :invoice_belongs_to_same_account

  before_validation :assign_account_from_invoice

  scope :confirmed, -> { where(status: CONFIRMED_STATUSES) }

  def confirmed?
    CONFIRMED_STATUSES.include?(status)
  end

  def can_transition_to?(new_status)
    target = new_status.to_s
    return false if status == target && status != "pending"

    # Never downgrade confirmed payments (except refund)
    return target == "refund" if confirmed?

    # Terminal failed payments cannot revert to pending
    return false if TERMINAL_FAILED_STATUSES.include?(status) && target == "pending"

    # Refund is terminal
    return false if status == "refund"

    true
  end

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
