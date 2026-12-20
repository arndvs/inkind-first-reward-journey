-- Measurement fixture: a copy of FIRST_REWARD in INKIND_POC.MEASUREMENT_DEMO, with its own entrants.
-- FIRST_REWARD is not changed, so sql/03_checks.sql still counts its 9 users there.
-- The clone's sample rows are cleared here, so the hand-computed figures in sql/04 cover only these entrants.
-- Synthetic data only. Run after sql/00, then sql/04 with the USE SCHEMA line pointing at MEASUREMENT_DEMO.

CREATE OR REPLACE SCHEMA INKIND_POC.MEASUREMENT_DEMO CLONE INKIND_POC.FIRST_REWARD;
USE SCHEMA INKIND_POC.MEASUREMENT_DEMO;

DELETE FROM app_events;
DELETE FROM transactions;
DELETE FROM rewards;
DELETE FROM users;

-- Treatment is bucket 10 to 99, holdout is bucket 0 to 9 (D-29). Buckets were computed with liquid/tools/bucket.py.
--   m_t1 (81), m_t2 (11), m_t3 (17), m_ti (77)   treatment
--   m_h2 (2),  m_x17 (7), m_x31 (9), m_x41 (6)   holdout
-- Entry weeks (Monday start): 2 Nov 2026 holds m_t1 to m_t3 and m_h2, m_x17, m_x31. 16 Nov 2026 holds m_ti and m_x41.

INSERT INTO users VALUES
  ('m_t1', '2026-10-01 00:00:00'), ('m_t2', '2026-10-01 00:00:00'), ('m_t3', '2026-10-01 00:00:00'),
  ('m_ti', '2026-10-01 00:00:00'), ('m_h2', '2026-10-01 00:00:00'), ('m_x17', '2026-10-01 00:00:00'),
  ('m_x31', '2026-10-01 00:00:00'), ('m_x41', '2026-10-01 00:00:00');

INSERT INTO rewards VALUES
  ('mrw_t1', 'm_t1', 'referral_welcome', 25.00, 50.00, NULL, '2026-10-01 00:00:00'),
  ('mrw_t2', 'm_t2', 'referral_welcome', 25.00, 50.00, NULL, '2026-10-01 00:00:00'),
  ('mrw_t3', 'm_t3', 'referral_welcome', 25.00, 50.00, NULL, '2026-10-01 00:00:00'),
  ('mrw_ti', 'm_ti', 'referral_welcome', 25.00, 50.00, NULL, '2026-10-01 00:00:00'),
  ('mrw_h2', 'm_h2', 'referral_welcome', 25.00, 50.00, NULL, '2026-10-01 00:00:00'),
  ('mrw_x17', 'm_x17', 'referral_welcome', 25.00, 50.00, NULL, '2026-10-01 00:00:00'),
  ('mrw_x31', 'm_x31', 'referral_welcome', 25.00, 50.00, NULL, '2026-10-01 00:00:00'),
  ('mrw_x41', 'm_x41', 'referral_welcome', 25.00, 50.00, NULL, '2026-10-01 00:00:00');

-- Purchases: m_t1 and m_t2 buy within 14 days; m_h2 buys within 14 days; m_x17 buys on day 22 (too late).
INSERT INTO transactions VALUES
  ('mtx_t1', 'm_t1', 30.00, FALSE, '2026-11-05 12:00:00', '2026-11-05 12:05:00'),
  ('mtx_t2', 'm_t2', 30.00, FALSE, '2026-11-12 19:00:00', '2026-11-12 19:05:00'),
  ('mtx_h2', 'm_h2', 30.00, FALSE, '2026-11-10 18:00:00', '2026-11-10 18:05:00'),
  ('mtx_x17', 'm_x17', 30.00, FALSE, '2026-11-25 18:00:00', '2026-11-25 18:05:00');

INSERT INTO app_events VALUES
  ('m_t1', 'restaurant_saved', 'r_101', '2026-11-03 10:00:00'),
  ('m_t2', 'restaurant_saved', 'r_101', '2026-11-03 10:00:00'),
  ('m_t3', 'restaurant_saved', 'r_101', '2026-11-04 10:00:00'),
  ('m_h2', 'restaurant_saved', 'r_101', '2026-11-03 11:00:00'),
  ('m_x17', 'restaurant_saved', 'r_101', '2026-11-04 11:00:00'),
  ('m_x31', 'restaurant_saved', 'r_101', '2026-11-04 12:00:00'),
  ('m_ti', 'restaurant_saved', 'r_101', '2026-11-18 10:00:00'),
  ('m_x41', 'restaurant_saved', 'r_101', '2026-11-18 11:00:00');