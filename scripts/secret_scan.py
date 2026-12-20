"""Fail when a tracked file looks like a secret.

    python scripts/secret_scan.py          scan the files git tracks in this repo

It lists tracked files with `git ls-files` and reports, by path (and line, for contents):
  - key files: a name ending .key, .p8 or .pem (this includes master.key)
  - environment files: .env or .env.<anything>, except .env.example
  - a private-key header inside any file

It never prints what it matched, so a leaked key doesn't end up in CI logs too.
Exit code 0 when clean, 1 when anything is found. Standard library only.
"""
import re
import subprocess
import sys
from pathlib import Path

KEY_SUFFIXES = (".key", ".p8", ".pem")
ENV_ALLOWED = {".env.example"}
# Built in pieces so this file doesn't contain the header it looks for.
PRIVATE_KEY_HEADER = re.compile(rb"-----BEGIN [A-Z0-9 ]*" + b"PRIVATE" + rb" KEY-----")


def tracked_files(repo):
    result = subprocess.run(["git", "ls-files", "-z"], cwd=repo, check=True, capture_output=True)
    return [name for name in result.stdout.decode("utf-8").split("\0") if name]


def path_problem(name):
    base = name.rsplit("/", 1)[-1]
    if base.endswith(KEY_SUFFIXES):
        return "key file"
    if (base == ".env" or base.startswith(".env.")) and base not in ENV_ALLOWED:
        return "environment file"
    return None


def scan(repo):
    """Every finding as (path, line or None, what it is). Contents are never returned."""
    repo = Path(repo)
    findings = []
    for name in tracked_files(repo):
        problem = path_problem(name)
        if problem:
            findings.append((name, None, problem))
        path = repo / name
        if not path.is_file():
            continue
        for number, line in enumerate(path.read_bytes().splitlines(), start=1):
            if PRIVATE_KEY_HEADER.search(line):
                findings.append((name, number, "private key header"))
    return findings


def main(repo="."):
    findings = scan(repo)
    for name, line, problem in findings:
        where = f"{name}:{line}" if line else name
        print(f"secret-scan: {where}: {problem}", file=sys.stderr)
    if findings:
        print(f"secret-scan: {len(findings)} problem(s). Remove the file from git and rotate anything real.", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "."))
