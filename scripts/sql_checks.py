"""Reads the SQL check count from sql/03_checks.sql and the counts the docs state for it.

The docs say two different things about the checks, and both can go stale:

- the current count: how many checks the file has ("13 SQL checks", "13 pass/fail checks",
  "`sql/03_checks.sql` (13 checks)", "The file has 13 checks");
- the recorded result: how many rows the last Snowflake run in sql/results/ has ("11 of 11",
  "11 recorded passing", "11 of them recorded").

Run directly to print both, with every doc line that states one.
"""
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CHECKS_FILE = ROOT / "sql" / "03_checks.sql"
RESULTS_DIR = ROOT / "sql" / "results"

# Dated history: its counts were true on the day they were written.
SKIP_DOCS = {"docs/change-log.md"}

# Each check is one `SELECT '<name>'` row in the checks CTE; the first carries `AS check_name`,
# the rest follow a UNION ALL on the line before.
CHECK_ROW = re.compile(r"^\s*SELECT\s+'", re.MULTILINE)

CURRENT_CLAIMS = [
    re.compile(r"\b(\d+) SQL checks\b"),
    re.compile(r"\b(\d+) pass/fail checks\b"),
    re.compile(r"03_checks\.sql`?\s*\((\d+) checks\)"),
    re.compile(r"\bThe file (?:now )?has (\d+) checks\b"),
]

RECORDED_CLAIMS = [
    re.compile(r"\b(\d+) of (\d+) (?:PASS|recorded)\b"),
    re.compile(r"\((\d+) recorded passing\)"),
    re.compile(r"\b(\d+) of them recorded\b"),
]


def count_checks(path=CHECKS_FILE):
    return len(CHECK_ROW.findall(Path(path).read_text(encoding="utf-8")))


def latest_result(results_dir=RESULTS_DIR):
    """The newest recorded run, by the date in its file name, and its number of data rows."""
    runs = sorted(Path(results_dir).glob("03_checks_*.csv"))
    if not runs:
        return None, 0
    lines = [line for line in runs[-1].read_text(encoding="utf-8").splitlines() if line.strip()]
    return runs[-1], len(lines) - 1


def docs(root=ROOT):
    out = subprocess.run(["git", "ls-files", "*.md"], cwd=root, capture_output=True, text=True, check=True)
    return [p for p in out.stdout.split() if p not in SKIP_DOCS]


def find_claims(patterns, root=ROOT):
    """Every (doc, line number, stated numbers, line) that matches one of the patterns."""
    found = []
    for rel in docs(root):
        for number, line in enumerate((Path(root) / rel).read_text(encoding="utf-8").splitlines(), 1):
            for pattern in patterns:
                for match in pattern.finditer(line):
                    found.append((rel, number, tuple(int(g) for g in match.groups()), line.strip()))
    return found


def main():
    print(f"{CHECKS_FILE.relative_to(ROOT)}: {count_checks()} checks")
    for rel, number, values, _ in find_claims(CURRENT_CLAIMS):
        print(f"  {rel}:{number} states {values[0]}")
    run, rows = latest_result()
    print(f"{run.relative_to(ROOT) if run else 'no recorded run'}: {rows} rows")
    for rel, number, values, _ in find_claims(RECORDED_CLAIMS):
        print(f"  {rel}:{number} states {'/'.join(map(str, values))}")


if __name__ == "__main__":
    main()
