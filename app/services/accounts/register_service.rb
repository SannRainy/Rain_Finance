module Accounts
  class RegisterService
    Result = Struct.new(:success?, :data, :error, keyword_init: true)

    def self.call(**params)
      new(**params).call
    end

    def initialize(
      full_name: nil,
      email_address: nil,
      password: nil,
      password_confirmation: nil,
      account_name: nil,
      default_currency: "IDR"
    )
      @full_name = full_name
      @email_address = email_address
      @password = password
      @password_confirmation = password_confirmation
      @account_name = account_name
      @default_currency = default_currency
    end

    def call
      user = User.new(
        full_name: @full_name,
        email_address: @email_address,
        password: @password,
        password_confirmation: @password_confirmation
      )
      account = Account.new(name: @account_name, default_currency: @default_currency)
      membership = Membership.new(account: account, user: user, role: :owner)

      ActiveRecord::Base.transaction do
        user.save!
        account.save!
        membership.save!
      end

      Result.new(success?: true, data: { user: user, account: account, membership: membership }, error: nil)
    rescue ActiveRecord::RecordInvalid => e
      Result.new(
        success?: false,
        data: { user: user, account: account, membership: membership },
        error: e.record.errors.full_messages.to_sentence
      )
    end
  end
end
