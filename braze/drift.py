"""Compares a desired Canvas (braze/canvases/*.json) with an export of the live Canvas (GET /canvas/details).

Compared: the entry event, the entry audience filters, the custom exit events, and control split steps.
Not compared, because the export shape doesn't carry them: delay times, the conversion window, and re-entry
(docs/gaps.md G-08). Braze's own fields (ids, timestamps, stats) are ignored.

    python braze/drift.py desired.json exported.json

Prints one line per difference and exits 1 when there are any, 0 when the export matches.
"""
import json
import sys
from pathlib import Path

# Step types that mean a Braze control split (a holdout), which the desired state forbids (D-29, D-36).
# Confirm against a real export; see braze/fixtures/README.md.
CONTROL_STEP_TYPES = {"control_split"}
STANDARD_EXIT_EVENTS = {"purchase"}


def compare(desired, exported):
    return [
        *_entry_event(desired, exported),
        *_filters(desired, exported),
        *_exit_events(desired, exported),
        *_control_splits(exported),
    ]


def _entry_event(desired, exported):
    trigger = desired["entry"]["trigger"]
    if trigger["type"] != "event":
        return []
    expected = [trigger["name"]]
    found = _custom_event_names(exported.get("entry_rules", {}).get("events"))
    if expected != found:
        return [f"entry event: desired {expected}, exported {found}"]
    return []


def _filters(desired, exported):
    wanted = desired["filters"]
    found = _exported_filters(exported)
    problems = [f"entry filter removed or changed: {_describe(item)}" for item in wanted if item not in found]
    problems += [f"entry filter not in the desired state: {_describe(item)}" for item in found if item not in wanted]
    return problems


def _exit_events(desired, exported):
    wanted = [name for name in desired["exit"]["criteria"] if name not in STANDARD_EXIT_EVENTS]
    found = _custom_event_names(exported.get("exit_rules", {}).get("events"))
    if sorted(wanted) != sorted(found):
        return [f"exit events: desired {sorted(wanted)}, exported {sorted(found)}"]
    return []


def _control_splits(exported):
    return [
        f"control split present in step '{step.get('name')}' ({step['type']})"
        for step in exported.get("steps", [])
        if step.get("type") in CONTROL_STEP_TYPES
    ]


def _exported_filters(exported):
    audience = (exported.get("entry_rules") or {}).get("audience") or {}
    found = []
    for item in audience.get("AND", []):
        if "custom_attributes_filter" not in item:
            continue
        exported_filter = item["custom_attributes_filter"]
        mapped = {"attribute": exported_filter["custom_attribute_field_name"], "operator": exported_filter["comparison"]}
        if "value" in exported_filter:
            mapped["value"] = exported_filter["value"]
        found.append(mapped)
    return found


def _custom_event_names(block):
    if not block:
        return []
    return [
        item["performed_custom_event"]["custom_event_name"]
        for item in block.get("OR", [])
        if "performed_custom_event" in item
    ]


def _describe(item):
    operator = item["operator"]
    value = f" {item['value']}" if "value" in item else ""
    return f"{item['attribute']} {operator}{value}"


def main(argv):
    desired_path, exported_path = argv
    desired = json.loads(Path(desired_path).read_text(encoding="utf-8"))
    exported = json.loads(Path(exported_path).read_text(encoding="utf-8"))
    problems = compare(desired, exported)
    for problem in problems:
        print(problem)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
