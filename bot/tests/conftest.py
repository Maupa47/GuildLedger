import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
for p in (ROOT / "bot", ROOT / "bot" / "tests", ROOT / "companion", ROOT / "companion" / "tests"):
    if str(p) not in sys.path:
        sys.path.insert(0, str(p))

import pytest  # noqa: E402

FIXTURES = ROOT / "companion" / "tests" / "fixtures"


@pytest.fixture
def fixtures() -> Path:
    return FIXTURES


@pytest.fixture
def archive():
    from guildledger_bot.archive.store import ChatArchive

    with ChatArchive(":memory:") as a:
        yield a
