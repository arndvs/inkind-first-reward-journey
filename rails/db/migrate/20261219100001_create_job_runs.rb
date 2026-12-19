class CreateJobRuns < ActiveRecord::Migration[8.1]
  def change
    create_table :job_runs do |t|
      t.string :name, null: false
      t.datetime :first_started_at
      t.datetime :last_started_at
      t.datetime :last_success_at
      t.datetime :last_failure_at
      t.text :last_error
    end

    add_index :job_runs, :name, unique: true
  end
end
