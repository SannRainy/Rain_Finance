class AiExtractionsController < ApplicationController
  before_action :set_extraction, only: %i[ show confirm ]

  def index
    authorize AiExtraction, :index?
    @extractions = policy_scope(AiExtraction).includes(:uploaded_by, :invoice, document_attachment: :blob).recent
  end

  def show
    authorize @extraction
    @clients = Current.account.clients.order(:name)
  end

  def new
    @extraction = Current.account.ai_extractions.new
    authorize @extraction
  end

  def create
    @extraction = Current.account.ai_extractions.new(
      uploaded_by: Current.user,
      status: :pending
    )
    @extraction.document.attach(params.dig(:ai_extraction, :document)) if params.dig(:ai_extraction, :document).present?
    authorize @extraction

    if @extraction.save
      Ai::ExtractOrderJob.perform_later(Current.account.id, @extraction.id)
      redirect_to @extraction, notice: "Order uploaded. Extraction is running in the background."
    else
      render :new, status: :unprocessable_content
    end
  end

  def confirm
    authorize @extraction, :confirm?

    result = Ai::ConfirmDraftService.call(
      extraction: @extraction,
      actor: Current.user,
      client_id: confirm_params[:client_id],
      new_client_name: confirm_params[:new_client_name],
      issue_date: confirm_params[:issue_date],
      due_date: confirm_params[:due_date],
      notes: confirm_params[:notes],
      items: parsed_items,
      ip_address: request.remote_ip
    )

    if result.success?
      redirect_to result.data, notice: "Draft invoice created from order upload. Review before issuing."
    else
      redirect_to @extraction, alert: result.error
    end
  end

  private
    def set_extraction
      @extraction = policy_scope(AiExtraction).includes(:uploaded_by, :invoice, document_attachment: :blob).find(params[:id])
    end

    def confirm_params
      params.permit(:client_id, :new_client_name, :issue_date, :due_date, :notes)
    end

    def parsed_items
      raw = params[:items]
      return [] unless raw.is_a?(ActionController::Parameters) || raw.is_a?(Hash)

      raw.values.map do |item|
        {
          description: item[:description],
          quantity: item[:quantity],
          unit_price: item[:unit_price]
        }
      end
    end
end
