"""experiment_bucket is computed in Snowflake (sql/01_braze_view.sql) and in Python (liquid/tools/bucket.py).
Both must give the same bucket for the same external_id, or the holdout and the uploaded users disagree."""
import csv
import importlib.util

from harness import LIQUID_DIR

# Buckets for the sample users, computed by bucket.py and checked against an independent MD5 of
# "first-reward-v1:<external_id>". sql/01 must produce the same numbers.
EXPECTED = {
    "u_1001": 91,
    "u_1002": 38,
    "u_1003": 47,
    "u_1004": 12,
    "u_1005": 78,
    "u_1006": 19,
    "u_1007": 80,
    "u_1008": 91,
    "u_1009": 51,
    "u_1010": 1,
    "u_9001": 64,
}


def _bucket_module():
    spec = importlib.util.spec_from_file_location("bucket", LIQUID_DIR / "tools" / "bucket.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def test_bucket_matches_the_committed_table():
    bucket_for = _bucket_module().bucket_for
    assert {user: bucket_for(user) for user in EXPECTED} == EXPECTED


def test_users_csv_carries_the_bucket_for_every_user(bundle):
    bucket_for = _bucket_module().bucket_for
    with open(bundle / "users_import.csv", newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    assert rows, "users_import.csv has no rows"
    for row in rows:
        assert row["experiment_bucket"] == str(bucket_for(row["external_id"])), row["external_id"]
