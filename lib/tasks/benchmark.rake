namespace :benchmark do
  desc "Benchmark Dashboard::MetricsQuery query count, timing, and query plan"
  task dashboard: :environment do
    account = Account.first
    abort "No accounts found. Create a workspace first." unless account

    query_count = 0
    counter = lambda { |_name, _start, _finish, _id, payload|
      query_count += 1 unless payload[:name] == "SCHEMA"
    }

    result = nil
    started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
      result = Dashboard::MetricsQuery.call(account: account)
    end
    elapsed_ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at) * 1000

    puts "Account: #{account.name} (invoices=#{account.invoices.count}, payments=#{account.payments.count})"
    puts "SQL queries: #{query_count}"
    puts "Elapsed: #{elapsed_ms.round(2)} ms"
    puts "KPIs: outstanding=#{result.outstanding_amount}, collected_month=#{result.collected_this_month}, overdue=#{result.overdue_count}, draft=#{result.draft_count}"

    sql = account.invoices.select(
      "COALESCE(SUM(CASE WHEN status IN ('issued', 'partially_paid', 'overdue') THEN total_amount - paid_amount ELSE 0 END), 0) AS outstanding_amount, " \
      "COALESCE(COUNT(CASE WHEN status = 'overdue' THEN 1 END), 0) AS overdue_count, " \
      "COALESCE(COUNT(CASE WHEN status = 'draft' THEN 1 END), 0) AS draft_count"
    ).to_sql

    puts "\nQuery plan:"
    ActiveRecord::Base.connection.execute("EXPLAIN QUERY PLAN #{sql}").each do |row|
      puts row.inspect
    end
  end
end
