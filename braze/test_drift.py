"""Drift between the desired Canvas in braze/canvases and an export of the live Canvas (GET /canvas/details).
The fixture is fictional and follows the export's shape; see braze/fixtures/README.md."""
import copy
import json
import subprocess
import sys
from pathlib import Path

from drift import compare

BRAZE = Path(__file__).resolve().parent
DESIRED = BRAZE / "canvases" / "first_reward_saved.json"
EXPORT = BRAZE / "fixtures" / "canvas_export_example.json"


def load(path):
    return json.loads(path.read_text(encoding="utf-8"))


def test_a_matching_export_reports_nothing():
    assert compare(load(DESIRED), load(EXPORT)) == []


def test_a_removed_entry_filter_is_named():
    exported = load(EXPORT)
    audience = exported["entry_rules"]["audience"]["AND"]
    exported["entry_rules"]["audience"]["AND"] = [
        item for item in audience if item.get("custom_attributes_filter", {}).get("custom_attribute_field_name") != "experiment_bucket"
    ]

    problems = compare(load(DESIRED), exported)

    assert any("experiment_bucket" in problem for problem in problems)


def test_a_changed_entry_event_is_named():
    exported = load(EXPORT)
    exported["entry_rules"]["events"]["OR"][0]["performed_custom_event"]["custom_event_name"] = "restaurant_viewed"

    problems = compare(load(DESIRED), exported)

    assert any("restaurant_saved" in problem and "restaurant_viewed" in problem for problem in problems)


def test_a_re_added_control_split_is_named():
    exported = load(EXPORT)
    exported["steps"].insert(0, copy.deepcopy(exported["steps"][0]) | {"id": "control", "type": "control_split", "name": "Control 10%"})

    problems = compare(load(DESIRED), exported)

    assert any("control split" in problem and "control" in problem for problem in problems)


def test_the_cli_is_silent_and_exits_zero_on_a_match():
    result = subprocess.run([sys.executable, str(BRAZE / "drift.py"), str(DESIRED), str(EXPORT)], capture_output=True, text=True)
    assert result.returncode == 0
    assert result.stdout == "" and result.stderr == ""


def test_the_cli_exits_one_on_drift(tmp_path):
    exported = load(EXPORT)
    exported["entry_rules"]["events"]["OR"][0]["performed_custom_event"]["custom_event_name"] = "restaurant_viewed"
    drifted = tmp_path / "drifted.json"
    drifted.write_text(json.dumps(exported), encoding="utf-8")

    result = subprocess.run([sys.executable, str(BRAZE / "drift.py"), str(DESIRED), str(drifted)], capture_output=True, text=True)

    assert result.returncode == 1
    assert "restaurant_saved" in result.stdout
