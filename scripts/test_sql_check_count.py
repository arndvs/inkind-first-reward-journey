"""The SQL check counts the docs state must match sql/03_checks.sql and the last recorded run.

This lives in scripts/ so the secret-scan workflow, which runs on every push with no path filter,
runs it too: a docs-only or SQL-only change can't skip it.
"""
import unittest

import sql_checks


class SqlCheckCountTest(unittest.TestCase):
    def test_the_checks_file_has_checks(self):
        self.assertGreater(sql_checks.count_checks(), 0)

    def test_every_stated_current_count_matches_the_file(self):
        actual = sql_checks.count_checks()
        claims = sql_checks.find_claims(sql_checks.CURRENT_CLAIMS)
        # If the wording changes and nothing matches any more, the test would pass on nothing.
        self.assertTrue(claims, "no doc states the SQL check count; update CURRENT_CLAIMS in sql_checks.py")
        wrong = [f"{rel}:{n} says {values[0]}: {line}" for rel, n, values, line in claims if values[0] != actual]
        self.assertEqual(wrong, [], f"sql/03_checks.sql has {actual} checks, but:\n" + "\n".join(wrong))

    def test_every_stated_recorded_result_matches_the_last_run(self):
        run, rows = sql_checks.latest_result()
        self.assertIsNotNone(run, "no recorded run in sql/results/")
        claims = sql_checks.find_claims(sql_checks.RECORDED_CLAIMS)
        self.assertTrue(claims, "no doc states the recorded result; update RECORDED_CLAIMS in sql_checks.py")
        wrong = [f"{rel}:{n} says {'/'.join(map(str, values))}: {line}"
                 for rel, n, values, line in claims if any(v != rows for v in values)]
        self.assertEqual(wrong, [], f"{run.name} has {rows} rows, but:\n" + "\n".join(wrong))


if __name__ == "__main__":
    unittest.main()
