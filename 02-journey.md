# 02 — Audience and Journey

Users enter when they show intent but have never paid and still have their referral reward to use. The main Canvas triggers on a save; a smaller second Canvas catches new users who keep opening the app without saving. Any purchase ends either one.

---

## 1. Audience

| Rule | Setting |
|---|---|
| Entry trigger | Performs `restaurant_saved` |
| Filters | `first_reward_amount` > 0 AND `first_transaction_at` is blank |
| Send settings | Subscribed or opted-in, per channel |
| Conversion event | Makes Purchase within 14 days |
| Re-entry | Once every 30 days at most |
| Holdout | Buckets 0 to 9 (10%) never enter the Canvas, set by the warehouse's `experiment_bucket` (D-29). The entry filter is the current ramp step (buckets 10 to 19 at step 1; see the Launch ramp in `04-qa-and-measurement.md`). A re-entering user stays in the same bucket |
| Exit criteria | Makes any purchase |

### The same audience in the warehouse

Used to spot-check Braze's audience count before launch.

```sql
SELECT u.user_id
FROM users u
JOIN rewards r           ON r.user_id = u.user_id
                        AND r.reward_type = 'referral_welcome'
                        AND r.redeemed_at IS NULL
LEFT JOIN transactions t ON t.user_id = u.user_id
WHERE t.user_id IS NULL;                           -- no purchase found = never paid
```

This counts everyone who matches the entry filters. The save is the trigger, so it isn't in this count. Braze only counts users its Send Settings can reach on push or email, so its count will be lower; the difference is users with no reachable channel.

---

## 2. The Canvas

```mermaid
flowchart TD
    A(["Entry<br/>saves a restaurant<br/>reward unused, bucket 10 to 19 at ramp step 1"]) --> C["Delay<br/>until 4:30 PM user's local time"]
    C --> D{"Audience Path<br/>Push Enabled?"}
    D -->|"yes"| E["Push<br/>Your $25 toward a $50+ meal<br/>at the restaurant you saved"]
    D -->|"no"| F["Email<br/>same message"]
    E --> G{"Action Path<br/>first purchase<br/>within 3 days?"}
    F --> G
    G -->|"paid"| H(["Exit: converted"])
    G -->|"no purchase"| K["Delay<br/>until Friday 4:30 PM local"] --> I["Follow-up<br/>other channel if allowed,<br/>else same channel<br/>three spots near you"]
    I --> J(["Exit<br/>eligible again in 30 days"])

    style E fill:#2196f3,color:#fff
    style H fill:#4caf50,color:#fff
```

Push carries the first nudge when push is enabled, email when it isn't, and anyone who hasn't bought within three days gets one follow-up on the next Friday at 4:30 PM, when weekend dinner plans get made. The follow-up goes on the other channel when the user has one, and on the same channel otherwise. The Canvas exit criteria remove anyone who purchases at any step.

---

## 3. Why these choices

| Choice | Reason |
|---|---|
| Trigger on a save, not a schedule | A save is the strongest intent signal a non-buyer gives |
| 4:30 PM local | Lands while people decide where to eat; test against Intelligent Timing |
| Push first | Timely, short, and links straight into the app |
| Send Settings: subscribed or opted-in | This is an onboarding nudge to someone who just acted, not a broad promotion; consent lives in one place instead of in the entry filters |
| Rule-based channel split, not Intelligent Channel | Intelligent Channel needs 3+ messages across 2+ channels, and a new user doesn't have that history yet |
| One follow-up, timed before the weekend | Interest fades over a week or two, and weekend meals are when people go out. Two touches spread over about a week keep the reward in mind longer than two touches in two days; more than two risks opt-outs |
| Holdout by bucket | Proves the journey caused the purchases, not the referral itself. Both Canvases use the same holdout (D-29) |
| State the $50 minimum in the copy | The reward only applies to a food and beverage subtotal of $50 or more, paid in the app; copy that hides the minimum sets up a disappointment at checkout |
| A first meal under $50 still counts as converted | The goal is a first meal; the reward stays unused on the account and could trigger its own follow-up |

---

## 4. Second entry: browsing without a save

A new user who opens the app three times in their first two weeks but never saves a restaurant is showing intent too. They get their own small Canvas rather than a second trigger on the main one: entry filters apply to every trigger in a Canvas, so a session-count filter there would also block savers, and checking it after entry would use up a user's 30-day re-entry on their first session.

| Rule | Setting |
|---|---|
| Entry trigger | Starts a session |
| Filters | `first_reward_amount` > 0 AND `first_transaction_at` is blank AND total sessions ≥ 3 AND First Used App less than 14 days ago AND `saved_restaurants` is empty |
| Send settings | Subscribed or opted-in, per channel |
| Conversion event | Makes Purchase within 14 days |
| Re-entry | Once |
| Holdout | Buckets 0 to 9, as in the main Canvas (D-29); the entry filter is the current ramp step (10 to 19 at step 1) |
| Exit criteria | Makes any purchase, or performs `restaurant_saved` (the main Canvas takes over) |

The flow is the main Canvas without the saved-restaurant branch: delay to 4:30 PM local, push if enabled, otherwise email, one follow-up on the next Friday if they haven't bought within three days. The same template sends the nearby-picks copy, because these users have no saved restaurant. Users who don't meet the filters never enter, so nothing counts against their re-entry until their third session.
