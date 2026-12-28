class WebhookEvent < ApplicationRecord
  STATUSES = {
    pending: "pending",
    processed: "processed",
    ignored: "ignored",
    failed: "failed"
  }.freeze

  belongs_to :account, optional: true
  belongs_to :payment, optional: true

  enum :status, STATUSES, validate: true

  validates :provider, presence: true
  validates :event_id, presence: true, uniqueness: { scope: :provider }

  scope :unprocessed, -> { where(status: %w[pending failed]) }

  def finalized?
    processed? || ignored?
  end
end
