# A payment at a restaurant. Named Txn to avoid clashing with ActiveRecord::Transactions.
class Txn < ApplicationRecord
  self.table_name = "transactions"
  MAX_CENTS = 9_999_999_999

  belongs_to :user
  # Optional so imported history (sql/00) can omit it. Payments made in the app must name one.
  belongs_to :restaurant, optional: true

  validates :restaurant, presence: true, on: :app_payment
  validates :transaction_key, presence: true, uniqueness: true
  # The warehouse column is NUMBER(10,2): $99,999,999.99 at most. A larger payment would fail every export after it.
  validates :subtotal_cents, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: MAX_CENTS }
  validates :tip_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: MAX_CENTS }
  validates :reward_amount_cents, numericality: { only_integer: true, greater_than: 0 }, if: :reward_applied?
  validate :reward_is_usable, if: :reward_applied?

  # After commit, so a rolled-back payment never reaches Braze.
  after_create_commit { Braze::TrackJob.perform_later("purchase", to_global_id.to_s) }

  private

  def reward_is_usable
    return if user.nil?

    reward = Reward.referral_welcome.unredeemed.find_by(user: user)
    if reward.nil?
      errors.add(:base, Reward::NO_UNUSED_REWARD)
      return
    end

    if reward.min_spend_cents.nil?
      errors.add(:base, "The referral reward has no minimum spend, so it can't be applied")
      return
    end

    return if subtotal_cents.to_i >= reward.min_spend_cents

    minimum = MoneyFormat.decimal(reward.min_spend_cents)
    errors.add(:base, "Subtotal must be at least $#{minimum} to use this reward")
  end
end
