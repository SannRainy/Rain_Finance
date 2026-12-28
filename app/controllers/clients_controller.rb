class ClientsController < ApplicationController
  before_action :set_client, only: %i[ show edit update destroy ]

  def index
    authorize Client, :index?
    @query = params[:q].to_s.strip
    @clients = policy_scope(Client).search(@query).order(:name)
  end

  def show
    authorize @client
  end

  def new
    @client = Current.account.clients.new
    authorize @client
  end

  def create
    @client = Current.account.clients.new(client_params)
    authorize @client

    saved = false
    ActiveRecord::Base.transaction do
      if @client.save
        @client.record_audit!(
          action: "client.created",
          actor: Current.user,
          account: Current.account,
          changes_data: @client.slice("name", "email", "phone"),
          ip_address: request.remote_ip
        )
        saved = true
      end
    end

    if saved
      redirect_to @client, notice: "Client created."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
    authorize @client
  end

  def update
    authorize @client

    saved = false
    ActiveRecord::Base.transaction do
      if @client.update(client_params)
        changes = @client.saved_changes.except("updated_at")
        if changes.any?
          @client.record_audit!(
            action: "client.updated",
            actor: Current.user,
            account: Current.account,
            changes_data: changes,
            ip_address: request.remote_ip
          )
        end
        saved = true
      end
    end

    if saved
      redirect_to @client, notice: "Client updated."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    authorize @client

    ActiveRecord::Base.transaction do
      @client.record_audit!(
        action: "client.deleted",
        actor: Current.user,
        account: Current.account,
        changes_data: @client.slice("name", "email"),
        ip_address: request.remote_ip
      )
      @client.destroy!
    end

    redirect_to clients_path, notice: "Client deleted.", status: :see_other
  end

  private
    def set_client
      @client = policy_scope(Client).find(params[:id])
    end

    def client_params
      params.require(:client).permit(:name, :email, :phone, :billing_address)
    end
end
