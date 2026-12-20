require "test_helper"

class WarehouseTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @user = create_user("u_1001")
    @lantern = create_restaurant("r_101")
  end

  test "the warehouse page shows how many rows are waiting to be exported" do
    Txn.create!(transaction_key: "tx_waiting", user: @user, restaurant: @lantern,
                subtotal_cents: 6240, tip_cents: 0, reward_applied: false)

    get warehouse_path

    assert_response :success
    assert_includes response.body, "Transactions waiting"
    assert_includes response.body, "1"
  end

  test "the warehouse page says when the export has never run" do
    get warehouse_path

    assert_includes response.body, "The export has never run"
  end

  test "the warehouse page shows the last success and failure, and warns when the export is overdue" do
    last_success = Time.utc(2026, 12, 19, 9, 0, 0)
    JobRun.create!(name: Warehouse::ExportJob::RUN_NAME, first_started_at: last_success, last_started_at: last_success + 20.minutes,
                   last_success_at: last_success, last_failure_at: last_success + 20.minutes,
                   last_error: "Snowflake::Error: warehouse suspended")

    travel_to(last_success + 30.minutes) { get warehouse_path }

    assert_includes response.body, "Overdue"
    assert_includes response.body, "2026-12-19 09:00:00 UTC"
    assert_includes response.body, "Snowflake::Error"
    assert_not_includes response.body, "warehouse suspended"
  end

  test "the warehouse page shows no warning while the export is on time" do
    last_success = Time.utc(2026, 12, 19, 9, 0, 0)
    JobRun.create!(name: Warehouse::ExportJob::RUN_NAME, first_started_at: last_success, last_started_at: last_success,
                   last_success_at: last_success)

    travel_to(last_success + 10.minutes) { get warehouse_path }

    assert_not_includes response.body, "Overdue"
    assert_not_includes response.body, "never run"
  end

  test "reconcile shows what Rails and RAILS_DEMO disagree on, and sends only SELECTs" do
    stub_snowflake_ok

    Snowflake::Client.stub(:new, snowflake_test_client) { post warehouse_reconcile_path }

    assert_response :success
    assert_includes response.body, "Rails and RAILS_DEMO agree."
    assert_not_requested :post, SnowflakeHelpers::STATEMENTS_URL, body: /MERGE|INSERT|UPDATE|DELETE/
  end

  test "run export now enqueues the export job" do
    assert_enqueued_with(job: Warehouse::ExportJob) do
      post warehouse_export_path
    end

    assert_redirected_to warehouse_path
  end
end
