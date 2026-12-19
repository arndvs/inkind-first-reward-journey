module Warehouse
  # Runs the export on the recurring schedule (config/recurring.yml) or on demand from the warehouse page.
  # A failed run leaves its rows pending; the next run sends them.
  #
  # Each run's start, success or failure is kept in job_runs, so the warehouse page can say when the
  # export last worked and warn when it is overdue.
  class ExportJob < ApplicationJob
    RUN_NAME = "warehouse_export".freeze
    # The schedule in config/recurring.yml is every 10 minutes: two missed runs plus 5 minutes of grace.
    OVERDUE_AFTER = 25.minutes

    queue_as :warehouse

    def perform
      JobRun.record(RUN_NAME) { Warehouse::Export.new.run }
    end
  end
end
