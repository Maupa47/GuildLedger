-- The raid news card (addon/AmazingHub/Features/Raids/RaidNews.lua). Synthetic names only. Run by addon/tests/test_hub_raids.py.
local function check(c, what) if not c then error("FAIL: " .. what, 0) end end
local level, mine, isGuest
local seats, officer, setting, db = {}, false, nil, { signups = {} }
local plan, answers, guests = { raids = {} }, {}, {}
AmazingHub = { UI = {}, Compat = {}, IsOfficer = function() return officer end, GetSetting = function() return setting end,
  Org = { DB = function() return db end, MyKey = function() return "Me Too-Realm" end, Today = function() return 100 end,
    WeekKeys = function() return {}, 99 end, CivilFromDays = function(d) return 2026, 12, d - 90 end,
    WeekdayName = function() return "Fri" end, ROLE_NAMES = { D = "Damage", H = "Healer" }, Guests = function() return guests end },
  OrgPlan = { WeeksNow = function() return { 1 } end, Mine = function() return { seats = seats } end,
    Published = function() return plan end, Answers = function() return answers end, raidName = function() return "Onyxia" end },
  Guest = { Stranger = function() return true end } }
local N = dofile(ADDON .. "/Features/Raids/RaidNews.lua")
local function diff() local l, s, v = N.Diff(); return l, s, v end
local function seat(night, role, answer) return { raid = { id = "r1", size = 40, gid = 0, night = night }, role = role, answer = answer } end

check(#diff() == 0, "nothing")
seats = { seat(3, "D") }
local l, s = diff()
check(#l == 1 and l[1] == "You have a seat: Onyxia, Fri 11.12, as Damage. Please answer.", "a new seat: " .. tostring(l[1]))
check(#diff() == 1, "until it was seen")
N.Commit(s); check(#diff() == 0, "once")
N._Reset(); l, s = diff(); check(#l == 1 and l[1]:find("^Please answer"), "asked again at the next login"); N.Commit(s)
check(#diff() == 0, "but only once")
seats = { seat(4, "H", { a = "yes" }) }
l, s = diff(); check(#l == 1 and l[1]:find("^Your seat changed") and not l[1]:find("answer"), "a changed seat"); N.Commit(s)
seats = {}
l, s = diff(); check(#l == 1 and l[1]:find("^You no longer"), "a lost seat"); N.Commit(s); check(#diff() == 0, "once too")
seats = { seat(1, "D") }; check(#diff() == 0, "a raid that is over is no news")

seats, officer = {}, true
plan.raids = { { id = "r2", size = 40, night = 3, seats = { { k = "Ann Brook-Realm" }, { k = "Cid Dale-Realm" } } } }
answers = { r2 = { ["Ann Brook-Realm"] = { a = "no" }, ["Cid Dale-Realm"] = { a = "yes" } } }
db.signups = { ["Gil Guest-Realm"] = { rec = { gc = "ROGUE" } }, ["Member-Realm"] = { rec = {} } }
local v
l, s, v = diff()
check(#l == 2 and l[1] == "Ann Brook can't make it: Onyxia, Fri 11.12." and l[2]:find("Gil Guest asks") and v == "planning", "officers")
N.Commit(s); check(#diff() == 0, "once for officers")
officer = false; l, s = diff(); N.Commit(s); officer = true
check(#diff() == 0, "a rank not known yet forgets nothing")

-- The weekly question (admin, 2026-12-15): Thursday on, level 60 guild characters, once per raid week.
officer, level, mine, isGuest = false, 59, nil, false
AmazingHub.Org.MyLevel = function() return level end
AmazingHub.Org.Mine = function() return mine end
AmazingHub.Guest.Is = function() return isGuest end
check(#diff() == 0, "under 60: no question")
level = 60
l, s, v = diff()
check(#l == 1 and l[1]:find("not signed up") and v == "mine" and s.weekly == 1, "60 and not signed up: " .. tostring(l[1]))
mine = { r = "D" }
check(#diff() == 0, "signed up: the reminder asks (OrgRemind.lua), not this card")
mine = nil
N.Commit(s); check(#diff() == 0, "once a week")
AmazingHub.OrgPlan.WeeksNow = function() return { 2 } end
check(#diff() == 1, "again the next week")
N.Memory().noraid = true; check(#diff() == 0, "not who said they do not raid"); N.Memory().noraid = nil
AmazingHub.Org.Today = function() return 99 end
check(#diff() == 0, "not on Wednesday")
AmazingHub.Org.Today = function() return 100 end
isGuest = true; check(#diff() == 0, "not for guests"); isGuest = false
mine = { off = true }; l = diff(); check(l[1]:find("not signed up"), "withdrawn counts as not signed up")

-- Another start time of my raid, and no seat in a published week (admin, 2026-12-15).
mine, seats, officer, db.news = nil, {}, false, nil
N._Reset()
level = 59   -- no weekly question in these
local O, P = AmazingHub.Org, AmazingHub.OrgPlan
local cfg = { slotHour = 20, slotMinute = 0 }
O.Cfg = function() return cfg end
O.SignedAt = function(rec) return not rec.off and rec.at or nil end
P.StartHour = function(c, raid) return raid.st or c.slotHour end
local my = { seats = {}, backup = {}, reasons = {} }
P.Mine = function() return my end
local s1 = seat(3, "D", { a = "yes" })
my.seats = { s1 }
l, s = diff()
check(l[1] == "You have a seat: Onyxia, Fri 11.12 at 20:00, as Damage.", "the seat's time: " .. tostring(l[1])); N.Commit(s)
db.news["Me Too-Realm"].seats.r1.st = nil
check(#diff() == 0, "a seat remembered before the update: no false news"); N.Commit(select(2, diff()))
s1.raid.st = 18
l, s = diff()
check(#l == 1 and l[1] == "New start time: Onyxia, Fri 11.12 at 18:00, as Damage (it was 20:00 server time).", "a new time: " .. tostring(l[1]))
N.Commit(s); check(#diff() == 0, "once")

local doc = { at = 500 }
plan.raids = { { id = "r9", size = 40, night = 3, seats = {} } }
P.Published = function() return doc and plan or nil, doc end
P.WeeksNow = function() return { 5 } end
my = { seats = {}, backup = { {}, {} }, reasons = { { size = 40, why = "no seat in your roles" }, { size = 10, why = "no seat in your roles" } } }
db.news = nil
check(#diff() == 0, "not signed up: nothing")
mine = { at = 501 }; check(#diff() == 0, "signed up after the publishing: nothing")
mine = { at = 400, off = true }; check(#diff() == 0, "withdrawn: nothing")
mine = { at = 400 }
l, s, v = diff()
check(#l == 1 and l[1] == "The raids of the week from Fri 09.12 are set. You have no seat this time (no seat in your roles). You are a backup for 2 of them.",
  "no seat: " .. tostring(l[1]))
check(v == "week", "Open shows This week")
N.Commit(s); doc = { at = 900 }; check(#diff() == 0, "once a week, also after another publish")
db.news = nil; isGuest = true; check(#diff() == 0, "not for guests"); isGuest = false
plan.raids[1].night = 1; check(#diff() == 0, "not once the week's raids are over"); plan.raids[1].night = 3
my.seats = { s1 }; l, s = diff(); N.Commit(s)
my.seats = {}; l, s = diff()
check(#l == 1 and l[1]:find("^You no longer"), "who lost a seat hears that, not both"); N.Commit(s)
check(#diff() == 0, "and nothing after it")

setting = false; check(not N.On(), "switched off")
return "ok"
