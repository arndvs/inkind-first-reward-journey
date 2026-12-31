# Verification

How to rerun each check in this repo, the last recorded result, and what was not run. Update the results table whenever a check is run.

## Commands and results

| Check | Command | Last result | Date | Run here? |
|---|---|---|---|---|
| Everything below except the SQL and the Braze trial | `bin/verify` (`--no-rails` without Ruby) | Python suites passed: scripts 9 tests, secret scan clean, Liquid 192, Braze 11. Rails part not run here | 2026-12-30 | Yes (Linux, Python 3.13), without Rails |
| Liquid blocks, messages, parity, bundle, trial body, contract attributes | `cd liquid && python -m pytest tests -q` | 192 passed | 2026-12-30 | Yes (Linux, Python 3.13) |
| Rails models, payloads, outbox, export, controllers, console | `cd rails && bin/ci` (WSL2) | 190 runs, 514 assertions, 0 failures, 0 errors. RuboCop: no offenses. Brakeman: no warnings. bundler-audit: no vulnerabilities. Importmap audit: passed. Seeds replant: passed | 2026-12-20 | Yes |
| Rails contract test (payload shape vs. `01-data-contract.md`) | Included in the Rails run | Passed, including the save and purchase samples in section 3 | 2026-11-06 | Yes |
| Secret scan and SQL check count, and their tests | `python -m unittest discover -s scripts` then `python scripts/secret_scan.py` | 9 tests passed; scan clean | 2026-12-30 | Yes (Linux, Python 3.13) |
| Warehouse checks | Run `sql/00`, `sql/01`, `sql/02`, then `sql/03_checks.sql` in a Snowflake worksheet | 11 of 11 recorded (per `sql/results/`; not re-run here). The file now has 13 checks: the two `experiment_bucket` checks were added after that run | Recorded earlier | No |
| Canvas desired state, drift check and ramp | `python -m pytest braze -q` | 11 passed | 2026-12-30 | Yes (Linux, Python 3.13) |
| Measurement fixture and checks (`sql/05` then `sql/04`) | Snowflake, not run here | Not run | 2026-12-20 | No (needs Snowflake; #31 closed as not planned) |
| Braze trial render | Preview in a Braze trial workspace (`liquid/README.md`) | Run in November 2026. That workspace expired on 2026-12-20; a new trial workspace can re-run it with the trial bundle | 2026-12-20 | No |

## Environment for the Liquid run

- Linux, Python 3.13 (2026-12-30). Earlier runs: Windows, Python 3.13.5
- `python-liquid` 1.12.1 and `pytest` 9.2.0, from `liquid/requirements.txt`
- 192 tests

## Rails run

Ruby 3.4.13 runs in WSL2 Ubuntu through `mise`. Start the command with `bash -ic`, so the `mise` shim loads; a plain `bash -lc` does not find Ruby. Native Windows Ruby is not supported (`rails/README.md`). The full check is `bin/ci`; CI runs `db:prepare test`, Brakeman and RuboCop. To run only the tests:

```bash
cd /mnt/c/Users/aaron/dev/clients/inkind/inkind-first-credit-journey/rails
bin/rails test
```

Then write the pass count and the date into the table above.

## Regenerating previews

```bash
python liquid/tests/build_previews.py              # HTML and text previews
python liquid/tests/build_previews.py --screenshots  # adds PNGs (needs playwright)
```

## What is not verified by this repo

- Braze Canvas settings: timing, holdout filter, conversion window, re-entry. These live in the Braze UI (G-08). The desired state is in `braze/canvases/` and is checked by `python -m pytest braze -q`.
- Braze delivery: the repo never sends. The `http` mode is covered by mocked tests only.
- Live Snowflake data: the SQL checks use fictional data in `INKIND_POC`.
- Customer behaviour: see [customer-validation.md](customer-validation.md).

## Latest pass: trial restore and drift checks (2026-12-30)

- Trial bundle code restored (revert of 086a39a): Liquid 165 to 189 passed.
- SQL check count test added in `scripts/`: it failed on `docs/journey-spec.md` (11 checks), then passed after the fix.
- Liquid contract attribute test added: Liquid 192 passed. A planted unknown attribute made it fail with the attribute and the file.
- `bin/verify --no-rails` passed, and exited 1 with a planted wrong count. Rails was not run here: no gem access in this workspace. CI runs it on the pull request.

## Pass: audit round two (2026-12-20)

- PR #51: Rails 189 runs, 0 failures; Liquid 189 passed; Braze 11 passed.
- Docs audit refresh: Rails 190 runs, 0 failures; Liquid 165 passed (24 trial tests removed); Braze 11 passed; secret scan clean.

## Pass: fix plan slices (2026-12-19)

Slices from the fix plan (#18), one pull request each.

- #20, bundle tests in a temporary folder: Liquid 185 passed (one new test). The tests no longer write to `liquid/build/`.
- #21, stale-preview check: Liquid 187 passed (two new tests). The previews were stale (the removed-context case was missing) and are rebuilt.
- #19, conditional reward redemption: Rails run in GitHub Actions only (the gem host is blocked in the workspace used). The red commit failed exactly the 2 new tests of 148; the fix passes 148 with Brakeman and RuboCop clean, after moving to Brakeman 8.1.1 and Ruby 3.4.13.
- #28, export heartbeat: Rails 158 runs, 0 failures in GitHub Actions (10 new tests); Brakeman and RuboCop clean.
- #22, secret scan in CI: 6 tests passed; the repo scans clean. A planted `rails/config/master.key` was reported and failed the scan.

## Earlier pass: remove a saved restaurant (2026-11-06)

- Rails: `bin/ci` passed, 146 runs (the earlier baseline was 137; nine tests were added for this change).
- Liquid: 184 passed (the earlier baseline was 180; four cases were added for the removed Canvas context).
- Dependencies: the Gem audit failed before this change on advisories against Rails 8.1.4 and two sanitizers. Fifteen gems were updated within `~> 8.1.4`: the Rails 8.1 family from 8.1.4 to 8.1.4.1, loofah from 2.25.2 to 2.25.3, and rails-html-sanitizer from 1.7.1 to 1.7.2. `rails/Gemfile.lock` is the only dependency file changed.
- Details: [change-log.md](change-log.md).

## Previous pass (docs refactor)

- Moved the earlier reconstruction and audit files out of `docs/` into `refs/` (git-ignored).
- Created the files in this folder.
- Corrected two claims in `01-data-contract.md`: `search_performed` is marked deferred, and the batching line now matches the code.
- Verified the Liquid test count.
- Added a link from the root `README.md` to this folder.
