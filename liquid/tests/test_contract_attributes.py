"""Every custom attribute the Liquid reads must be listed in 01-data-contract.md.

The Rails contract test (rails/test/contract/braze_contract_test.rb) checks what Rails sends. This is the
other side: a block that starts reading an attribute nobody owns or sends would render as blank in Braze.
"""
import re

from harness import LIQUID_DIR

ROOT = LIQUID_DIR.parent
CONTRACT = ROOT / "01-data-contract.md"
SOURCES = [*sorted((LIQUID_DIR / "blocks").glob("*/*.liquid")),
           *sorted((LIQUID_DIR / "messages").glob("*.liquid")),
           ROOT / "03-message.liquid"]

READ = re.compile(r"custom_attribute\.\$\{(\w+)\}")
# A row of the contract's field table: | `name` | Custom attribute (...) | owner | use |
CONTRACT_ROW = re.compile(r"^\|\s*`(\w+)`\s*\|\s*Custom attribute\b", re.MULTILINE)


def read_by_liquid():
    reads = {}
    for path in SOURCES:
        for name in READ.findall(path.read_text(encoding="utf-8")):
            reads.setdefault(name, []).append(path.relative_to(ROOT).as_posix())
    return reads


def documented():
    return set(CONTRACT_ROW.findall(CONTRACT.read_text(encoding="utf-8")))


def test_the_contract_lists_custom_attributes():
    # Guards the parser: if the table's wording changes, the next test would pass on nothing.
    assert {"first_reward_amount", "saved_restaurants"} <= documented()


def test_liquid_reads_attributes():
    assert read_by_liquid(), "no custom_attribute reads found; check SOURCES and READ"


def test_every_attribute_the_liquid_reads_is_in_the_contract():
    missing = {name: files for name, files in read_by_liquid().items() if name not in documented()}
    assert not missing, "read by Liquid but not in 01-data-contract.md: " + "; ".join(
        f"{name} (in {', '.join(sorted(set(files)))})" for name, files in sorted(missing.items()))
