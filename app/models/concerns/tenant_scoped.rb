module TenantScoped
  extend ActiveSupport::Concern

  included do
    belongs_to :account

    validates :account, presence: true
    before_validation :assign_current_account, on: :create

    scope :for_account, ->(account) { where(account: account) }
  end

  private
    def assign_current_account
      self.account ||= Current.account
    end
end
