"""Amazing Hub, Features/Wishes: wishlists (admin, 2026-12-26) and what of them is reserved (2026-12-29). Data and sync in
hub_wishes.lua; what a reserve does in hub_loot_reserves.lua. A wish that is not reserved is information only."""

from __future__ import annotations

import json
import sys
from pathlib import Path

from test_hub import HUB, ROOT, _luajit, _run_lua

for _p in (ROOT / "companion", ROOT / "bot", ROOT / "bot" / "tests"):
    sys.path.insert(0, str(_p))
from officer_pc import hub_rows  # noqa: E402


def test_wishlists_and_their_sync():
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_wishes.lua"), HUB) == "ok"


def test_the_wishlist_screen_searches_and_filters():
    _luajit()
    from test_hub_tour import _whole_hub_with

    assert _whole_hub_with("hub_wishpanel.lua") == "ok"


def test_guests_have_a_wishlist_and_the_loot_tab_shows_it():
    _luajit()
    from test_hub_tour import _whole_hub_with

    assert _whole_hub_with("hub_guest_wishes.lua") == "ok"


def test_no_loot_file_reads_the_wishes():
    for f in (HUB / "Features/Loot").rglob("*.lua"):
        assert "AmazingHub.Wishes" not in f.read_text(encoding="utf-8"), f"{f.name}: a wish is information only"


def test_the_hub_and_the_website_agree_on_who_can_wear_what():
    """Every known item and class, through the real WearRules.lua and the website's wear.py."""
    sys.path.insert(0, str(ROOT / "web"))
    from amazing_web import wear
    names = json.loads((ROOT / "shared/catalog/names.json").read_text("utf-8"))["names"]
    rows = [{k: i.get(k) or "" for k in ("name", "slot", "kind")}
            for i in json.loads((ROOT / "shared/catalog/items.json").read_text("utf-8"))["items"]]
    rows += [{"name": n if isinstance(n, str) else n[0], "slot": "", "kind": ""} for n in names.values()]
    rows = list({tuple(r.values()): r for r in rows}.values())
    lua = _luajit().LuaRuntime(unpack_returned_tuples=True)
    lua.execute("AmazingHub = { Wishes = { Raids = true } }")
    lua.execute((HUB / "Features/Wishes/WearRules.lua").read_text("utf-8"))
    w = lua.globals().AmazingHub.Wishes
    assert [(s[1], s[2]) for s in w.SLOTS.values()] == [s[:2] for s in wear.SLOTS]
    seen = set()
    for r in rows:
        facts = lua.table_from(r)
        assert w.SlotGroup(facts) == wear.slot_group(r), r
        seen.add(wear.slot_group(r))
        for cls in wear.WEARS:
            assert w.CanWear(cls, facts) == wear.can_wear(cls, r), (cls, r)
    assert seen == {s[0] for s in wear.SLOTS}
    helm = {"name": "Corrupted Helm of the Warden", "slot": "", "kind": ""}
    assert [c for c in wear.WEARS if wear.can_wear(c, helm)] == ["MAGE", "DRUID", "HUNTER"] and wear.slot_group(helm) == "head"


def test_what_the_hub_saves_is_what_the_companion_reads():
    lua = _luajit().LuaRuntime(unpack_returned_tuples=True)
    lua.globals().ADDON = HUB.as_posix()
    lua.execute(Path(__file__).with_name("hub_wishes.lua").read_text(encoding="utf-8"))
    lists = {k: {"at": r.at, "w": list(r.w.values())} for k, r in lua.globals().AmazingHub.db.wishBook.lists.items()}
    rows = hub_rows({"wishBook": {"lists": lists}})["wish"]
    assert [(r["id"], r["rec"]) for r in rows] == [("ann brook", {"w": [102, 101]})] and rows[0]["at"] > 1797000000 - 1
    lists["Ann Brook-Realm"]["r"] = [101, 1799000000]
    rows = hub_rows({"wishBook": {"lists": lists}})["wish"]
    assert rows[0]["rec"] == {"w": [102, 101], "r": [101, 1799000000]}, "what is reserved goes along"
