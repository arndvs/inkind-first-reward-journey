"""The desired Canvas settings in the repo, checked against 02-journey.md. Neither Canvas holds people out
with its own split: buckets 0 to 9 are held out by experiment_bucket for both (D-29)."""
import json
from pathlib import Path

CANVASES = Path(__file__).resolve().parent / "canvases"
NAMES = ["first_reward_saved", "first_reward_browsing"]
# The fields 02-journey.md lists for each Canvas.
REQUIRED = ["entry", "filters", "send_settings", "steps", "conversion", "re_entry", "exit"]


def load(name):
    return json.loads((CANVASES / f"{name}.json").read_text(encoding="utf-8"))


def test_each_canvas_has_every_field_the_journey_spec_lists():
    for name in NAMES:
        canvas = load(name)
        for key in REQUIRED:
            assert key in canvas, f"{name} is missing {key}"


def test_both_canvases_exclude_the_holdout_buckets():
    for name in NAMES:
        filters = load(name)["filters"]
        assert {"attribute": "experiment_bucket", "operator": "greater_than_or_equal", "value": 10} in filters, name


def test_neither_canvas_has_a_control_split():
    for name in NAMES:
        canvas = load(name)
        assert "control_group" not in canvas, name
        assert all(step["type"] != "control_split" for step in canvas["steps"]), name


def test_the_conversion_window_is_14_days_in_both():
    for name in NAMES:
        assert load(name)["conversion"]["window_days"] == 14, name


def test_the_ramp_range_matches_the_bucket_filter_in_both_canvases():
    for name in NAMES:
        canvas = load(name)
        low, high = canvas["ramp"]["bucket_range"]
        assert low == 10, name
        assert {"attribute": "experiment_bucket", "operator": "less_than_or_equal", "value": high} in canvas["filters"], name