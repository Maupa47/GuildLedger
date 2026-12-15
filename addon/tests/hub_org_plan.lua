-- Raid organisation O3 (addon/AmazingHub/Features/Raids/Org.lua and OrgPool.lua): the pool,
-- the planning numbers, the officers' settings and leads, and the digest and want. Synthetic names only.
-- Run by addon/tests/test_hub_raids.py with ADDON = the AmazingHub folder.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

local NOW = 1796900000            -- Thursday 2026-12-10, UTC
local clock = NOW
function GetServerTime() return clock end
function GetTime() return clock end
function time() return clock end
function UnitLevel() return 60 end
function GetRealmName() return "Realm" end
function IsInGuild() return true end

local roster = {}
function GetNumGuildMembers() return #roster end
function GetGuildRosterInfo(i)
  local r = roster[i]
  return r[1], "Member", r[4] or 3, r[2], nil, nil, nil, nil, r[5] ~= false, nil, r[3]
end

local timers, published = {}, {}
local officers = { ["Cid Officer"] = true, ["Dee Officer"] = true }
local me = "Cid Officer"
local handlers = {}
AmazingHub = {
  db = { profile = {}, members = {} },
  UI = { GetFeature = function() return nil end },
  Compat = {
    PlayerName = function() return me end,
    RealmOffset = function() return 3600 end,
    After = function(_, fn) timers[#timers + 1] = fn end,
  },
  SyncService = {
    OFFICER_DOMAINS = {}, MEMBER_ACTIONS = {},
    On = function(_, dom, fn) handlers[dom] = fn end,
    Publish = function(_, dom, act, data) published[#published + 1] = { act = act, data = data }; return "id" end,
  },
}
function AmazingHub:GetPlayerKey(name) return name .. "-Realm" end
function AmazingHub:KeyOfRosterName(full) return full .. "-Realm" end
function AmazingHub:LocalMemberKey(key) return (key:match("^([^-]+)") or key) .. "-Realm" end
function AmazingHub:WholeRoster() return roster end
function AmazingHub:IsOfficer() return officers[me] or false end
function AmazingHub:IsOfficerByName(sender) return officers[sender:match("^([^-]+)") or sender] or false end
function AmazingHub:SafeCall(fn, ...) return pcall(fn, ...) end

dofile(ADDON .. "/Features/Raids/Org.lua")
local Pool = dofile(ADDON .. "/Features/Raids/OrgPool.lua")
local Org = AmazingHub.Org
Pool.Use(Org)
local function runTimers() local t = timers; timers = {}; for _, fn in ipairs(t) do fn() end end

-- A sign-up as stored (signups[key] = { rec, src, by, got }).
local function su(roles, extra)
  local rec = { v = 1, at = NOW - 3600, ok = NOW - 3600, r = roles, s = 7, n = 3, w = "WCNNWCB" }
  for k, v in pairs(extra or {}) do rec[k] = v end
  return { rec = rec, src = "own", by = "x", got = NOW }
end

-- 1. The pool from sign-ups, roster and settings.
roster = {
  { "Ann Tank", 60, "WARRIOR" }, { "Bob Heal", 60, "PRIEST" }, { "Cy Lead", 60, "DRUID" }, { "Dot Young", 59, "MAGE" },
  { "Eve Low", 57, "ROGUE" }, { "Fay Stale", 60, "HUNTER" }, { "Gus Away", 60, "SHAMAN", 3, false }, { "Hal Off", 60, "MAGE" },
}
local signups = {
  ["Ann Tank-Realm"] = su("TD", { b = "bob heal", b2 = "Left Guild", b3 = "Cy Lead" }),
  ["Bob Heal-Realm"] = su("HD", { d = { ["20261218"] = "N" } }),
  ["Cy Lead-Realm"] = su("TH", { l = true }),
  ["Dot Young-Realm"] = su("D"),
  ["Eve Low-Realm"] = su("D"),
  ["Fay Stale-Realm"] = su("D", { ok = NOW - 22 * 86400, at = NOW - 22 * 86400 }),
  ["Gus Away-Realm"] = su("D"),
  ["Hal Off-Realm"] = { rec = { v = 1, at = NOW, off = true }, src = "own" },
  ["Ivy Gone-Realm"] = su("D"),
}
local rosterMap = {}
for _, r in ipairs(roster) do
  rosterMap[r[1] .. "-Realm"] = { name = r[1], level = r[2], class = r[3], seen = (r[5] == false) and (NOW - 15 * 86400) or NOW }
end
local cfg = Org.Cfg()
local keys = Org.WeekKeys(Org.WeekNum(NOW) + 1)
check(keys[1] == "20261216", "next week starts Wednesday 16 December")
local built = Pool.Build(signups, rosterMap, { ["Ann Tank-Realm"] = { avgIlvl = 61 } }, { ["Cy Lead-Realm"] = true }, cfg, keys, NOW)
local names = {}
for _, p in ipairs(built.pool) do names[#names + 1] = p.name end
check(table.concat(names, ",") == "Ann Tank,Bob Heal,Cy Lead,Dot Young", "pool: " .. table.concat(names, ","))
check(#built.low == 1 and built.low[1].name == "Eve Low", "below 58: not in the pool")
check(#built.stale == 2 and built.withdrawn == 1 and #built.gone == 1, "stale (unconfirmed, unseen), withdrawn, gone")
local by = {}
for _, p in ipairs(built.pool) do by[p.name] = p end
check(by["Cy Lead"].lead and not by["Ann Tank"].lead, "an approved offer is a lead")
check(#by["Ann Tank"].buddies == 2 and by["Ann Tank"].buddies[1] == "Bob Heal-Realm"
  and by["Ann Tank"].buddies[2] == "Cy Lead-Realm" and not by["Bob Heal"].buddies and by["Ann Tank"].ilvl == 61, "buddy by key, gear from member data")
check(by["Bob Heal"].avail == "WCNNWCB" and by["Bob Heal"].avail:sub(3, 3) == "N", "the week's states")
check(by["Ann Tank"].sizes[1] == 10 and #by["Ann Tank"].sizes == 3, "raids from the bits")
-- a date override in the planned week beats the weekday
local b2 = Pool.Build({ x = su("D", { w = "NNNNNNN", d = { ["20261218"] = "W" } }) }, { x = { name = "X", level = 60, class = "MAGE", seen = NOW } }, {}, {}, cfg, keys, NOW)
check(b2.pool[1].avail == "NNWNNNN", "override in the planned week")
-- an approved lead who withdrew the offer is no lead
check(not Pool.Build({ x = su("TD") }, { x = { name = "X", level = 60, class = "MAGE", seen = NOW } }, {}, { x = true }, cfg, keys, NOW).pool[1].lead, "no offer, no lead")

-- 2. The numbers and the bottleneck line, for three pools.
local n = Pool.Numbers(built, cfg)
check(n.signed == 3 and n.below == 1 and n.tank == 2 and n.heal == 2 and n.leads == 1, "numbers")
check(n.first.T == 2 and n.first.H == 1 and n.first.D == 0, "first roles")
check(n.line == "2 can tank: enough for one 10.", "a lead is no bottleneck: " .. n.line)
local function poolOf(t, h, leads, dps)
  local pool = {}
  for i = 1, t do pool[#pool + 1] = { roles = { "T", "D" }, sizes = { 10 }, level = 60, lead = i <= leads, offered = i <= leads } end
  for _ = 1, h do pool[#pool + 1] = { roles = { "H", "D" }, sizes = { 10 }, level = 60 } end
  for _ = 1, dps do pool[#pool + 1] = { roles = { "D" }, sizes = { 10, 40 }, level = 60 } end
  return { pool = pool, stale = {}, low = {}, gone = {}, withdrawn = 0 }
end
check(Pool.Numbers(poolOf(8, 20, 1, 30), cfg).line:find("1 can lead (0 in reserve)", 1, true), "few leads are said")
check(Pool.Numbers(poolOf(8, 20, 7, 30), cfg).line == "8 can tank: enough for four 10s.", "tanks short")
check(Pool.Numbers(poolOf(12, 5, 7, 30), cfg).line == "5 can heal: enough for two 10s.", "healers short")
check(Pool.Numbers(poolOf(0, 0, 0, 0), cfg).line == "Nobody has signed up yet.", "empty pool")
local rows = Pool.Nights(built.pool, cfg)
check(rows[1].W == 3 and rows[1].T == 2 and rows[1].H == 2 and rows[7].B == 3 and rows[3].W + rows[3].C == 0, "nights against roles")
check(#Pool.Filter({ { name = "Ann Tank", offered = false }, { name = "Cy Lead", offered = true } }, "", true) == 1
  and #Pool.Filter({ { name = "Ann Tank" }, { name = "Cy Lead" } }, "an", false) == 1, "the list's filter")
local st = Pool.SolverSettings(cfg)
check(st.templates[40].heal == 8 and st.minFill[40] == 0.6 and st.weights.role[1] == 4, "solver settings from cfg")

-- 3. Settings and leads: officers write, members cannot.
local doc = Org.SetCfg({ tries = 10, fill10 = 80 })
check(doc and doc.rev == 1 and published[#published].act == "cfg" and Org.Cfg().tries == 10 and Org.Cfg().fill10 == 80, "an officer saves the settings")
check(select(2, Org.SetCfg({ t10min = 3, t10max = 2 })):find("tanks 10"), "tanks at least above at most is refused")
check(select(2, Org.SetCfg({ t10max = 5, h10 = 6 })):find("seats 10"), "more seats than the raid has is refused")
check(Org.SetCfg({ tries = 1000 }) == nil, "out of range refused")
me = "Ann Tank"
check(Org.SetCfg({ tries = 5 }) == nil and Org.SetLead("Ann Tank-Realm", true) == nil, "a member cannot write")
handlers.org({ act = "cfg", data = { rev = 9, at = NOW, by = "Ann", v = { tries = 2 } } }, "Ann Tank-Realm")
handlers.org({ act = "leads", data = { rev = 9, at = NOW, by = "Ann", v = { ["Ann Tank-Realm"] = true } } }, "Ann Tank-Realm")
check(Org.Cfg().tries == 10 and not Org.Leads()["Ann Tank-Realm"], "cfg and leads from a member are ignored")
handlers.org({ act = "cfg", data = { rev = 2, at = NOW, by = "Dee", v = { tries = 20 } } }, "Dee Officer-Realm")
check(Org.Cfg().tries == 20 and Org.Cfg().fill10 == 90, "a newer cfg from an officer is taken whole")
handlers.org({ act = "cfg", data = { rev = 2, at = NOW - 5, by = "Zed", v = { tries = 3 } } }, "Dee Officer-Realm")
check(Org.Cfg().tries == 20, "same revision, older time: ignored")
handlers.org({ act = "cfg", data = { rev = 3, at = NOW, by = "Dee", v = { tries = 3, extra = 1, showCores = "yes" } } }, "Dee Officer-Realm")
check(Org.Cfg().tries == 20, "a cfg with a bad field is ignored whole")
me = "Cid Officer"
check(Org.SetLead("Cy Lead-Realm", true).rev == 1 and Org.Leads()["Cy Lead-Realm"], "an officer approves a lead")
check(AmazingHub.RaidSubsHidden().cores and AmazingHub.RaidSubsHidden().raiders, "old sub-tabs hidden by default")
Org.SetCfg({ tries = 20, showRaiders = true })
check(AmazingHub.RaidSubsHidden().cores and not AmazingHub.RaidSubsHidden().raiders, "the settings can show Raiders again")

-- 4. Digest and want: nothing lacking, no want; two askers, one answer.
Org._ResetSync()
published, timers = {}, {}
local mine = Org.Digest()
check(mine.cfg == 3 and mine.leads == 1, "digest: " .. mine.cfg .. "/" .. mine.leads)
handlers.org({ act = "digest", data = mine }, "Dee Officer-Realm")
check(#timers == 0, "nothing lacking: no want")
handlers.org({ act = "digest", data = { cfg = 9, leads = 1, su = mine.su } }, "Ann Tank-Realm")
check(#timers == 0, "a digest from a member is ignored")
handlers.org({ act = "digest", data = { cfg = 9, leads = 1, su = mine.su } }, "Dee Officer-Realm")
check(#timers == 1, "a newer cfg named: a want is queued")
runTimers()
check(#published == 1 and published[1].act == "want" and published[1].data.l[1] == "cfg", "want cfg")
handlers.org({ act = "digest", data = { cfg = 9, leads = 1, su = mine.su } }, "Dee Officer-Realm")
runTimers()
check(#published == 1, "not again within 5 minutes")
-- a member who hears somebody else ask stands down
Org._ResetSync(); published = {}
me = "Ann Tank"
handlers.org({ act = "digest", data = { cfg = 9, leads = 0, su = { n = 0, h = 0 } } }, "Dee Officer-Realm")
handlers.org({ act = "want", data = { l = { "cfg" } } }, "Bob Heal-Realm")
runTimers()
check(#published == 0, "somebody else asked: no second want")
-- officers: two askers, one answer; another officer answering first means none
me = "Cid Officer"
Org._ResetSync(); published, timers = {}, {}
handlers.org({ act = "want", data = { l = { "cfg" } } }, "Ann Tank-Realm")
handlers.org({ act = "want", data = { l = { "cfg" } } }, "Bob Heal-Realm")
check(#timers == 1, "one answer queued for two askers")
runTimers()
check(#published == 1 and published[1].act == "cfg" and published[1].data.rev == 3, "the answer is the settings document")
handlers.org({ act = "want", data = { l = { "cfg" } } }, "Eve Low-Realm")
check(#timers == 0, "not again within a minute")
Org._ResetSync(); published, timers = {}, {}
handlers.org({ act = "want", data = { l = { "leads" } } }, "Ann Tank-Realm")
handlers.org({ act = "leads", data = { rev = 1, at = NOW, by = "Dee", v = { ["Cy Lead-Realm"] = true } } }, "Dee Officer-Realm")
runTimers()
check(#published == 0, "another officer answered first: no second answer")
-- sign-ups: an officer whose count differs asks; the answer is every sign-up, marked whole
Org._ResetSync(); published, timers = {}, {}
AmazingHub.db.org.signups["Ann Tank-Realm"] = su("TD")
handlers.org({ act = "digest", data = { cfg = 3, leads = 1, su = { n = 99, h = 1 } } }, "Dee Officer-Realm")
runTimers()
check(published[1] and published[1].act == "want" and published[1].data.l[1] == "su", "want su")
published = {}
handlers.org({ act = "want", data = { l = { "su" } } }, "Dee Officer-Realm")
runTimers()
check(#published >= 1 and published[1].act == "relay" and published[1].data.all, "every sign-up sent")
-- an unknown kind is ignored
Org._ResetSync(); timers = {}
handlers.org({ act = "want", data = { l = { "plan9" } } }, "Ann Tank-Realm")
check(#timers == 0, "unknown want ignored")

-- Raids last 3 hours (admin, 2026-12-15): a stored 2 reads as 3; an officer's client writes 3 for the guild, once.
do
  local db = AmazingHub.db.org
  IsInGuild = nil
  db.cfgDoc = { rev = 50, at = 1, by = "Old", v = { tries = 20, showRaiders = true, hours = 2 } }   -- from a 0.10.0 officer
  check(Org.Cfg().hours == 3, "a stored 2 shows as 3 (20:00 to 23:00)")
  check(not Org.HoursToThree(), "outside a guild nothing is written")
  IsInGuild = function() return true end
  check(Org.HoursToThree() and db.cfgDoc.v.hours == 3 and db.cfgDoc.v.showRaiders == true and db.cfgDoc.rev > 50,
    "any officer's client writes 3, the rest kept")
  db.cfgDoc = { rev = 60, at = 2, by = "Old", v = { tries = 20, hours = 2 } }
  check(not Org.HoursToThree() and db.cfgDoc.v.hours == 2 and Org.Cfg().hours == 3, "once per character; still shown as 3")
  Org.SetCfg({ tries = 20, hours = 2 })
  check(db.cfgDoc.v.hours == 3, "an officer cannot save fewer than 3 hours")
  Org.SetCfg({ tries = 20, hours = 4 })
  check(Org.Cfg().hours == 4, "a longer raid can be set")
  db.hours3 = nil
  check(not Org.HoursToThree() and db.hours3, "4 stored: nothing to change")
  db.hours3 = nil
  db.cfgDoc = { rev = 70, at = 3, by = "Old", v = { tries = 20 } }
  check(Org.HoursToThree() and db.cfgDoc.v.hours == 3, "settings without a length: 3 is written (0.10.0 clients default to 2)")
  db.hours3, db.cfgDoc = nil, nil
  check(not Org.HoursToThree() and not db.hours3, "no settings arrived yet: wait, try again later")
  IsInGuild = nil
end
print("ok")
