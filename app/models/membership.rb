class Membership < ApplicationRecord
  include TenantScoped
  include Auditable

  ROLES = { owner: "owner", finance: "finance", staff: "staff" }.freeze

  belongs_to :user

  enum :role, ROLES, validate: true

  validates :user_id, uniqueness: { scope: :account_id }
end
