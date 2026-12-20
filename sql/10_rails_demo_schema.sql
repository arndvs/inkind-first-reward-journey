-- Rails demo schema: a copy of FIRST_REWARD that the Rails app writes to.
-- FIRST_REWARD is not changed, so sql/03_checks.sql still passes there.
-- Run once as SYSADMIN, after sql/00_sample_data.sql. Synthetic data only.

CREATE OR REPLACE SCHEMA INKIND_POC.RAILS_DEMO CLONE INKIND_POC.FIRST_REWARD;
USE SCHEMA INKIND_POC.RAILS_DEMO;

-- The Rails export MERGEs app events on event_key so a re-sent export can't duplicate a row.
-- FIRST_REWARD has no such column, so only this clone gets it. Rows cloned from FIRST_REWARD keep a NULL key;
-- Rails never re-sends them, because they are not Rails rows.
ALTER TABLE app_events ADD COLUMN IF NOT EXISTS event_key STRING;

-- The Cloud Data Ingestion view, the same definition as sql/01_braze_view.sql, in this schema.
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

-- Check: the schema is in place.
SELECT COUNT(*) AS rails_demo_reward_rows FROM INKIND_POC.RAILS_DEMO.rewards;
