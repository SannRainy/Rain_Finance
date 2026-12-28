module Memberships
  class InviteService
    Result = Struct.new(:success?, :data, :error, keyword_init: true)

    def self.call(**params)
      new(**params).call
    end

    def initialize(account:, actor:, email_address:, full_name:, role:, ip_address: nil)
      @account = account
      @actor = actor
      @email_address = email_address.to_s.strip.downcase
      @full_name = full_name.to_s.strip
      @role = role.to_s
      @ip_address = ip_address
    end

    def call
      unless Membership::ROLES.key?(@role.to_sym)
        return Result.new(success?: false, data: nil, error: "Role must be owner, finance, or staff.")
      end

      user_created = false
      user = User.find_by(email_address: @email_address)
      membership = nil

      ActiveRecord::Base.transaction do
        if user.nil?
          random_password = SecureRandom.base58(24)
          user = User.create!(
            email_address: @email_address,
            full_name: @full_name,
            password: random_password,
            password_confirmation: random_password
          )
          user_created = true
        end

        membership = @account.memberships.create!(user: user, role: @role)
        membership.record_audit!(
          action: "membership.added",
          actor: @actor,
          account: @account,
          changes_data: { email_address: user.email_address, role: membership.role, new_user: user_created },
          ip_address: @ip_address
        )
      end

      PasswordsMailer.reset(user).deliver_later if user_created

      Result.new(success?: true, data: membership, error: nil)
    rescue ActiveRecord::RecordInvalid => e
      Result.new(success?: false, data: nil, error: e.record.errors.full_messages.to_sentence)
    end
  end
end
