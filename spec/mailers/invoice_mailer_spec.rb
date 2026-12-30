require "rails_helper"

RSpec.describe InvoiceMailer, type: :mailer do
  let(:account) { create(:account, name: "PT Rain Demo") }
  let(:client) { create(:client, account: account, name: "CV Client", email: "ap@client.test") }
  let(:invoice) { create(:invoice, :issued, account: account, client: client) }

  it "renders due reminder email with invoice details and balance due" do
    mail = described_class.due_reminder(invoice, "due_today")

    expect(mail.to).to eq([ "ap@client.test" ])
    expect(mail.subject).to include("Payment due today")
    expect(mail.subject).to include(invoice.display_number)
    expect(mail.body.encoded).to include(client.name)
    expect(mail.body.encoded).to include(account.name)
    expect(mail.body.encoded).to include("Rp")
  end
end
