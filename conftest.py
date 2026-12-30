"""Lets `python -m pytest addon/tests companion/tests bot/tests` run from the repository root (CI)."""

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
for p in (ROOT / "companion", ROOT / "bot", ROOT / "bot" / "tests", ROOT / "addon" / "tests"):
    if str(p) not in sys.path:
        sys.path.insert(0, str(p))
