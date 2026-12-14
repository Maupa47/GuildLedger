"""Amazing Hub, The chat guard (Core/Compat.lua): what leaves the guild, and the file-local shadows of the chat functions in
every hub file that names one (CLAUDE.md hard rule 4).
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

import re
from pathlib import Path

from test_hub import HUB, _code, _luajit, _run_lua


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


def test_outbound_guard():
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_guard.lua"), HUB) == "ok"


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
