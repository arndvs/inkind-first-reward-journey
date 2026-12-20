require "test_helper"

class BrazeBackfillTest < ActiveSupport::TestCase
  # Records each body it accepts. With fail_on set, the request with that number (1-based) raises instead,
  # the way a Braze outage partway through a backfill would.
  class RecordingClient
    attr_reader :payloads

    def initialize(fail_on: nil)
      @payloads = []
      @fail_on = fail_on
    end

    def track(payload)
      raise Braze::RetryableError, "simulated outage" if @fail_on == @payloads.size + 1

      @payloads << payload
      { "message" => "recorded" }
    end
  end

  def create_users(count)
    Array.new(count) { |i| create_user(format("u_%04d", 2000 + i)) }
  end

  def backfill(client:, sleeps: [])
    Braze::Backfill.new(client: client, sleeper: ->(seconds) { sleeps << seconds }).run
  end

  def sent_external_ids(payloads)
    payloads.flat_map { |payload| payload["attributes"].map { |attribute| attribute["external_id"] } }
  end

  test "each request carries at most 75 attribute objects" do
    create_users(160)
    client = RecordingClient.new

    backfill(client: client)

    sizes = client.payloads.map { |payload| payload["attributes"].size }
    assert_equal User.count, sizes.sum
    assert_equal 75, sizes.max
  end

  test "each user's attribute carries their saved restaurant keys" do
    user = create_user("u_3001")
    SavedRestaurant.create!(user: user, restaurant: create_restaurant("r_101"))
    client = RecordingClient.new

    backfill(client: client)

    attribute = client.payloads.flat_map { |payload| payload["attributes"] }.find { |a| a["external_id"] == "u_3001" }
    assert_equal [ "r_101" ], attribute["saved_restaurants"]
  end

  test "it waits the pacing interval after each request" do
    create_users(160)
    sleeps = []

    backfill(client: RecordingClient.new, sleeps: sleeps)

    assert_equal [ Braze::Backfill::PACING_SECONDS ] * 3, sleeps
  end

  test "after a failed request, a rerun resumes after the last checkpointed user and sends nobody twice" do
    users = create_users(160)
    first = RecordingClient.new(fail_on: 2)
    assert_raises(Braze::RetryableError) { backfill(client: first) }

    second = RecordingClient.new
    backfill(client: second)

    sent = sent_external_ids(first.payloads + second.payloads)
    assert_equal users.map(&:external_id).sort, sent.sort
  end

  test "a finished backfill is marked done, and a rerun sends nothing" do
    create_users(3)
    backfill(client: RecordingClient.new)

    assert_not_nil BackfillCheckpoint.find_by!(name: Braze::Backfill::NAME).finished_at

    rerun = RecordingClient.new
    backfill(client: rerun)
    assert_empty rerun.payloads
  end

  test "record mode makes no network call" do
    create_users(2)

    Braze::Backfill.new(client: Braze::Client.new(mode: "record"), sleeper: ->(_seconds) { }).run

    assert_not_requested :post, %r{/users/track}
  end

  test "a backfill that loses the checkpoint race adopts the checkpoint the other run made" do
    create_users(2)
    BackfillCheckpoint.create!(name: Braze::Backfill::NAME)
    client = RecordingClient.new

    BackfillCheckpoint.stub(:find_or_create_by!, ->(*, **) { raise ActiveRecord::RecordNotUnique, "duplicate key" }) do
      backfill(client: client)
    end

    assert_equal 2, sent_external_ids(client.payloads).size
    assert_not_nil BackfillCheckpoint.find_by!(name: Braze::Backfill::NAME).finished_at
  end

  test "the rake task runs the backfill and prints the checkpoint" do
    require "rake"
    Rails.application.load_tasks
    checkpoint = BackfillCheckpoint.create!(name: Braze::Backfill::NAME, finished_at: Time.current)
    ran = false
    fake = Object.new
    fake.define_singleton_method(:run) { ran = true; checkpoint }
    Braze::Backfill.stub(:new, ->(**) { fake }) do
      Rake::Task["braze:backfill"].reenable
      assert_output(/saved_restaurants backfill finished/) { Rake::Task["braze:backfill"].invoke }
    end

    assert ran, "the task did not run Braze::Backfill"
  end
end
