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

-- ── 6. The rank below the officers, unnamed (admin, 2026-12-31) ──
names[#names + 1] = "Vic"; names[#names + 1] = "Val"; ranks.Vic, ranks.Val = 4, 4
worlds.Vic, worlds.Val = world(), world()
A.db.settings.officerMaxRank = 3
be("Vic")
check(LL.Rank() == 4 and LL.Window("Vic", now).rank and LL.Mine() and LP.Officer(), "a Veteran may always")
check(not LL.Is("Bo") and LL.Window("Vic", now - LL.KEEP - 1) == nil, "a member may not, nor for an old entry")
be("Cid"); check(#LL.Choices() == 2, "nobody names a Veteran"); be("Vic")
sent = {}
P:Charge(K("Bo"), 40, "Ring")
check(hear("Bo", "Vic", last("delta")) and hear("Dot", "Vic", last("delta")), "their charge counts")
sent, later = {}, {}
now = now + 700
check(hear("Vic", "Dot", { dom = "org", act = "digest", data = { cfg = 0, loot = 0 } }) and #later == 0, "0.16.0 would not take it: kept")
check(hear("Vic", "Dot", { dom = "org", act = "digest", data = { cfg = 0, loot = 0, lv = 2 } }) and #later > 0, "a newer hub does")
later = {}

-- ── 7. The lead of a published raid, unnamed ──
local start = now + 3600
A.OrgPlan.When = function() return start end
local plan = { v = { raids = { { id = "a", night = 3, lead = K("Bo"), seats = {} } } } }
for _, w in pairs(worlds) do w.org.plans = { [1] = plan } end
be("Bo")
check(LL.Mine() and LL.Window("Bo", now).lead and LL.Window("Bo", now).t == start + LL.AFTER, "from two hours before")
check(LL.Window("Bo", start - LL.BEFORE - LL.SLACK - 1) == nil and LL.Window("Bo", start + LL.AFTER + LL.SLACK + 1) == nil, "not all week")
local listed = LL.Choices({ lead = K("Bo"), seats = { { k = K("Bo") }, { k = K("Ann") }, { k = K("Vic") } } })
check(#listed == 0 or (#listed == 1 and listed[1].value == K("Ann")), "the list names only who needs it")

-- ── 8. Who pays: the first at once, the next when nobody did ──
local group, leader = { "Ann", "Vic", "Val" }, 1
UnitExists = function(u) return tonumber(u:match("%d+")) <= #group end
GetNumGroupMembers = function() return #group end
A.Compat.UnitIdentity = function(u) return group[tonumber(u:match("%d+"))], "Realm", "MAGE" end
UnitIsGroupLeader = function(u) return u == "player" and group[leader] == me or u == "raid" .. leader end
be("Val"); check(LL.BossWait() == 0, "a member leads: the first by name pays")
be("Vic"); check(LL.BossWait() == LL.TURN, "the second waits")
be("Ann"); check(LL.BossWait() == nil, "a member never")
A.LootMaster.MasterLooterName = function() return "Vic" end
be("Vic"); check(LL.BossWait() == 0, "the master looter comes first")
leader = 3
check(LL.BossWait() == LL.TURN, "a Veteran leads: their hub pays, mine only if it does not")
later = {}; P:OnBossKill("Dragon")
local before = P:Get(K("Ann"))
check(#later == 1, "nothing yet")
run(); check(P:Get(K("Ann")) == before + 10, "nobody paid: now")
later = {}; P:OnBossKill("Dragon Two")
P:ApplyEntry({ op = "hers", key = K("Ann"), name = "Ann", delta = 10, ts = now, kind = "raid", reason = "Dragon Two" })
before = P:Get(K("Ann")); run(); check(P:Get(K("Ann")) == before, "somebody paid: nothing twice")
group[4] = "Dot"; leader = 4; check(LL.BossWait() == nil, "an officer leads: theirs")
do   -- the raid's end
  later = {}
  local paid = 0
  LL.RaidEndLater(K("Dot"), { K("Vic") }, function() paid = paid + 1 end); check(#later == 0, "an officer pays it")
  LL.RaidEndLater(K("Val"), { K("Val"), K("Vic") }, function() paid = paid + 1 end); run(); check(paid == 1, "or I look later")
end

-- ── 9. What was handed out reaches the officers who were not there ──
A.db.lootHistory = {}
local function gave(at) return { itemLink = "|cffa335ee|Hitem:777::|h[Blade]|h|r", itemName = "Blade", quality = 4, player = "Ann",
  timestamp = at, raid = "Hyjal Summit", instanceID = 534, fromML = true } end
be("Vic"); sent, later = {}, {}
local op = LL.Awarded(gave(now), 777)
check(op and #worlds.Vic.org.lootAwards == 1 and last("lootaward") == nil, "gathered first")
run(); local m = last("lootaward")
check(m and #m.data.l == 1, "then told")
check(hear("Bo", "Vic", m) and #A.db.lootHistory == 0, "a member's hub keeps nothing")
hear("Dot", "Vic", m); hear("Dot", "Vic", m)
check(#A.db.lootHistory == 1 and A.db.lootHistory[1].player == "Ann" and A.db.lootHistory[1].aw == op, "an officer's has it, once")
A.db.lootHistory = { gave(now + 20) }
hear("Dot", "Vic", m); check(#A.db.lootHistory == 1 and A.db.lootHistory[1].aw == op, "heard in the raid already: the same one")
hear("Dot", "Ann", m); local forged = deep(m); forged.data.l[1].op = op:gsub("vic", "ann")
A.db.lootHistory = {}; hear("Dot", "Ann", forged); check(#A.db.lootHistory == 0, "not from a member")
hear("Dot", "Vic", m)
be("Vic"); LL.TakenBack(op); check(#worlds.Vic.org.lootAwards == 1 and worlds.Vic.org.lootAwards[1].u, "an undo waits")
hear("Vic", "Dot", { dom = "org", act = "lootgot", data = { n = "vic", o = op } })
check(#worlds.Vic.org.lootAwards == 1, "the answer to the award does not end the undo")
be("Vic"); run(); hear("Dot", "Vic", last("lootaward")); check(#A.db.lootHistory == 0, "taken back there too")
hear("Vic", "Dot", { dom = "org", act = "lootgot", data = { n = "vic", o = op } })
check(#worlds.Vic.org.lootAwards == 0, "confirmed: done")
return "ok"
