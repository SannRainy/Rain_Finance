require "rails_helper"

RSpec.describe "Invoices", type: :request do
  include ActiveJob::TestHelper

  let(:account_a) { create(:account, name: "Tenant A") }
  let(:account_b) { create(:account, name: "Tenant B") }

  let(:owner_user) { create(:user) }
  let(:finance_user) { create(:user) }
  let(:staff_user) { create(:user) }

  before do
    create(:membership, :owner, account: account_a, user: owner_user)
    create(:membership, :finance, account: account_a, user: finance_user)
    create(:membership, account: account_a, user: staff_user, role: :staff)
  end

  let!(:client_a) { create(:client, account: account_a, name: "Alpha Client") }
  let!(:client_b) { create(:client, account: account_b, name: "Beta Client") }
  let!(:invoice_a) { create(:invoice, :with_item, account: account_a, client: client_a) }
  let!(:invoice_b) { create(:invoice, :issued, account: account_b, client: client_b) }

  describe "tenant isolation" do
    before { sign_in_as(owner_user) }

    it "shows only invoices for the active tenant" do
      get invoices_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Alpha Client")
      expect(response.body).not_to include("Beta Client")
    end

    it "returns 404 for cross-tenant read, update, issue, void, delete, and pdf download" do
      get invoice_path(invoice_b)
      expect(response).to have_http_status(:not_found)

      patch invoice_path(invoice_b), params: { invoice: { notes: "tamper" } }
      expect(response).to have_http_status(:not_found)

      post issue_invoice_path(invoice_b)
      expect(response).to have_http_status(:not_found)

      post void_invoice_path(invoice_b)
      expect(response).to have_http_status(:not_found)

      delete invoice_path(invoice_b)
      expect(response).to have_http_status(:not_found)

      get pdf_invoice_path(invoice_b)
      expect(response).to have_http_status(:not_found)
    end

    it "filters invoices by status, search query, and due date range" do
      matching_client = create(:client, account: account_a, name: "PT Search Match")
      matching_invoice = create(:invoice, :issued, account: account_a, client: matching_client,
        issue_date: Date.new(2026, 12, 1), due_date: Date.new(2026, 12, 15))
      create(:invoice, :issued, account: account_a, client: client_a,
        issue_date: Date.new(2026, 10, 1), due_date: Date.new(2026, 10, 15))

      get invoices_path, params: {
        status: "issued",
        q: "search match",
        from_date: "2026-12-01",
        to_date: "2026-12-31"
      }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(matching_invoice.invoice_number)
      expect(response.body).not_to include("Beta Client")
    end

    it "rejects creating an invoice linked to another tenant's client" do
      expect do
        post invoices_path, params: {
          invoice: {
            client_id: client_b.id,
            issue_date: Date.current,
            due_date: Date.current + 7.days,
            invoice_items_attributes: { "0" => { description: "Work", quantity: 1, unit_price: 100_000 } }
          }
        }
      end.not_to change(Invoice, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "lifecycle & PDF download" do
    before { sign_in_as(finance_user) }

    it "creates a draft, issues it, runs PDF job, and downloads the PDF" do
      expect do
        post invoices_path, params: {
          invoice: {
            client_id: client_a.id,
            issue_date: Date.current,
            due_date: Date.current + 14.days,
            discount_amount: 100_000,
            tax_rate_percent: "11",
            invoice_items_attributes: {
              "0" => { description: "Platform setup", quantity: 2, unit_price: 1_000_000 }
            }
          }
        }
      end.to change(account_a.invoices, :count).by(1)

      created = account_a.invoices.order(:id).last
      expect(created.total_amount).to eq(2_109_000)

      perform_enqueued_jobs do
        post issue_invoice_path(created)
      end

      created.reload
      expect(created).to be_issued
      expect(created.invoice_number).to start_with("INV-#{Date.current.year}-")
      expect(created.pdf).to be_attached

      get pdf_invoice_path(created)
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include("application/pdf")
      expect(response.body).to start_with("%PDF")
    end
  end

  describe "RBAC for staff" do
    before { sign_in_as(staff_user) }

    it "allows staff to create a draft but forbids issuing, voiding, or deleting" do
      expect do
        post invoices_path, params: {
          invoice: {
            client_id: client_a.id,
            issue_date: Date.current,
            due_date: Date.current + 7.days,
            invoice_items_attributes: { "0" => { description: "Draft item", quantity: 1, unit_price: 250_000 } }
          }
        }
      end.to change(account_a.invoices, :count).by(1)

      post issue_invoice_path(invoice_a)
      expect(response).to have_http_status(:forbidden)
      expect(invoice_a.reload).to be_draft

      post void_invoice_path(invoice_a)
      expect(response).to have_http_status(:forbidden)

      delete invoice_path(invoice_a)
      expect(response).to have_http_status(:forbidden)
    end
  end
end
