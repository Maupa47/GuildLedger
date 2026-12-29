"""Amazing Hub, Features/Loot: one loot system for the guild, the Loot window, the wishlist import.
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

import sys
from pathlib import Path

from test_hub import CHECKS, HUB, ROOT, _luajit, _run_lua


def test_wishlist_import_takes_the_bots_export_line():
    sys.path[:0] = [str(ROOT / "bot"), str(ROOT / "companion")]
    import sqlite3

    from guildledger_bot.collection.loot import wish_export
    db = sqlite3.connect(":memory:")
    db.row_factory = sqlite3.Row
    db.execute("CREATE TABLE wishes (guild TEXT, member TEXT, name TEXT, item_id INT, offspec INT, added_at INT)")
    for i, (item, os_) in enumerate([(19019, 0), (17076, 1), (19019, 0)]):
        db.execute("INSERT INTO wishes VALUES ('G', 'testa collector', 'Testa Collector', ?, ?, ?)", (item, os_, i))
    line = wish_export(db, "G", "Testa Collector")
    assert line == "GLW1:Testa Collector:19019,17076o,19019"

    lua = _luajit().LuaRuntime()
    lua.execute("""
        added, prints, later = {}, {}, {}
        local mine = { { itemId = 18832 } }
        AmazingHub = { UI = {}, Colors = {}, Print = function(_, m) prints[#prints + 1] = m end,
            Compat = { PlayerName = function() return "Testa Collector" end },
            Wishlist = {
                GetMyList = function() return mine end,
                ItemFacts = function(_, id) if id ~= 17076 or #later > 0 then return "Item " .. id, "|Hitem:" .. id .. "|h" end end,
                AddToWishlist = function(_, id, link, os) added[#added + 1] = id .. (os and "o" or "") .. "=" .. link
                    mine[#mine + 1] = { itemId = id } end } }
        C_Timer = { After = function(_, fn) later[#later + 1] = fn end }
    """)
    lua.execute((HUB / "Features/Loot/WishImport.lua").read_text("utf-8"))
    g = lua.globals()
    ok, msg = g.AmazingHub.WishImport.Import(line)
    assert ok is True and "1 new, 0 already" in msg and "rest follows" in msg  # 17076 not cached yet
    lua.execute("later[1]()")  # the game knows it now
    assert list(g.added.values()) == ["19019=|Hitem:19019|h", "17076o=|Hitem:17076|h"]
    ok, msg = g.AmazingHub.WishImport.Import("GLW1:Someone Else:19019")
    assert ok is False and "Someone Else" in msg
    ok, msg = g.AmazingHub.WishImport.Import("GLW1:Testa Collector:12x")
    assert ok is False and "damaged" in msg
    ok, msg = g.AmazingHub.WishImport.Import("GLW1:Testa-Collector:18832, 19019")  # hyphenated name, spaces
    assert ok is True and "0 new, 2 already" in msg


def test_one_loot_system_for_the_whole_guild():
    """Loot L1 (docs/dev/archive/loot-instructions.md): Features/Loot/LootPack.lua against the hub's real loot modules."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_loot.lua"), HUB) == "ok"


def test_loot_window_hides_what_is_not_the_guilds_rule(tmp_path):
    """Loot L2: the real Loot window with Features/Loot/LootPack.lua, on upstream's own client stub (the part of
    hub-checks/loot-window.lua before its checks), as a member and as an officer."""
    lj = _luajit()
    up = (CHECKS / "loot-window.lua").read_text(encoding="utf-8")
    cut = up.index("local function lootTab(UI)")
    script = tmp_path / "loot-ui.lua"
    script.write_text(up[:cut] + "\n" + Path(__file__).with_name("hub_loot_ui.lua").read_text(encoding="utf-8"),
                      encoding="utf-8")
    assert _run_lua(lj, script, HUB) == "ok"


def test_everything_that_drops_in_a_raid_is_kept_with_who_got_it():
    """Admin, 2026-12-15: green and better (hub_drops.lua): Features/Loot/RaidDrops.lua with the real DropSeen.lua, and
    the lines of the raid night's Loot page (NightLoot.lua)."""
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_drops.lua"), HUB) == "ok"


def test_loot_steps_through_the_real_functions():
    """Cleanup C4b, Loot: the loot pack's steps (one system, rule, pool and price; no lists; the floor), Roster's names
    and guests and Crafts' item card in the hub's loot functions, on the whole hub loaded in TOC order."""
    from test_hub_tour import _whole_hub_with

    assert _whole_hub_with("hub_loot_hooks.lua") == "ok"


def test_everybody_sees_the_rolls_and_the_calendar_starts_on_monday():
    """Admin, 2026-12-20 (hub_loot_live.lua): the raider's roll popup lists every answer live and stays open after the
    player's own; an item's card lists the times it was given out, each opening who rolled what; the month grid starts
    on Monday. On the whole hub loaded in TOC order."""
    from test_hub_tour import _whole_hub_with

    assert _whole_hub_with("hub_loot_live.lua") == "ok"


def test_the_highest_bid_wins_and_the_raids_chat_hears_it_at_once():
    """Admin, 2026-12-28 (hub_loot_bids.lua): bids from 60 and 40, a click that rolls with the game's own /roll or says
    the bid in raid chat, guests start with 60."""
    from test_hub_tour import _whole_hub_with

    assert _whole_hub_with("hub_loot_bids.lua") == "ok"


def test_a_raid_loot_leader_for_a_raid_without_an_officer():
    """Admin, 2026-12-28 (hub_loot_lead.lua): an officer names a member; their hub charges and pays, the others take it
    within limits, and an officer who comes online later gets what nobody confirmed, once."""
    from test_hub_tour import _whole_hub_with

    assert _whole_hub_with("hub_loot_lead.lua") == "ok"


def test_whoever_reserved_an_item_rolls_for_it_alone():
    """Admin, 2026-12-29 (hub_loot_reserves.lua): two reserves a raid; the first of them who presses overrides the bids, the
    time starts again, the highest roll among them pays the off-spec price. From 6 January 2027."""
    from test_hub_tour import _whole_hub_with

    assert _whole_hub_with("hub_loot_reserves.lua") == "ok"
