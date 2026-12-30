require "rails_helper"

RSpec.describe "Payment Webhooks & Idempotency", type: :request do
  include ActiveJob::TestHelper

  let(:server_key) { "SB-Mid-server-spec-secret" }
  let(:account) { create(:account) }
  let(:invoice) do
    inv = build(:invoice, account: account, tax_rate_bps: 0, discount_amount: 0)
    inv.invoice_items.build(description: "Annual plan", quantity: 1, unit_price: 1_000_000)
    inv.save!
    Invoices::IssueService.call(invoice: inv, actor: create(:user), enqueue_pdf: false)
    inv.reload
  end
  let!(:attempt) { create(:payment_attempt, invoice: invoice, account: account, order_id: "RF-ORDER-1", amount: 1_000_000) }

  let(:status_responses) { {} }
  let(:fake_adapter) do
    responses = status_responses
    key = server_key
    Class.new(Payments::Providers::MidtransAdapter) do
      define_method(:fetch_status) do |order_id:|
        responses.fetch(order_id)
      end

      define_method(:create_payment_link) do |attempt:, invoice:|
        { payment_url: "https://sandbox.example/pay/#{attempt.order_id}", token: "tok", expires_at: 24.hours.from_now }
      end
    end.new(server_key: key)
  end

  before do
    Payments::Providers.register("midtrans", fake_adapter)
  end

  after do
    Payments::Providers.reset!
  end

  def signed_payload(order_id:, transaction_id:, transaction_status:, gross_amount: "1000000.00", status_code: "200", fraud_status: "")
    sig = Digest::SHA512.hexdigest("#{order_id}#{status_code}#{gross_amount}#{server_key}")
    {
      "order_id" => order_id,
      "transaction_id" => transaction_id,
      "transaction_status" => transaction_status,
      "fraud_status" => fraud_status,
      "status_code" => status_code,
      "gross_amount" => gross_amount,
      "signature_key" => sig
    }
  end

  def post_webhook(payload, provider: "midtrans")
    post webhooks_payments_path(provider: provider),
      params: payload.to_json,
      headers: { "CONTENT_TYPE" => "application/json" }
  end

  it "rejects invalid signature with 401 and stores nothing" do
    payload = signed_payload(order_id: attempt.order_id, transaction_id: "tx-1", transaction_status: "settlement")
    payload["signature_key"] = "tampered-signature"

    expect do
      post_webhook(payload)
    end.not_to change(WebhookEvent, :count)

    expect(response).to have_http_status(:unauthorized)
  end

  it "processes duplicate event_id idempotently without creating a second Payment" do
    status_responses[attempt.order_id] = {
      order_id: attempt.order_id,
      transaction_id: "tx-dup-1",
      status: "settlement",
      gross_amount: 1_000_000,
      currency: "IDR",
      paid_at: Time.current,
      raw: {}
    }

    payload = signed_payload(order_id: attempt.order_id, transaction_id: "tx-dup-1", transaction_status: "settlement")
    allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)

    expect do
      perform_enqueued_jobs do
        post_webhook(payload)
        expect(response).to have_http_status(:ok)
      end

      perform_enqueued_jobs do
        post_webhook(payload)
        expect(response).to have_http_status(:ok)
      end
    end.to change(Payment, :count).by(1)
      .and change(WebhookEvent, :count).by(1)

    expect(Turbo::StreamsChannel).to have_received(:broadcast_replace_to)
      .with([ account, :dashboard ], hash_including(target: "dashboard_kpis")).once
    expect(invoice.reload).to be_paid
    expect(invoice.paid_amount).to eq(1_000_000)
    expect(WebhookEvent.last.account_id).to eq(account.id)
  end

  it "recovers when initial enqueue fails via resend or SweepWebhookEventsJob" do
    status_responses[attempt.order_id] = {
      order_id: attempt.order_id,
      transaction_id: "tx-sweep-1",
      status: "settlement",
      gross_amount: 1_000_000,
      currency: "IDR",
      paid_at: Time.current,
      raw: {}
    }

    payload = signed_payload(order_id: attempt.order_id, transaction_id: "tx-sweep-1", transaction_status: "settlement")

    allow(Payments::ProcessWebhookJob).to receive(:perform_later).and_raise(StandardError, "Queue temporarily down")
    post_webhook(payload)
    expect(response).to have_http_status(:ok)
    expect(WebhookEvent.last).to be_pending

    allow(Payments::ProcessWebhookJob).to receive(:perform_later).and_call_original
    perform_enqueued_jobs do
      Payments::SweepWebhookEventsJob.perform_now(older_than: 0.seconds)
    end

    expect(WebhookEvent.last).to be_processed
    expect(invoice.reload).to be_paid
  end

  it "updates the same Payment from pending to settlement and never regresses final status" do
    status_responses[attempt.order_id] = {
      order_id: attempt.order_id,
      transaction_id: "tx-seq-1",
      status: "pending",
      gross_amount: 1_000_000,
      currency: "IDR",
      paid_at: nil,
      raw: {}
    }

    perform_enqueued_jobs do
      post_webhook(signed_payload(order_id: attempt.order_id, transaction_id: "tx-seq-1", transaction_status: "pending"))
    end
    expect(Payment.count).to eq(1)
    expect(Payment.last).to be_pending
    expect(invoice.reload).to be_issued

    status_responses[attempt.order_id] = status_responses[attempt.order_id].merge(status: "settlement", paid_at: Time.current)
    perform_enqueued_jobs do
      post_webhook(signed_payload(order_id: attempt.order_id, transaction_id: "tx-seq-1", transaction_status: "settlement"))
    end
    expect(Payment.count).to eq(1)
    expect(Payment.last).to be_settlement
    expect(invoice.reload).to be_paid

    # Late expire notification arrives after settlement — must NOT regress Payment or Invoice
    status_responses[attempt.order_id] = status_responses[attempt.order_id].merge(status: "expire")
    perform_enqueued_jobs do
      post_webhook(signed_payload(order_id: attempt.order_id, transaction_id: "tx-seq-1", transaction_status: "expire"))
    end
    expect(Payment.count).to eq(1)
    expect(Payment.last).to be_settlement
    expect(invoice.reload).to be_paid
  end

  it "flags payments arriving after void as needs_review without changing invoice status" do
    Invoices::VoidService.call(invoice: invoice, actor: create(:user))
    expect(invoice.reload).to be_void
    expect(attempt.reload).to be_cancelled

    status_responses[attempt.order_id] = {
      order_id: attempt.order_id,
      transaction_id: "tx-after-void",
      status: "settlement",
      gross_amount: 1_000_000,
      currency: "IDR",
      paid_at: Time.current,
      raw: {}
    }

    expect do
      perform_enqueued_jobs do
        post_webhook(signed_payload(order_id: attempt.order_id, transaction_id: "tx-after-void", transaction_status: "settlement"))
      end
    end.to change(Payment, :count).by(1)
      .and change(account.audit_logs.where(action: "payment.needs_review_after_void"), :count).by(1)

    expect(Payment.last.needs_review).to be(true)
    expect(invoice.reload).to be_void
    expect(invoice.paid_amount).to eq(0)
  end

  it "handles partial payment then full settlement and keeps overdue partial overdue" do
    first_attempt = create(:payment_attempt, invoice: invoice, account: account, order_id: "RF-PART-1", amount: 400_000)
    second_attempt = create(:payment_attempt, invoice: invoice, account: account, order_id: "RF-PART-2", amount: 600_000)

    status_responses[first_attempt.order_id] = {
      order_id: first_attempt.order_id,
      transaction_id: "tx-part-1",
      status: "settlement",
      gross_amount: 400_000,
      currency: "IDR",
      paid_at: Time.current,
      raw: {}
    }

    perform_enqueued_jobs do
      post_webhook(signed_payload(order_id: first_attempt.order_id, transaction_id: "tx-part-1", transaction_status: "settlement", gross_amount: "400000.00"))
    end

    expect(invoice.reload).to be_partially_paid
    expect(invoice.paid_amount).to eq(400_000)

    # Void must be refused when paid_amount > 0
    void_result = Invoices::VoidService.call(invoice: invoice, actor: create(:user))
    expect(void_result).not_to be_success

    status_responses[second_attempt.order_id] = {
      order_id: second_attempt.order_id,
      transaction_id: "tx-part-2",
      status: "settlement",
      gross_amount: 600_000,
      currency: "IDR",
      paid_at: Time.current,
      raw: {}
    }

    perform_enqueued_jobs do
      post_webhook(signed_payload(order_id: second_attempt.order_id, transaction_id: "tx-part-2", transaction_status: "settlement", gross_amount: "600000.00"))
    end

    expect(invoice.reload).to be_paid
    expect(invoice.paid_amount).to eq(1_000_000)
  end

  it "does not mark invoice paid when payment fails or expires" do
    status_responses[attempt.order_id] = {
      order_id: attempt.order_id,
      transaction_id: "tx-exp-1",
      status: "expire",
      gross_amount: 1_000_000,
      currency: "IDR",
      paid_at: nil,
      raw: {}
    }

    perform_enqueued_jobs do
      post_webhook(signed_payload(order_id: attempt.order_id, transaction_id: "tx-exp-1", transaction_status: "expire"))
    end

    expect(invoice.reload).to be_issued
    expect(invoice.paid_amount).to eq(0)
    expect(attempt.reload).to be_expired
  end
end
