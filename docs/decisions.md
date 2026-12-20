# Decisions

Each decision that changes behaviour, scope, or data, with its status and the reason. Accepted decisions can be reversed only by adding a new entry that supersedes them. Open decisions need an answer from the owner named in the entry.

Status values: **Accepted** (in force), **Open** (answer needed), **Deferred** (intentionally not now), **Proposed** (recommended, not yet agreed).

## Open

| ID | Question | Options | Recommendation | Owner | Blocks |
|---|---|---|---|---|---|
| D-01 | Can a user hold more than one referral welcome reward? | (a) No: keep the one-per-user index and document it. (b) Yes: change the index, reshape `first_reward_*` into per-reward records, update the view. | Confirm with the business before launch. The index makes (b) a schema change, so answer it before the first Braze import. | Product | Launch |
| D-02 | What reaches a user whose save happens late in the week and who does not buy before the Friday follow-up? | (a) A Saturday-evening follow-up for users who saved at least five days earlier and have not bought. (b) A re-entry on a browse session 14 days after the save, which the 30-day cap limits. | (a): it is one more Braze step, and it lands on the weekend decision moment the case describes. | Product | Canvas design |
| D-05 | Is a first meal under the minimum counted as a conversion? | (a) Yes, it ends the journey, and the reward stays unused. (b) No, it does not exit the journey. | (a), and send a separate reminder about the unused reward. | Product | Metrics |
| D-13 | What is the exact name of the total-sessions filter in Braze? | Confirm in the Braze filter picker. | Confirm before building Canvas B. | Operator | Canvas B |
| D-14 | Where does each user's time zone come from? | (a) Braze's user time zone, if populated from the SDK. (b) A time zone attribute the backend sends. | Check (a) in the Braze workspace. Use (b) only if (a) is empty. | Operator | 4:30 PM local send |

## Accepted

| ID | Decision | Reason | Where it lives |
|---|---|---|---|
| D-03 | A saved restaurant must be removable. | Without removal, the Braze array only grows and a message can name a place the user no longer wants. | Built: `DELETE /users/:id/saved_restaurants/:id`; see `docs/journey-spec.md` section 2. |
| D-04 | A transaction is reversed by a reversal record, not by deleting the row. | A payment is financial history; a reversal keeps the trail and lets the warehouse clear `first_transaction_at` on the next sync. | Not built: see G-02. |
| D-21 | Each delivery is built once and stored; retries resend the stored payload. | A rebuilt payload could differ from the one already sent, and a retry could double-count. | `rails/app/jobs/braze/track_job.rb` |
| D-06 | The default mode is `record`. Nothing in this repo calls Braze. | No live send has been approved. The Braze trial covers rendering only. | `rails/app/lib/braze/client.rb` |
| D-07 | `saved_restaurants` stores restaurant keys, not names. | Keys stay stable when a name changes; the message reads the current name from the Catalog. | `rails/app/lib/braze/payloads.rb` |
| D-08 | One system owns each profile field. | Two writers race, and the profile keeps whichever arrived last. | `docs/journey-spec.md` Â§4 |
| D-09 | Two Canvases: one on saves, one on browsing without saves. | Entry filters apply to every trigger in a Canvas, so a session filter on the save Canvas would also block savers. | `docs/journey-spec.md` Â§3 |
| D-10 | The nearby call is not retried. | With a retry, Braze aborts the message after repeated failures instead of falling back to the Explore copy. | `liquid/blocks/logic/ik_get_nearby.liquid` |
| D-11 | The copy always states the minimum, and a missing minimum aborts the send. | Copy that hides the minimum sets up a disappointment at checkout. | `03-message.liquid` |
| D-12 | The reward is checked for presence before it is compared. | Comparing a missing value in Liquid can error; the abort stops rendering at once. | `03-message.liquid` |
| D-15 | Each event key is deterministic, and events are append-only. | Event records are the audit trail for what happened; a deterministic key stops a re-run from duplicating them. | `rails/app/models/app_event.rb` |
| D-16 | The warehouse export writes `exported_at` only after a successful MERGE. | A failed export must be retried, not skipped. | `rails/app/lib/warehouse/export.rb` |
| D-22 | A removal is recorded as a `restaurant_unsaved` event, not only as a deleted row. | After `destroy`, a track job cannot locate the removed `SavedRestaurant` by its GlobalID. The event is what Braze can be sent from, and it keeps the history. | `rails/app/models/saved_restaurant.rb`, `rails/app/models/app_event.rb` |
| D-23 | A queued job whose record was removed returns without sending. | The removal's own event carries the current list, so nothing is lost. Retrying a missing record would fail on every attempt. | `rails/app/jobs/braze/track_job.rb` |
| D-24 | Deleting a user or restaurant writes no `restaurant_unsaved` event. | A cascade is not a user action, and an event for a record being deleted cannot be sent. `destroyed_by_association` makes the rule explicit, instead of depending on the order of the associations. | `rails/app/models/saved_restaurant.rb` |
| D-25 | A Canvas context restaurant is featured only while the profile lists it, or when the profile has no list. | A removed save must not be named after its removal. With no list, the context is the only signal, so it is kept. This is the one intended change to Liquid output. | `liquid/blocks/logic/ik_get_saved_restaurant.liquid`, `03-message.liquid` |
| D-26 | Patch-level Rails and sanitizer gems are updated within `~> 8.1.4`. | The audit found advisories against 8.1.4, and the fixes are patch releases. The constraint and the code are unchanged. | `rails/Gemfile.lock` |
| D-27 | A reward is redeemed by one conditional update that takes it only while `redeemed_at` is null. When it takes nothing, the payment is refused and rolled back with the usual "no unused referral reward" error. | The validation and the redeem were separate statements, so two payments made at the same time could both pass the validation and both spend the reward. SQLite serialises writes, which hid this locally; Postgres would not. | `rails/app/services/payments/record.rb` (#19) |
| D-28 | Each export run's start, success and failure are kept in `job_runs`, and the warehouse page decides at request time whether the export is overdue: never run, or no success within 25 minutes (the 10-minute schedule twice plus 5 minutes). A job that has never succeeded is measured from its first start, so `job_runs` also keeps `first_started_at`. | A failed or stopped export left rows pending with nothing to show it. A watchdog job on the same queue would stop with the queue, so the page works it out itself. | `rails/app/models/job_run.rb`, `rails/app/jobs/warehouse/export_job.rb` (#28) |
| D-29 | The holdout is one warehouse-owned `experiment_bucket` (0 to 99) per user, from a salted MD5 of `external_id`. Buckets 0 to 9 never enter either Canvas, and the per-Canvas Braze control splits are removed. | A Canvas holds out only the people who enter it, so two Canvases with separate splits can message the same person. One bucket, owned by the warehouse, gives both Canvases the same holdout. | #23, #24 (S0 answer 1) |
| D-30 | Lift and guardrails are measured in the warehouse (`sql/04_measurement.sql`), not in Braze Canvas analytics. | Holdout users never enter a Canvas, so Canvas analytics cannot see them. | #25 (S0 answer 2) |
| D-31 | The launch ramp widens treatment by bucket range: 10 to 19, then 10 to 49, then 10 to 99. Each step lasts 7 days, and a guardrail breach stops the ramp at its current width. | A staged widening limits the damage from a bad send to the smallest group that shows it. | #27 (S0 answer 3) |
| D-32 | Guardrail stop thresholds for the first ramp step: 0.5% unsubscribes and 1% push opt-outs among those sent. Tune them after the first step's real numbers. | Values from the plan. They are conservative for a 10% first step, and the first run gives real rates to tune from. | #27 (S0 answers 4 and 4a/4b) |
| D-33 | Braze Currents is brought into scope as the source for unsubscribe and push opt-out state. | Subscription state lives in Braze, not the warehouse, and Currents is the feed that exports it. This reverses the PRD's out-of-scope position and needs its own slice. | #25, #27 (S0 answer 5) |
| D-34 | Canvas settings in the repo are desired-state JSON per Canvas, checked by a stdlib Python drift checker. Live comparison waits for a workspace with the REST API. | The trial workspace has no REST API, so the check runs on exports copied by hand. | #26 (S0 answer 6) |
| D-35 | Existing users get `experiment_bucket` through a one-time bump of `rewards.updated_at` for referral rows, run at release (`sql/06_bucket_release.sql`). The bump is followed by a check that no row's `UPDATED_AT` is older than the release time. | Cloud Data Ingestion syncs only rows with a newer `UPDATED_AT`, and adding a payload field doesn't change it, so users who already synced would never receive a bucket. A release-time floor in the view would resend every row on every sync. | `sql/01_braze_view.sql`, `sql/06_bucket_release.sql` (#23) |
| D-36 | Each Canvas's desired settings are a JSON file in `braze/canvases/`, and `braze/test_canvases.py` checks them against `02-journey.md`. Both files hold out buckets 0 to 9 with a filter, not a Braze split. | Canvas settings can't be reviewed from version control otherwise (G-15). The filter is the only holdout that both Canvases can apply the same way (D-29). | `braze/canvases/`, `braze/test_canvases.py` (#24) |
| D-37 | The saved-restaurants backfill sends at most 75 users per request, pauses 0.1 s between requests, and writes its checkpoint only after a request succeeds. A rerun resumes after the last checkpointed user. | Batches of 75 match the validator's limit. 0.1 s is well under Braze's published burst and default limits (checked 2026-12-20), and the workspace's own hourly limit is not published, so it isn't known to be tighter. A checkpoint written after success means a failed request is resent on the rerun, and nobody is sent twice. | `rails/app/lib/braze/backfill.rb` (#30) |

## Deferred

| ID | Item | Reason | Revisit when |
|---|---|---|---|
| D-17 | `search_performed` event | No producer exists. Adding one needs a search surface in the app. | The app emits search events. |
| D-18 | Batching `/users/track` requests | Volume is one object per action in this version; the 75-object limit is enforced. | Volume approaches Braze's rate limits. |
| D-19 | Operator authentication on the console | The console runs locally with fictional data. | Before the console is reachable outside a developer machine. |
| D-20 | Reconcile job and saved-restaurant backfill | Needed before a real launch, not for the proof of concept. | Before production data is loaded. |
|
|