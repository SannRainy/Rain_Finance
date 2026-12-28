class PaymentAttemptsController < ApplicationController
  before_action :set_invoice

  def create
    authorize @invoice, :create_payment_link?

    amount = params[:amount].presence
    result = Payments::CreatePaymentLinkService.call(
      invoice: @invoice,
      actor: Current.user,
      amount: amount,
      ip_address: request.remote_ip
    )

    if result.success?
      redirect_to @invoice, notice: "Payment link created."
    else
      redirect_to @invoice, alert: result.error
    end
  end

  private
    def set_invoice
      @invoice = policy_scope(Invoice).find(params[:invoice_id])
    end
end
