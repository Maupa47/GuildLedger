-- Leadership > Data (addon/AmazingHub/Features/Leadership/DataPanel.lua) and the boss points as a witness
-- (OrgRecord.lua, Record.FromPoints). Synthetic names. Run by test_hub_strikes.py.
local function eq(a, b, what) if a ~= b then error("FAIL: " .. what .. ": " .. tostring(a) .. " instead of " .. tostring(b), 0) end end
local NOW = 2000000000
local DAY, HOUR = 86400, 3600
function GetServerTime() return NOW end
date = os.date
local officer, sent, roster, log, signups, nights = true, 0, {}, {}, {}, {}
local db = { raidTracker = { sessions = {} }, lootHistory = {}, points = {}, members = {}, org = { nights = nights, signups = signups } }
AmazingHub = { db = db, L = {},
  Org = { Handlers = {}, DigestParts = {}, DigestChecks = {}, Answerers = {}, DB = function() return db.org end,
    Roster = function() return roster end, WeekNum = function() return 10 end, MyKey = function() return "Off-R" end,
    Cfg = function() return { seatLevel = 60 } end, SignedAt = function(r) return r.f or r.at end,
    IsStale = function(r, now) return r.off or now - r.ok > 21 * DAY end },
  OrgPlan = { short = function(k) return k:match("^[^-]+") end, raidName = function(s) return "Raid " .. s end },
  LootPack = { Owner = function(k) return k == "Alt-R" and "Ann-R" or k end },
  SyncService = { Publish = function() sent = sent + 1 end },
  Points = { GetLog = function() return log end, GetStandings = function() return { { key = "Ann-R", class = "MAGE", current = 40, earned = 60, spent = 20 } } end } }
function AmazingHub:IsOfficer() return officer end
function AmazingHub:LocalMemberKey(k) return k end
function AmazingHub:LocalDate(f, t) return os.date(f, t) end
function AmazingHub:SafeCall(f, ...) return pcall(f, ...) end
local R = dofile(ADDON .. "/Features/Raids/OrgRecord.lua")
dofile(ADDON .. "/Features/Raids/OrgStrikes.lua")
local D = dofile(ADDON .. "/Features/Leadership/DataPanel.lua")

local st = NOW - 5 * DAY
local function raid(id, size, at, who)
  local rec = { id = id, w = 10, size = size, st = at, en = at + 3 * HOUR, at = at - 3 * DAY, r = {} }
  for _, k in ipairs(who) do rec.r[k .. "-R"] = { p = at - 3 * DAY, q = at - 3 * DAY } end
  nights[id] = rec
  return rec
end
local a = raid("10-10-0", 10, st, { "Ann", "Bob", "Cid", "Dee" })
local b = raid("10-10-1", 10, st, { "Eve", "Fay", "Gus" })

-- 1. The points: who was paid for a boss was there; two raids on one evening are told apart; an award to somebody by hand,
--    the raid's end and a loss prove nothing.
local function pay(key, t, by, reason, kind, delta) log[#log + 1] = { key = key .. "-R", ts = t, author = by, reason = reason, kind = kind or "raid", delta = delta or 5 } end
for _, k in ipairs({ "Ann", "Bob" }) do pay(k, st + HOUR, "Off", "Boss A") end
for _, k in ipairs({ "Eve", "Fay" }) do pay(k, st + HOUR + 1, "Lead", "Boss A") end
pay("Ann", st + 2 * HOUR, "Off", "Boss B"); pay("Bob", st + 2 * HOUR, "Off", "Boss B")
pay("Cid", st + HOUR, "Off", "Standby", "award"); pay("Dee", st + 3 * HOUR, "Off", "Raid attended"); pay("Gus", st + HOUR, "Off", "Boss A", "raid", -5)
eq(R.FromPoints(), 3, "three awards")
eq(a.r["Ann-R"].c and a.r["Bob-R"].c, true, "paid, so there"); eq(a.r["Cid-R"].c or a.r["Dee-R"].c or b.r["Gus-R"].c, nil, "no proof")
eq(b.r["Eve-R"].c and b.r["Fay-R"].c, true, "the other raid of the evening"); eq(a.r["Eve-R"], nil, "not mixed up")
eq(a.b == st + HOUR and a.e == st + 2 * HOUR, true, "the raid was recorded from its bosses")
local function result(rec, k) return (R.Result(rec, rec.r[k .. "-R"], NOW)) end
eq(result(a, "Cid"), "noshow", "seated, not paid, said nothing")
officer = false; eq(R.FromPoints(), 0, "officers only"); officer = true

-- 2. The reason for a "no", kept with the answer; anything else is dropped.
R.Answer("10-10-0", "Dee-R", "no", st - 2 * DAY, "s"); R.Answer("10-10-0", "Dee-R", "no", st - DAY, "zz")
eq(a.r["Dee-R"].y.s, "s", "the reason"); eq(result(a, "Dee"), "declined", "declined")
eq(R.Validate(a).r["Dee-R"].y.s, "s", "travels")

-- 3. The tables.
local function row(list, id) for _, r in ipairs(list) do if r.id == id then return r end end end
local raiders = D.Rows("raiders", "strikes", false)
eq(raiders[1].name, "Cid", "most strikes first (then by name)"); eq(row(raiders, "Dee-R").declined, 1, "a decline")
eq(row(raiders, "Ann-R").came, 1, "came")
db.raidTracker.sessions[1] = { size = 10, startTime = st, endTime = st + 2 * HOUR + 1800, players = { ["Ann-R"] = {}, ["Bob-R"] = {} },
  encounters = { { success = true }, { success = false }, { success = 1 } } }
db.raidTracker.sessions[2] = { size = 10, startTime = st, endTime = st + HOUR, isGuildRaid = false, players = { ["Zed-R"] = {} } }
raid("10-20-0", 20, NOW - 2 * DAY, { "Ann" })
raid("10-20-1", 20, NOW + 2 * DAY, { "Ann" })
local list = D.Rows("nights", "st", false)
eq(list[1].show.name, "Raid 20 (to come)", "newest first"); eq(list[2].show.name, "Raid 20 (not recorded)", "nobody recorded it")
local n = row(list, "10-10-0")
eq(n.came .. n.declined .. n.noshow .. n.bosses .. n.show.length, "21122:30", "came 2, declined 1, no-show 1, bosses 2, 2:30")
eq(row(list, "10-10-1").show.bosses, "", "another raid's session is not this one's")
db.lootHistory = { { playerKey = "Alt-R", timestamp = st }, { playerKey = "Ann-R", timestamp = st + 5, quantity = 2 }, { timestamp = 1 } }
local l = row(D.Rows("loot", "raids", false), "Ann-R")
eq(l.raids .. "/" .. l.items .. "/" .. l.points .. "/" .. l.class, "1/3/40/MAGE", "an alt's item is the main's")
eq(row(D.Rows("loot", "raids", false), "Zed-R"), nil, "a pickup group is no guild raid")
for k, lv in pairs({ Ann = 60, Alt = 60, Bob = 60, Cid = 60, Low = 20 }) do roster[k .. "-R"] = { level = lv, class = "MAGE", seen = NOW } end
AmazingHub.ChatTag = { MainName = function(k) return k == "Alt-R" and "Ann" or (k:match("^[^-]+")) end }
signups["Alt-R"] = { rec = { at = NOW - DAY, ok = NOW - DAY, n = 2 } }
signups["Bob-R"] = { rec = { at = NOW - 60 * DAY, ok = NOW - 60 * DAY, n = 1 } }
local s = D.Rows("signups", "order", true)
eq(#s, 3, "no low level character without a sign-up")
eq(s[1].name .. s[1].state .. "|" .. s[2].name .. s[2].state .. "|" .. s[3].name .. s[3].state,
  "CidNot signed up|BobOut of date|AnnSigned up", "who is missing comes first; an alt's sign-up is the player's")

-- 4. One raider, one raid, and an officer's word that can be taken back.
eq(D.Detail("raiders", "Dee-R")[1].words, "Declined 24 h after publishing (the sign-up was wrong)", "in words")
local d = D.Detail("nights", "10-10-0")
eq(#d .. d[1].name .. d[1].words, "4CidNo-show", "a raid's raiders, who was missing first"); eq(d[1].said, nil, "as recorded")
eq(R.Say("10-10-0", "Cid-R", "excused"), true, "excused"); eq(sent > 0, true, "the other officers hear it")
eq(D.Detail("raiders", "Cid-R")[1].words, "Excused by Off", "shown"); eq(row(D.Raiders(), "Cid-R").strikes, 0, "costs nothing")
NOW = NOW + 1
R.Say("10-10-0", "Cid-R", "auto")
eq(row(D.Raiders(), "Cid-R").strikes, 4, "undone"); eq(D.Detail("raiders", "Cid-R")[1].said, false, "as recorded again")

-- 5. The export: every column, plain numbers, sortable dates, no formula.
roster["=1+1-R"] = { level = 60, class = "MAGE", seen = 0 }
local text = D.Export("signups", "order", true)
eq(text:match("^[^\n]+"), "Player;Sign-up;Since;Confirmed;Nights;Last online", "headings")
eq(text:find("'=1+1;Not signed up;;;;", 1, true) ~= nil, true, "text stays text"); eq(text:find("Ann;Signed up;%d%d%d%d%-%d%d%-%d%d;") ~= nil, true, "a date")
eq(D.Export("raiders", "strikes", false):find("Cid;4;1;0;0;0;1;0;", 1, true) ~= nil, true, "numbers")
print("ok")
