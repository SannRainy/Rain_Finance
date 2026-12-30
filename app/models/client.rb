class Client < ApplicationRecord
  include TenantScoped
  include Auditable

  has_many :invoices, dependent: :restrict_with_error

  normalizes :name, with: ->(name) { name.strip }
  normalizes :email, with: ->(email) { email.strip.downcase.presence }
  normalizes :phone, with: ->(phone) { phone.strip.presence }

  validates :name, presence: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true

  scope :search, ->(query) {
    return all if query.blank?

    pattern = "%#{sanitize_sql_like(query.strip.downcase)}%"
    where("LOWER(clients.name) LIKE :q OR LOWER(clients.email) LIKE :q", q: pattern)
  }
end
