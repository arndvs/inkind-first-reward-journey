class CreateBackfillCheckpoints < ActiveRecord::Migration[8.1]
  def change
    create_table :backfill_checkpoints do |t|
      t.string :name, null: false
      t.integer :last_user_id
      t.datetime :finished_at
    end

    add_index :backfill_checkpoints, :name, unique: true
  end
end
