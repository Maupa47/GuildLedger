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
        AmazingHub = { Org = { Handlers = {}, DigestParts = {}, DigestChecks = {}, Answerers = {} }, OrgPlan = {} }
        AmazingHub.LootPack = { Owner = function(k) return OWNER[k] or k end }
    """)
    for f in ("OrgRecord.lua", "OrgStrikes.lua"):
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


def test_the_data_tab():
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_data.lua"), HUB) == "ok"
