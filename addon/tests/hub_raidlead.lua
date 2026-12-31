-- The raid lead window (addon/AmazingHub/Features/RaidLead) on the whole hub loaded in TOC order: who lacks which buff,
-- the lines for the raid's chat, the planned assistants, and what a fight holds back. Synthetic names only. Joined after
-- hub_frames.lua (check, CreateFrame, A, UI) by test_hub_raidlead.py.
local NOW = 1796900000
GetRealmName = function() return "Realm" end
GetServerTime = function() return NOW end
time = time or os.time
GetTime = function() return NOW end
C_Timer = C_Timer or { After = function() end, NewTicker = function() return { Cancel = function() end } end }
local Lead, Compat = A.RaidLead, A.Compat
local Win, B = Lead.Window, AmazingHubRaidBuffs
A.db = A.db or {}
local function id(list) return (next(B[list])) end
local function two(list) local a = next(B[list]); return a, (next(B[list], a)) end

-- ── 1. The rows ──
local FULL = Lead.NEEDS[1]
local function person(name, class, group, ...)
  local p = { name = name, class = class, group = group, buffs = {} }
  for _, i in ipairs({ ... }) do p.buffs[i] = true end
  return p
end
local function rowOf(rows, key) for _, r in ipairs(rows) do if r.key == key then return r end end end
local e1, e2 = two("elixir")
local people = {
  person("Ann", "PRIEST", 1, id("fort"), id("flask"), id("food"), id("kings")),
  person("Ben", "WARRIOR", 1, id("fort"), e1, e2, id("might")),
  person("Cat", "ROGUE", 2, e1, id("food"), id("wisdom")),
  person("Dan", "PALADIN", 2, id("food")),
}
local rows = Lead.Rows(people, FULL)
check(not rowOf(rows, "motw") and not rowOf(rows, "ai"), "no druid and no mage in the raid: their buffs are not asked for")
check(Lead.Short(rowOf(rows, "fort")) == "2 missing: group 2", "fortitude: " .. Lead.Short(rowOf(rows, "fort")))
check(Lead.Lines(rowOf(rows, "fort"))[1] == "Missing Fortitude: Cat, Dan", "names in the line")
local bless = rowOf(rows, "bless")
check(bless.label == "Blessings: 1 each" and #bless.missing == 2, "one paladin: one blessing each")
check(bless.missing[1].name == "Cat", "wisdom is of no use to a rogue, so it does not count")
check(Lead.Lines(rowOf(rows, "flask"))[1] == "Missing a flask or 2 elixirs: Cat (only 1 elixir), Dan",
  "two elixirs are as good as a flask, one is not: " .. Lead.Lines(rowOf(rows, "flask"))[1])
check(Lead.Short(rowOf(rows, "food")) == "1 missing: Ben", "food")
check(not rowOf(Lead.Rows(people, Lead.NEEDS[4]), "food"), "class buffs only")
check(rowOf(Lead.Rows(people, Lead.NEEDS[2]), "flask").missing[1].name == "Ben", "flask only: two elixirs do not count")

-- blessings: one per paladin, and no more than are of use to the class
check(Lead.BlessingsFor("DRUID", 2) == 2 and Lead.BlessingsFor("DRUID", 4) == 3, "three of use to a druid")
check(Lead.BlessingsFor("ROGUE", 3) == 2 and Lead.BlessingsFor("MAGE", 3) == 2 and Lead.BlessingsFor("MAGE", 1) == 1, "two to a rogue or mage")
people[5] = person("Eve", "PALADIN", 3, id("food"), id("kings"), id("might"))
local b2 = rowOf(Lead.Rows(people, FULL), "bless")
check(Lead.Lines(b2)[1] == "Missing blessings (2 paladins): Ann (only Kings), Ben (only Might), Cat, Dan", Lead.Lines(b2)[1])

-- not readable is never missing; partly read can be fine, never missing; an offline paladin gives nothing
people[5].why, people[5].buffs = "offline", nil
people[6] = { name = "Far", class = "MAGE", group = 3, why = "far" }
people[7] = person("Part", "WARRIOR", 3, id("fort")); people[7].partial = true
rows = Lead.Rows(people, FULL)
check(rowOf(rows, "bless").label == "Blessings: 1 each", "an offline paladin is not counted")
for _, r in ipairs(rows) do for _, m in ipairs(r.missing) do check(m.name ~= "Far" and m.name ~= "Part" and m.name ~= "Eve", "not readable: " .. m.name) end end
check(Lead.Unread(people) == "1 too far away, 1 offline, 1 hidden by the game", Lead.Unread(people))

-- everybody, and long lists in several lines of a size the game takes
local many = {}
for i = 1, 40 do many[i] = person("Longraidername" .. i, i == 1 and "PRIEST" or "MAGE", math.ceil(i / 5)) end
check(Lead.Lines(rowOf(Lead.Rows(many, FULL), "fort"))[1] == "Missing Fortitude: everybody", "everybody")
many[1].buffs[id("fort")] = true
local lines = Lead.Lines(rowOf(Lead.Rows(many, FULL), "fort"))
local names = 0
for _, l in ipairs(lines) do
  check(#l <= 255, "a chat line is at most 255 long")
  for _ in l:gmatch("Longraidername%d+") do names = names + 1 end
end
check(#lines > 1 and names == 39, "every name once: " .. names)

-- ── 2. The game's side ──
local raid = {
  { "Lead Er", "WARRIOR", 2, 1, { id("fort"), id("flask"), id("food") } },
  { "Tank Y", "WARRIOR", 0, 1, {} },
  { "Priest A", "PRIEST", 0, 2, { id("fort") } },
  { "Priest B", "PRIEST", 1, 2, {}, "dead" },
  { "Away C", "MAGE", 0, 2, {}, "far" },
}
local inCombat, said, promoted, count, ready = false, {}, {}, nil, 0
local function of(u) return raid[u == "player" and 1 or tonumber(u:match("^raid(%d+)$"))] end
InCombatLockdown = function() return inCombat end
IsInRaid = function() return true end
GetNumGroupMembers = function() return #raid end
UnitIsGroupLeader = function(u) return of(u)[3] == 2 end
UnitIsGroupAssistant = function(u) return of(u)[3] == 1 end
UnitIsConnected = function() return true end
UnitIsDeadOrGhost = function(u) return of(u)[6] == "dead" end
UnitIsVisible = function(u) return of(u)[6] ~= "far" end
GetRaidRosterInfo = function(i) return raid[i][1], raid[i][3], raid[i][4] end
C_Secrets = nil
C_UnitAuras = { GetBuffDataByIndex = function(u, i) local x = of(u)[5][i]; return x and { spellId = x } end }
C_PartyInfo = { PromoteToAssistant = function(n) promoted[#promoted + 1] = n end, DoCountdown = function(s) count = s end,
  DoReadyCheck = function() ready = ready + 1 end }
Compat.UnitIdentity = function(u) return of(u)[1], nil, of(u)[2] end
Compat.PlayerName = function() return raid[1][1] end
Compat.InChatLockdown = function() return false end
C_ChatInfo = { SendChatMessage = function(t, where) said[#said + 1] = where .. ": " .. t end }

local read = Lead.Read()
check(#read == 5 and read[2].buffs and not next(read[2].buffs), "somebody in sight without any buff is read as having none")
check(read[2].name == "Tank" and read[3].name == "Priest A" and read[4].name == "Priest B", "first names, whole where two share one")
check(read[4].why == "dead" and read[5].why == "far" and not read[5].buffs, "dead and far away are not readable")
inCombat = true
check(Lead.Read() == nil, "nothing is read in a fight")
inCombat = false
C_UnitAuras.GetBuffDataByIndex = function() error("no access") end
check(Lead.Read()[1].why == "hidden", "a refusal by the game is not a missing buff")
C_UnitAuras.GetBuffDataByIndex = function(u, i) local x = of(u)[5][i]; return x and { spellId = x } end

-- the plan: its lead and tanks who are in the raid and no assistant yet
local plan = { seats = { { k = read[2].key, r = "T" }, { k = read[4].key, r = "T" }, { k = "Nobody Here-Realm", r = "T" } }, lead = read[3].key }
local p = Lead.ToPromote(read, plan)
check(#p == 2 and p[1].name == "Tank" and p[1].role == "tank" and p[2].role == "lead", "lead and tanks, without the one who is assistant")

local Org, Plan = A.Org, A.OrgPlan
local function planned(start)
  Org.DB, Org.Cfg, Org.MyKey = function() return {} end, function() return {} end, function() return read[1].key end
  Plan.WeeksNow = function() return { 10, 11 } end
  Plan.Published = function(w) return w == 10 and { raids = { { id = "a", night = 1, seats = {} }, { id = "b", night = 1, seats = plan.seats, lead = plan.lead } } } or nil end
  Plan.When = function() return start end
  Plan.Answers = function() return {} end
  Plan.RaidTitle = function(r) return "Raid " .. r.id end
end
planned(NOW + 7 * 3600)
check(Lead.Tonight() == nil, "a raid in seven hours is not now")
planned(NOW + 3600)
check(Lead.Tonight().raid.id == "b", "of two at once, the one my group is seated in")

-- ── 3. The window ──
check(#said == 0, "nothing was said so far")
local macros = {}
Compat.SetSecureMacro = function(_, text) macros[#macros + 1] = text; return true end
Win.Toggle()
local f = AmazingHubLeadFrame
check(f and f:IsShown() and A.db.raidLead.open, "open")
check(f.rows[1].key == "fort" and f.rows[1].what:GetText() == "1 missing: Tank", "the row: " .. tostring(f.rows[1].what:GetText()))
check(#said == 0 and #promoted == 0 and ready == 0, "opening says and does nothing by itself")
f.rows[1].tell:GetScript("OnClick")(f.rows[1].tell)
check(#said == 1 and said[1] == "RAID: Missing Fortitude: Tank", "Tell: " .. tostring(said[1]))
raid[2][5] = { id("fort") }
f.rows[1].tell:GetScript("OnClick")(f.rows[1].tell)
check(#said == 1, "read again before it is said: Tank has it by now")
f.tellAll:GetScript("OnClick")(f.tellAll)
check(#said == 4 and said[2]:find("Intellect: Priest A") and said[3]:find("flask") and said[4]:find("food"), "everything missing, a line each")
f.promote:GetScript("OnClick")(f.promote)
check(#promoted == 2 and promoted[1] == "Tank Y" and promoted[2] == "Priest A", "assistants by their whole name")
f.ready:GetScript("OnClick")(f.ready); f.pull:GetScript("OnClick")(f.pull)
check(ready == 1 and count == 10, "ready check and countdown")
check(#macros == 9 and macros[1] == "/tm !8" and macros[9] == "/tm 0" and not f.marks[8]:GetScript("OnClick"), "the marks are secure macros")

-- a member who is neither leader nor assistant posts nothing
raid[1][3] = 0
Win.Refresh()
f.tellAll:GetScript("OnClick")(f.tellAll)
check(#said == 4, "only the leader and the assistants")
raid[1][3] = 2

-- a fight: closing waits, nothing is said
inCombat = true
Win.Close()
check(f:IsShown(), "the window cannot close in a fight")
f.tellAll:GetScript("OnClick")(f.tellAll)
check(#said == 4, "nothing is said in a fight")
inCombat = false
Win.OnEvent(nil, "PLAYER_REGEN_ENABLED")
check(not f:IsShown() and not A.db.raidLead.open, "it closes when the fight is over")
Win.Toggle(); Win.Fold(true)
check(A.db.raidLead.folded and not f.body:IsShown(), "folded to its title")
Win.Fold(false)
check(f.body:IsShown(), "and open again")
return "ok"
