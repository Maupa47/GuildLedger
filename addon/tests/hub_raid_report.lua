-- Admin, 2027-01-02 (Features/Raids/OrgReport.lua): a raid without an officer is reported to them by a Veteran or the
-- raid's lead; officers set which rank may pass on what. On the whole hub, joined after hub_frames.lua (check, CreateFrame,
-- A, UI) by test_hub_raids.py. Synthetic names only.
GetRealmName = GetRealmName or function() return "Realm" end
local now = 1796900000
GetServerTime = function() return now end
GetTime = function() return now end
IsInGuild = function() return true end
UnitFullName = UnitFullName or function() return "Vic", "Realm" end
GuildControlGetNumRanks = function() return 7 end
GuildControlGetRankName = function(i) return ({ "GM", "Chief", "Officer", "Helper", "Veteran", "Raider", "Member" })[i] end
local later = {}
A.Compat.After = function(_, fn) later[#later + 1] = fn end
local function run() for _ = 1, 3 do local l = later; later = {}; for _, fn in ipairs(l) do fn() end end end
local ranks = { Vic = 4, Val = 4, Ann = 5, Bo = 5, Dot = 0, Cid = 3, Eve = 5, Fay = 5 }
local names, online = { "Vic", "Val", "Ann", "Bo", "Dot", "Cid", "Eve", "Fay" }, {}
GetNumGuildMembers = function() return #names end
GetGuildRosterInfo = function(i) local n = names[i]; return n, "Rank", ranks[n], 60, "Mage", "", "", "", online[n] or false, 0, "MAGE" end
A.WholeRoster = function() return true end
local me = "Vic"
A.Compat.PlayerName = function() return me end
local Org, Plan, Record, Rep, LL, SS, RT, Drops = A.Org, A.OrgPlan, A.OrgRecord, A.OrgReport, A.LootLead, A.SyncService, A.RaidTracker, A.RaidDrops
Org.MyKey = function() return A:GetPlayerKey(me) end
A.IsOfficer = function() return ranks[me] <= 3 end
local sent = {}
SS.Publish = function(_, dom, act, data) sent[#sent + 1] = { dom = dom, act = act, data = data }; return "id" end
local function count(act) local n, l = 0, nil; for _, m in ipairs(sent) do if m.act == act then n = n + 1; l = m end end return n, l end
local function K(n) return A:GetPlayerKey(n) end
local function deep(t) if type(t) ~= "table" then return t end local o = {}; for k, v in pairs(t) do o[k] = deep(v) end return o end

-- the published raid: Ann leads; Bo and Eve have a seat and do not come
local st = now - 4 * 3600
Plan.When = function() return st end
local week = Org.WeekNum(now)
local id = week .. "-10-0"
local raid = { id = id, size = 10, gid = 0, night = 3, lead = K("Ann"),
  seats = { { k = K("Vic"), r = "T" }, { k = K("Ann"), r = "H" }, { k = K("Bo"), r = "D" }, { k = K("Eve"), r = "D" } } }
local plan = { rev = 1, at = st - 86400, by = "Dot", v = { week = week, raids = { raid }, reasons = {}, ev = {} } }
local function world()
  return { org = { plans = { [week] = deep(plan) }, answers = {}, events = {} }, raidTracker = { sessions = {}, attendance = {}, deletedSessions = {} },
    raidDrops = {}, points = { mode = "dkp", config = {}, standings = {}, log = {}, appliedOps = {} } }
end
local worlds = {}
for _, n in ipairs(names) do worlds[n] = world() end
A.db.settings = A.db.settings or {}
A.db.settings.officerMaxRank = 3
local function be(who)
  me = who
  local w = worlds[who]
  A.db.points, A.db.raidTracker, A.db.raidDrops = w.points, w.raidTracker, w.raidDrops
  w.org.signups, w.org.mine, w.org.receipts = w.org.signups or {}, w.org.mine or {}, w.org.receipts or {}
  Org.DB = function() return w.org end
end
local function hear(who, from, m)
  local was = me
  be(who)
  Org.OnSync({ v = 2, id = "x", dom = "org", act = m.act, data = deep(m.data) }, from .. "-Realm")
  be(was)
end
for _, n in ipairs({ "Dot", "Cid" }) do be(n); Record.Plan(week, worlds[n].org.plans[week]) end

local function snap(at, ...) local m = {}; for _, n in ipairs({ ... }) do m[K(n)] = { name = n } end return { time = at, members = m } end
local function session()
  return { instanceID = 409, name = "Molten Core", size = 10, startTime = st, endTime = st + 7200, duration = 7200, isGuildRaid = true, leader = K("Ann"),
    players = {}, snapshots = { snap(st, "Vic", "Val"), snap(st + 3600, "Vic", "Val", "Ann"), snap(st + 7200, "Vic", "Val", "Ann") },
    encounters = { { id = 663, name = "Lucifron", startTime = st + 600, endTime = st + 700, success = false },
      { id = 663, name = "Lucifron", startTime = st + 1200, endTime = st + 1500, success = true } } }
end
local function row(at, it, w) return { t = at, i = 409, n = "Molten Core", e = 663, b = "Lucifron", it = it, q = 4, l = "Blade", w = w } end

-- ── 1. Who may: the rank below the officers and the raid's lead, until an officer says otherwise ──
be("Vic")
check(Rep.Limit("who") == 4 and Rep.May("who", "Vic", now) and Rep.May("who", "Ann", now) and not Rep.May("who", "Eve", now), "Veterans and the lead")
check(Rep.SeesNight(), "a Veteran sees the Raid night page")
be("Ann"); check(Rep.SeesNight(), "and the lead of a raid of now"); be("Eve"); check(not Rep.SeesNight(), "a member does not")
check(Rep.SetLimit("who", 6) == nil, "only officers set it")

-- ── 2. The raid ends: the leader's hub first, then the Veterans; what is sent ──
worlds.Vic.raidDrops[1], worlds.Vic.raidDrops[2] = row(st + 1510, 777, "Ann"), row(st + 1511, 778)
worlds.Vic.raidDrops[3] = { t = st + 90000, i = 409, it = 1, q = 4 }
be("Eve"); Rep.Ended(session()); check(#later == 0 and not worlds.Eve.org.reports, "a member reports nothing")
be("Dot"); Rep.Ended(session()); check(#later == 0, "nor does an officer: theirs is the record itself")
be("Vic"); Rep.Ended(session())
check(#worlds.Vic.org.reports == 1 and #sent == 0, "kept, not sent at once")
run()
local n, m = count("report")
check(n == 1 and #m.data.b == 2 and #m.data.d == 2 and m.data.m[K("Ann")][1] == 3600, "who and when, bosses, this raid's drops")
check(not hear("Eve", "Vic", m) and not worlds.Eve.org.nights and #worlds.Eve.raidDrops == 0, "a member's hub keeps nothing")

-- ── 3. An officer takes it ──
local function dot() return worlds.Dot.org.nights[id] end
local function result(name) return Record.Result(dot(), dot().r[K(name)], now) end
check(result("Bo") == "unknown", "nobody recorded the raid yet")
worlds.Dot.raidDrops[1] = row(st + 1500, 778)   -- as if seen here too
sent = {}
hear("Dot", "Vic", m)
local what, d = result("Ann")
check(what == "came" and d.late, "Ann came late")
check(result("Vic") == "came" and result("Val") == "extra" and result("Bo") == "noshow", "came, without a seat, no-show")
check(dot().rp.Vic == now, "and who says so")
local s = worlds.Dot.raidTracker.sessions[st]
check(s and #s.encounters == 2 and s.players[K("Val")] and s.isGuildRaid and s.by == "Vic", "the raid and its bosses")
check(#worlds.Dot.raidDrops == 2 and worlds.Dot.raidDrops[2].it == 777 and worlds.Dot.raidDrops[2].by == "Vic", "the drop this hub did not have")
be("Dot"); run()
local _, got = count("reportgot")
check(got and got.data.n == "vic" and got.data.o == m.data.id, "and says so")
hear("Vic", "Eve", got); check(#worlds.Vic.org.reports == 1, "a member cannot say so")
hear("Vic", "Dot", got); check(#worlds.Vic.org.reports == 0, "Vic's hub lets it go")

-- ── 4. Twice changes nothing; an officer's word stays ──
be("Dot"); Record.Say(id, K("Bo"), "excused")
hear("Dot", "Vic", m); hear("Dot", "Ann", m)
check(result("Bo") == "excused" and #s.encounters == 2 and #worlds.Dot.raidDrops == 2, "nothing twice, the correction stays")
do   -- the record travels with the names of who reported it, and the sums do not differ for them
  local v = Record.Validate(deep(dot()))
  check(v.rp.Vic and v.rp.Ann, "names kept")
  local bare = deep(dot()); bare.rp = nil
  check(Record.Sum({ [id] = bare }, week) == Record.Sum({ [id] = dot() }, week), "an older hub's record is the same")
end

-- ── 5. What is not taken ──
local function fresh() worlds.Cid = world(); be("Cid"); Record.Plan(week, worlds.Cid.org.plans[week]); Rep._Reset(); later, sent = {}, {} end
local function nothing(from, change, why)
  fresh()
  local x = deep(m); change(x.data)
  hear("Cid", from, x)
  check(not worlds.Cid.org.nights[id].b and not next(worlds.Cid.raidTracker.sessions) and #worlds.Cid.raidDrops == 0 and #later == 0, "refused: " .. why)
end
nothing("Eve", function(x) x.m[K("Eve")] = { 0, 7200 } end, "a member's")
nothing("Vic", function(x) x.m[K("Vic")] = nil end, "a raid the sender was not in")
nothing("Vic", function(x) x.en = now + 9999 end, "a raid of tomorrow")
nothing("Vic", function(x) x.st = x.st - 30 * 86400; x.en = x.en - 30 * 86400 end, "a raid of last month")
nothing("Vic", function(x) x.m[K("Ann")] = { 0, 1 / 0 } end, "odd times")
nothing("Vic", function(x) x.d[1].it = "777" end, "an item that is none")
nothing("Vic", function(x) for i = 1, 99 do x.m["P" .. i .. "-Realm"] = { 0, 1 } end end, "too many players")
fresh(); do local x = deep(m); x.data.d[1].l = "|cffff0000Blade|r"; hear("Cid", "Vic", x); check(worlds.Cid.raidDrops[1].l == nil, "no colours or links in a name") end
fresh(); worlds.Cid.raidTracker.deletedSessions[st + 60] = true
hear("Cid", "Vic", m); check(not next(worlds.Cid.raidTracker.sessions), "a raid an officer deleted stays deleted")
-- a Veteran without a seat and unknown to the record: no word on who came
fresh(); do local x = deep(m); hear("Cid", "Val", x); check(not worlds.Cid.org.nights[id].b, "Val had no seat") end

-- ── 6. The officers' setting ──
fresh()
local doc = Rep.SetLimit("boss", 3)
check(doc and Rep.Limit("boss") == 3 and Rep.Limit("who") == 4, "bosses: officers only")
Rep.SetLimit("loot", 6); check(Rep.Limit("loot") == 4 and #Rep.Choices("loot") == 2 and #Rep.Choices("who") == 4, "loot never below the Veterans")
Rep.SetLimit("drop", 5)
hear("Cid", "Vic", m)
local c = worlds.Cid.raidTracker.sessions[st]
check(c and #c.encounters == 0 and c.players[K("Ann")] and worlds.Cid.org.nights[id].b, "the rest is taken, the bosses are not")
check(Rep.May("drop", "Eve", now) and not Rep.May("who", "Eve", now), "another rank for another kind")
local _, share = count("share")
hear("Vic", "Eve", share); check(not worlds.Vic.org.shareDoc, "a member cannot set it")
share.data = worlds.Cid.org.shareDoc; hear("Vic", "Cid", share)
be("Vic"); check(Rep.Limit("boss") == 3, "everybody hears it")
Rep.Ended(session()); sent = {}; run(); _, n = count("report"); check(n and n.data.b == nil and n.data.m and n.data.d, "and sends only what they may")
be("Cid"); Rep.SetLimit("loot", 3); check(not LL.Is("Vic") and LL.Is("Ann"), "loot closed for the rank, not for the raid's lead")
be("Cid"); check(Org.Digest().share == 4 and Org.Digest().rp == 1, "in the digest")
worlds.Cid.org.shareDoc, worlds.Vic.org.shareDoc = nil, nil

-- ── 7. No officer online: kept, told when one comes, quiet when two others did ──
Rep._Reset(); later, sent = {}, {}
worlds.Vic.org.reports = nil
be("Vic"); Rep.Ended(session()); later = {}
hear("Vic", "Dot", { act = "digest", data = { cfg = 0 } }); check(#later == 0, "an officer on an older pack: kept")
hear("Vic", "Dot", { act = "digest", data = { cfg = 0, rp = 1 } }); be("Vic"); run()
check(count("report") == 1, "told again")
hear("Vic", "Dot", { act = "digest", data = { cfg = 0, rp = 1 } }); check(#later == 0, "not at every digest")
for _, who in ipairs({ "ann", "val" }) do hear("Vic", "Dot", { act = "reportgot", data = { n = who, o = "x", i = 409, t = st + 100 } }) end
check(#worlds.Vic.org.reports == 0, "two others were enough")

-- ── 8. Seat answers ──
Rep._Reset(); later, sent = {}, {}
local function answer(from, a, t) for _, w in ipairs({ "Vic", "Val", "Eve" }) do hear(w, from, { act = "answer", data = { w = week, id = id, a = a, t = t } }) end end
online.Dot = true; answer("Bo", "yes", st - 5000); check(#(worlds.Vic.org.reportAnswers or {}) == 0, "an officer is online: theirs")
online.Dot = nil; answer("Bo", "no", st - 4000)
check(#worlds.Vic.org.reportAnswers == 1 and #worlds.Val.org.reportAnswers == 1 and not worlds.Eve.org.reportAnswers, "kept by the Veterans")
be("Vic"); Rep.TellAgain(); run()
local _, ans = count("reportans")
check(ans and #ans.data.l == 1, "told")
hear("Cid", "Eve", ans); check(not (worlds.Cid.org.answers[week] or {})[id], "not from a member")
worlds.Cid.org.nights = nil; be("Cid"); Record.Nights(); hear("Cid", "Vic", ans)
check(worlds.Cid.org.answers[week][id][K("Bo")].a == "no", "the officer has the answer")
local later_ = deep(ans); later_.data.l[1].t = now + 9999; later_.data.l[1].a = "yes"
hear("Cid", "Vic", later_); check(worlds.Cid.org.answers[week][id][K("Bo")].a == "no", "none from tomorrow")
sent = {}; hear("Val", "Vic", ans); be("Val"); Rep._Reset(); Rep.TellAgain(); run(); check(count("reportans") == 0, "Val stays quiet")
be("Cid"); hear("Cid", "Vic", ans); run(); _, got = count("reportgot")
hear("Vic", "Cid", got); hear("Val", "Cid", got)
check(got and #worlds.Val.org.reportAnswers == 0, "done for Val too")
return "ok"
