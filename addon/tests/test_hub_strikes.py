"""Amazing Hub, Features/Raids/OrgStrikes.lua and Features/Leadership/DataPanel.lua (admin, 2026-12-26): what declines and
no-shows cost, and the tables officers see. The cases in strikes_cases.json also run against the website's
reliability.py (web/tests/test_reliability.py)."""

from __future__ import annotations

import json
from pathlib import Path

from test_hub import HUB, _luajit, _run_lua

CASES = json.loads(Path(__file__).with_name("strikes_cases.json").read_text(encoding="utf-8"))["cases"]


def _lua(v) -> str:
    if isinstance(v, dict):
        return "{" + ",".join(f"[{int(k) if k.isdigit() else json.dumps(k)}]={_lua(x)}" for k, x in v.items()) + "}"
    if isinstance(v, list):
        return "{" + ",".join(map(_lua, v)) + "}"
    return json.dumps(v)


def test_the_shared_cases():
    lua = _luajit().LuaRuntime()
    lua.execute("""
        AmazingHub = { Org = { Handlers = {}, DigestParts = {}, DigestChecks = {}, Answerers = {}, KINDS = {} }, OrgPlan = {} }
        AmazingHub.LootPack = { Owner = function(k) return OWNER[k] or k end }
    """)
    for f in ("OrgRecord.lua", "OrgOld.lua", "OrgStrikes.lua"):
        lua.execute((HUB / "Features/Raids" / f).read_text("utf-8"))
    for c in CASES:
        lua.execute(f"OWNER = {_lua(c['owner'])}; OUT = AmazingHub.OrgStrikes.Of({_lua(c['nights'])}, {c['now']})")
        for who, want in c["want"].items():
            for field, value in want.items():
                assert lua.eval(f"OUT[{json.dumps(who)}][{json.dumps(field)}]") == value, (c["name"], who, field)
        for who, said in c["words"].items():
            got = lua.eval(f"(function() local t = {{}} for i, e in ipairs(OUT[{json.dumps(who)}].list) do"
                           " t[i] = AmazingHub.OrgStrikes.Words(e) end return table.concat(t, '|') end)()")
            assert got.split("|") == said, (c["name"], who)


def test_raids_older_than_the_record_keep_their_no_shows():
    """Admin, 2026-12-28 (OrgOld.lua): the hub folds a raid after 12 weeks; the strikes stay what the website says, and an
    officer who lacks the old raids gets them from another."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        OFFICER, SENT, HEARD = true, {}, {}
        AmazingHub = { Org = { Handlers = {}, DigestParts = {}, DigestChecks = {}, Answerers = {}, KINDS = {}, NoteHeard = function() end },
          OrgPlan = {}, IsOfficer = function() return OFFICER end, IsOfficerByName = function(_, n) return n == "Cid" end,
          SyncService = { Publish = function(_, _, act, data) SENT[#SENT + 1] = { act = act, data = data } end } }
        A = { nights = {} }; B = { nights = {}, oldNights = {} }; DB = A
        AmazingHub.Org.DB = function() return DB end
    """)
    for f in ("OrgRecord.lua", "OrgOld.lua", "OrgStrikes.lua"):
        lua.execute((HUB / "Features/Raids" / f).read_text("utf-8"))
    c = CASES[-1]
    lua.execute(f"NOW = {c['now']}; ALL = {_lua(c['nights'])}")
    lua.execute("""
        local Old, S = AmazingHub.OrgOld, AmazingHub.OrgStrikes
        for i, rec in ipairs(ALL) do if NOW - rec.st > 12 * 604800 then Old.Keep(rec, NOW) else A.nights[rec.id] = rec end end
        OUT = S.Of(A.nights, NOW, A.oldNights)
        LINE = S.Line(OUT.twice)
        -- another officer lacks them
        local d = {}; AmazingHub.Org.DigestParts[#AmazingHub.Org.DigestParts](d)
        DB = B
        LACK = {}; AmazingHub.Org.DigestChecks[#AmazingHub.Org.DigestChecks](d, LACK)
        DB = A; AmazingHub.Org.Answerers.old()
        DB = B
        AmazingHub.Org.Handlers.old({ data = SENT[1].data }, "Mallory")
        NONE = next(B.oldNights) == nil
        AmazingHub.Org.Handlers.old({ data = { l = { { id = "x", st = 1, n = "", c = "" } } } }, "Cid")
        AmazingHub.Org.Handlers.old({ data = SENT[1].data }, "Cid")
        SAME = select(2, Old.Sum())
        DB = A; SAME = SAME == select(2, Old.Sum())
    """)
    for who, want in c["want"].items():
        assert lua.eval(f"OUT[{json.dumps(who)}] and OUT[{json.dumps(who)}].strikes or 0") == want["strikes"], who
    assert lua.eval("LINE") == "2 no-shows"
    assert lua.eval("LACK.old") is True and lua.eval("NONE") is True and lua.eval("SAME") is True


def test_the_data_tab():
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_data.lua"), HUB) == "ok"


def test_unusual_sign_ups_a_kind_word_and_the_officers_list():
    """Admin, 2026-12-28 (OrgUnusual.lua): often no to set raids, regulars gone, no answer a day before, no on every day."""
    from test_hub_tour import _whole_hub_with

    assert _whole_hub_with("hub_unusual.lua") == "ok"
