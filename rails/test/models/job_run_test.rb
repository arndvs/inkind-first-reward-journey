require "test_helper"

class JobRunTest < ActiveSupport::TestCase
  START = Time.utc(2026, 12, 19, 9, 0, 0)

  def status_at(run, minutes_later)
    JobRun.status(run, now: START + minutes_later.minutes, overdue_after: 25.minutes)
  end

  test "a job that has never run reports never_run" do
    assert_equal :never_run, JobRun.status(nil, now: START, overdue_after: 25.minutes)
  end

  test "a recent success is ok, and a success older than the threshold is overdue" do
    run = JobRun.create!(name: "export", first_started_at: START, last_started_at: START, last_success_at: START)

    assert_equal :ok, status_at(run, 25)
    assert_equal :overdue, status_at(run, 26)
  end

  test "a job that started but never succeeded is measured from its first start" do
    run = JobRun.create!(name: "export", first_started_at: START, last_started_at: START + 20.minutes,
                         last_failure_at: START + 20.minutes, last_error: "boom")

    assert_equal :ok, status_at(run, 10)
    assert_equal :overdue, status_at(run, 26)
  end

  test "a failure after a recent success does not make it overdue on its own" do
    run = JobRun.create!(name: "export", first_started_at: START, last_success_at: START + 10.minutes,
                         last_failure_at: START + 20.minutes, last_error: "boom")

    assert_equal :ok, status_at(run, 30)
  end

  test "a run that loses the race to create the row records on the row that won" do
    JobRun.create!(name: "export", first_started_at: START)

    JobRun.stub(:find_or_create_by!, ->(*, **) { raise ActiveRecord::RecordNotUnique, "duplicate key" }) do
      assert_equal :done, JobRun.record("export", now: START + 1.minute) { :done }
    end

    assert_equal 1, JobRun.where(name: "export").count
    assert_not_nil JobRun.find_by!(name: "export").last_success_at
  end
end
