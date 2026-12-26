"""Amazing Hub, Features/Loot/PointsSync.lua and Points:MergeStandings (admin, 2026-12-16): several officers' real
Points.lua, SyncService.lua, Org.lua and PointsSync.lua, joined by a made-up guild channel. Synthetic names only."""

from __future__ import annotations

import pytest
from test_hub import HUB, _luajit

STUB = """
NOW, LATER, OUT = 1796900000, {}, {}
function GetServerTime() return NOW end
function GetTime() return NOW end
function time() return NOW end
function IsInGuild() return true end
function GetRealmName() return "Realm" end
function UnitLevel() return 60 end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
LibStub = function() return { Serialize = function(_, t) return "x" end } end
AmazingHub = { db = { members = {}, profile = {} }, L = setmetatable({}, { __index = function(_, k) return k end }),
  VERSION = "t", State = {}, Client = { forever = true, isRetail = false }, UI = {}, Colors = {},
  Compat = { PlayerName = function() return ME end, After = function(_, fn) LATER[#LATER + 1] = fn end },
  Logger = { Warn = function() end } }
function AmazingHub:IsOfficer() return OFFICER end
function AmazingHub:IsOfficerByName() return true end
function AmazingHub:GetPlayerKey(n) return n .. "-Realm" end
function AmazingHub:LocalMemberKey(k) return (k:match("^([^-]+)") or k) .. "-Realm" end
function AmazingHub:LocalizeMemberTable(t) return t end
function AmazingHub:Print() end
function AmazingHub:SafeCall(f, ...) return f(...) end
"""
SETUP = """
local SS, P, Org = AmazingHub.SyncService, AmazingHub.Points, AmazingHub.Org
function SS:Publish(dom, act, data, o)
  OUT[#OUT + 1] = { dom = dom, act = act, data = data, rev = o and o.rev, sender = ME, by = ME }
  return "id"
end
SS:Initialize(); P:Initialize(); AmazingHub.db.points.config.startingPoints = 30
function bal(n) local s = AmazingHub.db.points.standings[n .. "-Realm"] return s and s.current or "none" end
function run() local l = LATER LATER = {} for _, f in ipairs(l) do f() end return #l end
function recv(e)
  if e.dom == "points" then P:OnSync(e) else Org.OnSync(e, e.sender) end
end
"""


class Guild:
    """Clients with the real sync code, joined by a made-up channel; test_hub_org_fix.py uses it too."""

    FILES = ("Core/SyncService.lua", "Features/Loot/Points.lua", "Features/Raids/OrgSolver.lua", "Features/Raids/OrgSeats.lua",
             "Features/Raids/Org.lua", "Features/Raids/OrgFix.lua", "Features/Loot/PointsSync.lua")

    def __init__(self, **officers: bool):
        self.lj = _luajit()
        self.clients = {}
        for name, officer in officers.items():
            lua = self.lj.LuaRuntime(unpack_returned_tuples=True)
            lua.execute(STUB)
            lua.globals().ME, lua.globals().OFFICER = name + " Test", officer
            for f in self.FILES:
                lua.execute((HUB / f).read_text("utf-8"))
            lua.execute(SETUP)
            self.clients[name] = lua

    def do(self, name: str, code: str):
        names = "local P, Org, PS = AmazingHub.Points, AmazingHub.Org, AmazingHub.PointsSync\n"
        self.clients[name].execute(names + code)

    def _copy(self, value, lua):
        if self.lj.lua_type(value) != "table":
            return value
        t = lua.table()
        for k, v in value.items():
            t[k] = self._copy(v, lua)
        return t

    def settle(self, *online: str) -> list[str]:
        """Messages and timers until all is quiet, among the clients online. Returns what was sent."""
        sent = []
        for _ in range(40):
            busy = 0
            for name in online:
                lua = self.clients[name]
                out = list(lua.globals().OUT.values())
                lua.execute("OUT = {}")
                for e in out:
                    sent.append(f"{name} {e['dom']}:{e['act']}")
                    for other in online:
                        if other != name:
                            to = self.clients[other]
                            to.globals().ENV = self._copy(e, to)
                            to.execute("recv(ENV)")
                busy += len(out)
            for name in online:  # one client's timers at a time: the others hear it first, as in the game
                ran = self.clients[name].eval("run()")
                busy += ran
                if ran:
                    break
            if not busy:
                return sent
        raise AssertionError("never quiet: " + " ".join(sent[-20:]))

    def wait(self, seconds: int):
        for lua in self.clients.values():
            lua.execute(f"NOW = NOW + {seconds}")

    def points(self, who: str = "Raider"):
        return {n: c.eval(f'bal("{who}")') for n, c in self.clients.items()}


@pytest.fixture
def guild():
    g = Guild(A=True, B=True, C=True, M=False)
    g.do("A", 'P:Award("Raider-Realm", 10, "boss")')
    g.settle("A", "B", "C", "M")
    assert g.points() == {"A": 40, "B": 40, "C": 40, "M": 40}
    g.do("A", 'P:Award("Raider-Realm", 20, "raid")')  # C and the member M are offline
    g.settle("A", "B")
    assert g.points() == {"A": 60, "B": 60, "C": 40, "M": 40}
    return g


def test_a_changed_setting_takes_no_points_from_anybody(guild):
    """The fault the admin saw: C missed a raid, changed one loot setting, and everybody had C's old points."""
    guild.do("C", 'P:SetConfigKey("cap", 95)')
    assert guild.clients["C"].eval("OUT[1].data.standings") is None  # a client of 0.11.0 keeps its own then
    guild.settle("A", "B", "C")
    got = guild.points()
    assert got["A"] == got["B"] == 60
    assert guild.clients["A"].eval("AmazingHub.db.points.config.cap") == 95


def test_the_points_pages_sync_takes_no_points_either(guild):
    guild.do("C", 'P:BroadcastSnapshot("", true)')
    guild.settle("A", "B", "C")
    assert guild.points()["A"] == guild.points()["B"] == 60
    guild.do("A", 'P:BroadcastSnapshot("", true)')
    guild.settle("A", "B", "C", "M")
    assert set(guild.points().values()) == {60}


def test_missed_points_arrive_with_an_officers_digest(guild):
    guild.do("B", "Org.SendDigest()")
    sent = guild.settle("A", "B", "C", "M")
    assert set(guild.points().values()) == {60}
    assert sum("points:rows" in s for s in sent) == 1  # one officer answers, the others stand down
    guild.wait(700)
    guild.do("B", "Org.SendDigest()")
    assert not [s for s in guild.settle("A", "B", "C", "M") if "points" in s or "want" in s]  # nothing left to send


def test_an_officer_who_missed_points_gets_them_after_their_own_digest(guild):
    guild.do("C", "Org.SendDigest()")
    guild.settle("A", "C")
    assert guild.points()["C"] == 60 and guild.points()["A"] == 60


def test_two_officers_who_each_missed_something_both_end_whole(guild):
    guild.do("C", 'P:Award("Other-Realm", 5, "help")')
    guild.settle("C")  # alone online
    guild.do("A", "Org.SendDigest()")
    assert sum("points:rows" in s for s in guild.settle("A", "B", "M")) == 1
    for who in "ACAC":
        guild.do(who, "Org.SendDigest()")
        guild.settle("A", "C")
        guild.wait(700)
    assert guild.points()["C"] == 60 and guild.points("Other")["A"] == 35


def test_a_second_officers_setting_is_not_dropped():
    """Received revisions were counted in another place than a client's own ones."""
    g = Guild(A=True, B=True)
    for cap in (91, 92, 93):
        g.do("A", f'P:SetConfigKey("cap", {cap})')
        g.settle("A", "B")
    g.do("B", 'P:SetConfigKey("cap", 77)')
    g.settle("A", "B")
    assert g.clients["A"].eval("AmazingHub.db.points.config.cap") == 77
    # what a client saved before 0.13.0 under the old place counts on
    g.do("B", 'AmazingHub.db.sync.rev = { ["points:"] = { standings = 40 }, points = { standings = 2 } }')
    g.do("B", 'P:SetConfigKey("cap", 78)')
    assert g.clients["B"].eval("OUT[1].rev") == 41


def test_a_missed_setting_comes_with_the_points():
    g = Guild(A=True, M=False)
    g.do("A", 'P:SetConfigKey("cap", 70)')
    g.settle("A")
    g.do("A", "Org.SendDigest()")
    g.settle("A", "M")
    assert g.clients["M"].eval("AmazingHub.db.points.config.cap") == 70


def test_odd_rows_are_dropped_and_members_never_send():
    g = Guild(A=True, M=False)
    g.do("M", 'assert(PS.SendRows({ ["X-Realm"] = { current = 1 } }) == 0)')
    g.do("A", """
        local function rows(s, r) return PS.OnRows({ act = "rows", data = { r = r or 0, s = s } }) end
        assert(rows({ ["X-Realm"] = { 10, -5, 0 }, ["Y-Realm"] = { "a", 1, 1 }, ["Z-Realm"] = { 0/0, 1, 1 } }) == 0)
        assert(rows({ [5] = { 1, 1, 1 }, ["X-Realm"] = "x" }) == 0)
        assert(rows({ ["X-Realm"] = { 10, 5, 0 } }, 9) == 0)            -- belongs to settings not here yet
        assert(rows({ ["X-Realm"] = { 10, 5, 0, "MAGE" } }) == 1)
        assert(rows({ ["X-Realm"] = { 3, 2, 0 } }) == 0)                -- has heard less
        assert(PS.OnRows({ act = "rows", data = "x" }) == 0)
    """)


def test_a_difference_that_cannot_be_settled_does_not_go_round():
    g = Guild(A=True, B=True)
    g.do("A", 'P:Award("Raider-Realm", 10, "a")')
    g.settle("A")
    g.do("B", 'PS.OnRows = function() return 0 end')  # takes nothing
    asked = 0
    for _ in range(20):
        g.wait(700)
        g.do("A", "Org.SendDigest()")
        asked += sum("want" in s for s in g.settle("A", "B"))
    assert asked == g.clients["A"].eval("AmazingHub.PointsSync.PAIR_MAX")
