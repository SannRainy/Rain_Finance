class Account < ApplicationRecord
  has_many :memberships, dependent: :destroy
  has_many :users, through: :memberships
  has_many :clients, dependent: :destroy
  has_many :invoices, dependent: :destroy
  has_many :payment_attempts, dependent: :destroy
  has_many :payments, dependent: :destroy
  has_many :ai_extractions, dependent: :destroy
  has_many :audit_logs, dependent: :delete_all

  normalizes :name, with: ->(name) { name.strip }
  normalizes :default_currency, with: ->(currency) { currency.strip.upcase }

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true,
    format: { with: /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/, message: "only allows lowercase letters, numbers, and hyphens" }
  validates :default_currency, presence: true, length: { is: 3 }

  before_validation :generate_slug, on: :create

  private
    def generate_slug
      return if slug.present? || name.blank?

      base_slug = name.parameterize
      base_slug = "workspace" if base_slug.blank?
      candidate = base_slug

      while self.class.exists?(slug: candidate)
        candidate = "#{base_slug}-#{SecureRandom.hex(3)}"
      end

      self.slug = candidate
    end
end
