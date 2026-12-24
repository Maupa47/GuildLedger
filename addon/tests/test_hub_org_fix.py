"""Amazing Hub, Features/Raids/OrgFix.lua (admin, 2026-12-16): officers correct and remove sign-ups. Several clients'
real Org.lua and OrgFix.lua, joined by a made-up guild channel. Synthetic names only."""

from __future__ import annotations

import pytest
from test_hub_points_sync import Guild

REC = '{ r = "D", s = 1, n = 2, w = "WWNNNNN", m = "C", b = nil }'


def rec(g: Guild, who: str, field: str = "r", table: str = "mine"):
    path = f'AmazingHub.Org.DB().{table}["M Test-Realm"]' + ("" if table == "mine" else ".rec")
    return g.clients[who].eval(f"({path} or {{}}).{field}")


def own(g: Guild, to: str):
    """M's member data reaches `to`."""
    lua = g.clients[to]
    lua.globals().R = g._copy(g.clients["M"].eval("AmazingHub.Org.Outgoing()"), lua)
    lua.execute('AmazingHub.Org.ReceiveOwn("M Test-Realm", R, 60)')


@pytest.fixture
def guild():
    g = Guild(A=True, B=True, M=False, N=False)
    g.do("M", f"assert(Org.Save({REC}))")
    for o in "AB":
        own(g, o)
        assert rec(g, o, "r", "signups") == "D" and rec(g, o, "m", "signups") == "C"
    g.settle("A", "B", "M", "N")
    g.wait(60)
    return g


FIX = """
local F = AmazingHub.OrgFix
local held = F.Held("M Test-Realm")
local f = {} for k, v in pairs(held) do f[k] = v end
f.r = "HD"
assert(F.Save("M Test-Realm", f))
"""


def test_an_officers_change_reaches_the_member_and_the_other_officers(guild):
    guild.do("A", FIX)
    sent = guild.settle("A", "B", "M", "N")
    assert "A org:relay" in sent
    for who, table in (("M", "mine"), ("M", "signups"), ("A", "signups"), ("B", "signups")):
        assert rec(guild, who, "r", table) == "HD" and rec(guild, who, "x", table) == "A Test"
    assert rec(guild, "M", "m") == "C"  # the rest is as it was
    assert rec(guild, "M", "f") == 1796900000  # their place in the line too
    assert guild.clients["N"].eval("next(AmazingHub.Org.DB().mine)") is None  # nobody else keeps it
    line = guild.clients["M"].eval("AmazingHub.Org.StatusLine()")
    assert line.startswith("Officer A Test changed your sign-up on 10.12. If something is wrong")
    assert guild.clients["M"].eval("AmazingHub.Org.Outgoing().r") == "HD"  # and from now on sends it


def test_what_the_member_saves_afterwards_counts(guild):
    guild.do("A", FIX)
    guild.settle("A", "B", "M")
    guild.do("M", f"assert(Org.Save({REC}))")  # in the same second
    for o in "AB":
        own(guild, o)
        assert rec(guild, o, "r", "signups") == "D" and rec(guild, o, "x", "signups") is None


def test_a_removed_member_is_gone_until_they_save_again(guild):
    guild.do("A", 'assert(AmazingHub.OrgFix.Remove("M Test-Realm"))')
    guild.settle("A", "B", "M")
    assert rec(guild, "M", "off") is True and rec(guild, "B", "off", "signups") is True
    assert "removed your sign-up" in guild.clients["M"].eval("AmazingHub.Org.StatusLine()")
    guild.do("M", "assert(Org.StillRight() == nil)")
    guild.do("M", f"assert(Org.Save({REC}))")
    own(guild, "B")
    assert rec(guild, "B", "off", "signups") is None and rec(guild, "B", "r", "signups") == "D"


def test_a_member_who_was_offline_gets_it_when_they_come_back(guild):
    guild.do("A", FIX)
    guild.settle("A", "B")
    guild.wait(5 * 86400)  # longer than a relay looks back
    for o in "AB":
        own(guild, o)  # the old sign-up again: kept out
        assert rec(guild, o, "r", "signups") == "HD"
    sent = guild.settle("A", "B", "M")
    assert sum("org:relay" in s for s in sent) == 1  # one officer answers
    assert rec(guild, "M", "r") == "HD"
    guild.do("M", "assert(Org.DB().mine['M Test-Realm'].x == 'A Test')")


def test_it_is_not_sent_again_for_ever(guild):
    guild.do("A", FIX)
    guild.settle("A", "B")
    old = guild.clients["A"]
    old.execute("AmazingHub.Org.DB().signups['M Test-Realm'].rec.at = AmazingHub.Org.DB().signups['M Test-Realm'].rec.at + 5")
    sent = 0
    for _ in range(10):
        guild.wait(1000)
        own(guild, "A")
        sent += len(guild.settle("A"))
    assert sent == 3


def test_members_and_guests_cannot_do_it(guild):
    guild.do("M", 'assert(AmazingHub.OrgFix.Save("M Test-Realm", {}) == nil and AmazingHub.OrgFix.Remove("M Test-Realm") == nil)')
    # a relay from somebody who is no officer changes nothing
    guild.do("M", """
        AmazingHub.IsOfficerByName = function() return false end
        local at = Org.DB().mine["M Test-Realm"].at
        local r = { v = 1, at = at + 5, off = true, x = "N Test" }
        assert(AmazingHub.OrgFix.Take({ data = { l = { { k = "M Test-Realm", r = r } } } }, "N Test") == 0)
        AmazingHub.IsOfficerByName = function() return true end
        r.at = at + 99999                                             -- dated far ahead: could never be replaced
        assert(AmazingHub.OrgFix.Take({ data = { l = { { k = "M Test-Realm", r = r } } } }, "N Test") == 0)
        r.at, r.x = at + 5, nil                                       -- an ordinary relay is no change by an officer
        assert(AmazingHub.OrgFix.Take({ data = { l = { { k = "M Test-Realm", r = r } } } }, "N Test") == 0)
        assert(AmazingHub.OrgFix.Take({ data = "x" }, "N Test") == 0)
    """)
    assert rec(guild, "M", "r") == "D"
    guild.do("A", """
        Org.DB().signups["G Test-Realm"] = { rec = { v = 1, at = 1796900000, r = "D", s = 1, n = 1, w = "WNNNNNN", gc = "MAGE" } }
        local ok, why = AmazingHub.OrgFix.Remove("G Test-Realm")
        assert(not ok and why:find("guest"))
        assert(AmazingHub.OrgFix.Remove("Nobody-Realm") == nil)
    """)


def test_an_older_client_passes_the_new_fields_on(guild):
    """A client up to 0.11.0 does not know `m` and `x`, and keeps such short texts as they came."""
    guild.do("A", """
        local r = Org.Validate({ v = 1, at = 1796900000, r = "D", s = 1, n = 1, w = "WNNNNNN", m = "Q", x = "a|b" })
        assert(r and r.m == nil and r.x == nil)
        assert(Org.StyleOf({ m = "CR" }) == nil and Org.StyleOf({ m = "R" }) == "R" and Org.StyleOf({}) == nil)
        assert(#"m" <= 16 and #("x"):rep(48) <= Org.FUTURE_TEXT)
    """)
