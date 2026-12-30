require "rails_helper"

RSpec.describe "Order Uploads (AI Extraction)", type: :request do
  include ActiveJob::TestHelper

  let(:account_a) { create(:account) }
  let(:account_b) { create(:account) }
  let(:staff_user) { create(:user) }
  let!(:staff_membership) { create(:membership, account: account_a, user: staff_user, role: :staff) }

  let(:completed_a) { create(:ai_extraction, :completed, account: account_a, uploaded_by: staff_user) }
  let(:other_b) { create(:ai_extraction, :completed, account: account_b) }

  before { sign_in_as(staff_user) }

  it "uploads a valid PNG, enqueues extraction job, and rejects invalid file types" do
    png_file = Rack::Test::UploadedFile.new(
      StringIO.new("\x89PNG\r\n\x1a\nvalid-bytes"),
      "image/png",
      original_filename: "order.png"
    )

    expect do
      post ai_extractions_path, params: { ai_extraction: { document: png_file } }
    end.to change(account_a.ai_extractions, :count).by(1)
      .and have_enqueued_job(Ai::ExtractOrderJob)

    bad_file = Rack::Test::UploadedFile.new(
      StringIO.new("echo hi"),
      "text/plain",
      original_filename: "script.txt"
    )

    expect do
      post ai_extractions_path, params: { ai_extraction: { document: bad_file } }
    end.not_to change(AiExtraction, :count)

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "allows staff to review and confirm a completed extraction into a DRAFT invoice" do
    expect do
      post confirm_ai_extraction_path(completed_a), params: {
        new_client_name: "PT Customer PO",
        issue_date: "2026-12-30",
        due_date: "2027-01-13",
        items: {
          "0" => { description: "Design sprint", quantity: "1", unit_price: "3000000" }
        }
      }
    end.to change(account_a.invoices, :count).by(1)

    created = account_a.invoices.order(:id).last
    expect(created).to be_draft
    expect(created.total_amount).to eq(3_000_000)
    expect(response).to redirect_to(invoice_path(created))
  end

  it "enforces tenant isolation (returns 404 for another tenant's upload)" do
    get ai_extraction_path(other_b)
    expect(response).to have_http_status(:not_found)

    post confirm_ai_extraction_path(other_b), params: {
      new_client_name: "Hijack",
      items: { "0" => { description: "Bad", quantity: "1", unit_price: "1" } }
    }
    expect(response).to have_http_status(:not_found)
  end
end
