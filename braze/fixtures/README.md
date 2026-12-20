# Canvas export fixtures

`canvas_export_example.json` is a fictional export in the shape of `GET /canvas/details`, written so that it matches `braze/canvases/first_reward_saved.json`. It contains no real workspace data.

- Shape source: https://www.braze.com/docs/api/endpoints/export/canvas/get_canvas_details, with the OpenAPI document at https://www.braze.com/docs/assets/api/openapi/export_canvas_get_canvas_details.yaml. Checked 2026-12-20.
- Not verified against a live workspace. The Braze trial has expired, so the comparison operator names (`greater_than`, `is_blank`, and so on) and the step `type` values are mirrored from the desired-state files, not copied from a real export. Replace the fixture with a real export when Braze access returns, and fix any names `braze/drift.py` assumes.
- Not in the export shape, so not compared: delay times, the conversion window, and re-entry (see `docs/gaps.md`, G-08).