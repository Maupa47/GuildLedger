"""Amazing Hub, Features/Wishes: wishlists (admin, 2026-12-26) and what of them is reserved (2026-12-29). Data and sync in
hub_wishes.lua; what a reserve does in hub_loot_reserves.lua. A wish that is not reserved is information only."""

from __future__ import annotations

import sys
from pathlib import Path

from test_hub import HUB, ROOT, _luajit, _run_lua

for _p in (ROOT / "companion", ROOT / "bot", ROOT / "bot" / "tests"):
    sys.path.insert(0, str(_p))
from officer_pc import hub_rows  # noqa: E402


def test_wishlists_and_their_sync():
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_wishes.lua"), HUB) == "ok"


def test_no_loot_file_reads_the_wishes():
    for f in (HUB / "Features/Loot").rglob("*.lua"):
        assert "AmazingHub.Wishes" not in f.read_text(encoding="utf-8"), f"{f.name}: a wish is information only"


def test_what_the_hub_saves_is_what_the_companion_reads():
    lua = _luajit().LuaRuntime(unpack_returned_tuples=True)
    lua.globals().ADDON = HUB.as_posix()
    lua.execute(Path(__file__).with_name("hub_wishes.lua").read_text(encoding="utf-8"))
    lists = {k: {"at": r.at, "w": list(r.w.values())} for k, r in lua.globals().AmazingHub.db.wishBook.lists.items()}
    rows = hub_rows({"wishBook": {"lists": lists}})["wish"]
    assert [(r["id"], r["rec"]) for r in rows] == [("ann brook", {"w": [-102, 101]})] and rows[0]["at"] > 1797000000 - 1
    lists["Ann Brook-Realm"]["r"] = [101, 1799000000]
    rows = hub_rows({"wishBook": {"lists": lists}})["wish"]
    assert rows[0]["rec"] == {"w": [-102, 101], "r": [101, 1799000000]}, "what is reserved goes along"
