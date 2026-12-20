-- Run once, at release, after 00 to 03 pass. It gives every referred user a newer UPDATED_AT, so Braze's
-- Cloud Data Ingestion sync sends each row again and the new experiment_bucket reaches every profile.
-- Without it, a row that has already synced never gets a bucket (D-35). Run it in Snowflake, then the
-- check below.

USE SCHEMA INKIND_POC.FIRST_REWARD;

SET released_at = (SELECT CONVERT_TIMEZONE('UTC', CURRENT_TIMESTAMP())::TIMESTAMP_NTZ);

UPDATE rewards
SET updated_at = $released_at
WHERE reward_type = 'referral_welcome';

-- Expected 0: no row in the view is older than the release time.
SELECT COUNT(*) AS rows_older_than_release
FROM braze_first_reward_attributes
WHERE UPDATED_AT < $released_at;
