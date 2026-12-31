"""Amazing Hub, Features/Loot: guests' reserves from softres.it, what is still to hand over, the item tooltip's lines."""

from __future__ import annotations

import base64
import json
import re
import zlib
from pathlib import Path

RAID_START = 1799190000 + 3600

# Copied from softres.it on 2026-12-31: a WoW Forever test raid (Hyjal Summit) with two made-up characters.
REAL_GARGUL = (
    "eNqNks1OwzAQhF8l2nNE04r+5QZCXOBQgUBCTVRt4q1i6tjF6yBK1XdnU9oSRA8cs/PZnpnNFmoKqDAgpFvQClL4LN5ebjZJATE0"
    "3sigCmHNadbLeuyWwRNf6JD1PGqV9TqwthzQlsSQzqHavKLhpq51gDyGGj8eiMm/E8/IzwxuyEM6iKG95V4Lxe373VNpsotBacbC"
    "kLp2zPQXmefCVFopspAuZU4xlJ4wkFqg6P3xdDIejobJpWRZq7Pz1sFjQB/4ShTbGBODceWK1M+32CidV0/7OiSqdYGOWuFsw94Z"
    "wwv/HVEtnDWbk6EOUDor1vfAomE6IJLhUOy+IIm1BYu1yHCn6+gZDcmbpUEWDZRvZE1HD2AkVBwVWK4iDNG03UOg+vuSdp2D8WTQ"
    "H55w0SVIW77U2yH6Z4j+Lm+Zg5WsSRI18hjdaltWHUNVY4Pgv1v5t4l8J79HhV514ufd0vZb/gLyEeIt"
)
REAL_CSV = """Item Name,Item ID,From,Raider Name,Raider Class,Raider Spec,Raider Note,Extra Reserves,Date
Drape of the Black Thorn,278215,Bandalar,Kim Vale,Druid,Feral,"late, back at 9",0,2026-12-31 22:35:41
Grovewalker Treads,278211,Bandalar,Kim Vale,Druid,Feral,"late, back at 9",0,2026-12-31 22:35:41
Drape of the Black Thorn,278215,Bandalar,Öra Finch,Hunter,Marksmanship,,0,2026-12-31 22:36:19"""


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


def test_a_real_export_of_softres_it():
    from test_toc_load import load

    lua, errors = load("AmazingHub")
    assert errors == []
    lua.globals().EXPORTS = lua.table(gargul=REAL_GARGUL, csv=REAL_CSV)
    lua.execute("""
        IsInRaid = function() return false end
        local A = AmazingHub
        A.db = A.db or {}
        A.LootPack.Officer = function() return true end
        for kind, text in pairs(EXPORTS) do
            local _, found = A.SoftRes.Read(text)
            assert(found == kind, kind .. ": read as " .. tostring(found))
            local ok, why = A.GuestReserves.Import(text)
            assert(ok, kind .. ": " .. tostring(why))
            local s = A.GuestReserves.Sheet()
            local got = {}
            for _, g in ipairs(s.guests) do
                table.sort(g.items)
                got[#got + 1] = g.name .. "=" .. table.concat(g.items, "+") .. (g.over and " over" or "")
            end
            got = table.concat(got, ";")
            assert(got == "Kim Vale=278211+278215;Öra Finch=278215", kind .. ": " .. got)
            assert(s.till == s.at + A.GuestReserves.KEEP, kind .. ": no start in the export")
            A.GuestReserves.Clear()
        end
    """)
