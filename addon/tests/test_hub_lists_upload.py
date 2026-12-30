"""The guild's lists (shared/schema.md 8 "Guild lists"): written by the hub's real calendar, polls, bulletin, bank and craft
orders, saved, and read by the real companion code. A field renamed on either side fails here. Synthetic names only."""

from __future__ import annotations

import sys

from test_hub import HUB, ROOT, _luajit

for _p in (ROOT / "companion", ROOT / "bot", ROOT / "bot" / "tests"):
    sys.path.insert(0, str(_p))
from officer_pc import hub_rows  # noqa: E402

NOW = 1796900000
WORLD = f"""
function GetServerTime() return {NOW} end
time, date = os.time, os.date
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function GetRealmName() return "Realm" end
function UnitClass() return "Mage", "MAGE" end
function CreateFrame() return setmetatable({{}}, {{ __index = function() return function() end end }}) end
C_Timer = {{ After = function() end, NewTicker = function() end }}
AmazingHub = setmetatable({{ Alliance = false, AllianceSync = false, SelfTest = false, OrgPlan = false, CutBytes = false,
  db = {{ settings = {{}} }}, L = setmetatable({{}}, {{ __index = function(_, k) return k end }}),
  Client = {{ defaultRaidSize = 40 }}, UI = {{}}, Colors = {{}}, Compat = setmetatable({{ PlayerName = function() return "Offi Cer" end }},
    {{ __index = function() return function() end end }}),
  IsOfficer = function() return true end, IsOfficerByName = function() return true end, MayCreateEvents = function() return true end,
  GetPlayerKey = function(_, n, r) return n .. "-" .. (r or "Realm") end, RealmName = function() return "Realm" end,
  Finite = function(v) return tonumber(v) end, SanitizeUserText = function(_, s) return s end,
}}, {{ __index = function() return function() end end }})
"""


def test_what_the_hub_saves_is_what_the_companion_reads():
    lua = _luajit().LuaRuntime(unpack_returned_tuples=True)
    lua.execute(WORLD)
    # the revision store of the real SyncService, nothing sent
    src = (HUB / "Core" / "SyncService.lua").read_text(encoding="utf-8")
    cut = src[src.index("function SyncService:GetRevision"):]
    cut = cut[:cut.index("return nxt\nend") + len("return nxt\nend")]
    lua.execute("AmazingHub.SyncService = { On = function() end, Publish = function() end }\nlocal SyncService = AmazingHub.SyncService\n" + cut)
    for f in ("Features/Raids/Calendar.lua", "Features/Guild/Polls.lua", "Features/Guild/Bulletin.lua", "Features/Bank/GuildBank.lua",
              "Features/Crafts/CraftOrders.lua"):
        lua.execute((HUB / f).read_text(encoding="utf-8"))
    lua.execute(f"""
        local A = AmazingHub
        A.Calendar:Initialize(); A.Polls:Initialize(); A.Bulletin:Initialize()
        local e = A.Calendar:Create("Fishing", {NOW} + 9000, 10, "bring bait", "SOCIAL")
        A.Calendar:Rsvp(e.id, "yes", "DPS")
        local x = A.Calendar:Create("Mistake", {NOW} + 9000, 10, "", "SOCIAL")
        A.Calendar:Delete(x.id)
        A.Polls:Create("Earlier?", {{ "Yes", "No" }})
        for id in pairs(A.Polls:GetList()) do A.Polls:Vote(id, 2) end
        A.Bulletin:Post("Hello all", 3)
        A.GuildBank:SetNeed(2589, 40, "raid")
        A.GuildBank:Request(2589, 5, "bandages")
        A.CraftOrders:Apply("new", {{ id = "O1", item = 4240, n = 2, tip = 0, note = "thanks", ts = {NOW}, at = {NOW} }}, "Mem Ber-Realm")
        A.CraftOrders:Apply("acc", {{ id = "O1", at = {NOW} + 5 }}, "Cra Fter-Realm")
    """)

    def py(v):
        if not hasattr(v, "items"):
            return v
        d = {k: py(x) for k, x in v.items()}
        return [d[i] for i in range(1, len(d) + 1)] if d and set(d) == set(range(1, len(d) + 1)) else d

    out = hub_rows(py(lua.eval("AmazingHub.db")))
    ev = [r for r in out["calevent"] if not r.get("gone")]
    assert len(ev) == 1 and len(out["calevent"]) == 2 and ev[0]["rev"] == 1
    assert (ev[0]["rec"]["title"], ev[0]["rec"]["when"], ev[0]["rec"]["kind"]) == ("Fishing", NOW + 9000, "SOCIAL")
    assert ev[0]["rec"]["rsvps"]["Offi Cer-Realm"]["status"] == "yes"
    assert [r["rev"] for r in out["calevent"] if r.get("gone")] == [2]
    assert out["poll"][0]["rec"]["options"] == ["Yes", "No"] and out["poll"][0]["rec"]["votes"] == {"Offi Cer-Realm": 2}
    note = out["bulletin"][0]
    assert note["rev"] == 1 and note["rec"]["messages"][0]["text"] == "Hello all" and note["rec"]["messages"][0]["exp"] == NOW + 3 * 86400
    assert out["bankneeds"][0]["rev"] == 1 and out["bankneeds"][0]["rec"]["needs"]["2589"]["n"] == 40
    assert out["bankreq"][0]["rec"]["st"] == "open" and out["bankreq"][0]["rec"]["n"] == 5
    order = out["craftorder"][0]["rec"]
    assert (order["who"], order["cr"], order["st"], order["item"], order["n"]) == ("Mem Ber-Realm", "Cra Fter-Realm", "accepted", 4240, 2)
