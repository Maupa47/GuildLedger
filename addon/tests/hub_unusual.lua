-- Unusual sign-ups (admin, 2026-12-28; Features/Raids/OrgUnusual.lua): the player's friendly lines and the officers' list.
-- On the whole hub, joined after hub_frames.lua (check, CreateFrame, A, UI) by test_hub_strikes.py. Synthetic names only.
GetRealmName = GetRealmName or function() return "Realm" end
local Org, Plan, U, News = A.Org, A.OrgPlan, A.OrgUnusual, A.RaidNews
local DAY = 86400
local now = 1796900000
GetServerTime = function() return now end
IsInGuild = function() return true end
A.Compat.EpochOfRealm = function(d) return Org.DaysFromCivil(d.year, d.month, d.day) * DAY + d.hour * 3600 + (d.minute or 0) * 60 end
A.Compat.RealmOffset = function() return 0 end
local K = function(n) return n .. "-Realm" end
local me, db = "Ann", { signups = {}, plans = {}, news = {}, drafts = {}, nights = {}, oldNights = {} }
Org.DB = function() return db end
Org.MyKey = function() return K(me) end
Org.MyLevel = function() return 60 end
Org.Mine = function() return db.signups[Org.MyKey()] and db.signups[Org.MyKey()].rec end
A.OrgAlts.Signed = function() return nil end
local roster = {}
for _, n in ipairs({ "Ann", "Bo", "Cid", "Dot", "Eve" }) do roster[K(n)] = { level = 60, class = "MAGE", name = n, online = true, seen = now } end
Org.Roster = function() return roster end
if A.ChatTag then A.ChatTag.MainName = function(k) return (k:match("^([^-]+)")) end end
A.LootPack.Owner = function(k) return k end
A.IsOfficer = function() return false end
A.PackTour = nil
A.db.raidTracker = { sessions = {} }
local this = Org.WeekNum(now)
local answers = {}
Plan.Answers = function(w) return answers[w] or {} end
local function raidAt(w, night, seats, says)
  local id = Plan.RaidId(w, 10, night)
  local r = { id = id, size = 10, gid = 0, night = night, seats = {} }
  for i, n in ipairs(seats) do r.seats[i] = { k = K(n), r = "D" } end
  db.plans[w] = db.plans[w] or { rev = 1, at = now - 40 * DAY, by = "Off", v = { week = w, raids = {}, reasons = {} } }
  table.insert(db.plans[w].v.raids, r)
  answers[w] = answers[w] or {}
  answers[w][id] = {}
  for n, a in pairs(says or {}) do answers[w][id][K(n)] = { a = a, t = Plan.When(w, night, Org.Cfg(), r) - 3600 } end
  return r
end
local function signed(n, w, off) db.signups[K(n)] = { rec = { v = 1, at = now - DAY, ok = now - DAY, f = now - 50 * DAY, r = "D", s = 1, n = 2, w = w, off = off } } end
local function lines(m) local t = {}; for _, n in ipairs(U.Mine(m)) do t[#t + 1] = n.id:match("^%a+") end table.sort(t); return table.concat(t, " ") end

-- ── 1. Nothing unusual: nothing said ──
signed("Ann", "WWNNNNN")
check(lines({}) == "", "nothing: " .. lines({}))
check(#U.Rows(A.DataPanel and {} or {}) == 0, "an empty list")

-- ── 2. No on every day; a date that is not no is enough ──
signed("Ann", "NNNNNNN")
check(lines({}) == "allno", "no on every day: " .. lines({}))
db.signups[K("Ann")].rec.d = { [Org.WeekKeys(U.NextWeek())[3]] = "C" }
check(lines({}) == "", "one day of that week is on can")
signed("Ann", "NNNNNNN", true)
check(lines({}) == "", "withdrawn: not this line")

-- ── 3. Often no to raids that were set ──
signed("Ann", "WWNNNNN")
for i = 1, 3 do raidAt(this - i, 2, { "Ann", "Bo" }, { Ann = "no", Bo = "yes" }) end
local m = {}
check(lines(m) == "late", "three times no: " .. lines(m))
U.Seen(m, U.Mine(m)); check(lines(m) == "", "said once"); now = now + 15 * DAY
check(lines(m) == "", "and with fewer in the last four weeks not again: " .. lines(m)); now = now - 15 * DAY

-- ── 4. The raid is in less than a day and there is no answer ──
local today = Org.Today() - Org.WeekFirstDay(this) + 1
local w, night = this, today + 1
if night > 7 then w, night = this + 1, 1 end
now = Plan.When(w, night, Org.Cfg()) - 20 * 3600
local r = raidAt(w, night, { "Ann", "Cid" }, { Cid = "yes" })
m = { notes = { late = now } }
check(lines(m) == "soon", "asked again before the raid: " .. lines(m))
local text = U.Mine(m)[1].text
check(text:find("starts in less than a day", 1, true) and text:find("Barrow Deeps", 1, true), text)
do   -- on the card once, not twice
  News._Reset(); db.news = {}
  News.Memory().notes = { late = now }
  local l, state = News.Diff(); News.Commit({ seats = state.seats, seen = {}, told = state.told, asked = {} })
  l, state = News.Diff()
  check(#l == 1 and l[1] == text, "one line about it: " .. #l .. " " .. tostring(l[1]))
  News.Commit(state); check(#News.Diff() == 0, "and only once")
end
answers[w][r.id][K("Ann")] = { a = "yes", t = now }
check(lines(m) == "", "answered")
answers[w][r.id][K("Ann")] = nil

-- ── 5. A regular who is not signed up any more ──
signed("Ann", "WWNNNNN", true)
for i = 1, 3 do A.db.raidTracker.sessions[i] = { isGuildRaid = true, startTime = now - i * 7 * DAY, players = { [K("Ann")] = {} } } end
m = { notes = { late = now, ["soon|" .. r.id] = now } }
check(lines(m) == "gone", "missed: " .. lines(m))
m.noraid = true; check(lines(m) == "", "not who said they do not raid")
A.Guest.Is = function() return true end; check(lines({}) == "", "nothing for guests"); A.Guest.Is = function() return false end

-- ── 6. The officers' list ──
me = "Off"
A.IsOfficer = function() return true end
signed("Bo", "NNNNNNN"); signed("Cid", "WWNNNNN")
db.nights = {}
local function record(id, st, says)
  local rec = { id = id, w = 1, size = 10, st = st, en = st + 10800, at = st - 4 * DAY, b = st, e = st + 10800, r = {} }
  for n, what in pairs(says) do
    rec.r[K(n)] = what == "came" and { p = st - 4 * DAY, q = st - 4 * DAY, c = true, f = st, l = st + 10800 } or { p = st - 4 * DAY, q = st - 4 * DAY, h = { [st - 3600] = "n" } }
  end
  db.nights[id] = rec
end
for i = 1, 3 do record("n" .. i, now - i * 7 * DAY, { Dot = "no", Eve = "came", Cid = "came" }) end
local D
for _, v in pairs(A) do if type(v) == "table" and rawget(v, "PAGES") and rawget(v, "Rows") and rawget(v, "Export") then D = v end end
local got = {}
for _, row in ipairs(D.Rows("unusual", "name", true)) do got[#got + 1] = row.name .. ": " .. row.what end
local all = table.concat(got, "\n")
check(all:find("Ann: No answer yet: Barrow Deeps", 1, true), "no answer: " .. all)
check(all:find("Bo: Signed up, but no on every day of the week from", 1, true), "all no: " .. all)
check(all:find("Dot: Said no to 3 set raids in 4 weeks, 3 on the last day", 1, true), "often no: " .. all)
check(all:find("Eve: Came to 3 raids in 8 weeks; sign-up: not signed up", 1, true), "a regular gone: " .. all)
check(#got == 4 and not all:find("Cid", 1, true), "nobody else: " .. all)
check(D.Export("unusual", "name", true):find("^Player;What;Date;Last online"), "a spreadsheet of it")
return "ok"
