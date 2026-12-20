require "test_helper"

class WarehouseReconcileTest < ActiveSupport::TestCase
  setup do
    @user = create_user("u_1001")
    @lantern = create_restaurant("r_101")
    @reward = create_reward(@user, key: "rw_01")
  end

  def reconcile
    Warehouse::Reconcile.new(client: snowflake_test_client).run
  end

  def problems
    Warehouse::Reconcile.problems(reconcile)
  end

  # Each table's SELECT gets its own answer, matched on the table name in the statement.
  def stub_warehouse(transactions: [], app_events: [], rewards: [])
    stub_request(:post, SnowflakeHelpers::STATEMENTS_URL).with(body: /FROM transactions/)
      .to_return(status: 200, body: result([ "TRANSACTION_ID" ], transactions))
    stub_request(:post, SnowflakeHelpers::STATEMENTS_URL).with(body: /FROM app_events/)
      .to_return(status: 200, body: result([ "EVENT_KEY" ], app_events))
    stub_request(:post, SnowflakeHelpers::STATEMENTS_URL).with(body: /FROM rewards/)
      .to_return(status: 200, body: result([ "REWARD_ID", "REDEEMED_AT" ], rewards))
  end

  def result(columns, rows)
    { "resultSetMetaData" => { "rowType" => columns.map { |name| { "name" => name } } }, "data" => rows }.to_json
  end

  def snowflake_epoch(time)
    "#{time.to_i}.000000000"
  end

  def export_txn(key)
    Txn.create!(transaction_key: key, user: @user, restaurant: @lantern, subtotal_cents: 6240, tip_cents: 0,
                reward_applied: false, exported_at: Time.current)
  end

  def export_event(name = "restaurant_saved")
    AppEvent.create!(user: @user, restaurant: @lantern, event_name: name, occurred_at: Time.current,
                     exported_at: Time.current)
  end

  test "identical keys in Rails and the warehouse report nothing wrong" do
    export_txn("tx_1")
    event = export_event
    @reward.update_columns(exported_at: Time.current)
    stub_warehouse(transactions: [ [ "tx_1" ] ], app_events: [ [ event.event_key ] ], rewards: [ [ "rw_01", nil ] ])

    assert_equal [], problems
  end

  test "a key exported from Rails but missing from the warehouse is reported with an example" do
    export_txn("tx_1")
    export_txn("tx_2")
    stub_warehouse(transactions: [ [ "tx_1" ] ])

    assert_includes problems, [ :transactions, :missing_from_warehouse, 1, [ "tx_2" ] ]
  end

  test "a key in the warehouse that Rails never exported is reported" do
    export_txn("tx_1")
    stub_warehouse(transactions: [ [ "tx_1" ], [ "tx_9" ] ])

    assert_includes problems, [ :transactions, :extra_in_warehouse, 1, [ "tx_9" ] ]
  end

  test "a key the warehouse holds twice is reported as duplicated" do
    export_txn("tx_1")
    stub_warehouse(transactions: [ [ "tx_1" ], [ "tx_1" ] ])

    assert_includes problems, [ :transactions, :duplicated_in_warehouse, 1, [ "tx_1" ] ]
  end

  test "a reward whose redeemed_at differs between Rails and the warehouse is reported" do
    redeemed = Time.utc(2026, 12, 19, 18, 0, 0)
    @reward.update_columns(exported_at: Time.current, redeemed_at: redeemed)
    stub_warehouse(rewards: [ [ "rw_01", snowflake_epoch(redeemed + 1.minute) ] ])

    assert_includes problems, [ :rewards, :redeemed_at_differs, 1, [ "rw_01" ] ]
  end

  test "every check runs even when an earlier one finds a problem" do
    export_txn("tx_1")
    stub_warehouse(transactions: [ [ "tx_9" ] ])

    found = problems.map { |table, check, _count, _examples| [ table, check ] }
    assert_includes found, [ :transactions, :missing_from_warehouse ]
    assert_includes found, [ :transactions, :extra_in_warehouse ]
  end

  test "each problem lists at most five example keys but counts them all" do
    7.times { |i| export_txn("tx_#{i}") }
    stub_warehouse

    missing = problems.find { |table, check, _count, _examples| table == :transactions && check == :missing_from_warehouse }
    assert_equal 7, missing[2]
    assert_equal 5, missing[3].size
  end

  test "reconcile only reads: one SELECT per table and no write statement" do
    stub_warehouse

    reconcile

    assert_requested :post, SnowflakeHelpers::STATEMENTS_URL, body: /SELECT/, times: 3
    assert_not_requested :post, SnowflakeHelpers::STATEMENTS_URL, body: /MERGE|INSERT|UPDATE|DELETE/
  end
end
