module Payments
  # Records a payment made in the app. The payment and the reward redemption commit together, or not at
  # all. Braze hears about the payment only after commit (Txn's after_create_commit). See
  # rails/ARCHITECTURE.md section 6.6.
  #
  # Order: check the reward, save the transaction (validations run), then redeem the reward.
  #
  # Two payments can both read the reward as unused before either redeems it, so the validation alone
  # can't stop a double spend. The redeem is one conditional update that takes the reward only while
  # it is still unused; if another payment got there first, this one is refused and rolled back.
  class Record
    NO_UNUSED_REWARD = "This user has no unused referral reward".freeze

    def self.call(**attributes)
      new(**attributes).call
    end

    # Takes the reward only if it is still unused. Returns true when this call took it, false when
    # another payment already had. update_all skips timestamps, so updated_at is set here.
    def self.redeem_reward!(reward, at)
      Reward.where(id: reward.id, redeemed_at: nil).update_all(redeemed_at: at, updated_at: at) == 1
    end

    def initialize(user:, restaurant:, subtotal_cents:, tip_cents: 0, use_reward: false)
      @user = user
      @restaurant = restaurant
      @subtotal_cents = subtotal_cents
      @tip_cents = tip_cents
      @use_reward = use_reward
    end

    def call
      ActiveRecord::Base.transaction do
        reward = @use_reward ? @user.rewards.referral_welcome.unredeemed.first : nil

        txn = Txn.new(
          transaction_key: "tx_#{SecureRandom.hex(8)}",
          user: @user,
          restaurant: @restaurant,
          subtotal_cents: @subtotal_cents,
          tip_cents: @tip_cents,
          reward_applied: @use_reward,
          reward_amount_cents: reward&.amount_cents
        )
        txn.save!(context: :app_payment)

        if reward && !self.class.redeem_reward!(reward, Time.current)
          txn.errors.add(:base, NO_UNUSED_REWARD)
          raise ActiveRecord::RecordInvalid, txn
        end
        txn
      end
    end
  end
end
