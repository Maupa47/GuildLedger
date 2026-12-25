"""Amazing Hub, Features/Raids/OrgInbox.lua (admin, 2026-12-25): what the guild website hands over through Inbox.lua.
Several clients' real Org, OrgFix, OrgPlan and OrgInbox, joined by a made-up guild channel; the file is written by the
real companion code. Synthetic names only."""

from __future__ import annotations

import sys

import pytest
from test_hub import HUB, ROOT
from test_hub_points_sync import Guild

sys.path.insert(0, str(ROOT / "companion"))
from guildledger import drop  # noqa: E402

NOW = 1796900000
WEEK = (NOW - 1135742400) // 604800
WORLD = """
GUILD, SIZE = "Amazing", 60
function GetGuildInfo() return GUILD, "Rank", 1 end
AmazingHub.SameGuildName = function(a, b) return a == b end
function AmazingHub:KeyOfRosterName(n) return n .. "-Realm" end
function AmazingHub:WholeRoster() return true end
local NAMES = { "A Test", "B Test", "M Test", "N Test", "Low Test" }
function GetNumGuildMembers() return #NAMES end
function GetGuildRosterInfo(i) return NAMES[i], "Rank", 1, NAMES[i] == "Low Test" and 20 or 60, "", "", "", "", true, "", "MAGE" end
EVENTS, MADE, CHANGED, CANCELLED = {}, 0, 0, 0
AmazingHub.Calendar = {
  GetEvents = function() return EVENTS end,
  Create = function(_, title, when, size, note, kind, share, id)
    MADE = MADE + 1; id = id or (ME .. MADE); EVENTS[id] = { id = id, title = title, when = when }; return EVENTS[id] end,
  Update = function(_, id) CHANGED = CHANGED + 1; return EVENTS[id] end,
  Cancel = function(_, id) CANCELLED = CANCELLED + 1; EVENTS[id].canceled = true end }
"""


class Web(Guild):
    FILES = Guild.FILES + ("Features/Raids/OrgPool.lua", "Features/Raids/OrgPlan.lua", "Features/Raids/OrgInbox.lua")

    def __init__(self, **officers):
        super().__init__(**officers)
        for lua in self.clients.values():
            lua.execute(WORLD)

    def box(self, *who, **parts):
        text = drop.render({"v": 1, "at": NOW, "guild": "Amazing", "signups": [], "plans": [], "answers": [], **parts})
        for n in who:
            self.clients[n].execute(text)

    def take(self, who):
        return self.clients[who].eval("AmazingHub.OrgInbox.Take()")

    def ev(self, who, code):
        return self.clients[who].eval(code)


def su(name="M Test", at=NOW - 100, **more):
    return {"k": f"{name}-Realm", "r": {"v": 1, "at": at, "ok": at, "r": "H", "s": 3, "n": 2, "w": "WWNNNNN", "web": True, **more}}


def plan(rev=1, at=NOW - 100, week=WEEK, seats=(("M Test", "H"), ("A Test", "T")), rid="w1-10-0", **more):
    v = {"week": week, "mode": "fresh", "raids": [{"id": rid, "size": 10, "gid": 0, "night": 2, "lead": "A Test-Realm", "seats": [
        {"k": f"{n}-Realm", "r": r} for n, r in seats]}], "reasons": {"N Test-Realm": {"10": "came after the seats were full"}}, **more}
    return {"rev": rev, "at": at, "by": "Officer", "v": v}


SIGNUP = 'AmazingHub.Org.DB().signups["M Test-Realm"]'
MINE = 'AmazingHub.Org.DB().mine["M Test-Realm"]'
PLAN = f"AmazingHub.Org.DB().plans[{WEEK}]"


@pytest.fixture
def g():
    return Web(A=True, B=True, M=False, N=False)


def test_a_website_sign_up_reaches_the_member_and_the_officers_through_one_officer(g):
    g.box("A", signups=[su()])
    assert g.take("A") == (1, 0)
    sent = g.settle("A", "B", "M", "N")
    assert sum("org:relay" in s for s in sent) == 1
    assert g.ev("A", SIGNUP + ".rec.r") == g.ev("B", SIGNUP + ".rec.r") == g.ev("M", MINE + ".r") == "H"
    assert g.ev("N", "next(AmazingHub.Org.DB().mine)") is None
    assert g.ev("M", "AmazingHub.Org.StatusLine()").startswith("Changed on the website on 10.12. The newest counts")
    g.box("B", signups=[su()])                      # the second officer with a companion has nothing left to send
    assert g.take("B") == (0, 0) and not g.settle("A", "B", "M", "N")
    assert g.take("A") == (0, 0) and not g.settle("A", "B", "M", "N")    # nor the first one after a /reload


def test_a_newer_sign_up_in_the_game_stays_and_the_next_save_counts(g):
    g.do("M", 'assert(Org.Save({ r = "D", s = 1, n = 2, w = "WWNNNNN" }))')
    g.box("M", signups=[su()])
    g.take("M")
    assert g.ev("M", MINE + ".r") == "D"
    g.box("M", signups=[su(at=NOW + 300)])           # a website clock a little ahead
    g.take("M")
    assert g.ev("M", MINE + ".r") == "H" and g.ev("M", MINE + ".web") is True
    g.do("M", 'assert(Org.Save({ r = "D", s = 1, n = 2, w = "WWNNNNN" }))')
    assert g.ev("M", MINE + ".r") == "D" and g.ev("M", MINE + ".web") is None and g.ev("M", MINE + ".at") == NOW + 301


def test_a_members_client_takes_only_its_own_and_passes_nothing_on(g):
    g.box("M", signups=[su(), su("N Test")], plans=[plan()])
    assert g.take("M") == (0, 0)
    sent = g.settle("A", "B", "M", "N")
    assert not [s for s in sent if "org:" in s]
    assert g.ev("M", MINE + ".r") == "H" and g.ev("M", 'AmazingHub.Org.DB().signups["N Test-Realm"]') is None
    assert g.ev("M", f"(AmazingHub.Org.DB().plans or {{}})[{WEEK}]") is None


def test_a_withdrawal_on_the_website(g):
    g.box("A", signups=[su()])
    g.take("A")
    g.settle("A", "B", "M")
    g.box("A", signups=[{"k": "M Test-Realm", "r": {"v": 1, "at": NOW - 50, "off": True, "web": True}}])
    g.take("A")
    g.settle("A", "B", "M")
    assert g.ev("M", MINE + ".off") is True and g.ev("B", SIGNUP + ".rec.off") is True
    assert g.ev("M", "AmazingHub.Org.StatusLine()").startswith("Withdrawn on the website on 10.12.")


def test_a_member_who_was_offline_gets_it_later(g):
    g.do("M", 'assert(Org.Save({ r = "D", s = 1, n = 2, w = "WWNNNNN" }))')
    g.wait(1000)
    g.box("A", signups=[su(at=NOW + 900)])
    g.take("A")
    g.settle("A", "B")
    lua = g.clients["A"]
    lua.globals().R = g._copy(g.clients["M"].eval("AmazingHub.Org.Outgoing()"), lua)
    lua.execute('AmazingHub.Org.ReceiveOwn("M Test-Realm", R, 60)')       # they come online with the old one
    g.settle("A", "B", "M")
    assert g.ev("M", MINE + ".r") == "H"


def test_an_old_client_keeps_and_passes_on_the_mark():
    """0.13.0 does not know `web`: as any plain field of a later version it survives there (Org.lua keepFuture)."""
    import subprocess
    r = subprocess.run(["git", "-C", str(ROOT), "show", "6ca2152:addon/AmazingHub/Features/Raids/Org.lua"], capture_output=True)
    if r.returncode:
        pytest.skip("the old version is not in this checkout")
    g = Web(A=True)
    lua = g.clients["A"]
    lua.execute(r.stdout.decode())
    lua.globals().R = lua.table_from({"v": 1, "at": NOW, "r": "H", "s": 3, "n": 2, "w": "WWNNNNN", "web": True})
    assert lua.eval("AmazingHub.Org.Validate(R).web") is True


def test_a_published_week_arrives_with_its_revision_and_calendar_events(g):
    g.box("A", plans=[plan()], answers=[{"w": WEEK, "id": "w1-10-0", "k": "M Test-Realm", "a": "no", "t": NOW - 10}])
    assert g.take("A") == (0, 1)
    sent = g.settle("A", "B", "M", "N")
    assert sum("org:plan" in s for s in sent) == 1                        # the week and its answers in one message
    for who in "ABMN":
        assert (g.ev(who, PLAN + ".rev"), g.ev(who, PLAN + ".at"), g.ev(who, PLAN + ".by")) == (1, NOW - 100, "Officer")
        assert g.ev(who, f'AmazingHub.OrgPlan.Answers({WEEK})["w1-10-0"]["M Test-Realm"].a') == "no"
        assert g.ev(who, PLAN + '.v.reasons["N Test-Realm"][10]') == "came after the seats were full"
    assert g.ev("A", "MADE") == 1 and g.ev("B", "MADE") == 0
    assert g.ev("B", PLAN + '.v.ev["w1-10-0"]') == "pw1-10-0.1"
    g.box("B", plans=[plan()])
    assert g.take("B") == (0, 0) and g.ev("B", "MADE") == 0
    assert g.take("A") == (0, 0) and not g.settle("A", "B", "M", "N")


def test_two_officers_who_did_not_hear_each_other_make_the_same_event(g):
    for o in "AB":
        g.box(o, plans=[plan()])
        g.take(o)
    ids = {g.ev(o, "(next(EVENTS))") for o in "AB"}
    assert ids == {"pw1-10-0.1"}
    g.settle("A", "B", "M", "N")
    assert g.ev("A", PLAN + '.v.ev["w1-10-0"]') == g.ev("B", PLAN + '.v.ev["w1-10-0"]')


def test_a_changed_week_updates_the_event_and_an_older_one_is_not_taken(g):
    g.box("A", plans=[plan()])
    g.take("A")
    g.box("A", plans=[plan(rev=2, at=NOW - 50, seats=(("N Test", "H"),))])
    assert g.take("A") == (0, 1)
    assert (g.ev("A", "MADE"), g.ev("A", "CHANGED"), g.ev("A", "CANCELLED")) == (1, 1, 0)
    g.box("A", plans=[plan(rev=3, at=NOW - 60)])          # a higher revision, but published before the one held
    assert g.take("A") == (0, 0) and g.ev("A", PLAN + ".rev") == 2
    g.box("A", plans=[plan(rev=3, at=NOW - 40, rid="w1-10-9")])
    assert g.take("A") == (0, 1) and g.ev("A", "CANCELLED") == 1 and g.ev("A", "MADE") == 2


def test_an_officers_own_draft_stays(g):
    g.do("A", f"Org.DB().drafts = {{ [{WEEK}] = {{ week = {WEEK}, raids = {{}} }} }}")
    g.box("A", plans=[plan()])
    g.take("A")
    assert g.ev("A", f"AmazingHub.Org.DB().drafts[{WEEK}] ~= nil")


def test_an_answer_alone_goes_out_too_and_only_for_a_seat(g):
    g.box("A", plans=[plan()])
    g.take("A")
    g.settle("A", "B", "M")
    a = {"w": WEEK, "id": "w1-10-0", "k": "M Test-Realm", "a": "yes", "t": NOW - 5}
    g.box("A", answers=[a, {**a, "k": "N Test-Realm"}, {**a, "id": "gone"}, {**a, "a": "maybe", "t": NOW}])
    assert g.take("A") == (0, 1)
    g.settle("A", "B", "M")
    assert g.ev("B", f'AmazingHub.OrgPlan.Answers({WEEK})["w1-10-0"]["M Test-Realm"].a') == "yes"
    assert g.ev("B", f'AmazingHub.OrgPlan.Answers({WEEK})["w1-10-0"]["N Test-Realm"]') is None


def test_a_full_drop_box_does_not_flood_the_channel(g):
    rows = [su(f"P{i} Test") for i in range(150)]
    g.box("A", signups=rows)
    assert g.take("A") == (150, 0)
    lua = g.clients["A"]
    assert lua.eval("#OUT") == 1 and lua.eval("#OUT[1].data.l") == 60     # the rest later (In.GAP), one after the other
    sent = g.settle("A", "B")
    assert sum(s == "A org:relay" for s in sent) == 3
    assert g.ev("B", 'AmazingHub.Org.DB().signups["P149 Test-Realm"] ~= nil')


def test_odd_things_in_the_box_are_left_out(g):
    g.box("A", signups=[su("Low Test"), su(at=NOW + 5000), su(r="XX"), {"k": 5, "r": {}}, 7, su("N Test")],
          plans=[plan(week=WEEK - 1), plan(at=NOW + 5000), {"rev": "x", "v": {}}, 3], answers=[{}, 4])
    assert g.take("A") == (1, 0)
    assert g.ev("A", SIGNUP) is None and g.ev("A", 'AmazingHub.Org.DB().signups["N Test-Realm"].rec.r') == "H"


def test_another_guild_an_empty_box_and_a_guest_take_nothing(g):
    g.box("A", signups=[su()])
    g.clients["A"].execute('GUILD = "Other"')
    assert g.take("A") == (None, False)
    g.clients["A"].execute('GUILD = nil')
    assert g.take("A") == (None, True)                                     # not loaded yet: asks again
    g.clients["A"].execute('GUILD = "Amazing"; AmazingHub.Guest = { Is = function() return true end, DB = Org }')
    assert g.take("A") == (None, False)
    g.clients["B"].execute((HUB / "Inbox.lua").read_text("utf-8"))        # as the pack ships it
    assert g.take("B") == (None, False)


def test_it_tries_again_until_the_guild_is_known(g):
    g.box("A", signups=[su()])
    g.clients["A"].execute("GUILD = nil; AmazingHub.OrgInbox.Try(6); GUILD = 'Amazing'; run()")
    assert g.ev("A", SIGNUP + ".rec.r") == "H"
    g.clients["B"].execute("GUILD = nil")
    g.box("B", signups=[su()])
    g.clients["B"].execute("AmazingHub.OrgInbox.Try(6); N = 0; while run() > 0 do N = N + 1 end")
    assert g.ev("B", "N") == 5


def test_the_pack_ships_an_empty_drop_box():
    """What the companion writes there holds real names: it must never be packed or committed (rule 8)."""
    assert (HUB / "Inbox.lua").read_text("utf-8").replace("\r\n", "\n").endswith("AmazingHubInbox = {\n}\n")
    script = (ROOT / "tools" / "package-collector.ps1").read_text("utf-8")
    assert "Inbox.lua" in script
