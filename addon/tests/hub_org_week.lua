-- Raid organisation O4 (addon/AmazingHub/Features/Raids/OrgPlan.lua and OrgDraft.lua's Propose):
-- a draft from the solver, hand edits and the rule check, Publish and the calendar events, answers, backups,
-- Put in, keep groups, the catch-up of plans. Synthetic names only. Run by addon/tests/test_hub_raids.py.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

local NOW = 1796900000            -- Thursday 2026-12-10 (week 1093); next week 1094 starts Wednesday 16 December
local clock = NOW
function GetServerTime() return clock end
function GetTime() return clock end
function time() return clock end
function UnitLevel() return 60 end
function GetRealmName() return "Realm" end
function IsInGuild() return true end

-- A guild of twelve for one 10: a lead who tanks, a tank, two healers, damage; plus spares.
local roster = {
  { "Lead One", 60, "WARRIOR" }, { "Tank Two", 60, "DRUID" }, { "Heal One", 60, "PRIEST" }, { "Heal Two", 60, "SHAMAN" },
  { "Dps One", 60, "MAGE" }, { "Dps Two", 60, "ROGUE" }, { "Dps Three", 60, "HUNTER" }, { "Dps Four", 60, "WARLOCK" },
  { "Dps Five", 60, "PALADIN" }, { "Dps Six", 60, "MAGE" }, { "Spare Heal", 60, "PRIEST" }, { "Young One", 59, "ROGUE" },
  { "Cid Officer", 60, "PRIEST" },
}
function GetNumGuildMembers() return #roster end
function GetGuildRosterInfo(i)
  local r = roster[i]
  return r[1], "Member", 3, r[2], nil, nil, nil, nil, true, nil, r[3]
end

local published, events, cal = {}, {}, { created = 0, updated = 0, canceled = 0, rsvp = {} }
local me = "Cid Officer"
local officers = { ["Cid Officer"] = true, ["Dee Officer"] = true, ["Lead One"] = true }
local handlers = {}
AmazingHub = {
  db = { profile = {}, members = {} },
  UI = { GetFeature = function() return nil end },
  Colors = {},
  Compat = { PlayerName = function() return me end, RealmOffset = function() return 3600 end, After = function() end,
    EpochOfRealm = function(t) return 0 end },
  SyncService = { OFFICER_DOMAINS = {}, MEMBER_ACTIONS = {},
    On = function(_, dom, fn) handlers[dom] = fn end,
    Publish = function(_, dom, act, data) published[#published + 1] = { dom = dom, act = act, data = data }; return "id" end,
    GetRevision = function() return 1 end },
  Calendar = {
    GetEvents = function() return events end,
    Create = function(_, title, when, size, note, kind)
      cal.created = cal.created + 1
      local e = { id = "E" .. cal.created, title = title, when = when, size = size, note = note, kind = kind }
      events[e.id] = e
      return e
    end,
    Update = function(_, id, title, when, size, note) cal.updated = cal.updated + 1; events[id].note = note; events[id].title = title end,
    Cancel = function(_, id) cal.canceled = cal.canceled + 1; events[id].canceled = true end,
    Rsvp = function(_, id, status, role) cal.rsvp[#cal.rsvp + 1] = id .. ":" .. status .. ":" .. tostring(role) end,
  },
}
function AmazingHub:GetPlayerKey(name) return name .. "-Realm" end
function AmazingHub:KeyOfRosterName(full) return full .. "-Realm" end
function AmazingHub:LocalMemberKey(key) return (key:match("^([^-]+)") or key) .. "-Realm" end
function AmazingHub:WholeRoster() return roster end
function AmazingHub:IsOfficer() return officers[me] or false end
function AmazingHub:IsOfficerByName(sender) return officers[sender:match("^([^-]+)") or sender] or false end
function AmazingHub:SafeCall(fn, ...) return pcall(fn, ...) end
function AmazingHub:ShowDialog() end

dofile(ADDON .. "/Features/Raids/OrgSolver.lua")
dofile(ADDON .. "/Features/Raids/Org.lua")
dofile(ADDON .. "/Features/Raids/OrgPool.lua")
dofile(ADDON .. "/Features/Raids/OrgPlan.lua")
dofile(ADDON .. "/Features/Raids/OrgDraft.lua")
local leaderOrAssist = false
AmazingHub.Compat.IsLeaderOrAssist = function() return leaderOrAssist end
AmazingHub.CompanionImport = { CanInvite = function(_, roster)   -- asks OrgNight first, as the real one does
  local ours, why = AmazingHub.OrgNight.CanInvite(roster)
  if ours ~= nil then return ours, why end
  return false, "The web companion is off."
end }
dofile(ADDON .. "/Features/Raids/OrgNight.lua")
local Org, Plan = AmazingHub.Org, AmazingHub.OrgPlan
local K = function(name) return name .. "-Realm" end

-- Sign-ups: everyone wants the 10 on Wednesday ("W" first), one night a week.
local function signup(name, roles, extra)
  local rec = { v = 1, at = NOW - 60, ok = NOW - 60, r = roles, s = 1, n = 1, w = "WCNNNNN" }
  for k, v in pairs(extra or {}) do rec[k] = v end
  Org.DB().signups[K(name)] = { rec = rec, src = "own", got = NOW }
end
signup("Lead One", "TD", { l = true })
signup("Tank Two", "TD")
signup("Heal One", "HD"); signup("Heal Two", "HD")
for _, n in ipairs({ "Dps One", "Dps Two", "Dps Three", "Dps Four", "Dps Five", "Dps Six" }) do signup(n, "D") end
signup("Spare Heal", "HD", { w = "WWNNNNN" })
signup("Young One", "D")
Org.SetLead(K("Lead One"), true)

-- 1. Propose: one 10 on Wednesday 16 December, led by Lead One; the spare is a backup, the young one says why.
local WEEK = Org.WeekNum(NOW) + 1
local draft
Plan.Propose(WEEK, "fresh", function(d) draft = d end)
check(draft and #draft.raids == 1, "one raid proposed")
local raid = draft.raids[1]
check(raid.size == 10 and raid.night == 1 and raid.lead == K("Lead One") and #raid.seats == 10, "the 10 on Wednesday, full")
check(draft.reasons[K("Young One")][10] == "not level 60 yet", "the young one's reason")
check(Plan.DB().drafts[WEEK] == draft, "the draft is kept on this PC")
local built, cfg = Plan.PoolFor(WEEK)
local problems, total = Plan.Check(draft, built.pool, cfg, Org.Leads())
check(total == 0, "a proposed plan breaks no rule")

-- 2. Hand edits that break each hard rule are marked and named.
local function broken(edit, words)
  local copy = Plan.Copy(draft)
  edit(copy)
  local p, n = Plan.Check(copy, built.pool, cfg, Org.Leads())
  local parts = {}
  for _, r in ipairs(copy.raids) do for _, t in ipairs(p[r.id] or {}) do parts[#parts + 1] = t end end
  local all = table.concat(parts, " | ")
  check(n > 0 and all:find(words, 1, true), "marked: " .. words .. " (got: " .. all .. ")")
end
broken(function(d) d.raids[1].night = 3 end, "is not free on Fri")
broken(function(d) for _, s in ipairs(d.raids[1].seats) do if s.k == K("Dps One") then s.r = "H" end end end, "Dps One did not name healer")
broken(function(d) table.insert(d.raids[1].seats, { k = K("Young One"), r = "D" }) end, "Young One is not level 60 yet")
broken(function(d) table.insert(d.raids[1].seats, { k = K("Ghost"), r = "D" }) end, "Ghost has no valid sign-up")
broken(function(d) table.insert(d.raids[1].seats, { k = K("Spare Heal"), r = "D" }) end, "more seats than a 10 has")
broken(function(d) for _, s in ipairs(d.raids[1].seats) do if s.r == "H" then s.r = "D" end end end, "no healer")
broken(function(d) for _, s in ipairs(d.raids[1].seats) do if s.r == "T" then s.r = "D" end end end, "no tank")
broken(function(d) for _, s in ipairs(d.raids[1].seats) do if s.k == K("Heal One") then s.r = "D" end end
  for _, s in ipairs(d.raids[1].seats) do if s.k == K("Dps One") then s.k = K("Spare Heal"); s.r = "H" end end
  table.insert(d.raids[1].seats, 1, { k = K("Heal One"), r = "H" }); table.remove(d.raids[1].seats) end, "more than 2 healers")
broken(function(d) for _, s in ipairs(d.raids[1].seats) do if s.k == K("Heal Two") then s.r = "T" end end end, "did not name tank")
broken(function(d) Plan.TakeOut(d, d.raids[1].id, K("Lead One"), Org.Leads()) end, "no raid lead yet")
broken(function(d) Plan.Closed(WEEK)[1] = true end, "the night is closed")
Plan.Closed(WEEK)[1] = nil
-- a closed night: Propose plans no raid on it (admin, 2026-12-09: the raid opened later than the reset)
do
  Plan.Closed(WEEK)[1] = true
  local d2
  Plan.Propose(WEEK, "fresh", function(d) d2 = d end)
  for _, r in ipairs(d2.raids) do check(r.night ~= 1, "nothing on the closed night") end
  Plan.Closed(WEEK)[1] = nil
  Plan.DB().drafts[WEEK] = draft
end
-- raids in date order: night, the bigger raid first, then the group; moving a raid to another night re-sorts
do
  local d = { raids = { { id = "c", night = 5, size = 10, gid = 0, seats = {} }, { id = "a", night = 2, size = 10, gid = 1, seats = {} },
    { id = "b", night = 2, size = 20, gid = 0, seats = {} }, { id = "z", night = 2, size = 10, gid = 0, seats = {} } } }
  Plan.SortRaids(d.raids)
  check(d.raids[1].id == "b" and d.raids[2].id == "z" and d.raids[3].id == "a" and d.raids[4].id == "c", "sorted by date")
  Plan.SetNight(d, "c", 1, false)
  check(d.raids[1].id == "c", "re-sorted after a night change")
end
-- who the plan leaves out: no raid at all, no seat in a size they asked for; a "no" answer is no seat
do
  local cover = Plan.Coverage(draft, built.pool)
  local seated = {}
  for _, r in ipairs(draft.raids) do for _, s in ipairs(r.seats) do seated[s.k] = true end end
  local asked = 0
  for _, p in ipairs(built.pool) do if #p.sizes > 0 and not seated[p.id] then asked = asked + 1 end end
  check(#cover.none == asked and asked > 0, "no raid at all: " .. #cover.none .. " of " .. asked)
  for _, e in ipairs(cover.none) do check(not seated[e.key], e.name .. " has no seat") end
  local first = draft.raids[1].seats[1].k
  local before = #cover.none
  local answers = { [draft.raids[1].id] = { [first] = { a = "no" } } }
  local c2 = Plan.Coverage(draft, built.pool, answers)
  check(#c2.none == before + 1, "a 'no' answer leaves them without a raid")
  local found = false
  for _, e in ipairs(c2.missing[draft.raids[1].size] or {}) do if e.key == first then found = true end end
  check(found, "and without a " .. draft.raids[1].size)
  -- a made-up plan: A has a 10, B has nothing, C asked for a 10 and a 20 and has the 20
  local pool = { { id = "A", name = "A", sizes = { 10 } }, { id = "B", name = "B", sizes = { 10, 20 } },
    { id = "C", name = "C", sizes = { 10, 20 } }, { id = "D", name = "D", sizes = {} },
    { id = "G", name = "G", sizes = { 20 }, guest = true } }
  local plan = { raids = { { id = "r1", size = 10, seats = { { k = "A", r = "D" } } },
    { id = "r2", size = 20, seats = { { k = "C", r = "D" } } } }, reasons = { B = { [10] = "no raid on your nights" } } }
  local c3 = Plan.Coverage(plan, pool)
  check(#c3.none == 2 and c3.none[1].key == "B" and c3.none[1].why == "no raid on your nights (the 10)", "none = B with why")
  check(c3.none[2].key == "G" and c3.none[2].guest, "and the guest G, marked")
  check(#c3.missing[10] == 2 and c3.missing[10][1].key == "B" and c3.missing[10][2].key == "C", "no 10: B and C")
  check(#c3.missing[20] == 2 and c3.missing[20][1].key == "B" and c3.missing[20][2].key == "G", "no 20: B and G")
end
broken(function(d) for _ = 1, 2 do table.remove(d.raids[1].seats) end end, "only 8 of the 9 guild seats")
broken(function(d)
  local twin = Plan.Copy(d.raids[1]); twin.id = "x"; twin.gid = 1
  table.insert(d.raids, 2, twin)
end, "in two raids on Wed")
broken(function(d)
  local twin = Plan.Copy(d.raids[1]); twin.id = "x"; twin.gid = 1; twin.night = 2
  table.insert(d.raids, 2, twin)
end, "is in two 10s")
broken(function(d)
  local other = { id = "y", size = 20, gid = 0, night = 2, seats = { { k = K("Dps One"), r = "D" } } }
  table.insert(d.raids, other)
end, "over their 1 nights a week")
-- the edits themselves
local copy = Plan.Copy(draft)
check(Plan.TakeOut(copy, copy.raids[1].id, K("Dps One"), Org.Leads()) and #copy.raids[1].seats == 9
  and copy.reasons[K("Dps One")][10] == "taken out by an officer", "take out")
check(Plan.Add(copy, copy.raids[1].id, K("Spare Heal"), "D", Org.Leads()) and #copy.raids[1].seats == 10, "add")
check(Plan.Pin(copy, copy.raids[1].id, K("Spare Heal")) and Plan.SolverPins(copy).seats[1].id == K("Spare Heal"), "pin a seat")
check(Plan.SetNight(copy, copy.raids[1].id, 2, true) and Plan.SolverPins(copy).nights[10][0] == 2, "pin a night")
local cands = Plan.Candidates(draft, draft.raids[1], built.pool, cfg)
check(#cands == 1 and cands[1].key == K("Spare Heal") and cands[1].state == "W", "add lists who is free: " .. #cands)

-- Propose again keeps the pins.
Plan.Pin(draft, draft.raids[1].id, K("Dps Six"))
Plan.Propose(WEEK, "fresh", function(d) draft = d end)
local pinned = false
for _, s in ipairs(draft.raids[1].seats) do if s.k == K("Dps Six") and s.pin then pinned = true end end
check(pinned, "propose again keeps the pinned seat")

-- A raid kept whole (admin, 2026-12-15): changed by hand, Propose again leaves it exactly as it is.
do
  local o = Plan.DB()
  local held = Plan.Copy(draft)
  local id = draft.raids[1].id
  check(Plan.SetLock(draft, id, true) and draft.raids[1].lock, "keep the raid")
  check(Plan.TakeOut(draft, id, K("Dps One"), Org.Leads()), "an officer takes one out of the kept raid")
  check(next(Plan.SolverPins(draft).seats) == nil and next(Plan.SolverPins(draft).nights) == nil, "a kept raid needs no pins")
  local again
  Plan.Propose(WEEK, "fresh", function(d) again = d end)
  check(#again.raids == 1 and again.raids[1].lock and #again.raids[1].seats == 9, "the kept raid stays with its 9 members")
  local has = false
  for _, s in ipairs(again.raids[1].seats) do if s.k == K("Dps One") or s.k == K("Spare Heal") then has = true end end
  check(not has, "nobody is added to a kept raid")
  -- unkept, Propose again fills it as before
  Plan.SetLock(again, again.raids[1].id, false)
  o.drafts[WEEK] = held
  draft = held
end

-- 3. Publish: the plan to the guild and one calendar event per raid; a second publish updates it.
published = {}
Plan.SetLock(draft, draft.raids[1].id, true)
local doc = Plan.Publish(draft)
check(doc and doc.rev == 1 and cal.created == 1 and cal.updated == 0, "published, one event created")
local p1 = published[#published]
check(p1.data.v.raids[1].lock == nil, "a kept mark does not travel")
check(p1.act == "plan" and p1.data.v.raids[1].seats[1].pin == nil and p1.data.v.ev[draft.raids[1].id] == "E1", "the plan travels with the event id, no pins")
check(Plan.DB().drafts[WEEK] == nil, "the draft is gone after publishing")
local ev = events.E1
check(ev.title == "Barrow Deeps \194\183 group 1" and ev.size == 10 and ev.kind == "RAID", "event title and size")
-- the note: what a member on pack 0.8.0 reads
check(#ev.note <= 500 and ev.note:find("^Lead: Lead One%. Tanks: Lead One, Tank Two%. Healers: Heal One, Heal Two%. Damage: ")
  and ev.note:find("Answers and changes: Raids > Organisation%.$"), "the note: " .. ev.note)
-- the event only for those seated in it (admin, 2026-12-09); not a plan's event: always shown
check(Plan.HideEvent(ev), "Cid Officer has no seat: the event is hidden")
me = "Heal One"
check(not Plan.HideEvent(ev), "Heal One has a seat: shown")
me = "Cid Officer"
check(not Plan.HideEvent({ id = "OTHER" }) and AmazingHub.OrgHideEvent(ev) == true, "other events are shown")
local pub = Plan.Published(WEEK)
Plan.Publish(Plan.Copy(pub))
check(cal.created == 1 and cal.updated == 1 and Plan.Published(WEEK) and select(2, Plan.Published(WEEK)).rev == 2, "a second publish updates the event")
-- a 40 with many names keeps the note under 500 letters
local big = { size = 40, gid = 0, seats = {} }
for i = 1, 40 do big.seats[i] = { k = K(string.format("Raider Number%02d", i)), r = i <= 4 and "T" or (i <= 12 and "H" or "D") } end
big.lead = big.seats[1].k
local note = Plan.Note(big, cfg)
check(#note <= 500 and note:find("%+%d+ more") and note:find("Answers and changes"), "long note cut with +N more: " .. #note)

-- 4. Answers: a seat holder's counts; anyone else's is refused.
local rid = pub.raids[1].id
handlers.org({ act = "answer", data = { w = WEEK, id = rid, a = "no", t = NOW } }, "Spare Heal-Realm")
check(Plan.Answers(WEEK)[rid] == nil or Plan.Answers(WEEK)[rid][K("Spare Heal")] == nil, "an answer without a seat is refused")
handlers.org({ act = "answer", data = { w = WEEK, id = rid, a = "maybe", t = NOW } }, "Dps One-Realm")
check(Plan.Answers(WEEK)[rid] == nil or Plan.Answers(WEEK)[rid][K("Dps One")] == nil, "an unknown answer is refused")
handlers.org({ act = "answer", data = { w = WEEK, id = rid, a = "no", t = NOW } }, "Dps One-Realm")
check(Plan.Answers(WEEK)[rid][K("Dps One")].a == "no", "can't make it is taken")
handlers.org({ act = "answer", data = { w = WEEK, id = rid, a = "yes", t = NOW - 10 } }, "Dps One-Realm")
check(Plan.Answers(WEEK)[rid][K("Dps One")].a == "no", "an older answer does not replace a newer one")
-- "can't make it" opens the seat and lists the right backups
local _, open = Plan.Counts(Plan.Published(WEEK).raids[1], cfg, Plan.Answers(WEEK)[rid])
check(open.D == 1 and open.T == 0, "the seat is open")
cands = Plan.Candidates(Plan.Published(WEEK), Plan.Published(WEEK).raids[1], Plan.PoolFor(WEEK).pool, cfg, Plan.Answers(WEEK))
local names = {}
for _, c in ipairs(cands) do names[#names + 1] = c.name end
check(table.concat(names, ",") == "Dps One,Spare Heal" or table.concat(names, ",") == "Spare Heal,Dps One", "backups: " .. table.concat(names, ","))
-- a late sign-up is a backup for that week
signup("Late Comer", "D")
roster[#roster + 1] = { "Late Comer", 60, "HUNTER" }
Org.Roster = (function(base) return function() local r = base(); r[K("Late Comer")] = { name = "Late Comer", level = 60, class = "HUNTER", seen = NOW }; return r end end)(Org.Roster)
cands = Plan.Candidates(Plan.Published(WEEK), Plan.Published(WEEK).raids[1], Plan.PoolFor(WEEK).pool, cfg, Plan.Answers(WEEK))
local late = false
for _, c in ipairs(cands) do if c.key == K("Late Comer") then late = true end end
check(late, "a sign-up after publishing is a backup")
-- Put in: the backup takes the seat, the plan goes out again and the event follows
published = {}
local before = cal.updated
check(Plan.PutIn(WEEK, rid, K("Dps One"), K("Late Comer"), "D"), "put in")
local now3 = Plan.Published(WEEK)
local seated = {}
for _, s in ipairs(now3.raids[1].seats) do seated[s.k] = s.r end
check(seated[K("Late Comer")] == "D" and not seated[K("Dps One")] and #now3.raids[1].seats == 10, "the seat changed hands")
check(now3.reasons[K("Dps One")][10] == "said they cannot make it" and cal.updated == before + 1 and published[1].act == "plan", "republished")

-- 5. A seated member's view and answer (also the calendar's own answer).
me = "Heal One"
local mine = Plan.Mine(WEEK)
check(#mine.seats == 1 and mine.seats[1].role == "H" and mine.seats[1].answer == nil, "my seat")
published = {}
check(Plan.Answer(WEEK, rid, true) == "yes" and published[1].act == "answer" and cal.rsvp[1] == "E1:yes:HEALER", "I'll be there")
me = "Spare Heal"
Org.DB().mine[K("Spare Heal")] = Org.DB().signups[K("Spare Heal")].rec   -- its own sign-up, on its PC
check(#Plan.Mine(WEEK).seats == 0 and #Plan.Mine(WEEK).backup == 1, "the spare is a backup")
check(Plan.Answer(WEEK, rid, false) == nil, "no seat, no answer")
me = "Cid Officer"

-- 6. Keep groups after a published week: last week's raid stays on its night with whoever can still come.
local NEXT = WEEK + 1
Org.DB().signups[K("Dps Two")].rec.w = "NWNNNNN"    -- cannot come on Wednesday any more
local kept
Plan.Propose(NEXT, "keep", function(d) kept = d end)
check(kept and #kept.raids >= 1 and kept.raids[1].night == 1 and kept.raids[1].gid == 0, "same raid, same night")
local inKept = {}
for _, s in ipairs(kept.raids[1].seats) do inKept[s.k] = s.r end
check(inKept[K("Lead One")] == "T" and inKept[K("Heal One")] == "H" and not inKept[K("Dps Two")], "kept seats, the gone one replaced")
check(Plan.SatOut(NEXT)[K("Dps One")] and not Plan.SatOut(NEXT)[K("Heal One")], "sat out last week: from the plan before")

-- 7. Catch-up: the digest names the plan; a client without it asks; one officer answers with plan and answers.
local d = Org.Digest()
check(d.p and d.p[tostring(WEEK)] and d.p[tostring(WEEK)].r == 3, "the digest names the plan's revision")
local o = Plan.DB()
local saved = o.plans[WEEK]
o.plans[WEEK] = nil
Org._ResetSync()
local timers = {}
AmazingHub.Compat.After = function(_, fn) timers[#timers + 1] = fn end
handlers.org({ act = "digest", data = d }, "Dee Officer-Realm")
check(#timers == 1, "a want is queued")
published = {}
timers[1]()
check(published[1] and published[1].act == "want" and published[1].data.l[1] == "p" .. WEEK, "want p<week>")
o.plans[WEEK] = saved
Org._ResetSync(); timers = {}; published = {}
handlers.org({ act = "want", data = { l = { "p" .. WEEK } } }, "Heal Two-Realm")
handlers.org({ act = "want", data = { l = { "p" .. WEEK } } }, "Dps Three-Realm")
check(#timers == 1, "one answer for two askers")
timers[1]()
check(#published == 1 and published[1].act == "plan" and published[1].data.ans[rid], "the plan with its answers")
-- a member receives it: plan stored, answers merged; a plan from a member is ignored
o.plans[WEEK] = nil
o.answers[WEEK] = nil
handlers.org({ act = "plan", data = published[1].data }, "Heal Two-Realm")
check(Plan.Published(WEEK) == nil, "a plan from a member is ignored")
handlers.org({ act = "plan", data = published[1].data }, "Dee Officer-Realm")
check(Plan.Published(WEEK) and Plan.Answers(WEEK)[rid][K("Heal One")].a == "yes", "plan and answers received")
-- the same plan from an officer on pack 0.10.0 (no raid hours) first, then with them: the copy with them wins
do
  local full = Plan.Copy(published[1].data)
  full.v.raids[1].st = 18
  local bare = Plan.Copy(published[1].data)
  o.plans[WEEK] = nil
  handlers.org({ act = "plan", data = bare }, "Dee Officer-Realm")
  check(Plan.Published(WEEK).raids[1].st == nil, "the bare copy first")
  handlers.org({ act = "plan", data = full }, "Dee Officer-Realm")
  check(Plan.Published(WEEK).raids[1].st == 18, "the same revision with hours replaces it")
  handlers.org({ act = "plan", data = bare }, "Dee Officer-Realm")
  check(Plan.Published(WEEK).raids[1].st == 18, "and a bare copy never takes them away again")
  o.plans[WEEK] = nil
  handlers.org({ act = "plan", data = published[1].data }, "Dee Officer-Realm")
end
check(Plan.Validate({ week = 1, raids = { { id = "x", size = 15, gid = 0, night = 1, seats = {} } } }) == nil, "a bad plan is refused")

-- 8. Officers re-send the plan's events for clients that missed them (at most every 10 minutes).
published = {}
check(Plan.ResendEvents(true) == 1 and published[1].dom == "event" and published[1].act == "update", "events re-sent")
check(Plan.ResendEvents() == 0, "not again within 10 minutes")


-- 9. O5, the raid night. Who gets invited: seated, online, not in the group; a "no" gave the seat up.
local Night = AmazingHub.OrgNight
local plan9 = Plan.Published(WEEK)
local raid9 = plan9.raids[1]
local ans9 = Plan.Answers(WEEK)[raid9.id]          -- Heal One said yes earlier
ans9[K("Dps Three")] = { a = "no", t = NOW }
local onlineMap = {}
for _, r in ipairs(roster) do onlineMap[K(r[1])] = { name = r[1], online = r[1] ~= "Dps Four" } end
local grouped = { [K("Tank Two")] = true }
local missing = Night.Missing(raid9, ans9, onlineMap, function(k) return grouped[k] == true end, K("Lead One"))
local names9 = {}
for _, m in ipairs(missing) do names9[#names9 + 1] = m.name .. (m.online and "" or "*") end
check(table.concat(names9, ",") == "Dps Five,Dps Six,Heal One,Heal Two,Late Comer,Spare Heal,Dps Four*"
  or #missing == 7, "missing: " .. table.concat(names9, ","))
local inv = Night.ToInvite(missing)
local invNames = {}
for _, m in ipairs(inv) do invNames[m.name] = true end
check(#inv == #missing - 1 and not invNames["Dps Four"] and not invNames["Tank Two"] and not invNames["Lead One"]
  and not invNames["Dps Three"], "invited: online, seated, not grouped, not me, not who said no")
local r9 = Night.Roster(raid9, ans9)
check(r9.amzOrg and #r9.members == 9 and r9.members[1].group == 1 and r9.members[6].group == 2, "the stepper's roster")
check(r9.members[1].name == "Lead One" or r9.members[1].name == "Tank Two", "tanks first")
-- invites: only the group's leader or an assistant; a roster that is not ours keeps the hub's check
local Imp = AmazingHub.CompanionImport
local ok9, why9 = Imp:CanInvite(r9)
check(not ok9 and why9:find("leader or an assistant"), "neither leader nor assistant: nothing happens")
leaderOrAssist = true
check(Imp:CanInvite(r9) == true, "the leader may invite without the web companion")
check(Imp:CanInvite({ members = {} }) == false, "a roster from the site still needs the companion")

-- The counts: yes and came, no in time, no late, came without a word, no-show.
local start = 1000000
local raidC = { id = "c1", size = 10, seats = {
  { k = "A", r = "T" }, { k = "B", r = "H" }, { k = "C", r = "D" }, { k = "D", r = "D" }, { k = "E", r = "D" } } }
local ansC = { A = { a = "yes", t = start - 50000 }, B = { a = "no", t = start - 13 * 3600 },
  C = { a = "no", t = start - 3600 } }
local v, changed = Night.Count(nil, raidC, ansC, { A = true, D = true }, start)
check(changed and v.by.A.seated == 1 and v.by.A.yes == 1 and v.by.A.came == 1, "yes and came")
check(v.by.B.noInTime == 1 and v.by.B.noLate == 0 and v.by.B.came == 0 and v.by.B.noShow == 0, "no, in time")
check(v.by.C.noLate == 1 and v.by.C.noShow == 0, "no, less than 12 hours before")
check(v.by.D.came == 1 and v.by.D.yes == 0, "came without answering")
check(v.by.E.noShow == 1 and v.by.E.came == 0, "did not come without a word")
local v2, changed2 = Night.Count(v, raidC, ansC, { A = true }, start)
check(not changed2 and v2.by.A.came == 1, "a night is counted once")
check(Org.ValidateStats(v).by[K("A")].came == 1, "the stats travel checked")
check(Org.ValidateStats({ by = { A = { came = -1 } } }) == nil, "bad counts refused")

-- Close the night: who is in my group (and I) came; published as the officers' stats.
AmazingHub.Compat.GroupRoster = function() return { [K("Tank Two")] = true, [K("Heal One")] = true } end
AmazingHub.Compat.InGroup = function(members, key) return members[key] == true end
me = "Lead One"
published = {}
local sdoc = Night.Close(WEEK, raid9.id)
check(sdoc and published[#published].act == "stats", "closed and sent")
local st = Night.Stats().by
check(st[K("Lead One")].came == 1 and st[K("Tank Two")].came == 1 and st[K("Heal One")].came == 1 and st[K("Heal One")].yes == 1,
  "the lead and the group came")
check(st[K("Dps Three")].noLate == 1 or st[K("Dps Three")].noInTime == 1, "who said no")
check(st[K("Dps Five")].noShow == 1, "who did not come")
check(Night.Close(WEEK, raid9.id) == nil, "closing again changes nothing")
check(Night.Line(K("Heal One")):find("^seated 1, came 1, yes 1"), "a raider's counts: " .. Night.Line(K("Heal One")))
me = "Heal One"
check(Night.Close(WEEK, raid9.id) == nil, "a member cannot close a night")
handlers.org({ act = "stats", data = { rev = 50, at = NOW, by = "x", v = { by = { [K("Heal One")] = { came = 9 } } } } }, "Heal One-Realm")
check(Night.Stats().by[K("Heal One")].came == 1, "stats from a member are ignored")
me = "Cid Officer"

-- A second night: ranked by how many of the raid are free; behind its switch; the same seats, its own event.
local built9 = Plan.PoolFor(WEEK)
local nights9 = Night.SecondNights(plan9, raid9, built9.pool, ans9)
check(nights9[1].night == 2 and nights9[1].free >= 1 and nights9[#nights9].free == 0, "Thursday first (the C night)")
check(Night.AddSecond(WEEK, raid9.id, 2) == nil, "switched off: no second night")
Org.SetCfg({ second10 = true })
local createdBefore = cal.created
local sec = Night.AddSecond(WEEK, raid9.id, 2)
check(sec and cal.created == createdBefore + 1, "the second night has its own event")
local p2 = Plan.Published(WEEK)
local second = Plan.RaidOf(p2, raid9.id .. "-2")
check(second and second.second and second.night == 2 and #second.seats == #raid9.seats, "same seats, Thursday")
local probs2 = Plan.Check(p2, Plan.PoolFor(WEEK).pool, Org.Cfg(), Org.Leads())
local joined = table.concat(probs2[second.id] or {}, " | ")
check(not joined:find("in two 10s") and not joined:find("nights a week"), "a second night is not a second raid: " .. joined)
check(Plan.Title(second):find("second night$"), "its title says so")
check(Night.AddSecond(WEEK, raid9.id, 3) == nil, "only one second night")

-- Who a new publish moves (admin, 2026-12-15): the officer sees the names before confirming.
do
  local old = { raids = { { id = "w-10-0", size = 10, gid = 0, night = 1, seats = { { k = K("A"), r = "T" }, { k = K("B"), r = "D" }, { k = K("C"), r = "D" } } },
                          { id = "w-10-1", size = 10, gid = 1, night = 2, seats = { { k = K("D"), r = "H" } } } } }
  local new = Plan.Copy(old)
  new.raids[1].seats[2] = nil                         -- B is out
  table.insert(new.raids[2].seats, { k = K("C"), r = "D" }); table.remove(new.raids[1].seats, 2)   -- C to group 2
  new.raids[2].seats[1].r = "D"                       -- D heals no more
  table.insert(new.raids[1].seats, { k = K("E"), r = "D" })   -- E is new
  local ch = Plan.Changes(old, new)
  check(#ch.moved == 2 and #ch.out == 1 and #ch.new == 1, "two moved, one out, one new: " .. #ch.moved .. "/" .. #ch.out .. "/" .. #ch.new)
  check(ch.out[1].key == K("B") and ch.new[1].key == K("E"), "out B, new E")
  local text = Plan.ChangesText(ch)
  check(text:find("C: Wed 10 group 1 %(damage%) %-> Thu 10 group 2 %(damage%)") and text:find("D: Thu 10 group 2 %(healer%) %-> Thu 10 group 2 %(damage%)")
    and text:find("No longer seated %(1%): B") and text:find("Newly seated %(1%): E") and text:find("Raid News card"), "the dialog text: " .. text)
  check(Plan.ChangesText(Plan.Changes(old, Plan.Copy(old))) == "", "no change, no lines")
  check(next(Plan.Changes(nil, new).moved) == nil, "a first publish lists nobody")
end
-- Raid hours (admin, 2026-12-15): the window goes where most members can come; without hours, the guild's time.
do
  local hcfg = { hours = 3, slotHour = 20, slotMinute = 0 }
  local function by(list)
    local m, seats = {}, {}
    for i, h in ipairs(list) do
      local k = "M" .. i
      m[k] = { id = k, rec = { h = h or nil } }
      seats[#seats + 1] = { k = k, r = "D" }
    end
    return m, { seats = seats }
  end
  local m, r = by({ false, false })
  local w = Plan.Window(r, m, hcfg)
  check(w.st == 20 and w.fit == 2 and w.xt == 0, "nobody gave hours: the guild's time")
  m, r = by({ "1823", "1823", "1922" })
  w = Plan.Window(r, m, hcfg)
  check(w.st == 19 and w.fit == 3 and w.total == 3 and w.xt == 0, "19:00 fits all three: " .. w.st .. "/" .. w.fit)
  m, r = by({ "1802", "1802" })
  w = Plan.Window(r, m, hcfg)
  check(w.st == 20 and w.xt == Plan.EXTRA_MAX, "ties go to 20:00; it could run longer")
  m, r = by({ "1802", false })
  check(Plan.Window(r, m, hcfg).xt == 0, "a member without hours never runs longer")
  m, r = by({ "1720", "1720", false })
  w = Plan.Window(r, m, hcfg)
  check(w.st == 17 and w.fit == 2, "most members win over the guild's time")
  local plan = { raids = { r } }
  Plan.SetWindows(plan, m, hcfg)
  check(r.st == 17 and r.xt == nil, "the window on the raid")
  -- the start follows the window; past midnight is the next day
  local epoch = AmazingHub.Compat.EpochOfRealm
  AmazingHub.Compat.EpochOfRealm = nil   -- the stub answers 0 for every time
  local base = Plan.When(WEEK, 1, hcfg)
  check(Plan.When(WEEK, 1, hcfg, { st = 19 }) == base - 3600, "an hour earlier")
  check(Plan.When(WEEK, 1, hcfg, { st = 1 }) == base + 5 * 3600, "01:00 is after midnight")
  -- the start hour says which day it is: 10:00 to 09:00 (admin, 2026-12-15)
  check(Plan.When(WEEK, 1, hcfg, { st = 10 }) == base - 10 * 3600, "10:00 is the same day")
  check(Plan.When(WEEK, 1, hcfg, { st = 9 }) == base + 13 * 3600, "09:00 is the night after it")
  local hours = Org.DayHours()
  check(#hours == 24 and hours[1] == 10 and hours[14] == 23 and hours[15] == 0 and hours[24] == 9, "the hours' order")
  AmazingHub.Compat.EpochOfRealm = epoch
  local v = Plan.Validate({ week = WEEK, raids = { { id = "a", size = 10, gid = 0, night = 1, seats = {}, st = 17, xt = 2 },
    { id = "b", size = 10, gid = 1, night = 2, seats = {}, st = 24, xt = 9 } } })
  check(v.raids[1].st == 17 and v.raids[1].xt == 2 and v.raids[2].st == nil and v.raids[2].xt == nil, "the plan carries st and xt, checked")
end
-- Raids kept whole, before the solver (admin, 2026-12-15): members busy that night and in that size, numbers kept.
do
  local d = { raids = { { id = "k", size = 10, gid = 0, night = 2, lock = true, seats = { { k = "A", r = "D" } } },
    { id = "u", size = 10, gid = 1, night = 3, seats = { { k = "B", r = "D" } } } } }
  local orig = { id = "A", avail = "WWWNNNN", sizes = { 10, 20 }, max_nights = 2 }
  local input = { players = { orig, { id = "B", avail = "WWWNNNN", sizes = { 10 }, max_nights = 1 } },
    last = { [10] = { { gid = 0, night = 1, members = {} }, { gid = 1, night = 1, members = {} } } } }
  local gids = Plan.ApplyLocks(input, d)
  local a = input.players[1]
  check(a ~= orig and a.avail == "WNWNNNN" and #a.sizes == 1 and a.sizes[1] == 20 and a.max_nights == 1, "a kept member: busy that night and in that size")
  check(orig.avail == "WWWNNNN" and #orig.sizes == 2, "the pool's own entry is not changed")
  check(input.players[2].avail == "WWWNNNN", "others as they are")
  check(#input.last[10] == 1 and input.last[10][1].gid == 1, "keep groups: last week's group 1 of the kept number is not formed")
  local res = Plan.Renumber({ raids = { { size = 10, gid = 0 }, { size = 10, gid = 1 }, { size = 20, gid = 0 } } }, gids)
  check(res.raids[1].gid == 2 and res.raids[2].gid == 1 and res.raids[3].gid == 0, "a raid on a kept number gets the next free one")
  check(next(Plan.ApplyLocks({ players = {} }, { raids = {} })) == nil, "nothing kept, nothing changed")
end
print("ok")
