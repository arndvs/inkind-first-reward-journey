import subprocess
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))

BUNDLE_TOOL = Path(__file__).resolve().parent.parent / "tools" / "braze_bundle.py"


@pytest.fixture(scope="session")
def bundle(tmp_path_factory):
    """The Braze bundle, built once per test run into a temporary folder, never into liquid/build/."""
    out = tmp_path_factory.mktemp("braze") / "braze-bundle"
    subprocess.run([sys.executable, str(BUNDLE_TOOL), "--out", str(out)], check=True, capture_output=True)
    return out
