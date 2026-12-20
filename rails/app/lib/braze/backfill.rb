module Braze
  # Sends saved_restaurants for every existing user, in requests of at most 75 users, pausing between requests.
  # A checkpoint is written only after a request succeeds, so a rerun resumes after the last user sent and
  # nobody is sent twice. See rails/ARCHITECTURE.md section 6.4 and G-07.
  class Backfill
    NAME = "saved_restaurants".freeze
    BATCH_SIZE = Validator::MAX_OBJECTS_PER_ARRAY
    # Ten requests a second, 36,000 an hour. Braze publishes a burst limit of 3,000 requests per 3 seconds
    # for data-point pricing and a 250,000 requests/hour default (https://www.braze.com/docs/api/api_limits,
    # checked 2026-12-20). The workspace's own hourly limit is not published there.
    PACING_SECONDS = 0.1

    def initialize(client: Client.new, sleeper: Kernel.method(:sleep), now: Time.current)
      @client = client
      @sleeper = sleeper
      @now = now
    end

    def run
      checkpoint = BackfillCheckpoint.find_or_create_by_safely!(name: NAME)
      return checkpoint if checkpoint.finished_at

      loop do
        users = User.where("id > ?", checkpoint.last_user_id.to_i).order(:id).limit(BATCH_SIZE).to_a
        break if users.empty?

        @client.track({ "attributes" => users.map { |user| Payloads.saved_restaurants_attribute(user) } })
        checkpoint.update!(last_user_id: users.last.id)
        @sleeper.call(PACING_SECONDS)
      end

      checkpoint.update!(finished_at: @now)
      checkpoint
    end
  end
end
