FactoryBot.define do
  factory :invoice do
    account
    client { association :client, account: account }
    status { :draft }
    currency { account.default_currency }
    discount_amount { 0 }
    tax_rate_bps { 1100 }
    issue_date { Date.current }
    due_date { Date.current + 14.days }

    trait :with_item do
      after(:build) do |invoice|
        invoice.invoice_items << build(:invoice_item, invoice: invoice, account: invoice.account) if invoice.invoice_items.empty?
      end
    end

    trait :issued do
      with_item
      after(:create) do |invoice|
        Invoices::IssueService.call(invoice: invoice, actor: create(:user), enqueue_pdf: false)
      end
    end
  end
end
