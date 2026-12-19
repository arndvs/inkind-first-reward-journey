require "test_helper"
require "minitest/mock"

class WarehouseExportJobTest < ActiveJob::TestCase
  NOW = Time.utc(2026, 12, 19, 9, 0, 0)

  def run_job_with(export)
    travel_to(NOW) do
      Warehouse::Export.stub(:new, export) { Warehouse::ExportJob.perform_now }
    end
  end

  test "a successful export records its start and success" do
    run_job_with(Struct.new(:run).new({ transactions: 1 }))

    run = JobRun.find_by!(name: Warehouse::ExportJob::RUN_NAME)
    assert_equal NOW, run.first_started_at
    assert_equal NOW, run.last_started_at
    assert_equal NOW, run.last_success_at
    assert_nil run.last_failure_at
  end

  test "a failed export records the failure and its error, keeps the last success, and re-raises" do
    earlier = NOW - 1.hour
    JobRun.create!(name: Warehouse::ExportJob::RUN_NAME, first_started_at: earlier, last_started_at: earlier,
                   last_success_at: earlier)
    failing = Object.new
    def failing.run = raise(Snowflake::Error, "warehouse suspended")

    assert_raises(Snowflake::Error) { run_job_with(failing) }

    run = JobRun.find_by!(name: Warehouse::ExportJob::RUN_NAME)
    assert_equal earlier, run.first_started_at
    assert_equal NOW, run.last_started_at
    assert_equal NOW, run.last_failure_at
    assert_equal earlier, run.last_success_at
    assert_includes run.last_error, "warehouse suspended"
  end

  test "the overdue threshold is the 10-minute schedule twice plus 5 minutes of grace" do
    schedule = YAML.load_file(Rails.root.join("config/recurring.yml"))
    assert_equal "every 10 minutes", schedule.dig("production", "warehouse_export", "schedule")
    assert_equal 25.minutes, Warehouse::ExportJob::OVERDUE_AFTER
  end
end
