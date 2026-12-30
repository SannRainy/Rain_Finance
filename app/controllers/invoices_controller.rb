class InvoicesController < ApplicationController
  before_action :set_invoice, only: %i[ show edit update destroy issue void generate_pdf download_pdf ]
  before_action :load_clients, only: %i[ new create edit update ]

  def index
    authorize Invoice, :index?
    @status_filter = Invoice::STATUSES[params[:status]&.to_sym]
    @query = params[:q].to_s.strip
    @from_date = parse_filter_date(params[:from_date])
    @to_date = parse_filter_date(params[:to_date])

    @invoices = policy_scope(Invoice).includes(:client).order(created_at: :desc, id: :desc)
    @invoices = @invoices.where(status: @status_filter) if @status_filter.present?

    if @query.present?
      pattern = "%#{ActiveRecord::Base.sanitize_sql_like(@query.downcase)}%"
      @invoices = @invoices.joins(:client).where(
        "LOWER(COALESCE(invoices.invoice_number, '')) LIKE :q OR LOWER(clients.name) LIKE :q",
        q: pattern
      )
    end

    @invoices = @invoices.where(due_date: @from_date..) if @from_date.present?
    @invoices = @invoices.where(due_date: ..@to_date) if @to_date.present?
  end

  def show
    authorize @invoice
  end

  def new
    @invoice = Current.account.invoices.new(
      currency: Current.account.default_currency,
      issue_date: Date.current,
      due_date: Date.current + 14.days
    )
    @invoice.invoice_items.build(quantity: 1, unit_price: 0)
    authorize @invoice
  end

  def create
    @invoice = Current.account.invoices.new(build_invoice_attributes)
    authorize @invoice

    saved = false
    ActiveRecord::Base.transaction do
      if @invoice.save
        @invoice.record_audit!(
          action: "invoice.created",
          actor: Current.user,
          account: Current.account,
          changes_data: { total_amount: @invoice.total_amount, currency: @invoice.currency },
          ip_address: request.remote_ip
        )
        saved = true
      end
    end

    if saved
      redirect_to @invoice, notice: "Draft invoice created."
    else
      @invoice.invoice_items.build(quantity: 1, unit_price: 0) if @invoice.invoice_items.empty?
      render :new, status: :unprocessable_content
    end
  end

  def edit
    authorize @invoice
    @invoice.invoice_items.build(quantity: 1, unit_price: 0) if @invoice.invoice_items.empty?
  end

  def update
    authorize @invoice

    saved = false
    ActiveRecord::Base.transaction do
      if @invoice.update(build_invoice_attributes)
        @invoice.record_audit!(
          action: "invoice.updated",
          actor: Current.user,
          account: Current.account,
          changes_data: { total_amount: @invoice.total_amount, currency: @invoice.currency },
          ip_address: request.remote_ip
        )
        saved = true
      end
    end

    if saved
      redirect_to @invoice, notice: "Draft invoice updated."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    authorize @invoice

    ActiveRecord::Base.transaction do
      @invoice.record_audit!(
        action: "invoice.deleted",
        actor: Current.user,
        account: Current.account,
        changes_data: { display_number: @invoice.display_number },
        ip_address: request.remote_ip
      )
      @invoice.destroy!
    end

    redirect_to invoices_path, notice: "Draft invoice deleted.", status: :see_other
  end

  def issue
    authorize @invoice, :issue?

    result = Invoices::IssueService.call(
      invoice: @invoice,
      actor: Current.user,
      ip_address: request.remote_ip
    )

    if result.success?
      redirect_to @invoice, notice: "Invoice issued. PDF is being generated."
    else
      redirect_to @invoice, alert: result.error
    end
  end

  def void
    authorize @invoice, :void?

    result = Invoices::VoidService.call(
      invoice: @invoice,
      actor: Current.user,
      ip_address: request.remote_ip
    )

    if result.success?
      redirect_to @invoice, notice: "Invoice voided."
    else
      redirect_to @invoice, alert: result.error
    end
  end

  def generate_pdf
    authorize @invoice, :generate_pdf?

    Invoices::GeneratePdfJob.perform_later(Current.account.id, @invoice.id)
    redirect_to @invoice, notice: "PDF generation queued."
  end

  def download_pdf
    authorize @invoice, :download_pdf?

    unless @invoice.pdf.attached?
      redirect_to @invoice, alert: "PDF is not ready yet. Click Generate PDF and refresh in a moment."
      return
    end

    send_data(
      @invoice.pdf.download,
      filename: @invoice.pdf.filename.to_s,
      type: "application/pdf",
      disposition: "attachment"
    )
  end

  private
    def set_invoice
      @invoice = policy_scope(Invoice).includes(:client, :invoice_items).find(params[:id])
    end

    def load_clients
      @clients = Current.account.clients.order(:name)
    end

    def build_invoice_attributes
      attrs = invoice_params.to_h
      raw_tax_percent = attrs.delete("tax_rate_percent")
      attrs["tax_rate_bps"] = parse_tax_rate_bps(raw_tax_percent) if raw_tax_percent.present?
      attrs["client_id"] = resolve_client_id(attrs["client_id"])
      attrs
    end

    def resolve_client_id(raw_client_id)
      return nil if raw_client_id.blank?

      Current.account.clients.find_by(id: raw_client_id)&.id
    end

    def parse_tax_rate_bps(raw_percent)
      (BigDecimal(raw_percent.to_s.strip) * 100).round(0, :half_up).to_i
    rescue ArgumentError
      0
    end

    def parse_filter_date(raw_date)
      return nil if raw_date.blank?

      Date.iso8601(raw_date.to_s)
    rescue ArgumentError
      nil
    end

    def invoice_params
      params.require(:invoice).permit(
        :client_id,
        :issue_date,
        :due_date,
        :discount_amount,
        :tax_rate_percent,
        :notes,
        invoice_items_attributes: %i[ id description quantity unit_price _destroy ]
      )
    end
end
