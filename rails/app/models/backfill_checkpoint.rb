# Where a one-off backfill has got to, one row per backfill name. Written only after a batch is sent.
class BackfillCheckpoint < ApplicationRecord
  validates :name, presence: true, uniqueness: true
end
