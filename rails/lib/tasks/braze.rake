# Sends saved_restaurants for every existing user, in paced batches, resuming from the checkpoint.
namespace :braze do
  desc "Backfill saved_restaurants for every user through /users/track (resumes from the checkpoint)"
  task backfill: :environment do
    checkpoint = Braze::Backfill.new.run
    puts "saved_restaurants backfill finished at #{checkpoint.finished_at&.utc&.iso8601}"
  end
end
