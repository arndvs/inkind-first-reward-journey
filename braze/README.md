# braze/: Canvas desired state and drift check

The two Canvases in `02-journey.md` as JSON, and a check that compares them with an export of the fields Braze carries.

| File | What it is |
|---|---|
| `canvases/first_reward_saved.json` | The saved-restaurant Canvas: entry trigger, filters (including the ramp bucket range), steps, conversion, re-entry, exit |
| `canvases/first_reward_browsing.json` | The browsing Canvas: session trigger, filters, steps, exit |
| `drift.py` | Compares a desired-state file with a `GET /canvas/details` export and reports differences |
| `fixtures/canvas_export_example.json` | A fictional export in the shape of `GET /canvas/details`, matching `first_reward_saved.json` |
| `test_canvases.py` | Each Canvas has every field the journey spec lists; both filter out buckets 0 to 9; neither uses a control split |
| `test_drift.py` | The drift check reports a changed filter, a changed trigger, a control split, and a missing exit |

## Run it

```bash
python -m pytest braze -q
```

The drift check compares only what the export carries: entry trigger, filters, exit events, and control splits. Delay times, the conversion window and re-entry are not in the export shape (G-08). The fixture is not a live export; the Braze trial expired on 2026-12-20, so the comparison operator names and step types are mirrored from the desired-state files. Replace the fixture with a real export when Braze access returns.

## Changing a ramp step

Edit the bucket filter and `ramp.bucket_range` together in each Canvas file, merge, then change the Canvas in Braze to match. The Launch ramp in `04-qa-and-measurement.md` has the steps and the stop rule.