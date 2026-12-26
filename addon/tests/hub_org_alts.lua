-- One sign-up for all characters of a player (addon/AmazingHub/Features/Raids/OrgAlts.lua, OrgSeats.lua) with the real
-- Org, OrgFix, OrgPool, OrgSolver and OrgPlan. Synthetic names only. Run by addon/tests/test_hub_raids.py.
ADDON = ADDON or "."
local function check(cond, what) if not cond then error("FAIL: " .. what, 0) end end

local NOW = 1796900000
local clock, me, officer = NOW, "Kia", false
function GetServerTime() return clock end
function GetTime() return clock end
function time() return clock end
function UnitLevel() return 60 end
function GetRealmName() return "Realm" end
function GetNumGuildMembers() return 0 end
local sent = {}
AmazingHub = {
  db = { profile = {}, members = {}, altLinks = { ["Alto-Realm"] = "Kia-Realm", ["Low-Realm"] = "Kia-Realm" } },
  UI = { GetFeature = function() return nil end }, Colors = {}, Calendar = {},
  Compat = { PlayerName = function() return me end, RealmOffset = function() return 3600 end, After = function() end },
  SyncService = { OFFICER_DOMAINS = {}, MEMBER_ACTIONS = {}, On = function() end,
    Publish = function(_, _, act, data) sent[#sent + 1] = { act = act, data = data }; return "id" end },
}
function AmazingHub:GetPlayerKey(name) return name .. "-Realm" end
function AmazingHub:LocalMemberKey(key) return key end
function AmazingHub:IsOfficer() return officer end
function AmazingHub:IsOfficerByName() return true end
function AmazingHub:SafeCall(fn, ...) return pcall(fn, ...) end
for _, f in ipairs({ "Org", "OrgAlts", "OrgFix", "OrgPool", "OrgSolver", "OrgSeats", "OrgPlan" }) do dofile(ADDON .. "/Features/Raids/" .. f .. ".lua") end
local Org, Alts, Fix, Pool, S, Plan = AmazingHub.Org, AmazingHub.OrgAlts, AmazingHub.OrgFix, AmazingHub.OrgPool, AmazingHub.OrgSolver, AmazingHub.OrgPlan
local ROSTER = {}
for name, r in pairs({ Kia = { 60, "PRIEST" }, Alto = { 60, "WARRIOR" }, Low = { 40, "MAGE" }, Other = { 60, "MAGE" } }) do
  ROSTER[name .. "-Realm"] = { name = name, level = r[1], class = r[2], seen = NOW }
end
Org.Roster = function() return ROSTER end
local db = Org.DB()

-- The text of one character
do
  local n, r, p = Alts.Read(Alts.Text("Ann Tester", "HD", 2))
  check(n == "Ann Tester" and r == "HD" and p == 2, "there and back")
  check(Alts.Read("0 Ann Tester") == "Ann Tester", "not raiding needs no role")
  for _, bad in ipairs({ "2 Ann", "4T Ann", "2TT Ann", "2T ", "Ann", "2T A|nn", 5 }) do check(not Alts.Read(bad), "refused: " .. tostring(bad)) end
  local rec = Org.Validate({ v = 1, at = NOW, r = "T", s = 1, n = 1, w = "WNNNNNN", p = 9, a1 = "9X y", a2 = "1T Ann" })
  check(rec.p == nil and rec.a1 == nil and rec.a2 == "1T Ann", "odd ones are dropped, the sign-up stays")
end

-- Saving names the other characters and keeps their own records
local BASE = { r = "HD", s = 3, n = 2, w = "WCNNNNN" }
local function with(t) local o = {}; for k, v in pairs(BASE) do o[k] = v end; for k, v in pairs(t or {}) do o[k] = v end; return o end
local others = Alts.Others()
check(#others == 1 and others[1].key == "Alto-Realm" and others[1].p == 0, "the linked one of level 58 or more, not raiding yet")
others[1].r, others[1].p = "T", 2
local rec = Org.Save(with({ others = others }))
check(rec.p == 1 and rec.a1 == "2T Alto" and not rec.a2, "named: " .. tostring(rec.a1))
local alto = db.mine["Alto-Realm"]
check(alto and alto.r == "T" and alto.p == 2 and alto.w == "WCNNNNN" and alto.n == 2 and alto.a1 == "1HD Kia" and alto.at == rec.at, "Alto's own record")
check(Alts.Signed(), "signed up")

-- An officer who heard only Kia's record knows both
local LINKS = AmazingHub.db.altLinks
local function keyOf(n) return n .. "-Realm" end
do
  local all, who = Alts.Merge({ ["Kia-Realm"] = rec }, LINKS, keyOf)
  check(all["Alto-Realm"].r == "T" and all["Alto-Realm"].p == 2 and all["Alto-Realm"].w == rec.w and who["Alto-Realm"] == "Kia-Realm", "the alt from the main's record")
  local none = Alts.Merge({ ["Kia-Realm"] = rec }, {}, keyOf)
  check(none["Kia-Realm"] and not none["Alto-Realm"], "nobody signs up a character that is not linked to them")
  -- an older client: Alto's newer record says other days and names nobody
  local old = { v = 1, at = rec.at + 10, ok = rec.at + 10, r = "TD", s = 1, n = 1, w = "NNWNNNN" }
  all = Alts.Merge({ ["Kia-Realm"] = rec, ["Alto-Realm"] = old }, LINKS, keyOf)
  check(all["Kia-Realm"].w == "NNWNNNN" and all["Kia-Realm"].r == "HD" and all["Alto-Realm"].r == "TD" and all["Alto-Realm"].p == 2,
    "the newest days count for both, roles stay each character's, the priority said before stays")
  all = Alts.Merge({ ["Kia-Realm"] = rec, ["Alto-Realm"] = { v = 1, at = rec.at + 10, off = true } }, LINKS, keyOf)
  check(all["Alto-Realm"].off and not all["Kia-Realm"].off, "one character off, the other stays")
  local single = { v = 1, at = 1, r = "D" }
  check(Alts.Merge({ x = single }, LINKS, keyOf).x == single, "one character: untouched")
end

-- On the alt the same sign-up shows, and a change there counts for both
me = "Alto"
clock = clock + 60
check(Org.Mine().w == "WCNNNNN" and Alts.Others()[1].name == "Kia" and Alts.Others()[1].p == 1, "the same on the other character")
local f = {}
for k, v in pairs(Org.Mine()) do f[k] = v end
f.w = "WWWNNNN"
check(Org.Save(f).w == "WWWNNNN" and db.mine["Kia-Realm"].w == "WWWNNNN" and db.mine["Kia-Realm"].r == "HD" and db.mine["Alto-Realm"].p == 2, "changed on one, counts for all")
me = "Kia"
-- the receipt of either is good for both
db.receipts["Alto-Realm"] = { at = Org.Mine().at, by = "Officer", t = clock }
check(Org.StatusLine():find("Received by Officer"), "received")

-- An officer edits one: the days reach the other's record on the player's PC
do
  local change = {}
  for k, v in pairs(db.mine["Alto-Realm"]) do change[k] = v end
  change.at, change.ok, change.x, change.w, change.a1 = clock + 5, clock + 5, "Officer", "NNNNNWW", nil
  check(Fix.Take({ data = { l = { { k = "Alto-Realm", r = change } } } }, "Officer") == 1, "taken")
  check(db.mine["Kia-Realm"].w == "NNNNNWW" and db.mine["Kia-Realm"].x == "Officer" and db.mine["Kia-Realm"].r == "HD", "and shared")
  officer = true
  db.signups["Kia-Realm"], db.signups["Alto-Realm"] = { rec = rec }, nil
  check(Fix.Held("Alto-Realm").r == "T", "an officer can edit the alt known from the main's record")
  clock = clock + 100
  local r = Fix.Save("Alto-Realm", with({ r = "TD", w = "CCCCCCC", p = 2 }))
  check(r and r.p == 2 and not r.a1 and Alts.RecOf(db.signups, "Kia-Realm").w == "CCCCCCC" and Alts.RecOf(db.signups, "Kia-Realm").r == "HD", "an officer's edit")
  officer = false
end

-- Leads: approving one approves the player
db.leadsDoc = { rev = 1, at = NOW, by = "x", v = { ["Alto-Realm"] = true } }
check(Org.Leads()["Kia-Realm"] and Org.Leads()["Alto-Realm"] and not Org.Leads()["Other-Realm"], "the player leads")
officer = true
Org.SetLead("Kia-Realm", false)
check(not next(Org.Leads()), "taken back for all")
officer = false

-- Withdrawing takes all of them off
clock = clock + 100
local off = Org.Withdraw()
check(off.off and off.a1 == "0 Alto" and db.mine["Alto-Realm"].off and not Alts.Signed(), "all off")
do
  local all = Alts.Merge({ ["Kia-Realm"] = Org.Validate(off), ["Alto-Realm"] = alto }, LINKS, keyOf)
  check(all["Alto-Realm"].off, "an officer who never heard Alto again knows too")
end
-- A character linked later joins the sign-up as not raiding
clock = clock + 100
AmazingHub.db.altLinks = {}
db.mine["Alto-Realm"] = nil
Org.Save(with({ w = "WWWWWWW" }))
AmazingHub.db.altLinks = LINKS
me = "Alto"
check(Alts.Even() and Org.Mine().w == "WWWWWWW" and Org.Mine().p == 0, "linked later: there, not raiding")
me = "Kia"

----------------------------------------------------------------------
-- The pool and the solver
----------------------------------------------------------------------
local cfg = {}
for k, v in pairs(Org.DEFAULTS) do cfg[k] = v end
local week = Org.WeekNum(NOW) + 1
local keys = Org.WeekKeys(week)
local built = Pool.Build({ ["Kia-Realm"] = { rec = rec } }, ROSTER, {}, {}, cfg, keys, NOW, {}, LINKS)
check(#built.pool == 2 and built.pool[1].player == "Kia-Realm" and built.pool[1].several and built.pool[1].prio == 2, "two entries, one player")
local n = Pool.Numbers(built, cfg)
check(n.signed == 1 and n.tank == 1 and n.heal == 1 and n.first.H == 1 and n.wants[10] == 1, "counted once, with what both can do")
check(Pool.Nights(built.pool, cfg)[1].W == 1 and Pool.Nights(built.pool, cfg)[1].T == 1, "once per night")
do
  local none = Org.Validate(with({ v = 1, at = NOW, p = 0, a1 = "1T Alto" }))
  local b = Pool.Build({ ["Kia-Realm"] = { rec = none } }, ROSTER, {}, {}, cfg, keys, NOW, {}, LINKS)
  check(#b.pool == 1 and b.pool[1].id == "Alto-Realm" and not b.pool[1].several and b.withdrawn == 0, "not raiding on the main")
end

local function P(id, cls, roles, avail, extra)
  local p = { id = id, cls = cls, roles = roles, avail = avail or "WNNNNNN", sizes = { 10 }, max_nights = 1, ilvl = 60, level = 60 }
  for k, v in pairs(extra or {}) do p[k] = v end
  return p
end
local CL = { "MAGE", "ROGUE", "HUNTER", "WARLOCK", "PALADIN", "DRUID" }
local function nine()   -- a 10 without its second tank
  local list = { P("Lead", "WARRIOR", { "T" }, nil, { lead = true }), P("H1", "PRIEST", { "H" }), P("H2", "SHAMAN", { "H" }) }
  for i = 1, 6 do list[#list + 1] = P("D" .. i, CL[i], { "D" }) end
  return list
end
local function seatOf(res, id)
  for _, r in ipairs(res.raids) do for _, s in ipairs(r.seats) do if s.id == id then return r, s.role end end end
end
local function solve(list, more) local i = { players = list, tries = 5 }; for k, v in pairs(more or {}) do i[k] = v end; return S.Solve(i) end

-- one seat a night: the main heals, the alt could tank the same night
local list = nine()
list[#list + 1] = P("Main", "PRIEST", { "D" }, nil, { player = "m", prio = 1 })
list[#list + 1] = P("Alt", "WARRIOR", { "T" }, nil, { player = "m", prio = 2 })
local res = solve(list)
check(#res.raids == 1 and seatOf(res, "Alt") and not seatOf(res, "Main"), "the empty tank seat needs the alt more")
check(not res.reasons.Main and not res.reasons.Alt, "the player has their raid: no reason for the other character")
-- enough tanks: the first choice
list[#list + 1] = P("T2", "DRUID", { "T" })
res = solve(list)
check(seatOf(res, "T2") and not (seatOf(res, "Main") and seatOf(res, "Alt")), "never both in one night")
-- same role, same class: the first choice wins
list = nine()
list[#list + 1] = P("Aaa", "WARRIOR", { "T" }, nil, { player = "m", prio = 2 })
list[#list + 1] = P("Bbb", "WARRIOR", { "T" }, nil, { player = "m", prio = 1 })
check(seatOf(solve(list), "Bbb"), "first choice before also good")
-- only if needed: not before anybody else, but for the seat that would stay empty
list = nine()
list[#list + 1] = P("Need", "WARRIOR", { "T" }, nil, { player = "m", prio = 3, satout = true, signed = 1 })
check(seatOf(solve(list), "Need"), "needed")
list[#list + 1] = P("T2", "WARRIOR", { "T" }, "CNNNNNN", { signed = 2 })
check(seatOf(solve(list), "T2") and not seatOf(solve(list), "Need"), "not needed: somebody else can")

-- a second time the same raid: only the seat that stays empty
local function two(extraD)
  local l = {}
  for g, day in ipairs({ "WNNNNNN", "NWNNNNN" }) do
    l[#l + 1] = P("Lead" .. g, "WARRIOR", { "T" }, day, { lead = true })
    l[#l + 1] = P("Tank" .. g, "DRUID", { "T" }, day)
    l[#l + 1] = P("HA" .. g, "PRIEST", { "H" }, day); l[#l + 1] = P("HB" .. g, "SHAMAN", { "H" }, day)
    for i = 1, 5 do l[#l + 1] = P("D" .. g .. i, CL[i], { "D" }, day) end
  end
  l[#l + 1] = P("Main", "MAGE", { "D" }, "WWNNNNN", { player = "m", prio = 1, max_nights = 2 })
  l[#l + 1] = P("Alt", "ROGUE", { "D" }, "WWNNNNN", { player = "m", prio = 2, max_nights = 2 })
  for i = 1, extraD do l[#l + 1] = P("Extra" .. i, "MAGE", { "D" }, "WWNNNNN") end
  return l
end
res = solve(two(0))
check(#res.raids == 2 and seatOf(res, "Main") and seatOf(res, "Alt") and seatOf(res, "Main") ~= seatOf(res, "Alt"), "nobody else for the last seat: the alt")
res = solve(two(1))
check(seatOf(res, "Extra1") and not (seatOf(res, "Main") and seatOf(res, "Alt")), "everybody gets a first seat before anybody a second")
local tight = two(0)
for _, p in ipairs(tight) do if p.player then p.max_nights = 1 end end
res = solve(tight)
check(not (seatOf(res, "Main") and seatOf(res, "Alt")), "the nights count for the player")
-- a pinned second seat stays
res = solve(two(1), { pins = { seats = { { id = "Main", size = 10, gid = 0, role = "D" }, { id = "Alt", size = 10, gid = 1, role = "D" } } } })
check(seatOf(res, "Main").gid == 0 and seatOf(res, "Alt").gid == 1, "both pinned")
-- a wish names a character and means the player
do
  local a, m, b = { id = "A", me = { id = "A" }, buddies = { "m" } }, nil, nil
  check(S.friends(a, { who = { m = true }, ids = { Alt = true } }) == 1, "raiding with either character")
end

-- The draft's rules, backups and who is left out, by player
do
  local who = { { id = "Main", name = "Main", player = "m", prio = 1, several = true, avail = "WWNNNNN", roles = { "D" }, sizes = { 10 }, max_nights = 1, level = 60 },
    { id = "Alt", name = "Alt", player = "m", prio = 2, several = true, avail = "WWNNNNN", roles = { "D" }, sizes = { 10 }, max_nights = 1, level = 60 } }
  local plan = { week = week, reasons = {}, raids = {
    { id = "a", size = 10, gid = 0, night = 1, seats = { { k = "Main", r = "D" } } },
    { id = "b", size = 10, gid = 1, night = 1, seats = { { k = "Alt", r = "D" } } } } }
  local bad = Plan.Check(plan, who, cfg)
  local function says(id, t) for _, x in ipairs(bad[id] or {}) do if x:find(t) then return true end end end
  check(says("b", "Alt is in two raids on"), "the same night on two characters")
  plan.raids[2].night = 2
  bad = Plan.Check(plan, who, cfg)
  check(not says("b", "in two raids") and says("b", "over their 1 nights"), "their nights together")
  plan.raids[2].seats = {}
  local free = Plan.FreeFor(plan, plan.raids[2], who, cfg)
  check(#free == 1 and free[1].p.id == "Alt" and free[1].second and free[1].also == "group 1 as Main", "the alt can back up another night")
  plan.raids[2].night = 1
  check(#Plan.FreeFor(plan, plan.raids[2], who, cfg) == 0, "not the same night")
  check(#Plan.Coverage(plan, who).none == 0, "who raids with one character is not left out")
  plan.raids[1].seats = {}
  check(#Plan.Coverage(plan, who).none == 1, "and is left out once")
  -- a raid kept whole: the player is busy, the other character may only fill what stays open
  plan.raids[1].seats, plan.raids[1].lock = { { k = "Main", r = "D" } }, true
  local input = { players = who }
  who[1].max_nights, who[2].max_nights = 2, 2
  Plan.ApplyLocks(input, plan)
  local a = input.players[2]
  check(a.avail == "NWNNNNN" and a.max_nights == 1 and a.sizes[1] == 10 and a.held[1] == 10 and #input.players[1].sizes == 0, "kept raids")
end
-- This week, on the main: the alt's seat
do
  Org.DB().plans = { [week] = { rev = 1, at = NOW, by = "O", v = { week = week, reasons = {}, raids = {
    { id = week .. "-10-0", size = 10, gid = 0, night = 1, seats = { { k = "Alto-Realm", r = "T" } } } } } } }
  local m = Plan.Mine(week)
  check(#m.seats == 0 and m.others[1].other == "Alto" and #m.backup == 0, "the seat of the other character")
end
return "ok"
