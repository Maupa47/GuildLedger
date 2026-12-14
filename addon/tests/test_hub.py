"""Amazing Hub (addon/AmazingHub, our own code since cleanup C2, based on GuildOS 1.40.0): guard, defaults,
upstream checks. How it differs from GuildOS: docs/dev/archive/HUB_PATCHES.md."""

from __future__ import annotations

import glob
import os
import re
import subprocess
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
HUB = ROOT / "addon" / "AmazingHub"
CHECKS = Path(__file__).resolve().parent / "hub-checks"  # GuildOS's own checks and fixtures, never packed

# GuildOS's own checks (addon/tests/hub-checks) that fail on purpose in the hub, and why. Anything else failing is a
# regression. (Baseline at the pinned commit: compat-core and retail-stats fail there too.)
EXPECTED_FAIL = {
    "groups-panel.lua": "whispers open the hub's own whisper box, not the chat box (0.9.2, /ginvite taint)",
    "settings-panel.lua": "the Getting started button starts the guided tour instead of the old intro (0.9.2)",
    "client-detection.lua": "web is off until tested",
    "launch-flags.lua": "founding is off until tested",
    "dashboard-countdown.lua": "recruitment card hidden (module off)",
    "dashboard-recruit.lua": "recruitment module off by default",
    "startup-isolation.lua": "recruitment module off: its officer stage never starts",
    "guild-chat.lua": "GuildLedger keeps the guild chat",
    "secret-values.lua": "stops at GuildChat:Initialize (off); passes with it on",
    "window-shell.lua": "slash commands renamed to /amazing, /amazinghub",
    "no-brutus.lua": "needs `git ls-files` of the folder (fails until committed)",
    "compat-core.lua": "fails upstream too (needs a luajit CLI)",
    "retail-stats.lua": "fails upstream too",
    # 1.40.0 (HUB_AUDIT section 10)
    "alt-sync.lua": "our own versions decide who is a legacy alt client (LEGACY_ALT_MAX 0.6.99)",
    "dashboard-layout.lua": "recruitment card hidden (module off)",
    "roster-table.lua": "Trials is off (it belongs to recruitment)",
    "lfg-board.lua": "group lines in guild chat start off (decision 7)",
    "addon-reminder.lua": "whisper to a non-member is blocked",
    "site-night.lua": "whisper to a non-member is blocked",
    "whisper-not-found.lua": "whisper to a non-member is blocked",
    "whisper-queue.lua": "whisper to a non-member is blocked",
    # 0.9.0 (admin, 2026-12-04)
    "crafts-tab.lua": "craft orders have no materials step and no trade (docs/dev/archive/HUB_PATCHES.md section 12)",
    "roster-columns.lua": "rank is a default column of the member list (section 13)",
}

# Checks of the tools that act for the player (decision 7): hidden in the CurseForge pack, shown with the
# AmazingHubDev addon. Each must fail without it (the gate holds) and pass with it (the tool still works).
DEV_ONLY = {"discipline.lua", "groups-panel.lua", "groups.lua", "guild-bank-panel.lua", "guild-bank.lua",
            "mod-alerts-ui.lua", "mod-alerts.lua", "mod-away.lua", "mod-flood.lua", "newcomer.lua"}


def _luajit():
    return pytest.importorskip("lupa.luajit21")


def _run_lua(lj, path: Path, addon: Path, dev: bool = False) -> str:
    L = lj.LuaRuntime(unpack_returned_tuples=True)
    if dev:
        L.execute("AmazingHubDevFeatures = true")  # what addon/AmazingHubDev sets
    L.execute('os.exit = function(c) error("__EXIT__" .. tostring(c), 0) end; io.write = function() end;'
              ' print = function() end; io.stderr = { write = function() end }')
    L.globals().ADDON = str(addon).replace("\\", "/")
    try:
        L.execute(f"dofile([[{path.as_posix()}]])")
        return "ok"
    except Exception as e:  # lupa.LuaError
        msg = str(e)
        return "ok" if ("__EXIT__0" in msg or "__EXIT__true" in msg) else msg.splitlines()[0][:200]


def test_outbound_guard():
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_guard.lua"), HUB) == "ok"


def test_ledger_tab():
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_ledger.lua"), HUB) == "ok"


def test_settings_sections_and_world_map():
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_settings.lua"), HUB) == "ok"


def test_messages_of_removed_features_are_dropped():
    """Cleanup C3 step 3 item 4: a message of a removed feature, sent by a client of the last release, is dropped
    without an error, nothing saved and nothing sent back (hub_removed.lua; C3 step 3b: the founding; 3c: the
    alliance, its four sync kinds and its mesh prefix; 3d: the recruiting network, its four CommSystem codes and
    its two mesh prefixes; 3e: the hub's own guild map, its CommSystem code MP; 3f: the presence mesh, whose
    prefixes no file names any more and the hub's addon-message listeners drop)."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_removed.lua"), HUB) == "ok"


def test_guild_chat_feed_groups_lines():
    """The guild chat feed's grouping, copied from the removed AllianceChat into Features/Guild/CommunityPanel.lua (C3 step 3c),
    holds the four cases of its old self-test (hub_chatfeed.lua)."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_chatfeed.lua"), HUB) == "ok"


def test_ledger_tab_is_built_in():
    toc = (HUB / "AmazingHub.toc").read_text("utf-8")
    assert toc.rstrip().endswith(
        "Features\\Pack\\PackMigrate.lua\nFeatures\\Pack\\PackTweaks.lua\nFeatures\\Pack\\TableSort.lua\nFeatures\\Roster\\ChatTag.lua\nFeatures\\Loot\\WishImport.lua\nFeatures\\Ledger\\LedgerPanel.lua\nFeatures\\Pack\\SettingsPlus.lua\nFeatures\\Pack\\Windows.lua\nFeatures\\Pack\\Links.lua\nFeatures\\Search\\ClearBox.lua\nFeatures\\Crafts\\Materials.lua\nFeatures\\Roster\\Joined.lua\nFeatures\\Search\\SearchBox.lua\nFeatures\\Crafts\\OrderWhisper.lua\nFeatures\\Pack\\WhisperBox.lua\nFeatures\\Now\\NowWidgets.lua\nUI\\Style\\StyleProbe.lua\nUI\\Style\\StyleForever.lua\nUI\\Style\\StyleKit.lua\nUI\\Style\\StyleWire.lua\nFeatures\\Compat\\CompatGuard.lua\nFeatures\\Compat\\CompatLadder.lua\nFeatures\\Compat\\CompatLauncher.lua\nFeatures\\Now\\ServerClock.lua\nFeatures\\Raids\\OrgSolver.lua\nFeatures\\Raids\\Org.lua\nFeatures\\Raids\\OrgPool.lua\nFeatures\\Raids\\OrgPlan.lua\nFeatures\\Raids\\OrgPlanning.lua\nFeatures\\Raids\\OrgDraft.lua\nFeatures\\Raids\\OrgWeek.lua\nFeatures\\Raids\\OrgNight.lua\nFeatures\\Raids\\OrgPanel.lua\nFeatures\\Loot\\LootPack.lua\nFeatures\\Loot\\LootScreens.lua\nFeatures\\Loot\\LootAlts.lua\nFeatures\\Tour\\Tour.lua\nFeatures\\Roster\\Guest.lua\nData\\ItemCatalog.lua\nFeatures\\Crafts\\ItemCatalog.lua\nData\\RecipeLearn.lua\nFeatures\\Crafts\\RecipeSkill.lua\nFeatures\\Crafts\\TrainerSeen.lua\nFeatures\\Crafts\\DropSeen.lua\nData\\ItemSources.lua\nFeatures\\Crafts\\ItemDB.lua\nFeatures\\Crafts\\ItemCard.lua\nFeatures\\Crafts\\DropShare.lua\nFeatures\\Raids\\RaidFixes.lua\nFeatures\\Roster\\Names.lua\nFeatures\\Raids\\RaidNews.lua")


def test_luacheck_lints_exactly_our_own_hub_files():
    """.luacheckrc lists our own hub files one by one (HUB_OURS; they share Features/ and UI/ with upstream's files).
    The list is the TOC's "our own files" part (its Lua files but the generated Data\\ ones, in load order), so a new
    file of ours is linted too."""
    toc = (HUB / "AmazingHub.toc").read_text("utf-8").split("# Amazing Forever Guild Pack (our own files)\n", 1)[1]
    ours = [line[:-4].replace("\\", "/") for line in toc.splitlines()
            if line.endswith(".lua") and not line.startswith("Data\\")]
    rc = (ROOT / ".luacheckrc").read_text("utf-8")
    listed = re.findall(r'"([A-Za-z/]+)"', re.search(r"local HUB_OURS = \{(.*?)\}", rc, re.S).group(1))
    assert len(ours) >= 48 and listed == ours
    assert '"addon/AmazingHub/" .. name .. ".lua"' in rc


def test_no_upstream_names_left():
    """In game nothing says GuildOS or Chehul (admin's decision 2026-11-14). The MIT notice stays in LICENSE
    and the TOC's X-Upstream line (neither is shown in game) and in THIRD_PARTY.md. The names are the retired
    script's OLD_NAMES (docs/dev/archive/HUB_PATCHES.md part B), the two-colour logo included."""
    old = re.compile(r"guild[ -]?os|guild\|r \|c[0-9a-f]{8}os\|r|chehul|danielcosta|amazing\.me|(?<![\w/])/gos\b", re.I)
    hits = []
    for f in HUB.rglob("*"):
        if not f.is_file() or f.name == "LICENSE" or f.suffix.lower() in {".tga", ".ttf", ".blp", ".png", ".ogg"}:
            continue
        for n, line in enumerate(f.read_text("utf-8", errors="replace").splitlines(), 1):
            if old.search(line) and not line.startswith("## X-Upstream:"):
                hits.append(f"{f.relative_to(HUB)}:{n}")
    assert hits == []


def test_upstream_checks(monkeypatch):
    lj = _luajit()
    monkeypatch.chdir(CHECKS.parent)  # short chunk names (hub-checks/x.lua:12) in what a check says
    failed, passed = {}, 0
    for f in sorted(glob.glob("hub-checks/*.lua")):
        src = open(f, "rb").read().replace(b"hub-checks", b"")  # the folder's name is not a sign of a check
        if b"checks" not in src and b"check(" not in src:
            continue
        name = os.path.basename(f)
        res = _run_lua(lj, Path(f), HUB)
        if name in DEV_ONLY:
            assert res != "ok", f"{name} passes without the developer addon: its gate is gone"
            res = _run_lua(lj, Path(f), HUB, dev=True)
        if res == "ok":
            passed += 1
        else:
            failed[name] = res
    unexpected = {k: v for k, v in failed.items() if k not in EXPECTED_FAIL}
    assert not unexpected, f"new failures in GuildOS's checks: {unexpected}"
    assert passed >= 100, f"only {passed} upstream checks passed"


# The chat guard's file-local shadows (docs/dev/archive/HUB_PATCHES.md part D). Since cleanup C2 nothing writes
# them in: these tests are the only thing that keeps the promise "nothing leaves the guild".
CHAT_GLOBALS = re.compile(
    r"(?<![.\w:\"])(SendChatMessage|JoinChannelByName|JoinTemporaryChannel|ChatFrame_OpenChat|ChatFrame_SendTell)(?!\w)")
SHADOW_LINES = {
    "SendChatMessage": "local SendChatMessage = function(...) return AmazingHub.Compat.GuardedChat(...) end",
    "JoinChannelByName": "local JoinChannelByName = nil",
    "JoinTemporaryChannel": "local JoinTemporaryChannel = nil",
    "ChatFrame_OpenChat": "local ChatFrame_OpenChat = function(...) local f = AmazingHub.PackWhisperOpenChat; if f then return f(...) end end",
    "ChatFrame_SendTell": "local ChatFrame_SendTell = function(...) local f = AmazingHub.PackWhisperSendTell; if f then return f(...) end end",
}


def _code(path: Path) -> str:
    return "\n".join(l for l in path.read_text("utf-8").split("\n") if not l.lstrip().startswith("--"))


def test_every_direct_chat_call_is_shadowed():
    """A hub file that names one of the five chat functions carries its exact guard line in its first five lines
    (Core/Compat.lua holds the guard itself)."""
    guarded = 0
    for f in HUB.rglob("*.lua"):
        rel = f.relative_to(HUB).as_posix()
        if rel == "Core/Compat.lua":
            continue
        names = {m.group(1) for m in CHAT_GLOBALS.finditer(_code(f))}
        head = [l.rstrip("\r") for l in f.read_text("utf-8").split("\n", 6)[:5]]
        for n in names:
            assert SHADOW_LINES[n] in head, f"{rel} calls {n} without the guard"
        guarded += bool(names)
    assert guarded >= 10, f"only {guarded} files guarded: the scan no longer finds the calls"


def test_raw_addon_sends_only_in_guarded_places():
    allowed = {"Core/Compat.lua", "Libs/ChatThrottleLib.lua",
               "Libs/LibSerialize.lua", "Core/Probe.lua"}
    for f in HUB.rglob("*.lua"):
        rel = f.relative_to(HUB).as_posix()
        if rel in allowed:
            continue
        code = _code(f)
        assert "C_ChatInfo.SendAddonMessage" not in code and "SendCommMessage" not in code, rel


def test_defaults_and_names():
    core = (HUB / "Core" / "Core.lua").read_text("utf-8")
    assert "local OFF_UNTIL_TESTED = { alliance = true, recruitment = true, web = true, founding = true }" in core
    for k in ("consumableChecker", "recruitment"):
        assert re.search(rf"\n\s+{k} = false,", core), k
    assert re.search(r"\n\s+lootMaster = true,", core), "Loot Master on since 0.9.0 (loot-instructions L1)"
    toc = (HUB / "AmazingHub.toc").read_text("utf-8")
    assert "## Interface: 16001\n" in toc and "## SavedVariables: AmazingHubDB\n" in toc
    assert "## OptionalDeps: GuildLedger, AmazingHubDev\n" in toc
    # the whole header as the retired script wrote it (docs/dev/archive/HUB_PATCHES.md part E); only Version moves
    head = [line for line in toc.split("\n\n", 1)[0].splitlines() if not line.startswith("## Version:")]
    assert head == [
        "## Interface: 16001",
        "## Title: |cffFFD700Amazing Hub|r |cff888888(Amazing Forever Guild Pack)|r",
        "## Notes: Guild window for the Amazing guild: roster, professions and recipes, calendar, guild members on the map.",
        "## Author: Maupa",
        "## SavedVariables: AmazingHubDB",
        "## DefaultState: enabled",
        "## IconTexture: Interface\\AddOns\\AmazingHub\\Media\\minimap-logo",
        "## AddonCompartmentFunc: AmazingHub_OnAddonCompartmentClick",
        "## OptionalDeps: GuildLedger, AmazingHubDev",
        "## X-License: MIT",
        "## X-Category: Guild",
        "## X-Upstream: GuildOS 1.40.0 (1f9fa9d) https://github.com/danielcosta42/GuildOS",
    ]
    cmds = (HUB / "Core" / "Commands.lua").read_text("utf-8")
    assert 'SLASH_AMAZINGHUB1 = "/amazing"' in cmds and 'SLASH_AMAZINGHUB2 = "/amazinghub"' in cmds
    # every file the TOC loads exists
    for line in toc.splitlines():
        if line and not line.startswith("#"):
            assert (HUB / line.replace("\\", "/")).is_file(), line


def test_one_version_for_the_whole_pack():
    """The pack has one version number, written in four places (docs/addon/CURSEFORGE.md "Publish a new version")."""
    def meta(path: Path) -> str:
        return re.search(r"^## Version:\s*(\S+)\s*$", path.read_text("utf-8"), re.M).group(1)

    def lua(path: Path, rx: str) -> str:
        return re.search(rx, path.read_text("utf-8"), re.M).group(1)

    gl = ROOT / "addon" / "GuildLedger"
    found = {
        "AmazingHub.toc": meta(HUB / "AmazingHub.toc"),
        "AmazingHub Core/Config.lua": lua(HUB / "Core" / "Config.lua", r'^AmazingHub\.VERSION\s*=\s*"([^"]+)"'),
        "GuildLedger.toc": meta(gl / "GuildLedger.toc"),
        "GuildLedger Store.lua": lua(gl / "Store.lua", r'^S\.VERSION\s*=\s*"([^"]+)"'),
    }
    assert len(set(found.values())) == 1, found
    assert re.fullmatch(r"\d+\.\d+\.\d+", found["AmazingHub.toc"]), found


def test_classic_style_is_the_default():
    style = (HUB / "Core" / "Style.lua").read_text("utf-8")
    assert 'Style.DEFAULT = "forever"' in style and 'Style.ORDER = { "forever", "amazinghub" }' in style
    assert 'name = "Classic"' in style and 'name = "Modern"' in style
    assert 'Style.ALIASES = { classic = "forever", modern = "amazinghub" }' in style


def test_table_sort_flips_and_keeps_the_table_order_until_a_heading_is_clicked():
    lj = _luajit()
    lua = lj.LuaRuntime()
    lua.execute("""
        local settings = {}
        AmazingHub = { GetSetting = function(_, k) return settings[k] end, SetSetting = function(_, k, v) settings[k] = v end }
        function CreateFrame()
            return { SetAllPoints = function() end, SetScript = function(self, _, fn) self.click = fn end }
        end
    """)
    lua.execute((HUB / "Features/Pack/TableSort.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local T = AmazingHub.TableSort
        local function names(l) local o = {} for i, r in ipairs(l) do o[i] = r.name end return table.concat(o, ",") end
        local function rows() return { { name = "Cora", current = 5 }, { name = "alia", current = 50 },
            { name = "Bram" }, { name = "Dax", current = 50 } } end
        local res = {}
        res[#res + 1] = names(T.Apply("dkp", rows(), T.POINTS))           -- nothing chosen: as given
        local fs = { text = "", GetParent = function() return {} end, SetText = function(self, t) self.text = t end }
        local redraws = 0
        T.Header(fs, "dkp", "current", "CURRENT", function() redraws = redraws + 1 end, true)
        fs.amzSortButton.click()
        res[#res + 1] = names(T.Apply("dkp", rows(), T.POINTS))           -- largest first, empty last, ties stable
        fs.amzSortButton.click()
        res[#res + 1] = names(T.Apply("dkp", rows(), T.POINTS))           -- flipped
        T.Toggle("dkp", "name")
        res[#res + 1] = names(T.Apply("dkp", rows(), T.POINTS))           -- text, case-insensitive
        T.Header(fs, "dkp", "name", "MEMBER", function() end)
        res[#res + 1] = tostring(redraws) .. "|" .. fs.text
        return table.concat(res, " ; ")
    end)()""")
    assert out.split(" ; ") == [
        "Cora,alia,Bram,Dax",
        "alia,Dax,Cora,Bram",
        "Cora,alia,Dax,Bram",
        "alia,Bram,Cora,Dax",
        "2|MEMBER |TInterface\\BUTTONS\\Arrow-Up-Up:12:12|t",
    ]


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


def test_own_chat_tag_replaces_the_alt_tag_for_everyone_who_reads_it():
    lua = _luajit().LuaRuntime()
    lua.execute("""
        local settings = {}
        sent = 0
        AmazingHub = { UI = {}, Colors = {},
            GetSetting = function(_, k) return settings[k] end, SetSetting = function(_, k, v) settings[k] = v end,
            GetPlayerKey = function(_, n) return n end,
            Compat = { PlayerName = function() return "Testa Collector" end },
            CommSystem = { BroadcastMyData = function(_, force) if force then sent = sent + 1 end end },
            db = { members = { ["Sha Rer"] = { chatTag = "|cffff0000Da|Hitem:1|h(mti)|h", chatTagOff = false },
                               ["Old Hub"] = { name = "Old Hub" },
                               ["Quiet One"] = { chatTag = "Q", chatTagOff = true } } } }
    """)
    lua.execute((HUB / "Features/Roster/ChatTag.lua").read_text("utf-8"))
    lua.execute((HUB / "Features/Roster/ChatTweaks.lua").read_text("utf-8"))
    T = lua.globals().AmazingHub.ChatTag
    assert T.Clean("  [Floy]  ") == "Floy"
    assert T.Clean("ÄÖÜäöüßéèàçñ€abcdef") == "ÄÖÜäöüßéèàçñ€abc"  # 16 characters, no cut inside a letter
    assert T.Clean("|cffff0000Da|Hitem:1|h(mti)|h") == "cffff0000Da Hite"  # 16 characters
    assert T.For("Testa Collector") is None  # nothing chosen: the usual alt tag
    assert T.Set("Floy", False) is True and lua.eval("sent") == 1
    assert T.Set("Floy", False) is False and lua.eval("sent") == 1  # unchanged: nothing sent
    assert T.For("Testa Collector") == "Floy"
    assert "|" not in T.For("Sha Rer")
    assert T.For("Old Hub") is None and T.For("Quiet One") is False and T.For("Nobody") is None
    out = lua.eval("""(function()
        local CT = AmazingHub.ChatTweaks
        local long = { level = true, altTag = true }
        local short = { level = true, altTag = true, altShort = true }
        local alt = { level = 11, altTag = "alt of Floyd Mainchar", shortTag = "[Floyd Mainchar]" }
        local function with(own) local i = {} for k, v in pairs(alt) do i[k] = v end i.own = own return i end
        return table.concat({ CT:_BuildPrefix(with("Floy"), long), CT:_BuildPrefix(with("Floy"), short),
            CT:_BuildPrefix(with(false), long), CT:_BuildPrefix(with(nil), long),
            CT:_BuildPrefix(with("Floy"), { level = true, altTag = false }) }, " ; ")
    end)()""")
    assert out.split(" ; ") == [
        "[11] |cff888888(Floy)|r", "[11] |cff888888[Floy]|r", "[11]",
        "[11] |cff888888(alt of Floyd Mainchar)|r", "[11]",
    ]


def test_rank_arrows_only_below_your_own_rank():
    lua = _luajit().LuaRuntime()
    lua.execute("""
        AmazingHub = { db = {}, L = setmetatable({}, { __index = function(_, k) return k end }) }
        myRank = 2
        function GetGuildInfo() return "G", "Officer", myRank end
        function GuildControlGetNumRanks() return 6 end
    """)
    lua.execute((HUB / "Features/Leadership/GuildManager.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local GM, o = AmazingHub.GuildManager, {}
        for r = 0, 5 do o[#o + 1] = r .. (GM:MayPromote(r) and "P" or "") .. (GM:MayDemote(r) and "D" or "") end
        myRank = nil
        o[#o + 1] = tostring(GM:MayPromote(4)) .. tostring(GM:MayDemote(4))
        return table.concat(o, " ")
    end)()""")
    # rank 2 (you) may move 3 down, 4 and 5 up; 3 cannot go up to your rank; 5 is the lowest: no demote
    assert out == "0 1 2 3D 4PD 5P falsefalse"


def test_saved_data_without_realm_is_copied_to_the_realm_key_once():
    """0.6 saved under "<guild>-" since Forever's 21/11 patch; 0.7 opens "<guild>-<realm>" (HUB_AUDIT 10.5)."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        AmazingHub = {}
        function time() return 1790000000 end
        AmazingHubDB = {
          ["Amazing-"] = { settings = { uiScale = 1.1, newOnly = true },
            members = { ["Testa Wanderer"] = { level = 25, note = "new" }, ["Neu Ling"] = { level = 3 } },
            lootHistory = { { item = 1, who = "Testa Wanderer", t = 5 }, { item = 2, who = "Neu Ling", t = 9 } } },
          ["Amazing-Realm"] = { settings = { uiScale = 1.0, oldOnly = true },
            members = { ["Testa Wanderer-Realm"] = { level = 20, class = "MAGE" } },
            lootHistory = { { t = 5, who = "Testa Wanderer", item = 1 } } },
          ["Other-"] = { settings = { uiScale = 0.9 } },
        }
    """)
    lua.execute((HUB / "Features/Pack/PackMigrate.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local M, db = AmazingHub.PackMigrate, AmazingHubDB
        local r = { M:MergeRealmless("Amazing-Realm", "Realm") }
        local g = db["Amazing-Realm"]
        local w = g.members["Testa Wanderer-Realm"]
        r[#r + 1] = table.concat({ g.settings.uiScale, tostring(g.settings.oldOnly), tostring(g.settings.newOnly) }, ",")
        r[#r + 1] = table.concat({ w.level, w.class, w.note, tostring(g.members["Neu Ling-Realm"] ~= nil),
            tostring(g.members["Testa Wanderer"] == nil) }, ",")
        r[#r + 1] = tostring(#g.lootHistory) .. "," .. g.lootHistory[2].item
        r[#r + 1] = tostring(db["Amazing-"] ~= nil) .. "," .. tostring(db._packRealmMerged["Amazing-"])
        g.settings.uiScale = 1.2
        r[#r + 1] = M:MergeRealmless("Amazing-Realm", "Realm") .. "," .. g.settings.uiScale
        r[#r + 1] = M:MergeRealmless("Other-Realm", "Realm") .. "," .. db["Other-Realm"].settings.uiScale
        r[#r + 1] = M:MergeRealmless("Amazing-", "") .. "," .. M:MergeRealmless("Nobody-Realm", "Realm")
        return table.concat(r, " ; ")
    end)()""")
    assert out.split(" ; ") == [
        "merged",
        "1.1,true,true",            # both have it: the realmless (newer) value wins; nothing is lost
        "25,MAGE,new,true,true",    # member keys get the realm; fields merge
        "2,2",                      # the list gets only the entry it lacked (same entry, other key order)
        "true,1790000000",          # nothing deleted; done once
        "done before,1.2",          # a second login changes nothing
        "copied,0.9",               # no realm key yet: a copy
        "none,none",                # no realm known; nothing saved without the realm
    ]


def test_developer_addon_is_linked_locally_but_never_packed():
    dev = ROOT / "addon" / "AmazingHubDev"
    assert (dev / "AmazingHubDev.toc").is_file() and "AmazingHubDevFeatures = true" in (dev / "Dev.lua").read_text("utf-8")
    pack = (ROOT / "tools" / "package-collector.ps1").read_text("utf-8")
    assert "AmazingHubDev" not in pack and 'Join-Path $root "addon\\AmazingHub")' in pack
    assert "Get-ChildItem -Path $repoAddons -Directory" in (ROOT / "tools" / "install.ps1").read_text("utf-8")
    gated = [f for f in HUB.rglob("*.lua") if "AmazingHubDevFeatures" in f.read_text("utf-8")]
    assert len(gated) >= 12, [g.name for g in gated]


def test_item_catalogue_reaches_the_wishlist_on_forever_only():
    data = (HUB / "Data" / "ItemCatalog.lua").read_text("utf-8")
    for game, want in (("FOREVER", True), ("RETAIL", False)):
        lua = _luajit().LuaRuntime()
        lua.execute(f'AmazingHub = {{ Wishlist = {{ catalog = {{ [19019] = {{ name = "from the journal" }} }} }},'
                    f' Client = {{ game = "{game}" }} }}')
        lua.execute(data)
        lua.execute((HUB / "Features/Crafts/ItemCatalog.lua").read_text("utf-8"))
        g = lua.globals()
        assert g.AmazingHubItemCatalog is None
        n = g.AmazingHub.Wishlist.catalogCount
        assert (n is not None and n > 4000) is want, (game, n)
        assert g.AmazingHub.Wishlist.catalog[19019].name == "from the journal"  # never overwritten


def test_whispers_reach_guild_members_by_their_whisper_name_only():
    """U3 (2026-11-24): every whisper was dropped, because Forever whispers "First-Surname" for "First Surname"."""
    src = (HUB / "Core" / "Compat.lua").read_text("utf-8")
    start = src.index("local GUILD_ONLY")
    end = src.index("-- Stands in for the global SendChatMessage")
    lua = _luajit().LuaRuntime()
    lua.execute("""
        Compat = { IsSecret = function() return false end }
        AmazingHub = { IsGuildmate = function() return false end,
                       GetPlayerKey = function(_, n) return n .. "-Realm" end }
        ROSTER = { "Floyd Mainchar", "Neu", "Other-Elsewhere" }
        function GetTime() return 100 end
        function GetRealmName() return "Realm" end
        function GetNumGuildMembers() return #ROSTER end
        function GetGuildRosterInfo(i) return ROSTER[i] end
    """)
    lua.execute(src[start:end])
    ok = lua.eval("function(n) return Compat.AllowedOutbound('WHISPER', n) end")
    for name in ("Floyd-Mainchar", "Floyd Mainchar", "floyd-mainchar", "Neu", "Neu-Realm", "Other-Elsewhere",
                 "Floyd Mainchar-Realm"):
        assert ok(name) is True, name
    for name in ("Floyd", "Mainchar", "Stranger", "Neu-Elsewhere", "", None):
        assert ok(name) is False, name
    assert lua.eval("Compat.AllowedOutbound('SAY', 'Neu')") is False
    assert lua.eval("Compat.AllowedOutbound('GUILD')") is True



def test_alt_question_is_asked_once_and_remembered():
    """H8 (PLAN_COMMUNITY W18): upstream's fix, checked across logins: Not now and Link both stop the question."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_alts.lua"), HUB) == "ok"


def _frame_lua():
    return """
        local function frame(shown)
            local f = { shown = shown, raised = 0, top = false, hooks = {} }
            function f:SetToplevel(v) self.top = v end
            function f:Raise() self.raised = self.raised + 1 end
            function f:IsShown() return self.shown end
            function f:Show() self.shown = true; for _, h in ipairs(self.hooks) do h(self) end end
            function f:Hide() self.shown = false end
            function f:SetShown(v) if v then self:Show() else self:Hide() end end
            function f:HookScript(_, h) self.hooks[#self.hooks + 1] = h end
            return f
        end
        NEW_FRAME = frame
    """


def test_hub_windows_come_to_the_front_and_reopen_whole():
    """H1 (W11) and H5 (W15): Features/Pack/Windows.lua."""
    lua = _luajit().LuaRuntime()
    lua.execute(_frame_lua())
    lua.execute("""
        clicks, timers = nil, {}
        function CreateFrame() return { SetScript = function(_, _, fn) clicks = fn end } end
        AmazingHub = { db = { settings = { window = { collapsed = true } } },
            Compat = { RegisterEvent = function() end, After = function(_, fn) timers[#timers + 1] = fn end } }
        main = NEW_FRAME(false); main.band = "bar"; main.folds = 0
        function main:ToggleCollapsed() self.folds = self.folds + 1; AmazingHub.db.settings.window.collapsed = nil end
        AmazingHub.UI = {
            StylePopup = function(_, f) f.styled = true; return f end,
            GetMainWindow = function() AmazingHub.RosterFrame = main; return main end,
            ToggleMain = function(self) local f = self:GetMainWindow(); f:SetShown(not f:IsShown()) end,
        }
    """)
    lua.execute((HUB / "Features/Pack/Windows.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local UI, r = AmazingHub.UI, {}
        local p = NEW_FRAME(true)
        UI:StylePopup(p)
        r[#r + 1] = tostring(p.styled and p.top and p.raised == 1)      -- a styled popup: top-level, in front
        p:Hide(); p:Show()
        r[#r + 1] = tostring(p.raised == 2)                              -- in front again when shown
        UI:ToggleMain()
        r[#r + 1] = tostring(main.shown and main.folds == 1 and main.top) -- closed folded: opens whole
        UI:ToggleMain(); main.band = "full"; UI:ToggleMain()
        r[#r + 1] = tostring(main.folds == 1)                            -- not folded: left as it is
        AmazingHubWishlistFrame = NEW_FRAME(true)                        -- made later by a click
        clicks(); for _, fn in ipairs(timers) do fn() end
        r[#r + 1] = tostring(AmazingHubWishlistFrame.top and AmazingHubWishlistFrame.raised == 1)
        clicks(); for _, fn in ipairs(timers) do fn() end
        r[#r + 1] = tostring(AmazingHubWishlistFrame.raised == 1)        -- hooked once only
        return table.concat(r, ",")
    end)()""")
    assert out == "true,true,true,true,true,true"


def test_chat_annotation_defaults_apply_once():
    """H6 (W16): annotate on, class icon off, level on, alt tag on, once; the player's later choice stays."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        AmazingHub = { UI = { GetFeature = function() end }, db = { settings = {}, chatTweaks = { classIcon = true } } }
        started = 0
        AmazingHub.ChatTweaks = { Initialize = function() started = started + 1 end }
    """)
    lua.execute((HUB / "Features/Pack/PackTweaks.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local db, r = AmazingHub.db, {}
        AmazingHub.ChatTweaks:Initialize()
        local c = db.chatTweaks
        r[#r + 1] = table.concat({ tostring(c.enabled), tostring(c.classIcon), tostring(c.level), tostring(c.altTag),
            tostring(db.settings.packChatDefaults), started }, " ")
        c.enabled, c.level = false, false
        AmazingHub.ChatTweaks:Initialize()
        r[#r + 1] = tostring(c.enabled) .. " " .. tostring(c.level) .. " " .. started
        return table.concat(r, ";")
    end)()""")
    assert out == "true false true true 3 1;false false 2"


def test_short_alt_tag_on_again_and_from_the_points_alts():
    """2026-12-10: the short tag is switched on once more (3); [M] and the owner's name from the officers' alt list."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        AmazingHub = { UI = { GetFeature = function() end }, L = {},
          db = { settings = { packChatDefaults = 2 }, chatTweaks = { altShort = false, altTag = false, enabled = false },
            members = { ["Ann Brook-Realm"] = { name = "Ann Brook" }, ["Ann Alt-Realm"] = { name = "Ann Alt" } },
            points = { config = { packAlts = { ["Ann Alt"] = "Ann Brook" } } }, altLinks = {} } }
        AmazingHub.ChatTweaks = { Initialize = function() end }
        AmazingHub.AltRoster = { ShortTag = function(_, key, links) return nil end }
    """)
    lua.execute((HUB / "Features/Pack/PackTweaks.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local db, AR = AmazingHub.db, AmazingHub.AltRoster
        AmazingHub.ChatTweaks:Initialize()
        local c = db.chatTweaks
        return table.concat({ tostring(c.altShort), tostring(c.altTag), tostring(c.enabled), tostring(db.settings.packChatDefaults),
          tostring(AR:ShortTag("Ann Brook-Realm")), tostring(AR:ShortTag("Ann Alt-Realm")), tostring(AR:ShortTag("Zed-Realm")) }, " ")
    end)()""")
    assert out == "true true false 3 [M] [Ann Brook] nil"


def test_officers_are_ranks_zero_to_three():
    """2026-12-10: default 3; unset saved data moves to 3 once; the guild master's client sends it once."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        timers, sent, rank = {}, {}, 0
        C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
        function IsInGuild() return true end
        function GetGuildInfo() return "Amazing", "Rank", rank end
        AmazingHub = { UI = { GetFeature = function() end }, db = { settings = { officerMaxRank = 1 } } }
        function AmazingHub:InitModules() return "ran" end
        function AmazingHub:SetOfficerMaxRank(n) sent[#sent + 1] = n; self.db.settings.officerMaxRank = n; return true end
    """)
    lua.execute((HUB / "Features/Pack/PackTweaks.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local s, r = AmazingHub.db.settings, {}
        r[#r + 1] = AmazingHub:InitModules()
        r[#r + 1] = tostring(s.officerMaxRank)
        for _, fn in ipairs(timers) do fn() end
        r[#r + 1] = #sent
        -- stamped 1 by another client before: the guild master sends 3, once
        AmazingHub.db = { settings = { officerMaxRank = 1, officerMaxRankAt = 5 } }
        s, timers = AmazingHub.db.settings, {}
        AmazingHub:InitModules(); for _, fn in ipairs(timers) do fn() end
        r[#r + 1] = tostring(s.officerMaxRank) .. "/" .. #sent
        timers = {}; AmazingHub:InitModules(); for _, fn in ipairs(timers) do fn() end
        r[#r + 1] = #sent
        -- a member's client changes nothing stamped
        AmazingHub.db = { settings = { officerMaxRank = 1, officerMaxRankAt = 5 } }
        rank, timers = 5, {}
        AmazingHub:InitModules(); for _, fn in ipairs(timers) do fn() end
        r[#r + 1] = tostring(AmazingHub.db.settings.officerMaxRank) .. "/" .. #sent
        return table.concat(r, " ")
    end)()""")
    assert out == "ran 3 0 3/1 1 1/1"
    assert "officerMaxRank = 3," in (HUB / "Core" / "Core.lua").read_text("utf-8")


def test_shift_click_links_the_tooltip_item_once():
    """H7 (W17): Features/Pack/Links.lua links what the tooltip shows unless the row linked it itself."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        T, linked, mouse = 10, {}, true
        function GetTime() return T end
        hooks = {}
        function hooksecurefunc(name, fn) hooks[name] = fn end
        function HandleModifiedItemClick(l) linked[#linked + 1] = l; if hooks.HandleModifiedItemClick then hooks.HandleModifiedItemClick(l) end end
        tip = "|cff1eff00|Hitem:2589::::::::|h[Linen Cloth]|h|r"
        GameTooltip = { IsShown = function() return tip ~= nil end }
        AmazingHub = { Compat = { TooltipItem = function() return "Linen Cloth", tip end } }
        AmazingHub.RosterFrame = { IsShown = function() return true end, IsMouseOver = function() return mouse end }
    """)
    lua.execute((HUB / "Features/Pack/Links.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local L, r = AmazingHub.PackLinks, {}
        r[#r + 1] = tostring(L.AfterClick(10))                -- a row with only a tooltip: linked
        HandleModifiedItemClick("row's own")                  -- a row that links itself, same click
        r[#r + 1] = tostring(L.AfterClick(10))                -- not linked twice
        T = 11; mouse = false
        r[#r + 1] = tostring(L.AfterClick(11))                -- not over a hub window
        mouse = true; tip = "|Hspell:123|h[Enchant]|h"
        r[#r + 1] = tostring(L.AfterClick(11))                -- a spell is not an item
        return table.concat(r, ",") .. ";" .. #linked
    end)()""")
    assert out == "true,false,false,false;2"


def test_search_fields_get_a_clear_button():
    """H3 (W13): Features/Search/ClearBox.lua."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        local function widget()
            local w = { shown = true, hooks = {}, scripts = {} }
            function w:SetSize() end
            function w:SetPoint() end
            function w:SetShown(v) self.shown = v end
            function w:SetScript(k, fn) self.scripts[k] = fn end
            function w:HookScript(k, fn) self.hooks[k] = self.hooks[k] or {}; table.insert(self.hooks[k], fn) end
            return w
        end
        function CreateFrame() return widget() end
        local function input()
            local b = widget()
            b.text = ""
            function b:GetText() return self.text end
            function b:SetText(t) self.text = t; for _, fn in ipairs(self.hooks.OnTextChanged or {}) do fn(self) end end
            function b:ClearFocus() end
            function b:SetTextInsets() end
            return b
        end
        AmazingHub = { UI = {
            CreateText = function() return { SetPoint = function() end } end,
            CreateInput = function() return input() end,
        } }
        function AmazingHub:CreateRosterPanel(parent, host)
            host.searchBox = AmazingHub.UI:CreateInput(parent, 160, 22, { placeholder = "Search" })
            host.segment, host.classFilter, host.refreshed = "all", nil, 0
            function host:UpdateRailActive() end
            function host:SetSegment(id) self.segment = id; self:UpdateRailActive() end
            host.searchBox:HookScript("OnTextChanged", function(b) host.searchFilter = b:GetText() end)
        end
    """)
    lua.execute((HUB / "Features/Search/ClearBox.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local UI, r = AmazingHub.UI, {}
        local plain = UI:CreateInput(nil, 100, 22, { placeholder = "Search recipes" })
        local note = UI:CreateInput(nil, 100, 22, { multiline = true, placeholder = "Note" })
        local amount = UI:CreateInput(nil, 100, 22, { numeric = true, placeholder = "0" })
        r[#r + 1] = tostring(plain.packClear ~= nil and note.packClear == nil and amount.packClear == nil)
        r[#r + 1] = tostring(plain.packClear.shown)                 -- empty: no x
        plain:SetText("linen")
        r[#r + 1] = tostring(plain.packClear.shown)                 -- text: x
        plain.packClear.scripts.OnClick()
        r[#r + 1] = tostring(plain:GetText() == "" and not plain.packClear.shown)
        return table.concat(r, ",")
    end)()""")
    assert out == "true,false,true,true"


def test_recipe_materials_show_the_guild_bank_count():
    """H9 (W19): Features/Crafts/Materials.lua."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        local function fs() return { t = "", SetText = function(s, t) s.t = t end, GetText = function(s) return s.t end } end
        seen = 0
        AmazingHub = {
            GuildBank = { Newest = function() return seen end,
                          CountOf = function(_, id) return ({ [2589] = 40 })[id] or 0 end },
            CraftOrders = { Reagents = function() return { { itemID = 2589, count = 2 }, { itemID = 2320, count = 1 } } end },
        }
        function AmazingHub:CreateCraftDetail()
            local d = { mats = { { name = fs() }, { name = fs() } } }
            function d:Paint() self.mats[1].name:SetText("Linen Cloth"); self.mats[2].name:SetText("Coarse Thread") end
            return d
        end
    """)
    lua.execute((HUB / "Features/Crafts/Materials.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local d = AmazingHub:CreateCraftDetail()
        d.recipe = { item = 2580 }
        d:Paint()
        local before = d.mats[1].name.t
        seen = 1790000000
        d:Paint()
        return before .. "#" .. d.mats[1].name.t .. "#" .. d.mats[2].name.t
    end)()""")
    before, linen, thread = out.split("#", 2)
    assert before == "Linen Cloth"                       # never saw the bank: nothing added
    assert linen.startswith("Linen Cloth") and "bank 40" in linen
    assert thread == "Coarse Thread"                     # the bank holds none


def test_join_dates_from_guildledger_fill_the_member_history_read_only():
    """H10 (W21): Features/Roster/Joined.lua."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        H = {
          ["Seen-Realm"]   = { stints = { { joinAt = 5000, joinEst = true } } },
          ["Exact-Realm"]  = { stints = { { joinAt = 5000 } } },
          ["Noted-Realm"]  = { stints = { { joinAt = 5000, joinEst = true, joinSrc = "note" } } },
          ["Gone-Realm"]   = { stints = { { joinAt = 5000, leftAt = 6000 } } },
          ["Back-Realm"]   = { stints = { { joinAt = 1000, leftAt = 3000 }, { joinAt = 5000, joinEst = true } } },
        }
        AmazingHub = { MemberHistory = {}, IsGuildmate = function(_, k) return k == "New-Realm" end }
        local MH = AmazingHub.MemberHistory
        function MH:Stints(key) return H[key] and H[key].stints or {} end
        function MH:JoinedAt(key)
            local s = self:Stints(key); local last = s[#s]
            if last and last.leftAt == nil and last.joinAt then return last.joinAt, last.joinEst == true end
        end
        LEDGER = { Seen = 4000, Exact = 4000, Noted = 4000, Gone = 4000, Back = 2000, New = 4000, Stranger = 4000 }
        GuildLedgerAPI = { GetJoined = function(n) return LEDGER[n] and { t = LEDGER[n], estimated = true } end }
    """)
    lua.execute((HUB / "Features/Roster/Joined.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local MH, r = AmazingHub.MemberHistory, {}
        for _, k in ipairs({ "Seen", "Exact", "Noted", "Gone", "Back", "New", "Stranger" }) do
            local t, est = MH:JoinedAt(k .. "-Realm")
            r[#r + 1] = k .. "=" .. tostring(t) .. ":" .. tostring(est)
        end
        LEDGER.Seen = 6000
        local t = MH:JoinedAt("Seen-Realm"); r[#r + 1] = "later=" .. tostring(t)
        return table.concat(r, " ") .. " " .. tostring(H["Seen-Realm"].stints[1].joinAt)
    end)()""")
    assert out.split() == [
        "Seen=4000:true",       # only seen by a hub: GuildLedger's earlier date, estimated
        "Exact=5000:false",     # the game's own line stays
        "Noted=5000:true",      # a day from the note stays
        "Gone=nil:nil",         # not a member now
        "Back=5000:true",       # GuildLedger's date lies in the earlier stay: ignored
        "New=4000:true",        # no history yet, in the roster now
        "Stranger=nil:nil",     # not in the roster
        "later=5000",           # a later date changes nothing
        "5000",                 # nothing written into the history
    ]


def test_title_bar_search_groups_its_results():
    """H2 (W12): Features/Search/SearchBox.lua's query, and the Settings index it reads (SettingsPlus)."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        opened = {}
        AmazingHub = {
            L = setmetatable({}, { __index = function(_, k) return k end }),
            UI = { featureOrder = { "roster", "bank", "settings", "dkp" },
                   features = { roster = { id = "roster", label = "Roster", tab = true },
                                bank = { id = "bank", label = "Bank", tab = true },
                                settings = { id = "settings", label = "Settings", tab = true },
                                dkp = { id = "dkp", label = "DKP", tab = false } },
                   OpenWindow = function(_, id, sub) opened[#opened + 1] = id .. ":" .. tostring(sub); return true end },
            IsFeatureEnabled = function() return true end,
            Search = { Query = function(_, q) return { members = q:find("^lin") and { { name = "Linnea", class = "MAGE", level = 30, online = true } } or {} } end },
            ProfDirectory = { RecipeRows = function(_, _, q)
                local out = {}
                for _, r in ipairs({ { id = 1, name = "Linen Bandage", out = 1251, crafters = {} },
                                     { id = 2, name = "Linen Cloak", out = 2570, crafters = { "a" } } }) do
                    if r.name:lower():find(q, 1, true) then out[#out + 1] = r end
                end
                return out
            end },
            Wishlist = { catalog = { [2589] = { name = "Linen Cloth" }, [4306] = { name = "Silk Cloth" } } },
            GuildBank = { Index = function() return { list = { { id = 2589, total = 40 } } } end,
                          ItemInfo = function() return {} end, CountOf = function(_, id) return id == 2589 and 40 or 0 end },
            SettingsPlus = { Index = function() return {
                { page = "chat", pageLabel = "Settings", label = "Chat" },
                { page = "interface", pageLabel = "Settings > Interface", label = "Online members first, whatever column is sorted",
                  section = "Member list" } } end, Reveal = function(e) opened[#opened + 1] = "reveal:" .. e.page end },
            Compat = {},
            SafeCall = function(_, fn, ...) return fn(...) end,
        }
        for i = 1, 20 do AmazingHub.Wishlist.catalog[10000 + i] = { name = "Linen Thing " .. i } end
        local guild = { { "Linnea Brook-Realm", "Officer", 30, "Mage", "MAGE" }, { "Ann Other-Realm", "Member", 60, "Priest", "PRIEST" } }
        function GetNumGuildMembers() return #guild end
        function GetGuildRosterInfo(i) local g = guild[i]; return g[1], g[2], 1, g[3], g[4], nil, nil, nil, true, nil, g[5] end
    """)
    lua.execute((HUB / "Features/Search/SearchBox.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local S, r = AmazingHub.PackSearch, {}
        r[#r + 1] = tostring(#S.Query("l"))                    -- one letter: nothing
        local g = S.Query("Lin")
        for _, x in ipairs(g) do r[#r + 1] = x.key .. "=" .. #x.rows end
        r[#r + 1] = g[2].rows[1].text:sub(1, 11)               -- a recipe the guild knows first
        r[#r + 1] = g[3].rows[1].text                          -- an item whose name starts with it first
        g[4].rows[1].go(); g[2].rows[1].go = g[2].rows[1].go
        local t = S.Query("bank")
        r[#r + 1] = t[#t].key .. ":" .. t[#t].rows[1].text     -- a tab
        local s = S.Query("online members")
        s[1].rows[1].go()
        r[#r + 1] = s[1].key
        -- 0.9.0: words in any order, joined words, rank and class, places
        r[#r + 1] = tostring(S.Match("Guild bank", "bank guild")) .. tostring(S.Match("Guild bank", "guildbank"))
            .. tostring(S.Match("Guild bank", "bank raid"))
        local b = S.Query("brook linnea")
        r[#r + 1] = b[1].key .. ":" .. #b[1].rows
        local o = S.Query("officer")
        r[#r + 1] = o[1].key .. ":" .. o[1].rows[1].text:sub(1, 12)
        local cl = S.Query("cloak linen")
        r[#r + 1] = cl[1].key .. ":" .. cl[1].rows[1].text:sub(1, 11)
        AmazingHub.UI.features.raids = { id = "raids", label = "Raids", tab = true }
        local pl = S.Query("raid sign")
        r[#r + 1] = pl[#pl].key .. ":" .. pl[#pl].rows[1].text:sub(1, 12)
        pl[#pl].rows[1].go()
        return table.concat(r, ",") .. ";" .. table.concat(opened, ",")
    end)()""")
    head, opened = out.split(";")
    assert head.split(",") == ["0", "members=1", "recipes=2", "items=8", "bank=1", "settings=1", "tabs=1", "Linen Cloak",
                               "Linen Cloth", "tabs:Bank", "settings", "truetruefalse", "members:1", "members:Linnea Brook",
                               "recipes:Linen Cloak", "tabs:Raid sign-up"]
    assert opened == "bank:nil,reveal:interface,raids:organisation"



def test_whisper_box_drops_the_realm_of_a_member_key_on_forever():
    """U3c (2026-11-26): an order's Whisper opened "/w First-Surname-Realm"."""
    src = (HUB / "Core" / "Utils.lua").read_text("utf-8")
    start = src.index("function AmazingHub:WhisperTarget")
    end = src.index("\nend\n", src.index("function AmazingHub:OpenWhisper")) + 5
    lua = _luajit().LuaRuntime()
    lua.execute("opened = {}; function ChatFrame_OpenChat(t) opened[#opened + 1] = t end;"
                " AmazingHub = { Client = { has = { surnames = true } } }")
    lua.execute(src[start:end])
    lua.execute('AmazingHub:OpenWhisper("Floyd Mainchar-OtherRealm"); AmazingHub:OpenWhisper("Neu", "hi");'
                ' AmazingHub.Client.has.surnames = false; AmazingHub:OpenWhisper("Bob-Realm")')
    assert list(lua.eval("opened").values()) == ["/w Floyd-Mainchar ", "/w Neu hi", "/w Bob-Realm "]


def test_whispers_never_write_into_the_chat_box():
    """0.9.2 (admin, 2026-12-05): a /ginvite typed after a hub whisper was blocked. Text an addon writes into the chat
    box taints it, so every opener goes to the hub's own whisper box (Features/Pack/WhisperBox.lua)."""
    openers = re.compile(r"(?<![.\w:\"])(ChatFrame_OpenChat|ChatFrame_SendTell)(?!\w)")
    for f in HUB.rglob("*.lua"):
        rel = f.relative_to(HUB).as_posix()
        head = f.read_text("utf-8").split("\n", 6)[:5]
        for n in {m.group(1) for m in openers.finditer(_code(f))}:
            assert any(l.startswith(f"local {n} = function(...) local f = AmazingHub.PackWhisper") for l in head), \
                f"{rel} calls {n} without the guard"
    lua = _luajit().LuaRuntime()
    lua.execute("""
        sent, shown, members = {}, {}, { ["Ana Lima"] = true }
        AmazingHub = {
            Client = { has = { surnames = true } },
            Dialogs = {},
            Compat = { InOurGuild = function(n) return members[n] == true end, InChatLockdown = function() return false end,
                       SendWhisper = function(text, target) sent[#sent + 1] = target .. "=" .. text; return true end },
        }
        function AmazingHub:WhisperTarget(n) return (n:gsub(" ", "-")) end
        function AmazingHub:ShowDialog(which, a, b, data) shown[#shown + 1] = { which = which, a = a, data = data }; return {} end
    """)
    lua.execute((HUB / "Features/Pack/WhisperBox.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local r = {}
        AmazingHub.PackWhisperOpenChat("/w Ana-Lima Can you craft it?")
        AmazingHub.PackWhisperSendTell("Ana Lima-Realm")
        AmazingHub.PackWhisperOpenChat("/w Stranger ")
        AmazingHub.PackWhisperOpenChat("hello")
        for _, s in ipairs(shown) do r[#r + 1] = s.which .. ":" .. s.a .. ":" .. tostring(s.data.text or s.data.line) end
        local box = { GetText = function() return "  hi\tthere " end, GetParent = function() return { Hide = function() end } end }
        AmazingHub.Dialogs.PACK_WHISPER.EditBoxOnEnterPressed(box, shown[1].data)
        r[#r + 1] = sent[1]
        r[#r + 1] = tostring(AmazingHub.PackWhisper.Send("Stranger", "x"))
        return table.concat(r, "|")
    end)()""")
    assert out.split("|") == ["PACK_WHISPER:Ana Lima:Can you craft it?", "PACK_WHISPER:Ana Lima:",
                              "PACK_WHISPER_TYPE:Stranger:/w Stranger ", "Ana-Lima=hi there", "false"]


def test_order_to_one_crafter_whispers_them_and_to_anyone_does_not():
    """Round H-b (2026-11-26): Features/Crafts/OrderWhisper.lua."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        sent = {}
        AmazingHub = {
            Client = { has = { surnames = true } },
            Compat = { GetItemInfo = function(id) return "Cloak", "|Hitem:" .. id .. "|h[Linen Cloak]|h" end,
                       SendWhisper = function(text, target) sent[#sent + 1] = target .. "=" .. text; return true end },
            CraftOrders = { NameOf = function(k) return k end,
                            Place = function(_, item, opts) return { item = item, n = opts.n, to = opts.to } end },
        }
        function AmazingHub:WhisperTarget(n) return (n:gsub(" ", "-")) end
    """)
    lua.execute((HUB / "Features/Crafts/OrderWhisper.lua").read_text("utf-8"))
    lua.execute('AmazingHub.CraftOrders:Place(2570, { n = 2, to = "Floyd Mainchar-Realm" })'
                '; AmazingHub.CraftOrders:Place(2570, { n = 1 })')
    sent = list(lua.eval("sent").values())
    assert len(sent) == 1
    assert sent[0].startswith("Floyd-Mainchar=[Amazing Hub] I sent you a craft order: ")
    assert "[Linen Cloak]" in sent[0] and " x2." in sent[0]


def test_opened_recipe_lists_its_recipe_and_what_teaches_it():
    """Round H-b: Features/Crafts/Materials.lua's two link lines."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        AmazingHub = {
            PackLinks = { RecipeLink = function(id) return "|Hspell:" .. id .. "|h[Tailoring: Linen Cloak]|h" end },
            Compat = { GetItemInfo = function(id) if id == 6270 then return "P", "|Hitem:6270|h[Pattern: Linen Cloak]|h" end end },
            Wishlist = { catalog = { [7000] = { name = "Plans: Copper Bracers" } } },
        }
    """)
    lua.execute((HUB / "Features/Crafts/Materials.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local M, r = AmazingHub.PackMaterials, {}
        for _, rec in ipairs({ { recipeId = 2387, recipeItem = 6270 }, { recipeId = 2662, recipeItem = 7000 }, { recipeId = 7418 } }) do
            local parts = {}
            for _, e in ipairs(M.RecipeLines(rec)) do parts[#parts + 1] = e.label .. (e.text or e.link) .. (e.link and "*" or "") end
            r[#r + 1] = table.concat(parts, " / ")
        end
        return table.concat(r, " # ")
    end)()""")
    a, b, c = out.split(" # ")
    assert "Recipe: " in a and "[Tailoring: Linen Cloak]" in a and "Learned from: |Hitem:6270|h[Pattern: Linen Cloak]|h*" in a
    assert "Learned from: Plans: Copper Bracers" in b and not b.endswith("Bracers*")   # not cached: name, no link yet
    assert "Learned from" not in c                                                       # trainer recipe: nothing to link



def test_now_page_is_a_grid_of_widgets_the_player_chooses():
    """0.8.0: Features/Now/NowWidgets.lua. Which widgets show, how many in a row, how tall."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        local settings = {}
        function GetServerTime() return 1790000000 end
        AmazingHub = { GuildBank = {}, db = {}, UI = { Agora = { Notices = function() return NOTICES or {} end } },
                       Colors = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1 } end }),
                       CraftOrders = {
                           IsActive = function(o) return o.st ~= "done" end,
                           StateOf = function(o) return o.st end,
                           NameOf = function(k) return k end,
                           Rows = function(_, view)
                               if view == "forme" then return { { id = "a", item = 1, n = 2, who = "Buyer", st = "open" } } end
                               return { { id = "b", item = 2, n = 1, who = "Me", to = "Smith", st = "accepted", cr = "Smith" },
                                        { id = "c", item = 3, n = 1, who = "Me", st = "done" },
                                        { id = "a", item = 1, n = 2, who = "Buyer", st = "open" } }
                           end } }
        function AmazingHub:GetSetting(k) return settings[k] end
        function AmazingHub:SetSetting(k, v) settings[k] = v end
        function AmazingHub.UI:IsFeatureAllowed() return true end
        function AmazingHub.UI:GetFeature(id) return id end
        function AmazingHub:CreateNowPanel() end
    """)
    lua.execute((HUB / "Features/Now/NowWidgets.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local N, r = AmazingHub.NowWidgets, {}
        local cards = {}
        for _, w in ipairs(N.WIDGETS) do cards[w.id] = { id = w.id } end
        local function ids()
            local t = {}
            for _, e in ipairs(N.Shown(cards)) do t[#t + 1] = e.id end
            return table.concat(t, ",")
        end
        r[#r + 1] = ids()                                   -- defaults: no notice, no recruitment
        NOTICES = { {} }
        N.SetOn("recruit", true); N.SetOn("activity", false)
        r[#r + 1] = ids()
        local cols, cw, ch, used = N.Grid(1000, 7, 12)       -- 3 in a row by default, medium
        r[#r + 1] = cols .. "/" .. cw .. "/" .. ch .. "/" .. used
        N.SetPerRow(9); N.SetSize("large")
        cols, cw, ch, used = N.Grid(1000, 7, 12)             -- at most 4, and only while each keeps 240
        r[#r + 1] = cols .. "/" .. ch .. "/" .. used
        cols = N.Grid(400, 7, 12)
        r[#r + 1] = tostring(cols)
        N.SetSize("huge")                                    -- not a size: stays
        r[#r + 1] = N.Size()
        local lines, waiting = N.OrderLines()
        r[#r + 1] = #lines .. "/" .. waiting .. "/" .. lines[1].who .. "/" .. lines[2].who .. "/" .. tostring(lines[2].mine)
        return table.concat(r, "#")
    end)()""")
    first, second, grid, big, narrow, size, orders = out.split("#")
    assert first == "adjust,needs,raid,orders,chat,activity,event,pulse,bank,ready"   # loot: no tracker in this fake
    assert second == "adjust,needs,raid,orders,chat,bulletin,event,pulse,bank,ready,recruit"
    moved = lua.eval("""(function()
        local N, r = AmazingHub.NowWidgets, {}
        local function ids() local t = {}; for i, w in ipairs(N.Ordered()) do if i <= 3 then t[#t + 1] = w.id end end; return table.concat(t, ",") end
        r[1] = tostring(N.Move("adjust", -1)) .. ":" .. ids()      -- already first
        r[2] = tostring(N.Move("raid", -1)) .. ":" .. ids()
        r[3] = tostring(N.Move("adjust", 1)) .. ":" .. ids()
        AmazingHub:SetSetting("nowOrder", { "bank", "gone", "bank" })   -- an unknown and a repeated name
        r[4] = ids() .. "/" .. #N.Ordered()
        N.ResetOrder()
        r[5] = ids()
        return table.concat(r, "#")
    end)()""")
    assert moved == ("false:adjust,needs,raid#true:adjust,raid,needs#true:raid,adjust,needs"
                     "#bank,adjust,needs/14#adjust,needs,raid")
    folded = lua.eval("""(function()
        local N = AmazingHub.NowWidgets
        AmazingHub.db.rosterLog = { events = {
            { action = "promote", timestamp = 1000 }, { action = "promote", timestamp = 990 },
            { action = "demote", timestamp = 980 }, { action = "promote", timestamp = 100 }, { action = "join", timestamp = 970 } } }
        local out = N.FoldActivity({
            { ts = 1005, text = "loot" }, { ts = 1000, text = "p1", id = "management", sub = "log" }, { ts = 990, text = "p2" },
            { ts = 980, text = "d1" }, { ts = 970, text = "joined" }, { ts = 100, text = "p-old" } })
        local t = {}
        for _, v in ipairs(out) do t[#t + 1] = v.text end
        return table.concat(t, "|") .. "#" .. tostring(out[2].id) .. "#" .. #N.FoldActivity({ { ts = 1000, text = "p1" }, { ts = 990, text = "p2" } })
    end)()""")
    assert folded == "loot|3 rank changes|joined|p-old#management#2"   # three in a row fold; two do not

    assert grid == "3/325/190/594"
    assert big == "4/250/512"            # 9 asked: at most 4, which 1000 px just holds
    assert narrow == "1"
    assert size == "large"
    assert orders == "2/1/Buyer/Smith/true"   # for me first; my own running order; finished and repeats left out


def test_now_page_builds_places_and_fills_its_widgets():
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_now.lua"), HUB) == "ok"


def test_style_probe_lists_each_candidate_once_and_marks_what_is_missing():
    """Redesign R0 (docs/dev/archive/ui-redesign-instructions.md): UI/Style/StyleProbe.lua."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        local settings, applied = {}, nil
        AmazingHub = { Style = { Apply = function(_, id) applied = id; return "applied" end } }
        function AmazingHub:SetSetting(k, v) settings[k] = v end
        function AmazingHub:GetSetting(k) return settings[k] end
        function APPLIED() return applied end
        function GetBuildInfo() return "1.60.1", "71139" end
        C_Texture = { GetAtlasInfo = function(name)
            if name == "common-insideframe" then error("no such atlas") end
            if name == "bank-divider" then return nil end
            return { width = 64.4, height = 32, tilesHorizontally = name:sub(1, 1) == "_", tilesVertically = false,
                     sliceData = name == "Profession-overview-Card" and {} or nil }
        end }
    """)
    lua.execute((HUB / "UI/Style/StyleProbe.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local P = AmazingHub.StyleProbe
        local rows, missing = P.Rows()
        local seen, twice = {}, {}
        for _, r in ipairs(rows) do
            if seen[r.name] then twice[#twice + 1] = r.name end
            seen[r.name] = true
        end
        for _, name in ipairs(P.SLICED) do if not seen[name] then twice[#twice + 1] = "unlisted " .. name end end
        P.Save(rows, missing)
        local s = AmazingHub:GetSetting("styleProbe")
        table.sort(missing)
        local passed = AmazingHub.Style:Apply("forever")
        return table.concat({ #rows, table.concat(twice, ","), table.concat(missing, ","), s.build,
            s.sizes["_UI-Frame-Metal-EdgeTop"], s.sizes["Profession-overview-Card"],
            tostring(s.sizes["Interface\\\\FrameGeneral\\\\UI-Background-Rock"]), tostring(passed), APPLIED() }, "#")
    end)()""")
    count, twice, missing, build, edge, card, rock, passed, applied = out.split("#")
    assert int(count) > 100 and twice == ""
    assert missing == "bank-divider,common-insideframe"       # nil and an error both read as missing
    assert build == "1.60.1.71139"
    assert edge == "64x32 tilesH" and card == "64x32 ownSlices"
    assert rock == "nil"                                      # a texture file has no atlas size
    assert passed == "applied" and applied == "forever"       # any other word still switches the style


def test_forever_chrome_stock_frame_parchment_emblem_and_folded_bar():
    """Redesign R1 (docs/dev/archive/ui-redesign-instructions.md): UI/Style/StyleForever.lua."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_chrome.lua"), HUB) == "ok"


def test_generated_art_is_what_the_script_makes(tmp_path):
    """The .tga files are build output of tools/make-hub-art.py (into addon/AmazingHub/Media): 32-bit, power-of-two."""
    import struct
    for name, size in (("parchment", (512, 512)), ("leather", (512, 128)), ("piece-card", (128, 128)),
                       ("piece-card-hover", (128, 128)), ("piece-card-selected", (128, 128)), ("piece-well", (128, 128)),
                       ("piece-button", (64, 32)), ("piece-button-hover", (64, 32)), ("piece-button-pressed", (64, 32)),
                       ("piece-button-disabled", (64, 32)), ("piece-bar", (128, 32))):
        src = HUB / "Media" / f"{name}.tga"
        head = struct.unpack("<BBBHHBHHHHBB", src.read_bytes()[:18])
        assert head[2] == 2 and (head[8], head[9]) == size and head[10] == 32


def test_forever_components_states_fallbacks_and_the_kit_page():
    """Redesign R2 (docs/dev/archive/ui-redesign-instructions.md 5): UI/Style/StyleKit.lua, AmazingHubDev/Kit.lua."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_kit.lua"), HUB) == "ok"


def test_forever_look_reaches_every_screen_through_the_factories():
    """Redesign R3 to R5 (docs/dev/archive/ui-redesign-instructions.md 6.1): UI/Style/StyleWire.lua."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_wire.lua"), HUB) == "ok"


def test_every_hub_file_compiles():
    """A patch can push a long upstream function over Lua's limits (200 locals): every file must still compile."""
    lua = _luajit().LuaRuntime()
    compile_ = lua.eval("function(s, n) local fn, err = loadstring(s, n); return err end")
    files = list(HUB.rglob("*.lua"))
    files += list((HUB.parent / "AmazingHubDev").glob("*.lua"))
    assert len(files) > 150
    for f in files:
        assert compile_(f.read_text("utf-8"), "@" + f.name) is None, f.name


def test_no_global_functions_with_generic_names():
    """Other addons (2026-11-30): a global `function X(` with a generic name clashes with any addon that has one too."""
    import re
    rx = re.compile(r"^function ([A-Za-z_][A-Za-z0-9_]*)\(", re.M)
    found = []
    for f in list(HUB.rglob("*.lua")) + list((HUB.parent / "GuildLedger").glob("*.lua")):
        rel = f.relative_to(HUB.parent).as_posix()
        if "/Libs/" in rel:
            continue
        text = f.read_text("utf-8")
        for name in rx.findall(text):
            declared = re.search(r"^local [A-Za-z_, ]*\b" + name + r"\b", text, re.M)
            if not declared and not name.startswith(("AmazingHub", "GuildLedger")):
                found.append(f"{rel}: {name}")
    assert found == []


def test_other_addons_guards_black_box_self_repair_and_launcher():
    """K3/K4 (docs/dev/archive/compat-instructions.md 9): Core guards, CompatGuard, CompatLadder, CompatLauncher."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_compat.lua"), HUB) == "ok"


def test_compat_lab_switches_sets_records_steps_bisects_and_restores():
    """K5 (docs/dev/archive/compat-instructions.md 10): addon/AmazingHubDev/Lab.lua on a fake addon list."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_lab.lua"), HUB) == "ok"


def test_raid_signup_checks_merges_relays_and_receipts():
    """Raid organisation O2 (docs/dev/archive/organisation-instructions.md): Features/Raids/Org.lua."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_org.lua"), HUB) == "ok"


def test_raid_planning_pool_numbers_settings_leads_digest_and_want():
    """Raid organisation O3: Features/Raids/OrgPool.lua and the cfg, leads, digest and want of Org.lua."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_org_plan.lua"), HUB) == "ok"


def test_raid_week_draft_rules_publish_answers_backups_and_catch_up():
    """Raid organisation O4: Features/Raids/OrgPlan.lua and OrgDraft.lua's Propose."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_org_week.lua"), HUB) == "ok"


def test_item_database():
    """docs/dev/archive/database-instructions.md B1, B4, B5: recipe skill, trainer, drops, the card's text, the browser's rows."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_itemdb.lua"), HUB) == "ok"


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


def test_the_tour_once_per_account_and_on_command():
    """0.9.0: Features/Tour/Tour.lua."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_tour.lua"), HUB) == "ok"


def test_my_signup_screen_builds_clicks_and_saves():
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_org_panel.lua"), HUB) == "ok"


def test_raids_tab_has_organisation_first_and_hides_cores_and_raiders():
    text = (HUB / "Features/Roster/RosterFrame.lua").read_text(encoding="utf-8")
    assert text.count('key = "organisation"') == 1 and 'SetSubTab("organisation")' in text
    assert "RaidSubsHidden" in text and "not hide.signup" in text
    toc = (HUB / "AmazingHub.toc").read_text(encoding="utf-8")
    assert toc.index("Features\\Raids\\Org.lua") < toc.index("Features\\Raids\\OrgPanel.lua")
    tweaks = (HUB / "Features/Pack/PackTweaks.lua").read_text(encoding="utf-8")
    assert "OFF_BY_DEFAULT = { trials = true }" in tweaks


def test_raid_solver_hand_made_cases():
    """Raid organisation O1 (docs/dev/archive/organisation-instructions.md 7): Features/Raids/OrgSolver.lua."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_org_solver.lua"), HUB) == "ok"


def _org_check_hard_rules(players: dict, res, minfill={40: 0.6, 20: 0.9, 10: 0.9}) -> None:
    tmpl = {40: (4, 6, 8), 20: (3, 4, 4), 10: (2, 2, 2)}
    nights, sizes = {}, {}
    for raid in res.raids.values():
        size, night = raid.size, raid.night
        tmin, tmax, heal = tmpl[size]
        seats = [(s.id, s.role) for s in raid.seats.values()]
        roles = [r for _, r in seats]
        assert 1 <= night <= 7 and len(seats) <= size
        assert len(seats) >= minfill[size] * size - 1e-9, "minimum of guild seats"
        assert 1 <= roles.count("T") <= tmax and 1 <= roles.count("H") <= heal, "tanks and healers within the template"
        assert raid.lead and players[raid.lead]["lead"] and raid.lead in dict(seats), "an approved lead is seated"
        for pid, role in seats:
            p = players[pid]
            assert p["avail"][night - 1] in "WC", "seated only on want or can"
            assert role in p["roles"] and size in p["sizes"], "only a named role and a wanted raid"
            assert night not in nights.setdefault(pid, set()), "once a night"
            nights[pid].add(night)
            assert size not in sizes.setdefault(pid, set()), "once per raid size"
            sizes[pid].add(size)
    for pid, ns in nights.items():
        assert len(ns) <= players[pid]["max_nights"], "at most their nights a week"


def test_raid_solver_matches_the_prototype_and_keeps_every_hard_rule(tmp_path):
    """30 made-up guilds from tools/roster-sim/sim.py: the Lua plain solve is the prototype's plan exactly; the
    best of 30 tries obeys every hard rule and is worth at least as much; 150 raiders solve in < 50 ms a try."""
    import json
    import time
    sim = ROOT / "tools" / "roster-sim"
    subprocess.run([sys.executable, "sim.py", "fixtures", str(tmp_path)], cwd=sim, check=True, capture_output=True)
    lj = _luajit()
    L = lj.LuaRuntime(unpack_returned_tuples=True)
    S = L.execute(f"return dofile([[{(HUB / 'Features/Raids/OrgSolver.lua').as_posix()}]])")

    def lua(v):
        if isinstance(v, dict):
            return L.table_from({k: lua(x) for k, x in v.items()})
        if isinstance(v, list):
            return L.table_from([lua(x) for x in v])
        return v

    files = sorted(tmp_path.glob("*.json"))
    assert len(files) == 30
    slowest = 0.0
    for f in files:
        d = json.loads(f.read_text())
        players = {p["id"]: p for p in d["players"]}
        inp = lua({"players": [{k: v for k, v in p.items() if v is not None} for p in d["players"]], "seed": 7})
        inp.needLead = True  # the prototype has no raid without a lead
        inp.classCut = 6     # and wanted six classes in a 10
        plain = S.SolvePlain(inp)
        got = [(r.size, r.gid, r.night, [(s.id, s.role) for s in r.seats.values()]) for r in plain.raids.values()]
        want = [(r["size"], r["gid"], r["night"], [tuple(m) for m in r["members"]]) for r in d["plan"]]
        assert got == want and plain.value == d["value"], f"{f.name}: the Lua solve differs from the prototype"
        _org_check_hard_rules(players, plain)
        t = time.perf_counter()
        best = S.Solve(inp)
        per_try = (time.perf_counter() - t) / 31
        if len(players) >= 150:
            slowest = max(slowest, per_try)
        _org_check_hard_rules(players, best)
        assert best.value >= plain.value, f"{f.name}: the best of 30 is worth less than the plain solve"
        for pid, by_size in best.reasons.items():
            for size, why in by_size.items():
                assert why != "seat open, not filled", f"{f.name}: solver fault for {pid} ({size})"
    assert 0 < slowest < 0.05, f"150 raiders take {slowest * 1000:.1f} ms a try"


def test_role_icons_in_front_of_guild_chat_lines():
    """0.9.0: Features/Roster/ChatTag.lua puts the member's roles in front of their guild chat lines."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        settings = {}
        AmazingHub = {
            Compat = { PlayerName = function() return "Me Myself" end, TextureExists = function() return true end },
            db = { members = { ["Ann One-Realm"] = { prefRoles = { HEALER = true, DPS = true } } } },
            Org = { DB = function() return { signups = { ["Bob Two-Realm"] = { rec = { r = "TD" } } } } end },
            ChatTweaks = { _BuildPrefix = function(_, info, cfg) return "[60]" end },
        }
        function AmazingHub:GetSetting(k) return settings[k] end
        function AmazingHub:SetSetting(k, v) settings[k] = v end
        function AmazingHub:GetPlayerKey(n) return n .. "-Realm" end
        function AmazingHub:GetMyRoles() return { TANK = true } end
        C_Texture = { GetAtlasInfo = function(name) return { width = 16 } end }
    """)
    lua.execute((HUB / "Features/Roster/ChatTag.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local T, CT = AmazingHub.ChatTag, AmazingHub.ChatTweaks
        local r = {}
        local off = CT:_BuildPrefix({ fullKey = "Bob Two-Realm" }, {})   -- off by default
        settings.chatRoleIcons = true
        r[#r + 1] = T.RolesOf("Bob Two-Realm") .. "/" .. T.RolesOf("Ann One-Realm") .. "/" .. T.RolesOf("Me Myself-Realm")
            .. "/" .. T.RolesOf("Nobody-Realm")
        r[#r + 1] = CT:_BuildPrefix({ fullKey = "Bob Two-Realm" }, {})
        r[#r + 1] = CT:_BuildPrefix({ fullKey = "Nobody-Realm" }, {})
        settings.chatRoleIcons = false
        r[#r + 1] = CT:_BuildPrefix({ fullKey = "Bob Two-Realm" }, {})
        r[#r + 1] = T.RoleIcon("H", "file") .. "|" .. T.RoleIcon("D", "none")
        return off .. "~" .. table.concat(r, "~")
    end)()""")
    parts = out.split("~")
    assert parts.pop(0) == "[60]"                       # off until the player switches it on
    assert parts[0] == "TD/HD/T/"                       # sign-up order first, else the hub's roles
    assert parts[1] == "|A:UI-LFG-RoleIcon-Tank:13:13|a|A:UI-LFG-RoleIcon-DPS:13:13|a [60]"
    assert parts[2] == "[60]" and parts[3] == "[60]"    # none known, or switched off: the line as before
    assert parts[4].startswith("|TInterface\\LFGFrame\\UI-LFG-ICON-ROLES:13:13:0:0:256:256:67:134:0:67|t|")
    assert parts[4].endswith("D|r")


def test_guests_see_only_the_sign_up_and_reach_the_officers():
    """Guest mode: Features/Roster/Guest.lua; members keep everything as it was."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_guest.lua"), HUB) == "ok"


def test_raid_fixes_secret_tooltips_and_loot_trades():
    """Features/Raids/RaidFixes.lua: no error from a secret spell; the winner is recognised by first name and surname."""
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_raidfixes.lua"), HUB) == "ok"


def test_one_name_for_one_player():
    """Features/Roster/Names.lua: whole names in a raid, one balance per name, typed names resolved."""
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_names.lua"), HUB) == "ok"


def test_the_data_editor():
    """AmazingHubDev/Fix.lua: the admin's editor changes fields, books points, cancels orders, forgets drops."""
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_fix.lua"), HUB) == "ok"


def test_officers_cancel_any_craft_order(monkeypatch):
    """Our patch (docs/dev/archive/HUB_PATCHES.md section 2): an officer may cancel anyone's open order (the admin's data
    editor uses it)."""
    monkeypatch.chdir(HUB)
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_orders_officer.lua"), Path(".")) == "ok"


def test_the_raid_news_card():
    """Features/Raids/RaidNews.lua: what is new is shown once; officers hear of absences and guests."""
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_news.lua"), HUB) == "ok"


def test_server_clock_shows_my_time_only_when_it_differs():
    lua = _luajit().LuaRuntime()
    lua.execute("""
        zone, server = 3600, 3600
        local real = os.date
        function date(f, t) if f:sub(1, 1) == "!" then return real(f, t) end return real("!" .. f, t + zone) end
        function GetServerTime() return 1796900000 end
        C_DateAndTime = { GetServerTimeLocal = function() return 1796900000 + server end }
        AmazingHub = { UI = {} }
    """)
    lua.execute((HUB / "Features/Now/ServerClock.lua").read_text("utf-8"))
    yours = lambda: lua.eval("AmazingHub.ServerClock.Yours(1200, 1320)")
    assert yours() == "" and "your time" not in lua.eval("AmazingHub.ServerClock.Text()")
    lua.execute("zone = 0")
    assert yours() == " (19:00 to 21:00 your time)" and "your time" in lua.eval("AmazingHub.ServerClock.Text()")
    lua.execute("zone = 5 * 3600 + 1800; server = -8 * 3600")
    assert yours() == " (09:30 to 11:30 your time)"


def test_letting_go_of_the_mouse_ends_resizing():
    lua = _luajit().LuaRuntime()
    lua.execute("""
        AmazingHub = { UI = {}, Compat = { RegisterEvent = function() end } }
        function CreateFrame() return { SetScript = function(_, _, fn) event = fn end } end
        stopped, settled = 0, 0
        AmazingHub.RosterFrame = { sizingFrom = { 1, 1 }, StopMovingOrSizing = function() stopped = stopped + 1 end,
            Settle = function(f) settled = settled + 1; f.sizingFrom = nil end }
    """)
    lua.execute((HUB / "Features/Pack/Windows.lua").read_text("utf-8"))
    lua.execute("event(nil, 'GLOBAL_MOUSE_UP', 'RightButton'); event(nil, 'GLOBAL_MOUSE_UP', 'LeftButton'); event(nil, 'GLOBAL_MOUSE_UP', 'LeftButton')")
    assert lua.eval("stopped") == 1 and lua.eval("settled") == 1
