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
check(#l == 1 and l[1]:find("not signed up") and v == "mine" and s.still == false, "60 and not signed up: " .. tostring(l[1]))
mine = { r = "D" }
l, s = diff()
check(#l == 1 and l[1]:find("still right") and s.still == true and s.weekly == 1, "signed up: Still right")
N.Commit(s); check(#diff() == 0, "once a week")
AmazingHub.OrgPlan.WeeksNow = function() return { 2 } end
check(#diff() == 1, "again the next week")
AmazingHub.Org.Today = function() return 99 end
check(#diff() == 0, "not on Wednesday")
AmazingHub.Org.Today = function() return 100 end
isGuest = true; check(#diff() == 0, "not for guests"); isGuest = false
mine = { off = true }; l = diff(); check(l[1]:find("not signed up"), "withdrawn counts as not signed up")

setting = false; check(not N.On(), "switched off")
return "ok"
