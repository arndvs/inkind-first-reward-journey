"""experiment_bucket for a user: the number sql/01_braze_view.sql computes in Snowflake.

    MOD(TO_NUMBER(SUBSTR(MD5('first-reward-v1:' || external_id), 1, 8), 'XXXXXXXX'), 100)

Buckets 0 to 9 are the holdout and never enter either Canvas. Changing the salt moves every user's
bucket, so a change needs a new version (first-reward-v2) and a new decision. See docs/decisions.md D-29.
"""
import hashlib

SALT = "first-reward-v1:"


def bucket_for(external_id):
    digest = hashlib.md5((SALT + external_id).encode("utf-8")).hexdigest()
    return int(digest[:8], 16) % 100
