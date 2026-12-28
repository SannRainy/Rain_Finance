require "rails_helper"

RSpec.describe "Clients", type: :request do
  let(:account_a) { create(:account, name: "Tenant A") }
  let(:account_b) { create(:account, name: "Tenant B") }

  let(:owner_user) { create(:user) }
  let(:finance_user) { create(:user) }
  let(:staff_user) { create(:user) }

  let!(:owner_membership) { create(:membership, :owner, account: account_a, user: owner_user) }
  let!(:finance_membership) { create(:membership, :finance, account: account_a, user: finance_user) }
  let!(:staff_membership) { create(:membership, account: account_a, user: staff_user, role: :staff) }

  let!(:client_a) { create(:client, account: account_a, name: "Alpha Client", email: "ap@alpha.test") }
  let!(:client_b) { create(:client, account: account_b, name: "Beta Secret Client", email: "secret@beta.test") }

  describe "tenant isolation" do
    before { sign_in_as(owner_user) }

    it "lists only clients belonging to the active tenant" do
      get clients_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Alpha Client")
      expect(response.body).not_to include("Beta Secret Client")
    end

    it "returns 404 when reading, updating, or deleting another tenant's client" do
      get client_path(client_b)
      expect(response).to have_http_status(:not_found)

      patch client_path(client_b), params: { client: { name: "Hacked" } }
      expect(response).to have_http_status(:not_found)
      expect(client_b.reload.name).to eq("Beta Secret Client")

      expect do
        delete client_path(client_b)
      end.not_to change(Client, :count)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "CRUD and audit logs" do
    before { sign_in_as(finance_user) }

    it "creates a client and writes an audit log" do
      expect do
        post clients_path, params: {
          client: { name: "PT Karya Baru", email: "finance@karya.test", phone: "+62 811 0000 1111" }
        }
      end.to change(account_a.clients, :count).by(1)
        .and change(account_a.audit_logs.where(action: "client.created"), :count).by(1)

      expect(response).to redirect_to(client_path(account_a.clients.order(:id).last))
    end

    it "updates a client and writes an audit log" do
      expect do
        patch client_path(client_a), params: { client: { name: "Alpha Renamed" } }
      end.to change(account_a.audit_logs.where(action: "client.updated"), :count).by(1)

      expect(client_a.reload.name).to eq("Alpha Renamed")
    end

    it "deletes a client and writes an audit log" do
      expect do
        delete client_path(client_a)
      end.to change(account_a.clients, :count).by(-1)
        .and change(account_a.audit_logs.where(action: "client.deleted"), :count).by(1)

      expect(response).to redirect_to(clients_path)
    end

    it "filters clients with search query" do
      create(:client, account: account_a, name: "Gamma Studios")

      get clients_path, params: { q: "Gamma" }
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Gamma Studios")
      expect(response.body).not_to include("Alpha Client")
    end
  end

  describe "RBAC for staff" do
    before { sign_in_as(staff_user) }

    it "allows staff to view clients" do
      get clients_path
      expect(response).to have_http_status(:ok)

      get client_path(client_a)
      expect(response).to have_http_status(:ok)
    end

    it "forbids staff from creating, updating, or deleting clients" do
      get new_client_path
      expect(response).to have_http_status(:forbidden)

      expect do
        post clients_path, params: { client: { name: "Unauthorized Client" } }
      end.not_to change(Client, :count)
      expect(response).to have_http_status(:forbidden)

      patch client_path(client_a), params: { client: { name: "Changed" } }
      expect(response).to have_http_status(:forbidden)
      expect(client_a.reload.name).to eq("Alpha Client")

      expect do
        delete client_path(client_a)
      end.not_to change(Client, :count)
      expect(response).to have_http_status(:forbidden)
    end
  end
end
