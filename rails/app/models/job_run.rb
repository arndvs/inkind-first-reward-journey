# The last start, success and failure of a scheduled job, one row per job name.
#
# Whether a job is overdue is worked out when a page asks (JobRun.status), not by another queued job,
# so the warning still shows when the job queue itself has stopped.
class JobRun < ApplicationRecord
  validates :name, presence: true, uniqueness: true

  # :never_run, :ok or :overdue. A job that has never succeeded is measured from its first start.
  def self.status(run, now:, overdue_after:)
    return :never_run if run.nil?

    since = run.last_success_at || run.first_started_at
    return :never_run if since.nil?

    now - since > overdue_after ? :overdue : :ok
  end

  # The error class only, for the warehouse page: the message can carry query text or account details.
  def last_error_class
    last_error&.split(": ", 2)&.first
  end

  def self.record(name, now: Time.current)
    run = find_or_start(name, now)
    run.update!(last_started_at: now)
    begin
      result = yield
    rescue => error
      run.update!(last_failure_at: Time.current, last_error: "#{error.class}: #{error.message}")
      raise
    end
    run.update!(last_success_at: Time.current)
    result
  end

  # Two runs starting together can both miss the row; the one that loses the insert finds the winner's row.
  def self.find_or_start(name, now)
    find_or_create_by!(name: name) { |new_run| new_run.first_started_at = now }
  rescue ActiveRecord::RecordNotUnique
    find_by!(name: name)
  end
  private_class_method :find_or_start
end
