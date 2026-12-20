module Warehouse
  # Compares the keys Rails exported with the keys RAILS_DEMO holds: one SELECT per table, and nothing is
  # written. Every check runs even when an earlier one finds a problem. See rails/ARCHITECTURE.md section 6.8.
  class Reconcile
    EXAMPLE_LIMIT = 5

    Finding = Data.define(:count, :examples)

    def self.problems(report)
      report.flat_map do |table, checks|
        checks.filter_map { |check, finding| [ table, check, finding.count, finding.examples ] if finding.count.positive? }
      end
    end

    def self.lines(report)
      found = problems(report)
      return [ "Rails and RAILS_DEMO agree." ] if found.empty?

      found.map do |table, check, count, examples|
        "#{table} #{check.to_s.tr('_', ' ')}: #{count} (e.g. #{examples.join(', ')})"
      end
    end

    def initialize(client: Snowflake::Client.new)
      @client = client
    end

    def run
      {
        transactions: keys_report(Txn.where.not(exported_at: nil).pluck(:transaction_key), warehouse_keys("transactions", "transaction_id")),
        app_events: keys_report(AppEvent.where.not(exported_at: nil).pluck(:event_key), warehouse_keys("app_events", "event_key")),
        rewards: rewards_report
      }
    end

    private

    def warehouse_keys(table, column)
      @client.query("SELECT #{column} FROM #{table}").map { |row| row[column.upcase] }
    end

    def keys_report(rails_keys, warehouse_key_list)
      {
        missing_from_warehouse: finding(rails_keys - warehouse_key_list),
        extra_in_warehouse: finding(warehouse_key_list.uniq - rails_keys),
        duplicated_in_warehouse: finding(warehouse_key_list.tally.filter_map { |key, times| key if times > 1 })
      }
    end

    def rewards_report
      rails = Reward.where.not(exported_at: nil).pluck(:reward_key, :redeemed_at).to_h
      rows = @client.query("SELECT reward_id, redeemed_at FROM rewards")
      warehouse = rows.to_h { |row| [ row["REWARD_ID"], row["REDEEMED_AT"] && Snowflake::Timestamp.parse(row["REDEEMED_AT"]) ] }

      keys_report(rails.keys, rows.map { |row| row["REWARD_ID"] }).merge(
        redeemed_at_differs: finding(
          (rails.keys & warehouse.keys).select { |key| rails[key]&.floor(6) != warehouse[key]&.floor(6) }
        )
      )
    end

    def finding(keys)
      Finding.new(count: keys.size, examples: keys.first(EXAMPLE_LIMIT))
    end
  end
end
