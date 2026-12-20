-- Measurement for the first-reward journey: who entered, which group they were in, whether they bought within
-- 14 days, and the lift from treatment over holdout. Only entries with 14 full days behind them (matured) count
-- toward rates. Pending entries are listed apart. See 04-qa-and-measurement.md section 3.
--
-- Run sql/05_measurement_sample.sql first to build the fixture, then this file with the USE SCHEMA line set to
-- INKIND_POC.MEASUREMENT_DEMO. For live figures, use INKIND_POC.FIRST_REWARD and set AS_OF to the report date.

USE SCHEMA INKIND_POC.MEASUREMENT_DEMO;

-- The report date. Entries made less than 14 days before it are pending.
SET AS_OF = '2026-11-20 00:00:00'::TIMESTAMP_NTZ;

-- One row per entrant: the first restaurant_saved while the referral reward was still unused and before any purchase.
-- Group comes from the same bucket as the Canvas filter and the Braze view (D-29).
CREATE OR REPLACE VIEW measurement_entries AS
WITH entries AS (
  SELECT user_id, MIN(event_at) AS entry_at
  FROM app_events
  WHERE event_name = 'restaurant_saved'
  GROUP BY user_id
),
eligible AS (
  SELECT e.user_id, e.entry_at
  FROM entries e
  JOIN rewards r ON r.user_id = e.user_id
                AND r.reward_type = 'referral_welcome'
                AND (r.redeemed_at IS NULL OR r.redeemed_at > e.entry_at)
  WHERE NOT EXISTS (
    SELECT 1 FROM transactions t WHERE t.user_id = e.user_id AND t.created_at <= e.entry_at
  )
)
SELECT
  el.user_id,
  el.entry_at,
  DATE_TRUNC('WEEK', el.entry_at) AS entry_week,
  IFF(MOD(TO_NUMBER(SUBSTR(MD5('first-reward-v1:' || el.user_id), 1, 8), 'XXXXXXXX'), 100) >= 10,
      'treatment', 'holdout') AS grp,
  EXISTS (
    SELECT 1 FROM transactions t
    WHERE t.user_id = el.user_id
      AND t.created_at > el.entry_at
      AND t.created_at <= DATEADD(DAY, 14, el.entry_at)
  ) AS converted
FROM eligible el;

-- Rates by entry week and group, matured entries only. Rates are unrounded until the last step.
SELECT
  entry_week,
  grp,
  COUNT(*) AS entrants,
  COUNT_IF(converted) AS converted,
  ROUND(COUNT_IF(converted) / COUNT(*), 4) AS conversion_rate
FROM measurement_entries
WHERE DATEADD(DAY, 14, entry_at) <= $AS_OF
GROUP BY entry_week, grp
ORDER BY entry_week, grp;

-- Lift per entry week: treatment rate minus holdout rate. Blank when a week has only one group.
SELECT
  entry_week,
  ROUND(
    MAX(IFF(grp = 'treatment', rate, NULL)) - MAX(IFF(grp = 'holdout', rate, NULL)), 4
  ) AS lift
FROM (
  SELECT entry_week, grp, COUNT_IF(converted) / COUNT(*) AS rate
  FROM measurement_entries
  WHERE DATEADD(DAY, 14, entry_at) <= $AS_OF
  GROUP BY entry_week, grp
)
GROUP BY entry_week
ORDER BY entry_week;

-- Pending entries: not yet 14 days old at AS_OF, so no conversion can be measured yet.
SELECT entry_week, grp, COUNT(*) AS pending_entrants
FROM measurement_entries
WHERE DATEADD(DAY, 14, entry_at) > $AS_OF
GROUP BY entry_week, grp
ORDER BY entry_week, grp;

-- GUARDRAILS: NOT RUNNABLE. Unsubscribes and push opt-outs come from Braze Currents (D-33). Currents is parked
-- until Braze access returns (#42), so no table exists yet. The query below is written against the expected shape
-- and stays commented until that table is loaded. Expected table: CURRENTS_SUBSCRIPTION_EVENTS(user_id STRING,
-- event_name STRING, channel STRING, event_at TIMESTAMP_NTZ).
--
-- SELECT
--   ramp_step,
--   COUNT(*) AS sent,
--   COUNT_IF(event_name = 'unsubscribe') AS unsubscribes,
--   COUNT_IF(event_name = 'push_opt_out') AS push_opt_outs,
--   ROUND(COUNT_IF(event_name = 'unsubscribe') / COUNT(*), 4) AS unsubscribe_rate,
--   ROUND(COUNT_IF(event_name = 'push_opt_out') / COUNT(*), 4) AS push_opt_out_rate
-- FROM ramp_sends s
-- LEFT JOIN CURRENTS_SUBSCRIPTION_EVENTS c ON c.user_id = s.user_id AND c.event_at >= s.sent_at
-- GROUP BY ramp_step;

-- Pass/fail checks, in the 03_checks.sql style. Hand-computed from the fixture in sql/05.
WITH matured AS (
  SELECT * FROM measurement_entries WHERE DATEADD(DAY, 14, entry_at) <= $AS_OF
),
pending AS (
  SELECT * FROM measurement_entries WHERE DATEADD(DAY, 14, entry_at) > $AS_OF
),
checks AS (
  SELECT 'Matured entrants counted' AS check_name, '6' AS expected,
         (SELECT COUNT(*) || '' FROM matured) AS actual
  UNION ALL
  SELECT 'Pending entrants listed apart (the 16 Nov week is still immature)', '2',
         (SELECT COUNT(*) || '' FROM pending)
  UNION ALL
  SELECT 'Immature week excluded from rates', '0',
         (SELECT COUNT(*) || '' FROM matured WHERE entry_week = DATE_TRUNC('WEEK', '2026-11-18'::TIMESTAMP_NTZ))
  UNION ALL
  SELECT 'Treatment conversion rate (2 of 3)', '0.6667',
         (SELECT ROUND(COUNT_IF(converted) / COUNT(*), 4)::STRING FROM matured WHERE grp = 'treatment')
  UNION ALL
  SELECT 'Holdout conversion rate (1 of 3; the purchase on day 22 does not count)', '0.3333',
         (SELECT ROUND(COUNT_IF(converted) / COUNT(*), 4)::STRING FROM matured WHERE grp = 'holdout')
  UNION ALL
  SELECT 'Lift, treatment minus holdout', '0.3333',
         (SELECT ROUND(
            (SELECT COUNT_IF(converted) / COUNT(*) FROM matured WHERE grp = 'treatment')
            - (SELECT COUNT_IF(converted) / COUNT(*) FROM matured WHERE grp = 'holdout'), 4)::STRING)
  UNION ALL
  SELECT 'Users in both groups', '0',
         (SELECT (COUNT(*) - COUNT(DISTINCT user_id)) || '' FROM measurement_entries)
)
SELECT check_name, expected, actual, IFF(expected = actual, 'PASS', 'FAIL') AS result
FROM checks;