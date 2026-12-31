# Change log

Each change is recorded with the process stage that found it, the failing test for each step, what the tests caught, and what was left open. Older passes are in the [verification record](verification.md).

---

## 2026-12-30: test the documented SQL check count, test the Liquid attributes, add bin/verify

### Why this change

PR #53 corrected the SQL check count in most docs but missed `docs/journey-spec.md`, which still said 11 checks, and nothing would have caught it. The repo also had no single command for every check: `rails/bin/ci` covers Rails only, and the three workflows each run on their own paths.

### Red and green

- `scripts/test_sql_check_count.py` reads the count from `sql/03_checks.sql` and the row count of the latest run in `sql/results/`, then checks every doc that states either (the change log is skipped as history). Red: it failed on `docs/journey-spec.md:102`. Green after the fix. It runs in the secret-scan workflow, which has no path filter.
- `liquid/tests/test_contract_attributes.py` checks that every `custom_attribute` the Liquid reads is listed in `01-data-contract.md`. It passes; a planted unknown attribute made it fail with the attribute and the file. Liquid: 189 to 192.
- `bin/verify` runs the scripts tests, the secret scan, the Liquid and Braze tests, then `rails/bin/ci`. It exited 1 with a planted wrong count.

### Left open

- `rails/bin/ci` runs bundler-audit and importmap audit; CI does not. Adding them to `rails-tests.yml` is a workflow change for review.
- The test counts in the README are updated by hand.

---

## 2026-12-30: restore the trial Braze bundle code

### Why this change

The 2026-12-20 removal took out the trial email body, the nearby stub and their 24 tests because the trial workspace had expired. The 8-Content-Block cap and the Connected Content block apply to any Braze trial workspace, not only the one that expired, and the Braze walkthrough video shows this build in use. The tests are also the only check that the 8-block email renders the same markup as the full email.

### Red and green

No new test: this reverts 086a39a. The Liquid suite goes from 165 to 189 passed, and the bundle test again expects one block per live block plus the trial stub.

### Left open

- The READMEs no longer call the trial section expired history. They say the workspace used here expired and the build stays for any workspace with the same limits.

---

## 2026-12-20: state the SQL check count and the recorded result separately

### Why this change

`sql/03_checks.sql` has 13 checks, but the recorded run in `sql/results/` has 11 rows from 2026-11-01. The docs said "11 of 11" as if it were current, so a reader who ran the file would see 13 rows and stop trusting the rest. The two `experiment_bucket` checks were added in S5 and never run in Snowflake.

### Red and green

No test: this is a documentation correction. The count is checked by reading `sql/03_checks.sql` (13 `SELECT '` rows) against `sql/results/03_checks_2026-11-01.csv` (11 data rows).

### Left open

- G-29 records that the two `experiment_bucket` checks have not run in Snowflake.

---
## 2026-12-20: remove the trial-only Braze bundle code

### Why this change

The Braze trial workspace expired on 2026-12-20. The trial-only email body and nearby stub in `liquid/tools/braze_bundle.py` and their tests existed only for that workspace. The bundle tool now writes the full body and the live blocks only.

### Red and green

No new test: this is a removal. The Liquid suite went from 189 to 165 passed (24 trial tests removed), and the bundle test now expects one block per live block.

### Left open

- The trial results in `liquid/README.md` and the root README are kept as dated history.

---
## 2026-12-20: docs audit refresh and the backfill rake task

### Why this change

The docs audit found the docs out of date with the code: stale test counts, a false CI claim, the Canvas bucket filter described as 10 to 99, missing routes and files, and G-07 marked Done with no way to run the backfill. This entry records the backfill task; the doc edits are in the same branch.

### Red and green

| Red test | Red failure | Green change |
|---|---|---|
| `backfill_test`: the rake task runs the backfill and prints the checkpoint | `RuntimeError: Don't know how to build task 'braze:backfill'` | `rails/lib/tasks/braze.rake` runs `Braze::Backfill.new.run` and prints the finish time |

Counts: 1 new Rails test. Rails: 189 to 190 runs.

### Left open

- The backfill task has no live Braze run (the trial expired).
- The trial-only bundle code is removed in a later commit on this branch.

---
## 2026-12-20: codebase audit round two (S1, S2, S3)

### Why this change

The second audit found three defects. The Rails demo view in `sql/10` was a stale copy of the Braze view and lacked `experiment_bucket`, so a demo reset dropped the holdout bucket. Snowflake and Braze read an unreadable or blank response body as an empty result, so a failure looked like success. Nothing checked the view copies against `sql/01`. `sql/10` is run by hand as SYSADMIN, so it stays a complete file; a test holds its copy equal to `sql/01` instead of loading it from there.

### Red and green

| Red test | Red failure | Green change |
|---|---|---|
| `demo_schema_test`: the Rails demo view and the contract's section 4 view match `sql/01` | `assert_equal` failed: the `sql/10` view differs from `sql/01` | `sql/10` carries the `sql/01` view, with `experiment_bucket` |
| `snowflake/client_test`: a body that is not JSON raises `Snowflake::Error` with the body | `NoMethodError` from `query` on the empty `{}` result | `Client#parse` raises `Error` with the raw body |
| `snowflake/client_test`: a blank 200 body raises `Snowflake::Error` | same as above | same as above |
| `braze/client_test`: a blank 2xx body raises `PermanentError` | `Braze::PermanentError expected but nothing was raised` | `Client#parse` parses the body as-is, so blank input raises |

Counts: 4 new tests (1 in `test/lib/warehouse/demo_schema_test.rb`, 2 in `test/lib/snowflake/client_test.rb`, 1 in `test/lib/braze/client_test.rb`). Rails: 185 to 189 runs, 0 failures.

### Left open

- A Snowflake error response that is not JSON now reports its raw body instead of `Snowflake returned <status>`. It is still a `Snowflake::Error`.
- The audit's plan to load the view from `sql/01` was not built: `sql/10` is run by hand, so it stays complete. The test is the guard.
- G-27 (export, CDI preview and reconcile load full result sets) and G-28 (purchase lookup in `mark_failed!`) are recorded in `docs/gaps.md`.
- Live Snowflake and Braze runs were not possible.

---
## 2026-12-20: Braze sending fixes from the codebase audit (S1, S4, S5, S9)

### Why this change

The codebase audit found four Braze defects: an unreadable 2xx response was recorded as sent (S1); a delivery whose record was removed before retries ran out could not be marked failed (S4); a removed restaurant made the unsaved and viewed payloads raise (S5); and the delivery key rule was written twice (S9).
## 2026-12-20: payment cap, money formatting and the save race (S2, S6, S10)

### Why this change

The codebase audit found a payment the app accepts but the warehouse can't store: a subtotal above the NUMBER(10,2) limit fails its export batch and blocks every later export (S2). Money had two formatting paths (S10). A double-submitted save could return a server error (S6).
## 2026-12-20: Snowflake token, checkpoint race and the demo SQL splitter (S7, S8, S12)

### Why this change

A Snowflake client kept the token it was built with, so a long-lived client sent an expired token (S7). Backfill checkpoint creation had no race handling, while job runs already did (S8). The demo SQL splitter cut statements at any ';' or '--', including inside quoted literals (S12).
## 2026-12-20: refuse to re-send a delivery Braze already recorded (S3)

### Why this change

The Re-send button on the deliveries page said "Re-send queued" for a delivery that was already recorded. The job then did nothing, so the page claimed a send that never happened (audit: deliveries_controller.rb).

### Red and green

| Red test | Red failure | Green change |
|---|---|---|
| `client_test`: a 2xx body that is not JSON raises `PermanentError` with the raw body | `Braze::PermanentError expected but nothing was raised` | `Client#parse` raises instead of returning `{}` |
| `track_job_test`: retries running out after the record was removed still marks the delivery failed | `NoMethodError` in `mark_failed!` | The identifier comes from the GlobalID when the record is gone; keys built by `BrazeDelivery.key_for` |
| `payloads_test`: viewed and unsaved events omit `restaurant_id` when the restaurant was removed | `NoMethodError: undefined method 'key' for nil` | `Payloads.event_restaurant_properties` |

Counts: 3 new tests in `test/lib/braze`, `test/jobs/braze` and `test/lib/braze/payloads_test.rb`.
| `txn_test`: a subtotal or tip above ,999,999.99 is refused | the payment validated | `Txn::MAX_CENTS` in the subtotal and tip validations |
| `money_format_test`: `decimal` keeps two places | `NoMethodError: undefined method 'decimal'` | `MoneyFormat.decimal`, used by the minimum-spend message; `number` uses `dollars` |
| `saved_restaurants_test`: a save that loses the insert race shows a message | `ActiveRecord::RecordNotUnique` (server error) | `create` rescues `RecordNotUnique` and renders "already saved" |

Counts: 4 new tests (txn, money format, saved restaurants).
| `snowflake/client_test`: a client that outlives one token sends the renewed token | `Bearer token-1` sent twice | `Client#authorize` sets the header per request; the connection no longer holds a token |
| `braze/backfill_test`: a backfill that loses the checkpoint race adopts the checkpoint | `RecordNotUnique` raised | `ApplicationRecord.find_or_create_by_safely!`, used by `JobRun` and `Backfill` |
| `warehouse/demo_schema_test`: a ';' or '--' inside a quoted literal stays in its statement | the statement was cut at the literal | `DemoSchema.statements` reads comments and semicolons only outside quotes |

Also: `Snowflake::Jwt` uses `Time.current`, matching the rest of the app.

Counts: 3 new tests (snowflake, backfill, demo schema).
| `resend_delivery_test`: re-sending a recorded delivery refuses with a message and queues nothing | the redirect said "Re-send queued" and a job was queued | `DeliveriesController#resend` refuses a recorded delivery with an alert |

Two existing tests were updated to match the new rule: a double click on a recorded delivery now queues nothing, and the deleted-record test uses a failed delivery, since a recorded one now hits the earlier check.

Counts: 1 new test (resend), 2 updated.

### Verification

| Check | Result |
|---|---|
| Braze and track job tests (WSL) | 40 runs, 0 failures |
| Model, money, save and Braze tests (WSL) | 50 runs, 0 failures |
| Snowflake, Braze, warehouse, model and job tests (WSL) | 117 runs, 0 failures |
| Resend and Braze job tests (WSL) | 14 runs, 0 failures |
| RuboCop on touched files | No offenses |
## 2026-12-20: remove scaffold files and record the local-only posture (S12, S13)

### Why this change

The codebase audit found scaffold files nothing uses: the PWA views with no route, an unused Stimulus controller, and an empty helper. The repo also needs to say plainly that its console is for local use only.

### Red and green

Documentation and file removal have no test to fail first. The suite is the check: the removed files had no references, so the suite should pass unchanged.

| Change | Check |
|---|---|
| Delete `views/pwa/*`, `javascript/controllers/hello_controller.js`, `helpers/application_helper.rb` | No references in `rails/`; full suite below |
| README warning, gaps G-25 and G-26 | Each gap names its file and its fix |
| Decisions D-41, D-42, D-43 | Record the cap, the resend rule and the local-only posture |

---
## 2026-12-20: launch ramp runbook and ramp range in the desired state (#27)

### Why this change

The ramp (D-31) and its guardrails (D-32) were decided but written nowhere the team would follow. A widened range in Braze would also go unnoticed. Recorded as D-40 in the fix plan (#18, slice S9).

### Red and green

| Red test | Red failure | Green change |
|---|---|---|
| `braze/test_canvases.py`: the ramp range is 10 to a value that matches the bucket filter in both Canvases | `KeyError: 'ramp'` (1 failed) | `ramp.bucket_range` in both desired-state files, with the matching `less_than_or_equal` bucket filter (step 1, 10 to 19); the export fixture carries the same filter |

Counts: 1 new test in `braze/` (10 to 11).

The runbook is documentation and was not tested. Its guardrail check can't run until #42.

### Verification

| Check | Result |
|---|---|
| `python -m pytest braze -q` (Windows, Python 3.13) | 11 passed |

### Files changed

- `braze/canvases/first_reward_saved.json`, `braze/canvases/first_reward_browsing.json`, `braze/fixtures/canvas_export_example.json`, `braze/test_canvases.py`
- Docs: `04-qa-and-measurement.md` (Launch ramp), `docs/decisions.md` D-40, this log, `docs/verification.md`

---## 2026-12-20: drift check between the desired Canvas and an export (#26)

### Why this change

The desired Canvas in `braze/canvases/` could drift from what Braze runs, with nothing to say so. The export shape (`GET /canvas/details`) carries the entry event, the entry filters, the custom exit events and the steps, so the check compares those. Recorded as D-38 in the fix plan (#18, slice S8).

### Red and green

| Red test | Red failure | Green change |
|---|---|---|
| `braze/test_drift.py`: a matching export is silent; a removed entry filter, a changed entry event and a re-added control split are each named; the CLI exits 0 on a match and 1 on drift | `ModuleNotFoundError: No module named 'drift'` (collection error) | `braze/drift.py` with a pure `compare(desired, exported)` and a CLI; fictional fixture `braze/fixtures/canvas_export_example.json` with its README |

Counts: 6 new tests in `braze/` (4 to 10).

Not checked, and why: delay times, the conversion window and re-entry are not in the export shape (D-38, G-08). The planted-drift list in #26 asked for a changed delay and conversion window; those can't be checked from the export and are not in the test set.

### Verification

| Check | Result |
|---|---|
| `python -m pytest braze -q` (Windows, Python 3.13) | 10 passed |

### Files changed

- `braze/drift.py`, `braze/test_drift.py`, `braze/fixtures/canvas_export_example.json`, `braze/fixtures/README.md`
- Docs: `docs/decisions.md` D-38, `docs/gaps.md` G-15 (partly done), `docs/verification.md`, this log

---## 2026-12-20: measurement of matured entrants, with a fixture and checks (#25)

### Why this change

The journey's primary metric (purchase within 14 days, treatment vs holdout) had no query in the repo. Entries that were not yet 14 days old would also drag the rate down. Recorded as D-39 in the fix plan (#18, slice S7).

### Red and green

The checks are SQL and need Snowflake to run, which this environment doesn't have, so no red run was possible here. The expected values were worked out by hand from the fixture before the query was written; they are the red side. The owner runs them in S13.

| Check (`sql/04` bottom) | Expected (hand-computed) | Why |
|---|---|---|
| Matured entrants | 6 | 8 entrants, 2 in the 16 Nov week, which is not 14 days old at 20 Nov |
| Pending entrants | 2 | the 16 Nov week |
| Immature week in matured rates | 0 | the exclusion |
| Treatment conversion | 0.6667 | 2 of 3 |
| Holdout conversion | 0.3333 | 1 of 3; the purchase on day 22 does not count |
| Lift | 0.3333 | unrounded rates, so the rounded values don't add an error |
| Users in both groups | 0 | one bucket per user |

### Verification

| Check | Result |
|---|---|
| Snowflake: `sql/05` then `sql/04` | Not run here; S13 |
| Repo suites | Unchanged (no code change) |

### Files changed

- `sql/05_measurement_sample.sql`, `sql/04_measurement.sql`
- Docs: `04-qa-and-measurement.md` §3, `docs/decisions.md` D-39, this log, `docs/verification.md`

---## 2026-12-20: backfill saved restaurants in paced, resumable batches (#30)

### Why this change

Existing users never had their saved restaurants sent to Braze, so the profile attribute was empty for them (G-07). The backfill had to send at most 75 users a request, pause between requests, and resume after a failure without sending anyone twice. Recorded as D-37 in the fix plan (#18, slice S12).

### Red and green

| Red test | Red failure | Green change |
|---|---|---|
| `test/lib/braze/backfill_test.rb`: at most 75 per request; saved keys carried; pacing between requests; a rerun after a failed request resumes without resending; a finished backfill sends nothing; record mode makes no network call | `NameError: uninitialized constant Braze::Backfill` | `Braze::Backfill` with `BackfillCheckpoint`; the attribute builder moves to `Payloads.saved_restaurants_attribute` and is shared with the save and unsave events |

Counts: 6 new Rails tests (168 to 174).

Braze's rate-limit page was checked on 2026-12-20. The live run needs http mode, which has not been verified against a workspace, because the Braze trial has expired.

### Verification

| Check | Result |
|---|---|
| Rails tests (WSL) | 174 runs, 0 failures, 0 errors |
| RuboCop and Brakeman | No offenses; 0 security warnings |

### Files changed

- Rails: `app/lib/braze/backfill.rb`, `app/models/backfill_checkpoint.rb`, `app/lib/braze/payloads.rb`, `db/migrate/20261220120001_create_backfill_checkpoints.rb`, `db/schema.rb`
- Rails tests: `test/lib/braze/backfill_test.rb`
- Docs: this log, [decisions.md](decisions.md) D-37, [gaps.md](gaps.md) G-07, [verification.md](verification.md)

---## 2026-12-20: Canvas desired state with a bucket holdout, no control split (#24)

### Why this change

Each Canvas held out 10% with its own Braze split, so the same person could be held out in one Canvas and messaged in the other. The desired settings were in the docs only. Recorded as D-29 and D-36 in the fix plan (#18, slice S6).

### Red and green

| Red test | Red failure | Green change |
|---|---|---|
| `braze/test_canvases.py`: each Canvas has every field the journey spec lists; both filter out buckets 0 to 9; neither has a control split; the conversion window is 14 days | `FileNotFoundError` for `braze/canvases/first_reward_saved.json` and `first_reward_browsing.json` (4 failed) | The two desired-state JSON files, with the `experiment_bucket >= 10` filter and no split; the Liquid workflow runs `braze` tests and its paths include `braze/**` |

Counts: 4 new tests in `braze/` (no earlier suite covered it).

### Verification

| Check | Result |
|---|---|
| `python -m pytest braze -q` (Windows, Python 3.13) | 4 passed |
| Liquid tests | 189 passed (unchanged) |
| Braze Canvases | Live settings not checked here; S13 |

### Files changed

- `braze/canvases/first_reward_saved.json`, `braze/canvases/first_reward_browsing.json`, `braze/test_canvases.py`
- `.github/workflows/liquid-tests.yml`
- Docs: `02-journey.md` (diagram, Canvas tables, rationale), `docs/journey-spec.md` §3 and §4, `README.md`, `docs/decisions.md` D-36, `docs/verification.md`, this log

---

## 2026-12-20: one experiment bucket per user, owned by the warehouse (#23)

### Why this change

The holdout needs one number per user that both Canvases and the measurement query read the same way. Each Canvas holding out its own share caused cross-Canvas contamination. Recorded as D-29 and D-35 in the fix plan (#18, slice S5).

### Red and green

| Red test | Red failure | Green change |
|---|---|---|
| `test_bucket_parity`: the Python bucket matches the committed table for u_1001 to u_1010 and u_9001; the users CSV carries each user's bucket | `FileNotFoundError: ... liquid\tools\bucket.py` (2 failed) | `liquid/tools/bucket.py` computes `MD5('first-reward-v1:' || id)`, first 8 hex digits, mod 100; the bundle's `users_import.csv` gets an `experiment_bucket` column |

The committed table was checked against an independent MD5 computed in PowerShell, not only against `bucket.py`.

Counts: 2 new Liquid tests (187 to 189).

The SQL change is not run here: it needs Snowflake, which is S13. `sql/03_checks.sql` gets two new checks, and the release script `sql/06_bucket_release.sql` runs once. The recorded results in `sql/results/` are not changed.

### Verification

| Check | Result |
|---|---|
| Liquid tests (Windows, Python 3.13) | 189 passed |
| Snowflake (`sql/01`, `03`, `06`) | Not run here; S13 |

### Files changed

- Liquid: `tools/bucket.py`, `tools/braze_bundle.py`, `tests/test_bucket_parity.py`, `tests/conftest.py`
- SQL: `sql/01_braze_view.sql`, `sql/03_checks.sql`, `sql/06_bucket_release.sql`
- Docs: `01-data-contract.md` §1, §4, §5; `docs/decisions.md` D-35; `docs/gaps.md` G-24; this log; [verification.md](verification.md)

---

## 2026-12-20: reconcile the exported keys with RAILS_DEMO (#29)

### Why this change

Rails marks rows exported after each Snowflake statement succeeds, but nothing compared the keys afterwards. A missing, extra, duplicated or changed row would go unseen. Recorded in the fix plan (#18, slice S11).

### Red and green

The red run came first, with the tests written before `Warehouse::Reconcile` existed.

| Red test | Red failure | Green change |
|---|---|---|
| `reconcile_test`: 8 tests covering identical keys, missing, extra, duplicated and changed `redeemed_at`, every check running, five examples at most, and SELECT-only | `NameError: uninitialized constant Warehouse::Reconcile` (8 errors) | `Warehouse::Reconcile` reads each table with one SELECT and compares it with the Rails rows whose `exported_at` is set; the page button and `bin/rails warehouse:reconcile` print the same lines |
| `warehouse_test`: the Reconcile button shows the result and sends no write | Not run before the green change; the same controller path is covered by the unit tests above | `reconcile` action and route |

Counts: 9 new Rails tests (159 to 168).

The timestamp parser moved from `Warehouse::CdiPreview` to `Snowflake::Timestamp` so both read Snowflake's epoch-seconds format the same way.

### Verification

| Check | Result |
|---|---|
| Rails tests (WSL) | 168 runs, 0 failures, 0 errors |
| RuboCop and Brakeman | No offenses; no warnings |

### Files changed

- Rails: `app/lib/warehouse/reconcile.rb`, `app/lib/snowflake/timestamp.rb`, `app/lib/warehouse/cdi_preview.rb`, `app/controllers/warehouse_controller.rb`, `app/views/warehouse/show.html.erb`, `config/routes.rb`, `lib/tasks/warehouse.rake`
- Rails tests: `test/lib/warehouse/reconcile_test.rb`, `test/integration/warehouse_test.rb`
- Docs: this log, [verification.md](verification.md)

---

## 2026-12-19: export heartbeat on the warehouse page (#28)

### Why this change

A failed export leaves its rows pending for the next run, and a stopped queue runs nothing, but nothing showed either. Found by the build-patterns reverse audit (fix plan #18, slice S10). Recorded as D-28.

### Red and green

The red commit ran in CI first: 158 runs, 9 errors and 1 failure, all in the 10 new tests (`uninitialized constant JobRun` and `Warehouse::ExportJob::OVERDUE_AFTER`; the never-run page text missing).

| Red test | Green change |
|---|---|
| `job_run_test`: never run; ok within 25 minutes and overdue after; never succeeded is measured from the first start; a failure after a recent success isn't overdue on its own | `JobRun.status` |
| `warehouse/export_job_test`: a success records start and success; a failure records time and error, keeps the last success and re-raises; the threshold matches the schedule in `config/recurring.yml` | `job_runs` table; `JobRun.record` wraps `Warehouse::ExportJob#perform`; `OVERDUE_AFTER = 25.minutes` |
| `warehouse_test`: the page says when the export never ran, shows the last success, failure and error with an Overdue warning, and shows no warning when on time | "Export health" section on the warehouse page |

Counts: 10 new Rails tests (148 to 158).

### Verification

| Check | Result |
|---|---|
| Rails tests (GitHub Actions) | 158 runs, 0 failures; Brakeman and RuboCop clean |

### Files changed

- Rails: `db/migrate/20261219100001_create_job_runs.rb`, `db/schema.rb` (written by hand to match the migration; the CI run loads it), `app/models/job_run.rb`, `app/jobs/warehouse/export_job.rb`, `app/controllers/warehouse_controller.rb`, `app/views/warehouse/show.html.erb`
- Rails tests: `test/models/job_run_test.rb`, `test/jobs/warehouse/export_job_test.rb`, `test/integration/warehouse_test.rb`
- Docs: `rails/ARCHITECTURE.md` §5, [decisions.md](decisions.md) D-28, this log, [verification.md](verification.md)

---

## 2026-12-19: redeem the reward with one conditional update (#19)

### Why this change

`Payments::Record` validated the reward as unused, then redeemed it in a separate update. Two payments made at the same time could both pass the validation and both spend the same reward. SQLite serialises writes, so the local tests never showed it; Postgres would. Found by the build-patterns reverse audit (fix plan #18, slice S1). Recorded as D-27.

### Red and green

The race can't be reproduced with two real transactions inside the test transaction, so it is tested in two parts. The red commit (`1cfdc14`) ran in CI before the fix.

| Red test | Red failure | Green change |
|---|---|---|
| `record_test`: redeeming a reward that another payment redeemed after it was read takes nothing and reports it | `Expected: false, Actual: true` (the old redeem overwrote the first payment's `redeemed_at`) | `redeem_reward!` is `Reward.where(id:, redeemed_at: nil).update_all(redeemed_at:, updated_at:) == 1` |
| `record_test`: a payment whose reward was taken by another payment is refused and changes nothing | `ActiveRecord::RecordInvalid expected but nothing was raised.` | `call` adds the "no unused referral reward" error and raises inside the transaction, so the payment rolls back and no purchase job is queued |

Counts: 2 new Rails tests (146 to 148).

### Verification

| Check | Result |
|---|---|
| Rails tests | Run in GitHub Actions (this workspace can't install the gems). Red commit: 148 runs, 2 failures, both the new tests. Green: 148 runs, 0 failures; Brakeman and RuboCop clean |
| Brakeman | 8.1.0 refused to run once 8.1.1 was out (`--ensure-latest`); 8.1.1 then reported CVE-2026-132825 in Ruby 3.4.12. Both fixed on this branch: Brakeman 8.1.1 and Ruby 3.4.13 |

### Files changed

- Rails: `app/services/payments/record.rb`, `app/models/txn.rb` (shares the error message constant), `Gemfile.lock` (Brakeman 8.1.1), `.ruby-version` (3.4.13), `README.md`
- Rails tests: `test/services/payments/record_test.rb`
- Docs: [journey-spec.md](journey-spec.md) §4 rules table, [decisions.md](decisions.md) D-27, this log, [verification.md](verification.md)

---

## 2026-12-19: secret scan in CI (#22)

### Why this change

Keeping keys out of git relied on running `git check-ignore` by hand before commits (`rails/ARCHITECTURE.md` §4 and §11). Found by the build-patterns reverse audit (fix plan #18, slice S4).

### Red and green

| Red test | Red failure | Green change |
|---|---|---|
| `scripts/test_secret_scan.py`: key files, `.env` files (not `.env.example`) and private-key headers are each caught, by path and line, in a throwaway git repo; output never contains the secret; untracked files are ignored | `ModuleNotFoundError: No module named 'secret_scan'` | `scripts/secret_scan.py` (standard library) and `.github/workflows/secret-scan.yml`, which runs the tests and then the scan on every push and pull request |

The scanner and its tests were written in the same sitting; the red run above was made by running the tests without the scanner.

### Verification

| Check | Result |
|---|---|
| Secret scan tests | 6 passed |
| Scan of this repo | Clean. A planted `rails/config/master.key` was reported and exited 1 |

### Files changed

- `scripts/secret_scan.py`, `scripts/test_secret_scan.py`, `.github/workflows/secret-scan.yml`
- `rails/ARCHITECTURE.md` §4 and §11: the manual `check-ignore` step now points at the scan
- Docs: this log, [verification.md](verification.md)

---

## 2026-12-19: fail when committed previews are stale (#21)

### Why this change

`liquid/previews/` is built from the blocks and fixtures and committed, but nothing checked it was rebuilt after a change. Found by the build-patterns reverse audit (fix plan #18, slice S3).

### Red and green

| Red test | Red failure | Green change |
|---|---|---|
| `test_previews_current.py`: the committed previews match a fresh build, and the check catches a missing, extra and edited preview | `TypeError: build() got an unexpected keyword argument 'out'` | `build_previews.build(out=...)`, default `liquid/previews/` |
| Same test, after the green change | `missing from previews/: email-context-removed.html`, `push-context-removed.txt`; `out of date: index.html` | Previews rebuilt. The removed-context case added on 2026-11-06 had never been built into them |

Counts: 2 new Liquid tests (185 to 187).

### Verification

| Check | Result |
|---|---|
| Liquid tests | 187 passed |

### Files changed

- `liquid/tests/build_previews.py`, `liquid/tests/test_previews_current.py`, `liquid/README.md`
- Previews: `index.html` and the new `email-context-removed.html` and `push-context-removed.txt`. Screenshots unchanged
- Docs: this log, [verification.md](verification.md)

---

## 2026-12-19: bundle tests build into a temporary folder (#20)

### Why this change

The Braze bundle tests ran `liquid/tools/braze_bundle.py`, which always wrote into `liquid/build/braze-bundle/` in the working tree. Running the tests replaced whatever bundle was there. Found by the build-patterns reverse audit (fix plan #18, slice S2).

### Red and green

| Red test | Red failure | Green change |
|---|---|---|
| `test_bundle.py`: `--out` writes only to the given folder and leaves `liquid/build/` as it was | `AssertionError: assert False` on `(out / "email_body.liquid").exists()`: the tool ignored `--out` and wrote to `liquid/build/` | `braze_bundle.main(out)` and an `--out` option, default unchanged; one session fixture in `conftest.py` builds into a temporary folder for `test_bundle.py`, `test_trial_body.py` and `test_trial_outputs.py` |

Counts: 1 new Liquid test (184 to 185).

### Verification

| Check | Result |
|---|---|
| Liquid tests | 185 passed; `liquid/build/` absent before and after the run |

### Files changed

- `liquid/tools/braze_bundle.py`, `liquid/tests/conftest.py`, `liquid/tests/test_bundle.py`, `liquid/tests/test_trial_body.py`, `liquid/tests/test_trial_outputs.py`
- Docs: this log, [verification.md](verification.md)

---

## 2026-11-06: remove a saved restaurant

### Why this change

The stage 2 check (every entity that can be created must also be changeable and removable) found that a saved restaurant could be added and never removed. The gap was in the Braze profile too: `saved_restaurants` could only grow, so a message could keep naming a place the user had given up. It was recorded as G-01 and decision D-03 before any code changed.

### Process trace

| Stage | What happened |
|---|---|
| 1. Problem | Unchanged. The pain statement already covers a restaurant the user wants to keep or drop. |
| 2. Entities | The CRUD check failed for saved restaurants. A removal needs an event, a payload, and a route. |
| 3. Flow | Added the removal to the journey: a removal sends the remaining list, and a removed restaurant is not named later. |
| 4. Attributes | `saved_restaurants` must match the database after a removal. The payload already reads the current rows, so it needed no new attribute. |
| 5. Screen contract | Each saved restaurant gets one Remove action. It returns to the user page with a notice. |
| 6. Build | Model, then payload, then delivery, then route and controller, then the view. One slice at a time, each starting with a failing test. |
| 7. Validate | The tests and a walk of the flow found three problems the design had not covered (below). Targeted tests ran after each slice; the full CI run passed at the end. |
| 8. Ship | Not done. A live send needs the Canvas exit on removal (G-20) first. |

### Red and green, slice by slice

Each red step was run and checked for the expected failure before the green change.

| Slice | Red test | Red failure | Green change |
|---|---|---|---|
| Model writes the event | `callbacks_test`: removing a saved restaurant writes one `restaurant_unsaved` event and one track job | `1 jobs expected, but 0 were enqueued` | `after_destroy` writes the event; `AppEvent` enqueues for `TRACKED_EVENTS` |
| Removal and event commit together | `callbacks_test`: the two are written together or not at all | Passed on the first run | None. The guard stays: the callback runs inside the destroy transaction |
| Deleting a user writes no event | `callbacks_test`: deleting a user sends no unsave | Passed on the first run | Refactor: `unless: :destroyed_by_association` makes the rule explicit instead of depending on association order |
| Payload | `payloads_test`: `restaurant_unsaved` carries the remaining keys | `NoMethodError: undefined method 'restaurant_unsaved'` | Builder added; refactor extracted `saved_restaurant_keys`, shared with the save payload |
| Resend | `braze_delivery_test`: a `restaurant_unsaved` delivery is rebuilt from its event | `ArgumentError: unknown delivery kind` | `job_arguments` accepts the kind |
| Route, controller, view | `console_test`: removal sends one delivery with the remaining list; unknown ID returns 404 and sends nothing; the page has a Turbo-off delete form | `NoMethodError: undefined method 'user_saved_restaurant_path'` | `DELETE` route, `destroy` action, Remove forms |
| Removed before its job ran | `track_job_test`: a job for a removed record sends nothing and does not raise | `ActiveRecord::RecordNotFound: Couldn't find SavedRestaurant` | `locate` returns nil; the job returns |
| Removed context not named | `test_messages`: a Canvas that started on a removed save does not name it | The nearby copy was shown instead of the saved restaurant, so the test failed on `See Lantern Row` | Context used only while the profile lists it, or when there is no list; same rule in the block and the single-file message |

Counts: 9 new Rails tests (137 to 146) and 4 new Liquid cases (180 to 184).

### Defects the tests found

1. **A queued job crashed after its record was removed (G-22).** A save that was removed before its `restaurant_saved` job ran made `GlobalID` lookup fail. The console test found it, because the job runs in the same test as the removal. Fixed in `Braze::TrackJob#locate`. The removal's own event carries the current list, so nothing is lost.
2. **A removed restaurant could still be named (D-25).** Walking the flow found it: the Canvas context carries the restaurant from the save that started it, and a Canvas can be in its delay for hours. A failing test then reproduced it, and the same rule went into the library block and the single-file message, so the parity test still holds.
3. **The CI gem audit failed (G-23).** The audit reported advisories against Rails 8.1.4 and two HTML sanitizers before this change. The fix is patch-level, within `~> 8.1.4`. Fifteen gems moved (see `rails/Gemfile.lock`).

### Mistakes made along the way

- **Two structural edits broke test files.** A replacement that spanned a class's closing `end` left the file unparseable, and an indentation mismatch in a model. Each file held only my edits, so I restored it from git and reapplied the change with anchors that begin at non-whitespace text. The next test run caught each break; none reached the record.
- **Two red steps did not fail.** The cascade and atomicity tests passed on their first run. They stay as guards, and the cascade rule is now explicit in code (D-24). The change log says so rather than counting them as red.
- **A count was wrong in my own notes.** I wrote "eight tests" for the Rails change; the diff is nine. I also wrote "eight gems"; the lockfile shows fifteen. Both are corrected in [verification.md](verification.md).

### What the process would have caught earlier

- The stage 2 check found the removal. It did not find the job crash or the message gap, because neither shows up in a diagram. The job crash came from a test; the message gap came from walking the flow. Stage 7d in [process.md](process.md) now makes that walk a required step after each slice.

### Verification

| Check | Result |
|---|---|
| `bin/ci` (style, gem audit, importmap audit, Brakeman, Rails tests, seeds) | All steps passed |
| Rails tests | 146 runs, 0 failures, 0 errors |
| RuboCop | 98 files, no offenses |
| Brakeman | No warnings |
| bundler-audit | No vulnerabilities |
| Liquid tests | 184 passed |

### Files changed

- Rails: `app/models/saved_restaurant.rb`, `app/models/app_event.rb`, `app/models/braze_delivery.rb`, `app/lib/braze/payloads.rb`, `app/jobs/braze/track_job.rb`, `app/controllers/saved_restaurants_controller.rb`, `app/views/users/show.html.erb`, `config/routes.rb`, `Gemfile.lock`
- Rails tests: `test/models/callbacks_test.rb`, `test/models/braze_delivery_test.rb`, `test/lib/braze/payloads_test.rb`, `test/integration/console_test.rb`, `test/jobs/braze/track_job_test.rb`
- Liquid: `blocks/logic/ik_get_saved_restaurant.liquid`, `03-message.liquid`, `tests/fixtures.py`, `tests/test_messages.py`
- Docs: `01-data-contract.md`, `rails/ARCHITECTURE.md`, `docs/` (journey spec, gaps, decisions, verification, process, this log, index)

### Still open

- **G-02**: transaction reversal and the reward link. This is the next slice, and it needs D-04 confirmed first.
- **G-20**: a Canvas does not exit on removal. This is a Braze setting; the repo cannot configure it.
- **G-21**: the attribute list is built when the job runs, not when the event happened. The fix is to snapshot the list on the event.
- **D-01, D-02**: the one-reward rule and the Saturday follow-up are product decisions. This change does not answer them.
- **Customer validation**: none of this was tested with a customer.
