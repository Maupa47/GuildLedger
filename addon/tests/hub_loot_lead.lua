-- Admin, 2026-12-28 (Features/Loot/LootLead.lua): an officer names a member raid loot leader; their hub opens the loot
-- table, charges and pays the bosses; the others take those entries within limits; what no officer heard is told again.
-- On the whole hub, joined after hub_frames.lua (check, CreateFrame, A, UI) by test_hub_loot.py. Synthetic names only.
GetRealmName = GetRealmName or function() return "Realm" end
local now = 1796900000
GetServerTime = function() return now end
GetTime = function() return now end
IsInGuild = function() return true end
IsInRaid = function() return true end
UnitFullName = UnitFullName or function() return "Lead", "Realm" end
local later = {}
A.Compat.After = function(_, fn) later[#later + 1] = fn end
local function run() local l = later; later = {}; for _, fn in ipairs(l) do fn() end end
local ranks = { ["Cid"] = 0, ["Ann"] = 5, ["Bo"] = 5, ["Dot"] = 0 }
local names = { "Ann", "Bo", "Cid", "Dot" }
GetNumGuildMembers = function() return #names end
GetGuildRosterInfo = function(i) return names[i], "Rank", ranks[names[i]], 60, "Mage", "", "", "", true, 0, "MAGE" end
A.WholeRoster = function() return true end
local me = "Cid"
A.Compat.PlayerName = function() return me end
local Org, LL, P, LP, SS = A.Org, A.LootLead, A.Points, A.LootPack, A.SyncService
Org.MyKey = function() return A:GetPlayerKey(me) end
A.IsOfficer = function() return ranks[me] == 0 end
A.IsOfficerByName = function(_, n) return ranks[(n:match("^([^-]+)"))] == 0 end
local sent = {}
SS.Publish = function(_, dom, act, data) sent[#sent + 1] = { dom = dom, act = act, data = data }; return "id" end
local function last(act) for i = #sent, 1, -1 do if sent[i].act == act then return sent[i], i end end end
local function world()   -- one player's saved data
  return { points = { mode = "dkp", config = { startingPoints = 30, cap = 90, itemCost = 60, bossAward = 10, autoAward = true, raidEndAwards = true },
    standings = {}, log = {}, appliedOps = {}, appliedCount = 0 }, org = {} }
end
local worlds = { Ann = world(), Cid = world(), Dot = world(), Bo = world() }
local function be(who)
  me = who
  A.db.points = worlds[who].points
  local w = worlds[who]
  Org.DB = function() w.org.signups = w.org.signups or {}; return w.org end
end
local function deep(t) if type(t) ~= "table" then return t end local o = {}; for k, v in pairs(t) do o[k] = deep(v) end return o end
local function hear(who, from, m)   -- `who` receives a message of `from`
  local was = me
  be(who)
  local env = { v = 2, id = tostring(math.random(1e9)), dom = m.dom, act = m.act, data = deep(m.data) }
  local ok = SS:Validate(env, from .. "-Realm", "GUILD")
  if ok then if m.dom == "points" then P:OnSync(env, from .. "-Realm") else Org.OnSync(env, from .. "-Realm") end end
  be(was)
  return ok
end
local K = function(n) return A:GetPlayerKey(n) end

-- ── 1. Only an officer names one ──
be("Ann")
check(LL.Set(K("Ann"), now + 3600) == nil and not LL.Keeper() and not LP.Officer(), "a member names nobody")
be("Cid")
local doc = LL.Set(K("Ann"), now + 3600)
check(doc and LL.Is("Ann-Realm") and LL.Is("Ann") and not LL.Is("Bo") and not LL.Mine(), "Ann is one for an hour")
local msg = last("loot")
check(hear("Ann", "Cid", msg) and hear("Bo", "Cid", msg), "everybody hears it")
check(not hear("Dot", "Bo", { dom = "org", act = "loot", data = { rev = 9, at = now, by = "Bo", v = { [K("Bo")] = { f = now, t = now + 9999 } } } }), "not from a member")
be("Bo"); check(not LL.Is("Bo") and LL.Is("Ann"), "Bo is none")
do   -- the digest brings it to whoever missed it
  be("Cid"); local d = Org.Digest(); check(d.loot == 1, "in the digest")
  check(#LL.Choices() == 2 and LL.Choices()[1].value == K("Ann"), "officers need no appointment")
end

-- ── 2. Ann charges and pays; her entries wait for an officer ──
be("Ann")
check(LL.Mine() and LL.Keeper() and LP.Officer() and A.LootMaster:Keeps(), "the loot table is open for Ann")
local e = P:Charge(K("Bo"), 45, "Blade")
check(e and P:Get(K("Bo")) == -15 and last("delta").data.entries[1].op == e.op, "charged and told")
check(#worlds.Ann.org.lootPending == 1, "and kept")
UnitExists = function(u) return u == "raid1" or u == "raid2" end
GetNumGroupMembers = function() return 2 end
A.Compat.UnitIdentity = function(u) return u == "raid1" and "Bo" or "Ann", "Realm", "MAGE" end
UnitIsGroupLeader = function(u) return u == "raid1" end
check(LL.PaysBosses(), "the raid leader is a member: Ann pays the bosses")
P:OnBossKill("Boss")
check(P:Get(K("Ann")) == 40 and P:Get(K("Bo")) == -5, "10 each")
UnitIsGroupLeader = function(u) return u == "player" end
check(P:RaidEndPayer({ leader = K("Bo") }, { K("Bo"), K("Ann") }) == K("Ann"), "and the raid's end")
check(P:RaidEndPayer({ leader = K("Bo") }, { K("Bo"), K("Ann"), K("Dot") }) == K("Dot"), "an officer who was there comes first")
P:SetConfigKey("cap", 999)
check(worlds.Ann.points.config.cap == 90, "no settings for Ann")
UnitIsGroupLeader = function(u) return u == "raid1" end

-- ── 3. Bo's hub takes them; nothing else ──
local deltas = {}
for _, m in ipairs(sent) do if m.act == "delta" then deltas[#deltas + 1] = m end end
check(#deltas == 2 and hear("Bo", "Ann", deltas[1]) and hear("Bo", "Ann", deltas[2]), "both arrive")
check(worlds.Bo.points.standings[K("Bo")].current == -5, "the same points")
local function bad(change, why)
  local m = deep(deltas[1]); m.data.entries[1].op = "new" .. why; change(m.data.entries[1], m)
  check(not hear("Bo", "Ann", m), "refused: " .. why)
end
bad(function(x) x.delta = 50 end, "a charge that gives")
bad(function(x) x.delta = -500 end, "too much")
bad(function(x) x.delta = 0 / 0 end, "no number")
bad(function(x) x.kind = "award" end, "points by hand")
bad(function(x) x.kind, x.delta = "raid", 5000 end, "a boss worth 5000")
bad(function(x) x.ts = now - 9999 end, "before the time")
bad(function(_, m) m.act = "snapshot"; m.data = { config = {} } end, "settings")
bad(function(_, m) m.act = "cdelta" end, "counters")
check(not hear("Bo", "Bo", deltas[1]), "nor from anybody else")

-- ── 4. An officer comes online later: told again, confirmed, not told a third time ──
now = now + 7200          -- her time is over
be("Ann"); check(not LL.Mine() and P:Charge(K("Bo"), 40, "Late") == nil, "over: no more charges")
sent = {}
check(hear("Ann", "Dot", { dom = "org", act = "digest", data = { cfg = 0 } }) and #later == 0, "an officer on an older pack: kept")
check(hear("Ann", "Dot", { dom = "org", act = "digest", data = { cfg = 0, loot = 1 } }), "one who can take them")
run()
local again = last("delta")
check(again and #again.data.entries == 3 and #worlds.Ann.org.lootPending == 1, "joined to one message")
check(not hear("Dot", "Ann", again), "Dot has not heard of Ann yet")
check(hear("Dot", "Cid", msg) and hear("Dot", "Ann", again), "then she has")
check(worlds.Dot.points.standings[K("Bo")].current == -5 and worlds.Dot.points.standings[K("Ann")].current == 40, "Dot's hub has the raid")
check(hear("Bo", "Ann", again) and worlds.Bo.points.standings[K("Bo")].current == -5, "who had them counts nothing twice")
be("Dot"); run()
local got = last("lootgot")
check(got and got.data.n == "ann", "Dot's hub says so")
check(hear("Ann", "Bo", got) == false and #worlds.Ann.org.lootPending == 1, "a member cannot say so")
check(hear("Ann", "Dot", got) and #worlds.Ann.org.lootPending == 0, "Ann's hub lets them go")

-- ── 5. Taken back ──
be("Cid"); LL.Set(K("Bo"), now + 3600); check(#LL.Now() == 1 and LL.Is("Bo"), "Bo now")
LL.Set(K("Bo"), nil); now = now + LL.SLACK + 1
check(not LL.Is("Bo") and #LL.Now() == 0, "and taken back")
check(LL.Validate({ x = { f = 1, t = 2 } }) == nil and LL.Validate({ x = true }) == nil, "nonsense is no document")
return "ok"
