"""Amazing Hub, Features/Loot: guests' reserves from softres.it, what is still to hand over, the item tooltip's lines."""

from __future__ import annotations

import base64
import json
import re
import zlib
from pathlib import Path

RAID_START = 1799190000 + 3600


def _export(entries, **meta) -> str:
    """What softres.it copies for Gargul: base64 of the zlib-compressed JSON."""
    text = json.dumps({"metadata": meta, "softreserves": entries, "hardreserves": []})
    return base64.b64encode(zlib.compress(text.encode())).decode()


def _three_of_one_raid() -> list[int]:
    listed = json.loads((Path(__file__).parents[2] / "shared/catalog/listed.json").read_text("utf-8"))
    ids = [int(i) for i in re.findall(r'"id": (\d+)', json.dumps(listed))]
    return sorted(i for i in (17064, 17068, 17075) if i in ids)


def test_guests_reserves_hand_over_and_tooltip():
    from test_toc_load import load

    items = _three_of_one_raid()
    assert len(items) == 3
    export = _export([
        {"name": "kim vale", "class": "Warrior", "note": "", "plusOnes": 0, "items": items},
        {"name": "Orra Finch", "class": "Rogue", "items": items[:1]},
        {"name": "Ann Smith", "class": "Mage", "items": items[1:2]},
        {"name": "Tam", "class": "Mage", "items": items[1:2]},
        {"name": "Gone Far-Otherrealm", "class": "Mage", "items": [str(items[0]), items[0]]},
    ], id="abc123", raidStartsAt=RAID_START)
    objects = _export([{"name": "Kim Vale", "class": "Warrior", "items": [{"id": items[0], "order": 1}]}], id="abc123")
    lua, errors = load("AmazingHub")
    assert errors == []
    here = Path(__file__).parent
    head = f"EXPORT, EXPORT_OBJECTS, RAID_START = '{export}', '{objects}', {RAID_START}\n"
    text = head + (here / "hub_frames.lua").read_text("utf-8") + "\n" + (here / "hub_loot_desk.lua").read_text("utf-8")
    assert lua.execute(text) == "ok"
