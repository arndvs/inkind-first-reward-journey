# 01 — Data Contract

The journey needs browse intent, the referral reward, and purchase state on the Braze profile. The app, the Rails backend, and the warehouse should already have all of it; the work is getting it across the wire with one owner per field.

---

## 1. What the journey needs

| Name | Type | Owner and path | Used for |
|---|---|---|---|
| `first_reward_amount` | Custom attribute (number) | Warehouse → Cloud Data Ingestion | Entry filter, abort |
| `first_reward_display` | Custom attribute (string, e.g. "25" or "12.50") | Warehouse → Cloud Data Ingestion | Message copy, so Liquid never formats currency |
| `first_reward_min_spend` | Custom attribute (number, e.g. 50) | Warehouse → Cloud Data Ingestion | Message copy: the minimum the reward needs |
| `first_transaction_at` | Custom attribute (time) | Warehouse → Cloud Data Ingestion | Entry filter (blank = never paid) |
| `experiment_bucket` | Custom attribute (number, 0 to 99) | Warehouse → Cloud Data Ingestion | Holdout: buckets 0 to 9 never enter either Canvas (D-29). The entry filter is the current ramp step (10 to 19 at step 1; see the Launch ramp in `04-qa-and-measurement.md`) |
| `saved_restaurants` | Custom attribute (array of restaurant IDs) | Rails backend → `/users/track` | Message personalization |
| `restaurants` | Catalog (`id`, `name`, `location_id`, `cuisine`, `price`, `rating`, `cashback_pct`, `image_url`, `thumb_url`, `description`) | Braze Catalog, loaded by hand (no Catalogs API code in `rails/`) | Restaurant names, links, and cards in the message |
| `restaurant_saved` | Custom event (`restaurant_id`, `cuisine`) | App SDK or Rails backend → `/users/track` | Entry trigger; exits the browsing Canvas |
| `restaurant_unsaved` | Custom event (`restaurant_id`) | Rails backend → `/users/track` | Removes the restaurant from `saved_restaurants`. Sent with the remaining list |
| `restaurant_viewed` | Custom event (`restaurant_id`) | App SDK or Rails backend → `/users/track` | Intent signal |
| `search_performed` | Custom event (`area`) | App SDK or Rails backend → `/users/track` | Intent signal. **Deferred:** no code produces it yet (see `docs/gaps.md`, G-06) |
| Purchase | Purchase event | Rails backend → `/users/track` | Exit criteria, conversion |
| Push / email subscription state | Standard | SDK, preferences | Channel routing |
| Total sessions, First Used App | Collected by the Braze SDK | SDK | Entry filters for the browsing Canvas (02, section 4) |

**Braze types.** Set these on purpose in Braze, because Braze guesses a type when a value arrives without one:

| Attribute | Braze type | Why |
|---|---|---|
| `first_reward_amount` | Number | Used in the entry filter and the abort check |
| `first_reward_display` | String | Shows "12.50" as text. Braze guessed Number from the values; it was set to String in the import mapping before importing, and the preview shows $12.50. |
| `first_reward_min_spend` | Number | Used in the copy as a whole number |
| `first_transaction_at` | Time | Used for the "never paid" filter |
| `experiment_bucket` | Number | Entry filter `experiment_bucket >= 10` and `<= 19` at ramp step 1; Braze would guess Number from the values, so it is set here on purpose |
| `saved_restaurants` | Array | A list of restaurant IDs. CSV import can't set it |

Arrays arrive only through `/users/track` or the warehouse sync (Cloud Data Ingestion), not through CSV import. The `restaurants` Catalog imports every column as String unless the type is set during import, so set numeric columns (`rating`, `cashback_pct`) on purpose.

`saved_restaurants` stores IDs because they stay stable when a restaurant changes its name; the message looks up the current name and card details from the `restaurants` Catalog and builds the link from `location_id`. Address and distance come from the recommendations endpoint instead, because distance depends on where the user is. The `restaurant_saved` event's `restaurant_id` reaches the message as Canvas context (`context.${restaurant_id}`), so the message names the restaurant that triggered entry and uses `saved_restaurants` as the fallback.

The referral reward is its own record, not a wallet balance. The app's terms say a Reward applies only when the food and beverage subtotal meets its minimum and the bill is paid in the app, and that it can't be combined with inKind Cash, Cash Back, or other wallet balances. So the journey reads the reward's amount and minimum directly.

Any other per-user value the messaging needs follows the same path as `first_reward_amount`: computed where the data lives, synced to the profile, read in Liquid.

---

## 2. How the data reaches Braze

Two paths, split by how fresh the data has to be:

- **Real time (`/users/track`):** events that trigger or exit the journey, where a delay would mean a late or wrong message.
- **Warehouse (Cloud Data Ingestion):** computed attributes that already live in Snowflake. Braze syncs only rows whose `UPDATED_AT` has changed since the last sync.

```mermaid
sequenceDiagram
    autonumber
    participant U as User (app)
    participant BE as Rails backend
    participant DW as Warehouse (Snowflake)
    participant BZ as Braze
    participant C as Canvas

    U->>BE: save restaurant / search / view
    BE->>BZ: POST /users/track (event + saved_restaurants)
    BE->>DW: event log
    DW->>BZ: Cloud Data Ingestion: first_reward_amount, first_reward_display,<br/>first_reward_min_spend, first_transaction_at (only rows with a new UPDATED_AT)
    BZ->>C: restaurant_saved triggers entry check
    C->>C: filters: first_reward_amount > 0, first_transaction_at blank
    C->>U: 4:30 PM local: push or email
    U->>BE: pays at a restaurant
    BE->>BZ: purchase event (real time)
    BZ->>C: exit criteria met, user leaves the journey
    DW->>BZ: first_transaction_at on the next sync
```

The purchase event goes through `/users/track` so the exit fires immediately; `first_transaction_at` catches up on the next warehouse sync.

---

## 3. Sample `/users/track` payloads

When a user saves a restaurant:

```json
{
  "attributes": [
    {
      "external_id": "u_123",
      "saved_restaurants": ["r_456", "r_789"]
    }
  ],
  "events": [
    {
      "external_id": "u_123",
      "name": "restaurant_saved",
      "time": "2026-10-24T18:02:00Z",
      "properties": { "restaurant_id": "r_456", "cuisine": "mexican" }
    }
  ]
}
```

When a user removes a saved restaurant, the backend sends the same shape as the save, with the event name `restaurant_unsaved` and the remaining `saved_restaurants`. The removed restaurant is absent from the list. This sample is prose, not a JSON block, so the contract test still counts two samples in this section.

On a purchase:

```json
{
  "purchases": [
    {
      "external_id": "u_123",
      "product_id": "dine_in",
      "currency": "USD",
      "price": 62.40,
      "time": "2026-10-25T19:41:00Z",
      "properties": {
        "restaurant_id": "r_456",
        "subtotal": 62.40,
        "tip": 12,
        "reward_applied": true,
        "reward_amount": 25
      }
    }
  ]
}
```

`price` is the food and beverage subtotal, the amount the reward minimum applies to. `tip` is a separate property. `restaurant_id` is omitted when a payment has no restaurant, as with imported history.

The reward's state isn't in this payload. The warehouse owns the reward fields, so the backend marks the reward redeemed in its own database and the next warehouse sync clears them. The purchase only records whether this meal used the reward, which lets Braze report redemptions without waiting for the sync. The purchase exit doesn't wait for that sync either.

---

## 4. Snowflake view for Cloud Data Ingestion

Braze reads a table or view with `EXTERNAL_ID`, `UPDATED_AT` (UTC), and a `PAYLOAD` JSON column in `/users/track` attribute format.

```sql
CREATE OR REPLACE VIEW braze_first_reward_attributes AS
SELECT
  r.user_id                         AS EXTERNAL_ID,              -- must match the backend's external_id
  GREATEST(r.updated_at, COALESCE(t.first_at, r.updated_at)) AS UPDATED_AT,  -- COALESCE stops a NULL from blanking it
  OBJECT_CONSTRUCT_KEEP_NULL(                                    -- keeps nulls so a used reward clears in Braze
    'first_reward_amount',    IFF(r.redeemed_at IS NULL, r.amount, NULL),
    'first_reward_display',   IFF(r.redeemed_at IS NULL,
                                  IFF(r.amount = FLOOR(r.amount),
                                      TO_VARCHAR(r.amount::INT),
                                      TRIM(TO_VARCHAR(r.amount, '9999990.00'))),
                                  NULL),
    'first_reward_min_spend', IFF(r.redeemed_at IS NULL, r.min_spend::INT, NULL),
    'first_transaction_at',   t.first_at,                        -- NULL = never paid
    'experiment_bucket',      MOD(TO_NUMBER(SUBSTR(MD5('first-reward-v1:' || r.user_id), 1, 8), 'XXXXXXXX'), 100)  -- 0 to 9 = holdout (D-29)
  )                                 AS PAYLOAD
FROM rewards r
LEFT JOIN (                                                      -- LEFT JOIN keeps users with no purchases
  SELECT user_id, MIN(created_at) AS first_at
  FROM transactions
  GROUP BY user_id                                               -- one row per user, so the join can't duplicate users
) t
  ON t.user_id = r.user_id
WHERE r.reward_type = 'referral_welcome';
```

`OBJECT_CONSTRUCT_KEEP_NULL` sends nulls on purpose. When a reward is redeemed, its three fields go to null and Braze removes them from the profile; plain `OBJECT_CONSTRUCT` would drop those keys, and the profile would keep showing $25 after it was spent. A user with no transactions gets a null `first_transaction_at`, which the entry filter reads as blank. `first_reward_display` drops the decimals for whole-dollar amounts ("25") and keeps two otherwise ("12.50"), so the message never shows "$25.0". The view assumes one welcome reward per user and that redeeming it updates `rewards.updated_at`.

In production, `UPDATED_AT` should come from when the row was loaded or changed, not when the transaction happened, so late-arriving data still syncs. The view above derives it from event times for readability. At production scale I'd also make it a dynamic table or an incremental model, so each sync doesn't rescan every transaction; the view keeps the logic readable here.

---

## 5. Sync rules

| Rule | Why |
|---|---|
| One owner per field: either the warehouse or the backend writes it, never both | Two writers race, and the profile ends up with whichever arrived last |
| `experiment_bucket` is computed and owned by the warehouse only; Rails never writes it | One bucket per user keeps the holdout the same in both Canvases and in the measurement query (D-29) |
| Send attributes only when they change (`UPDATED_AT` for the warehouse, change detection for the backend) | Avoids wasted data points and keeps the profile accurate |
| Limit each `/users/track` request to Braze's 75-object limit. The validator enforces it (`rails/app/lib/braze/validator.rb`). Batching is not built: each delivery is one request | Keeps requests within Braze's limit; batching is a planned change (`docs/gaps.md`, G-07) |
| Backend records each event ID it has sent, in the outbox (`braze_deliveries`, unique `idempotency_key`) | Braze doesn't dedupe custom events or purchases, so a retried job would double-count a save or a purchase unless the backend prevents it |
| Reconcile against the warehouse by hand (`bin/rails warehouse:reconcile` or the warehouse page; no schedule) | Catches users whose events silently failed to sync |
