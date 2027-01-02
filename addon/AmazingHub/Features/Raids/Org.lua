----------------------------------------------------------------------
-- Amazing Hub - raid organisation, data and sync (Amazing Forever Guild Pack; our own file, not upstream)
-- docs/dev/archive/organisation-instructions.md section 8, phase O2; the hub's side in docs/dev/archive/ORG_AUDIT.md.
--   A sign-up rides in the member data of its character as the field `org` (DataCollector:GetBroadcastData), one record
--   per character; since 2026-12-26 (admin) the characters of a player share one sign-up, read together in
--   OrgAlts.lua. Only the member and, since 0.13.0 (admin, 2026-12-16), an officer may change it (OrgFix.lua).
--   Officers pass sign-ups on (domain "org", action "relay") and confirm what they stored ("seen"),
--   which the member's screen shows as "Received by <officer>".
--   Its screens (OrgPanel.lua) are the Raids tab's first sub-tabs; Cores, Raiders and the Core Sign-up button are hidden
--   (their data stays). The patch that adds the sub-tab: docs/dev/archive/HUB_PATCHES.md section 10.
----------------------------------------------------------------------
local Org = {}
AmazingHub.Org = Org

Org.VERSION = 1
Org.DEFAULTS = {
    minLevel = 58,          -- sign-up from this level (decision 21)
    seatLevel = 60,         -- seated only at this level (the hub's level cap)
    staleDays = 21,         -- a sign-up not confirmed for this long no longer counts
    seenDays = 14,          -- nor one whose character was not seen for this long
    stillRightDays = 14,    -- before 2026-12-26: when the "Still right" button showed; kept for older clients
    remindDays = 2,         -- the reminder asks again this long after the last answer; 0 = off (admin, 2026-12-26)
    slotHour = 20, slotMinute = 0, hours = 3,   -- raids from 20:00 server time (decision 6), 3 hours (admin, 2026-12-15; was 2)
    -- seats (decision 8) and the guild's minimum share per size, in % (decision 10)
    t10min = 2, t10max = 2, h10 = 2, t20min = 3, t20max = 4, h20 = 4, t40min = 4, t40max = 6, h40 = 8,
    fill10 = 90, fill20 = 90, fill40 = 60,
    -- the solver's weights (section 7, decision 22)
    w_want = 10, w_can = 3, w_role1 = 4, w_role2 = 2, w_role3 = 0, w_satout = 8, w_buddy = 5,
    w_class_missing = 20, w_class_extra = 3, w_scarce = 6, w_seat_missing = 15,
    w_tank_missing = 40,    -- an empty tank seat (admin, 2026-12-09: tanks first)
    w_prio1 = 6, w_prio2 = 3, w_prio3 = 0,   -- first choice, also good, only if needed (admin, 2026-12-26)
    w_style = 6,            -- competitive or relaxed players together (admin, 2026-12-16)
    w_reliable = 8,         -- taken off for ten strikes: declines and no-shows (admin, 2026-12-26); 0 = off
    classCut = 5,           -- a 10 wants this many classes
    tries = 30,
    second10 = false, second20 = false, second40 = false,   -- a second night per size (decision 20), off
    showCores = false, showRaiders = false,                 -- the hub's old sub-tabs (ORG_AUDIT item 6)
}
-- Range of every number a cfg message may carry: { low, high }. Switches are the false defaults above.
Org.CFG_RANGE = {
    minLevel = { 1, 60 }, seatLevel = { 1, 60 }, staleDays = { 1, 90 }, seenDays = { 1, 90 },
    stillRightDays = { 1, 90 }, remindDays = { 0, 30 }, slotHour = { 0, 23 }, slotMinute = { 0, 59 }, hours = { 1, 8 },
    t10min = { 1, 10 }, t10max = { 1, 10 }, h10 = { 1, 10 }, t20min = { 1, 20 }, t20max = { 1, 20 }, h20 = { 1, 20 },
    t40min = { 1, 40 }, t40max = { 1, 40 }, h40 = { 1, 40 }, fill10 = { 10, 100 }, fill20 = { 10, 100 }, fill40 = { 10, 100 },
    w_want = { -50, 50 }, w_can = { -50, 50 }, w_role1 = { -50, 50 }, w_role2 = { -50, 50 }, w_role3 = { -50, 50 },
    w_satout = { -50, 50 }, w_buddy = { -50, 50 }, w_class_missing = { -50, 50 }, w_class_extra = { -50, 50 },
    w_scarce = { -50, 50 }, w_seat_missing = { -50, 50 }, w_tank_missing = { -100, 100 }, w_style = { -50, 50 }, w_reliable = { 0, 50 },
    w_prio1 = { -50, 50 }, w_prio2 = { -50, 50 }, w_prio3 = { -50, 50 }, classCut = { 1, 9 },
    tries = { 0, 100 },
}
Org.MIN_HOURS = 3   -- the guild raids 3 hours at least (admin, 2026-12-15); a stored 1 or 2 is read as 3 (Org.Cfg)
Org.MAX_DATES = 60       -- single dates of one sign-up (admin, 2027-01-02; 20 before)
Org.NEAR_DATES = 20      -- of these in `d`: a client up to 0.16.1 refuses a sign-up with more; the later ones are in `d2`, `d3`
Org.LATER = { "d2", "d3" }
Org.LATER_DAYS = 52      -- days in each of the two: text of at most FUTURE_TEXT, so older clients pass it on
Org.NAME_MAX = 48
Org.RELAY_EVERY = 600       -- seconds between two relays from one officer
Org.RELAY_DAYS = 3          -- a relay carries sign-ups stored in the last 3 days
Org.RELAY_MAX = 60          -- sign-ups per relay
Org.SEEN_EVERY = 60         -- seconds between two receipts from one officer
Org.SEEN_MAX = 20           -- keys per receipt
Org.WEEK_ORIGIN = 1135742400 -- 2005-12-28 04:00 UTC, the EU reset (RaidTracker's origin), when RaidTracker is missing
Org.ROLE_KEYS = { T = "TANK", H = "HEALER", D = "DPS" }
Org.ROLE_NAMES = { T = "Tank", H = "Healer", D = "Damage" }
Org.STATE_NAMES = { W = "Want", C = "Can", B = "Backup only", N = "No" }
Org.STATE_NEXT = { W = "C", C = "B", B = "N", N = "W" }
-- A single date steps through "as the weekday" (nil) and the four states.
Org.DATE_NEXT = { W = "C", C = "B", B = "N" }
Org.RAIDS = {   -- bit, size, name (Readiness.FOREVER_RAIDS)
    { bit = 1, size = 10, name = "Barrow Deeps" },
    { bit = 2, size = 20, name = "Hyjal Summit" },
    { bit = 4, size = 40, name = "Onyxia's Lair" },
}

----------------------------------------------------------------------
-- Pure helpers (no game call): tested under lupa (addon/tests/hub_org.lua)
----------------------------------------------------------------------
local floor = math.floor

local function whole(x, lo, hi)
    return type(x) == "number" and x == x and x == floor(x) and x >= lo and x <= hi
end

-- Days since 1970-01-01 of a calendar date, and back (Howard Hinnant's algorithms).
function Org.DaysFromCivil(y, m, d)
    y = (m <= 2) and (y - 1) or y
    local era = floor(y / 400)
    local yoe = y - era * 400
    local mp = (m > 2) and (m - 3) or (m + 9)
    local doy = floor((153 * mp + 2) / 5) + d - 1
    local doe = yoe * 365 + floor(yoe / 4) - floor(yoe / 100) + doy
    return era * 146097 + doe - 719468
end

function Org.CivilFromDays(z)
    z = z + 719468
    local era = floor(z / 146097)
    local doe = z - era * 146097
    local yoe = floor((doe - floor(doe / 1460) + floor(doe / 36524) - floor(doe / 146096)) / 365)
    local y = yoe + era * 400
    local doy = doe - (365 * yoe + floor(yoe / 4) - floor(yoe / 100))
    local mp = floor((5 * doy + 2) / 153)
    local d = doy - floor((153 * mp + 2) / 5) + 1
    local m = (mp < 10) and (mp + 3) or (mp - 9)
    return (m <= 2) and (y + 1) or y, m, d
end

function Org.KeyOfDays(days)
    local y, m, d = Org.CivilFromDays(days)
    return string.format("%04d%02d%02d", y, m, d)
end

-- Days of a "YYYYMMDD" key, or nil when it is no real date.
function Org.DaysOfKey(key)
    if type(key) ~= "string" or not key:match("^%d%d%d%d%d%d%d%d$") then return nil end
    local y, m, d = tonumber(key:sub(1, 4)), tonumber(key:sub(5, 6)), tonumber(key:sub(7, 8))
    if m < 1 or m > 12 or d < 1 or d > 31 then return nil end
    local days = Org.DaysFromCivil(y, m, d)
    if Org.KeyOfDays(days) ~= key then return nil end   -- 31 February
    return days
end

local WEEKDAYS = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
function Org.WeekdayName(days) return WEEKDAYS[(days + 4) % 7 + 1] end   -- 1970-01-01 was a Thursday

-- Fields this version reads; any other plain field a later version adds is kept as it came (FUTURE_*), so a
-- sign-up passed on by an older client loses nothing (admin, 2026-12-04: the data must outlive changes).
local function alts(rec, out)   -- p and a1 to a5; an odd one is dropped
    local A = AmazingHub.OrgAlts
    if not A then return out end
    out.p = A.Priority(rec.p)
    for _, f in ipairs(A.FIELDS) do out[f] = A.Read(rec[f]) and rec[f] or nil end
    return out
end
local KNOWN = { v = true, at = true, ok = true, r = true, l = true, s = true, n = true, w = true, d = true, b = true, off = true,
    b2 = true, b3 = true,   -- b2, b3: the second and third member to raid with (admin, 2026-12-15)
    e = true,    -- e: reserve lead, for emergencies (admin 2026-12-09)
    f = true,    -- f: first signed up (first come, first served; admin 2026-12-08)
    h = true,    -- h: the hours I can raid, "FFTT" server time, one window for all days (admin, 2026-12-15)
    m = true,    -- m: "C" competitive, "R" relaxed, "CR" either (admin, 2026-12-16); missing: did not say
    p = true, a1 = true, a2 = true, a3 = true, a4 = true, a5 = true,   -- the player's characters (admin, 2026-12-26; OrgAlts.lua)
    x = true,    -- x: the officer who changed or removed this sign-up (admin, 2026-12-16; OrgFix.lua)
    d2 = true, d3 = true,   -- the dates after the first 20 (admin, 2027-01-02; Org.SplitDates)
    web = true } -- web: saved on the guild website (admin, 2026-12-25; OrgInbox.lua)
Org.FUTURE_MAX, Org.FUTURE_TEXT = 8, 60
local function keepFuture(rec, out)
    local n = 0
    for k, x in pairs(rec) do
        if not KNOWN[k] and type(k) == "string" and #k <= 16 and n < Org.FUTURE_MAX then
            local t = type(x)
            if t == "number" or t == "boolean" or (t == "string" and #x <= Org.FUTURE_TEXT and not x:find("[%c|]")) then
                out[k] = x
                n = n + 1
            end
        end
    end
    return out
end

-- The hours of a sign-up's `h` ("FFTT": from FF to TT o'clock server time; TT at or before FF is the next day):
-- from (0-23) and length (1-23 hours), or nil when there is none or it is odd.
function Org.HoursOf(h)
    if type(h) ~= "string" or not h:match("^%d%d%d%d$") then return nil end
    local from, to = tonumber(h:sub(1, 2)), tonumber(h:sub(3, 4))
    if from > 23 or to > 23 or from == to then return nil end
    return from, (to - from) % 24
end
-- The hours in the order of a raid's day: from 10:00 to 09:00 (admin, 2026-12-15). The start hour says which day it
-- is: one before DAY_START is the night after that day's evening.
Org.DAY_START = 10
function Org.DayHours()
    local out = {}
    for i = 0, 23 do out[i + 1] = (Org.DAY_START + i) % 24 end
    return out
end
function Org.HoursKey(from, to) return string.format("%02d%02d", from % 24, to % 24) end

-- Single dates as a sign-up carries them (admin, 2027-01-02): the nearest NEAR_DATES in `d`, the later ones as text in `d2`
-- and `d3`: the first day's key, then a letter a day, "-" for a day without one: "20270210W--N". The form has all in one table.
function Org.SplitDates(all)
    local days, near, later = {}, nil, {}
    for k in pairs(all or {}) do days[#days + 1] = Org.DaysOfKey(k) end
    table.sort(days)
    for i, day in ipairs(days) do
        local key = Org.KeyOfDays(day)
        if i <= Org.NEAR_DATES then
            near = near or {}
            near[key] = all[key]
        else
            local last = later[#later]
            if not last or day - last.from >= Org.LATER_DAYS then
                last = { from = day, text = key }
                later[#later + 1] = last
            end
            last.text = last.text .. ("-"):rep(day - last.from - (#last.text - 8)) .. all[key]
        end
    end
    return near, later[1] and later[1].text, later[2] and later[2].text
end
local function laterText(t)   -- checked: the text and its first day
    local from = type(t) == "string" and #t <= 8 + Org.LATER_DAYS and t:match("^%d+[WCBN%-]+$") and Org.DaysOfKey(t:sub(1, 8))
    if from then return t, from end
end
-- The answer `d2` or `d3` has for a date, or nil.
local function laterOn(rec, key)
    if not rec.d2 and not rec.d3 then return nil end
    local day = Org.DaysOfKey(key)
    for _, f in ipairs(Org.LATER) do
        local t, from = laterText(rec[f])
        if t and day and day >= from then
            local s = t:sub(9 + day - from, 9 + day - from)
            if s ~= "" and s ~= "-" then return s end
        end
    end
end
-- All single dates of a sign-up in one new table, or nil.
function Org.Dates(rec)
    local out = {}
    for _, f in ipairs(Org.LATER) do
        local t, from = laterText(rec[f])
        for i = 9, t and #t or 0 do
            if t:sub(i, i) ~= "-" then out[Org.KeyOfDays(from + i - 9)] = t:sub(i, i) end
        end
    end
    for k, v in pairs(rec.d or {}) do out[k] = v end
    return next(out) and out or nil
end

-- A sign-up as it may travel, or nil and why. Returns a clean copy: the known fields checked, later ones kept.
-- A record of a later version (v > 1) is read by its version-1 fields.
function Org.Validate(rec)
    if type(rec) ~= "table" or not whole(rec.v, 1, 99) then return nil, "version" end
    if not whole(rec.at, 1500000000, 4000000000) then return nil, "time" end
    local function name(x)   -- an odd further name is dropped, the sign-up stays
        return type(x) == "string" and #x >= 2 and #x <= Org.NAME_MAX and not x:find("[%c|]") and x or nil
    end
    if rec.off == true then return keepFuture(rec, alts(rec, { v = rec.v, at = rec.at, off = true, x = name(rec.x),
        web = rec.web == true or nil })) end
    if rec.off ~= nil then return nil, "withdrawn" end
    local ok = rec.ok
    if ok == nil then ok = rec.at end
    if not whole(ok, 1500000000, 4000000000) then return nil, "confirmed" end
    local r = rec.r
    if type(r) ~= "string" or #r < 1 or #r > 3 or not r:match("^[THD]+$") then return nil, "roles" end
    for i = 1, #r do
        if r:find(r:sub(i, i), i + 1, true) then return nil, "roles" end
    end
    -- A tank or healer alone is fine since 2026-12-15 (admin; decision 2 asked for a second role): the form warns.
    if rec.l ~= nil and rec.l ~= true then return nil, "lead" end
    if not whole(rec.s, 1, 7) then return nil, "raids" end
    if not whole(rec.n, 1, 7) then return nil, "nights" end
    if type(rec.w) ~= "string" or not rec.w:match("^[WCBN][WCBN][WCBN][WCBN][WCBN][WCBN][WCBN]$") then
        return nil, "week"
    end
    local d
    if rec.d ~= nil then
        if type(rec.d) ~= "table" then return nil, "dates" end
        d = {}
        local count = 0
        for k, v in pairs(rec.d) do
            count = count + 1
            if count > Org.NEAR_DATES or not Org.DaysOfKey(k) or type(v) ~= "string"
                or not v:match("^[WCBN]$") then
                return nil, "dates"
            end
            d[k] = v
        end
        if count == 0 then d = nil end
    end
    local b = rec.b
    if b ~= nil then
        if type(b) ~= "string" or #b < 2 or #b > Org.NAME_MAX or b:find("[%c|]") then return nil, "buddy" end
    end
    local f = whole(rec.f, 1500000000, rec.at) and rec.f or nil   -- an odd one is dropped: `at` counts instead
    local e = rec.e == true and not rec.l or nil
    local h = Org.HoursOf(rec.h) and rec.h or nil   -- odd hours are dropped: the guild's time counts instead
    return keepFuture(rec, alts(rec, { v = rec.v, at = rec.at, ok = ok, r = r, l = rec.l, e = e, s = rec.s, n = rec.n, w = rec.w, d = d, b = b,
        d2 = laterText(rec.d2) and rec.d2 or nil, d3 = laterText(rec.d3) and rec.d3 or nil,
        b2 = name(rec.b2), b3 = name(rec.b3), f = f, h = h, x = name(rec.x), web = rec.web == true or nil,
        m = Org.STYLES[rec.m] and rec.m or nil }))
end

-- How a player likes to raid: the one style they named ("C" or "R"), or nil for either, both or nothing said.
Org.STYLES = { C = "competitive", R = "relaxed", CR = "competitive or relaxed" }
function Org.StyleOf(rec)
    local m = type(rec) == "table" and rec.m
    return (m == "C" or m == "R") and m or nil
end

-- The members a sign-up would like to raid with: a list of at most 3 names.
Org.BUDDY_FIELDS = { "b", "b2", "b3" }
function Org.Buddies(rec)
    local out = {}
    for _, f in ipairs(Org.BUDDY_FIELDS) do
        if type(rec) == "table" and type(rec[f]) == "string" and rec[f] ~= "" then out[#out + 1] = rec[f] end
    end
    return out
end

-- The dates from `todayDays` on: past ones are dropped (organisation-instructions 8 A).
function Org.DropPast(d, todayDays)
    if type(d) ~= "table" then return nil end
    local out, any = {}, false
    for k, v in pairs(d) do
        local days = Org.DaysOfKey(k)
        if days and days >= todayDays then out[k] = v; any = true end
    end
    return any and out or nil
end

-- The state of one night: the single date wins over the weekday (decision 5). `i` = 1..7 from the reset day.
function Org.StateOn(rec, i, dateKey)
    if type(rec) ~= "table" or rec.off or type(rec.w) ~= "string" then return "N" end
    local o = rec.d and rec.d[dateKey] or laterOn(rec, dateKey)
    if o then return o end
    return rec.w:sub(i, i)
end

-- How many nights of a week (seven date keys from the reset day) are on want or can.
function Org.GoodNights(rec, keys)
    local n = 0
    for i = 1, 7 do
        local s = Org.StateOn(rec, i, keys[i])
        if s == "W" or s == "C" then n = n + 1 end
    end
    return n
end

-- The form's steps. A role clicked joins the end of the order, clicked again leaves it.
function Org.ToggleRole(r, letter)
    r = r or ""
    local at = r:find(letter, 1, true)
    if at then return r:sub(1, at - 1) .. r:sub(at + 1) end
    if #r >= 3 then return r end
    return r .. letter
end

-- One weekday steps want → can → backup only → no → want.
function Org.StepDay(w, i)
    local s = w:sub(i, i)
    return w:sub(1, i - 1) .. (Org.STATE_NEXT[s] or "W") .. w:sub(i + 1)
end

-- A single date steps "as the weekday" → want → can → backup only → no → "as the weekday". Returns a new table
-- (nil when empty) and false when the date could not be added (MAX_DATES reached).
function Org.StepDate(d, key)
    local out, count = {}, 0
    for k, v in pairs(d or {}) do out[k] = v; count = count + 1 end
    local cur = out[key]
    if cur == nil then
        if count >= Org.MAX_DATES then return d, false end
        out[key] = "W"
    elseif cur == "N" then
        out[key] = nil
    else
        out[key] = Org.DATE_NEXT[cur]
    end
    return next(out) and out or nil, true
end

-- Does `rec` (from `src`) replace the entry held? The newest wins; a relay never replaces an own one of the
-- same time, and an own one of the same time replaces a relay (it came from the member themself).
function Org.Newer(held, rec, src)
    if type(held) ~= "table" or type(held.rec) ~= "table" then return true end
    if rec.at > held.rec.at then return true end
    return rec.at == held.rec.at and src == "own" and held.src ~= "own"
end

-- No longer counted: not confirmed for staleDays, or the character not seen for seenDays.
function Org.IsStale(rec, now, seenAt, cfg)
    cfg = cfg or Org.DEFAULTS
    if type(rec) ~= "table" or rec.off then return true end
    if now - (rec.ok or rec.at) > cfg.staleDays * 86400 then return true end
    if seenAt and now - seenAt > cfg.seenDays * 86400 then return true end
    return false
end

----------------------------------------------------------------------
-- Game side
----------------------------------------------------------------------
local function compat() return AmazingHub.Compat or {} end

local function serverNow()
    return type(GetServerTime) == "function" and GetServerTime() or time()
end

local function realmOffset()
    local C = compat()
    if C.RealmOffset then
        local ok, off = pcall(C.RealmOffset)
        if ok and type(off) == "number" then return off end
    end
    return 0
end

-- The settings in force: the officers' published values (cfg, O3) over the defaults.
function Org.Cfg()
    local db = Org.DB()
    local doc = db and db.cfgDoc
    local out = {}
    for k, v in pairs(Org.DEFAULTS) do out[k] = v end
    if type(doc) == "table" and type(doc.v) == "table" then
        for k, v in pairs(doc.v) do if Org.DEFAULTS[k] ~= nil then out[k] = v end end
    end
    -- The guild raids 3 hours (admin, 2026-12-15: "we are raiding for 3 hours"): settings an older pack stored
    -- with 2 read as 3 here, everywhere the time is shown (20:00 to 23:00).
    if type(out.hours) == "number" and out.hours < Org.MIN_HOURS then out.hours = Org.MIN_HOURS end
    return out
end

local restoredFor = setmetatable({}, { __mode = "k" })
-- Guest mode (Features/Roster/Guest.lua, loaded later): the table when this player is a guest of another guild, else nil.
-- The functions below ask it by name (cleanup C4b, Roster; Guest.lua wrapped them before).
local function guest()
    local G = AmazingHub.Guest
    if G and G.Is and G.Is() then return G end
    return nil
end

-- The pack's part of the per-guild saved data, made on first use (AmazingHub.db exists only after the guild
-- was resolved).
function Org.DB()
    if guest() then return guest().DB() end
    local db = AmazingHub.db
    if type(db) ~= "table" then return nil end
    local o = db.org
    if type(o) ~= "table" then
        o = {}
        db.org = o
    end
    o.v = o.v or Org.DATA_VERSION   -- the layout of db.org; Org.Migrate moves an older one forward
    o.mine = o.mine or {}           -- [characterKey] = this account's own sign-up of that character
    o.signups = o.signups or {}     -- [memberKey] = { rec, src = "own"|"relay", by, got }
    o.receipts = o.receipts or {}   -- [characterKey] = { at, by, t }: an officer stored this sign-up
    if not restoredFor[o] then   -- once a session per table (not saved in the file)
        restoredFor[o] = true
        pcall(Org.Migrate, o)
        pcall(Org.Restore, o)
    end
    if AmazingHub.Guest and AmazingHub.Guest.CarryOver then o = AmazingHub.Guest.CarryOver(o) end
    return o
end

Org.DATA_VERSION = 1

-- An older layout of db.org, moved forward (nothing to move yet: version 1 is the first).
function Org.Migrate(o)
    if type(o) ~= "table" then return end
    if (o.v or 1) < Org.DATA_VERSION then o.v = Org.DATA_VERSION end
end

-- The account's own sign-ups, also kept outside the guild's data (AmazingHubDB.orgMine[<guild's db key>]), so a
-- reset of the guild's data (/amazing reset) or a broken file does not lose them. Restored where missing.
local function guildDbKey()
    if type(AmazingHubDB) ~= "table" or type(AmazingHub.db) ~= "table" then return nil end
    for k, v in pairs(AmazingHubDB) do
        if v == AmazingHub.db and type(k) == "string" then return k end
    end
end
function Org.Mirror(key, rec)
    local g = guildDbKey()
    if not g or type(key) ~= "string" then return false end
    AmazingHubDB.orgMine = type(AmazingHubDB.orgMine) == "table" and AmazingHubDB.orgMine or {}
    local m = AmazingHubDB.orgMine
    m[g] = type(m[g]) == "table" and m[g] or {}
    m[g][key] = rec
    return true
end
function Org.Restore(o)
    local g = guildDbKey()
    local m = g and type(AmazingHubDB.orgMine) == "table" and AmazingHubDB.orgMine[g]
    if type(m) ~= "table" then return 0 end
    local n = 0
    for key, rec in pairs(m) do
        local held = o.mine[key]
        if type(rec) == "table" and Org.Validate(rec) and (type(held) ~= "table" or (held.at or 0) < (rec.at or 0)) then
            o.mine[key] = rec
            n = n + 1
        end
    end
    return n
end

function Org.Today()
    return floor((serverNow() + realmOffset()) / 86400)
end

function Org.DateKey(utc)
    return Org.KeyOfDays(floor((utc + realmOffset()) / 86400))
end

-- "21:04" on the server's clock.
function Org.ServerClock(utc)
    local t = (utc or serverNow()) + realmOffset()
    local rest = t - floor(t / 86400) * 86400
    return string.format("%02d:%02d", floor(rest / 3600), floor((rest % 3600) / 60))
end

function Org.WeekNum(utc)
    local RT = AmazingHub.RaidTracker
    if RT and RT.GetWeekNum then
        local ok, n = pcall(RT.GetWeekNum, RT, utc)
        if ok and type(n) == "number" then return n end
    end
    return floor((utc - Org.WEEK_ORIGIN) / 604800)
end

function Org.WeekStart(n)
    local RT = AmazingHub.RaidTracker
    if RT and RT.WeekStart then
        local ok, t = pcall(RT.WeekStart, RT, n)
        if ok and type(t) == "number" then return t end
    end
    return Org.WEEK_ORIGIN + n * 604800
end

-- The server-calendar day of a raid week's first day (the reset day). The reset is early in the morning
-- UTC; half a day later is safely the same date on the server's clock.
function Org.WeekFirstDay(n)
    return floor((Org.WeekStart(n) + 43200 + realmOffset()) / 86400)
end

function Org.WeekKeys(n)
    local first, keys = Org.WeekFirstDay(n), {}
    for i = 1, 7 do keys[i] = Org.KeyOfDays(first + i - 1) end
    return keys, first
end

function Org.MyKey()
    local C = compat()
    local name = C.PlayerName and C.PlayerName()   -- with the surname on Forever, never UnitName
    if not name then return nil end
    return AmazingHub:GetPlayerKey(name, type(GetRealmName) == "function" and GetRealmName() or nil)
end

function Org.MyLevel()
    return type(UnitLevel) == "function" and UnitLevel("player") or 0
end

local function shortName(sender)
    return type(sender) == "string" and (sender:match("^([^-]+)") or sender) or "?"
end

-- The guild roster by key: level and class (GetGuildRosterInfo 4 and 11), read at most every 30 s.
local rosterCache, rosterAt = nil, -1000
function Org.Roster()
    local now = type(GetTime) == "function" and GetTime() or 0
    if rosterCache and now - rosterAt < 30 then return rosterCache end
    if type(GetNumGuildMembers) ~= "function" or not AmazingHub.WholeRoster or not AmazingHub:WholeRoster() then
        return rosterCache or {}
    end
    local out = {}
    local GM, nowS = AmazingHub.GuildManager, serverNow()
    for i = 1, GetNumGuildMembers() or 0 do
        local full, _, rankIndex, level, _, _, _, _, online, _, classFile = GetGuildRosterInfo(i)
        if type(full) == "string" then
            -- last seen: now when online, else the game's last login (GuildManager:GetDaysOffline, our patch)
            local seen = online and nowS or nil
            if not online and GM and GM.GetDaysOffline then
                local ok, d = pcall(GM.GetDaysOffline, GM, i)
                if ok and type(d) == "number" and d == d then seen = nowS - floor(d * 86400) end
            end
            out[AmazingHub:KeyOfRosterName(full)] = { level = level, class = classFile, online = online, name = full,
                rank = rankIndex, seen = seen }
        end
    end
    rosterCache, rosterAt = out, now
    return out
end

-- A guild member's roster name ("First Surname") for what a player typed, ignoring case; nil if none.
function Org.FindMember(text)
    if guest() then return guest().FindMember(text) end
    if type(text) ~= "string" then return nil end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil end
    local want = text:lower()
    for _, m in pairs(Org.Roster()) do
        local short = m.name and (m.name:match("^([^-]+)") or m.name)
        if short and short:lower() == want then return short end
    end
    return nil
end

----------------------------------------------------------------------
-- Own sign-up: save, confirm, withdraw
----------------------------------------------------------------------
function Org.Mine()
    local db, key = Org.DB(), Org.MyKey()
    if not db or not key then return nil, key end
    return db.mine[key], key
end

local pendingSeen, seenQueued = {}, false

-- Store a sign-up that came from `src` ("own" = the member's own broadcast, "relay" = an officer passed it on).
-- Returns true when it was new to this client.
function Org.Store(key, rec, src, by)
    local db = Org.DB()
    if not db or type(key) ~= "string" then return false end
    local clean = Org.Validate(rec)
    if not clean then return false end
    local held = db.signups[key]
    if not Org.Newer(held, clean, src) then return false end
    local fresh = not (held and held.rec and held.rec.at == clean.at)
    db.signups[key] = { rec = clean, src = src, by = by, got = serverNow() }
    if fresh and not db.mine[key] and AmazingHub.IsOfficer and AmazingHub:IsOfficer() then
        pendingSeen[key] = clean.at
        Org.QueueSeen()
    end
    if Org.OnChanged then pcall(Org.OnChanged) end
    return fresh
end

-- Did this sign-up not come from the player's own Save in the game: an officer changed it (x), or it was saved on the
-- website (web)? The player's hub then takes it over from an officer's relay (OrgFix.lua), and says so.
function Org.FromElsewhere(rec) return type(rec) == "table" and (rec.x or rec.web) and true or false end

-- When a sign-up was first made: kept through changes and "still right", new after a withdrawal. Sign-ups made
-- before this was recorded count from their last save.
function Org.SignedAt(rec) return rec and not rec.off and (rec.f or rec.at) or nil end

-- Now, or just after `old` when that is later: an officer's change may be dated a moment ahead, and the newest counts.
function Org.After(old) return math.max(serverNow(), type(old) == "table" and (old.at or 0) + 1 or 0) end

-- The sign-up of `key` at `now` from what the form hands over, in place of `old`. Returns the record, or nil and a
-- sentence for the player. Org.Save and an officer's change (OrgFix.lua) both make it here.
function Org.Build(fields, key, old, now)
    local d, d2, d3 = Org.SplitDates(Org.DropPast(fields.d, Org.Today()))
    local rec = {
        v = Org.VERSION, at = now, ok = now, r = fields.r, l = fields.l and true or nil,
        e = fields.e and not fields.l or nil, s = fields.s, n = fields.n,
        w = fields.w, d = d, d2 = d2, d3 = d3,
        h = Org.HoursOf(fields.h) and fields.h or nil, m = fields.m, p = fields.p,
        f = math.min(Org.SignedAt(old) or now, now),
    }
    if type(rec.r) ~= "string" or rec.r == "" then return nil, "Pick at least one role." end
    if not rec.s or rec.s < 1 then return nil, "Tick at least one raid." end
    local seen, at = {}, 0   -- each name once, without gaps; the own name counts for nothing
    for _, typed in ipairs(Org.Buddies(fields)) do
        if typed:find("%S") then
            local found = Org.FindMember(typed)
            if not found then return nil, "\"" .. typed .. "\" is not on the guild's member list." end
            if not seen[found] and found ~= shortName(key) then
                seen[found], at = true, at + 1
                rec[Org.BUDDY_FIELDS[at]] = found
            end
        end
    end
    local clean, why = Org.Validate(rec)
    if not clean then return nil, "This sign-up cannot be saved (" .. tostring(why) .. ")." end
    return clean
end

-- What the screen hands over; returns the saved record, or nil and a sentence for the player.
function Org.Save(fields)
    local db, key = Org.DB(), Org.MyKey()
    if not db or not key then return nil, "The guild's data is not loaded yet. Try again in a moment." end
    local cfg = Org.Cfg()
    local level = Org.MyLevel()
    if level < cfg.minLevel then
        return nil, string.format("Sign-up opens at level %d. You are level %d.", cfg.minLevel, level)
    end
    local old = db.mine[key]
    local clean, why = Org.Build(fields, key, old, Org.FromElsewhere(old) and Org.After(old) or serverNow())
    if not clean then return nil, why end
    if AmazingHub.OrgAlts and not guest() then clean = AmazingHub.OrgAlts.Put(clean, key, fields.others) end
    db.mine[key] = clean
    pcall(Org.Mirror, key, clean)
    Org.Store(key, clean, "own", shortName(key))
    if AmazingHub.IsOfficer and AmazingHub:IsOfficer() then
        db.receipts[key] = { at = clean.at, by = "you", t = serverNow() }
    end
    Org.Spread(clean)
    if guest() then guest().Stamped(clean) end
    return clean
end

-- This character's changed sign-up into the hub's own roles, and out with the member data.
function Org.Spread(clean)
    -- The hub's own "my roles" (roster's Roles column, group finder) follow the sign-up (ORG_AUDIT item 6).
    if AmazingHub.SetMyRoles and clean.r then
        local roles = {}
        for i = 1, #clean.r do roles[Org.ROLE_KEYS[clean.r:sub(i, i)]] = true end
        pcall(AmazingHub.SetMyRoles, AmazingHub, roles)   -- also broadcasts the member data
    elseif AmazingHub.CommSystem and AmazingHub.CommSystem.BroadcastMyData then
        pcall(AmazingHub.CommSystem.BroadcastMyData, AmazingHub.CommSystem, true)
    end
end

function Org.StillRight()
    local mine = Org.Mine()
    if not mine or mine.off then return nil end
    local fields = {}
    for k, v in pairs(mine) do fields[k] = v end
    return Org.Save(fields)
end

function Org.Withdraw()
    local db, key = Org.DB(), Org.MyKey()
    if not db or not key or not db.mine[key] then return nil end
    -- A field left out never clears a receiver's copy, so a withdrawal is a record of its own (ORG_AUDIT item 2).
    local rec = { v = Org.VERSION, at = Org.FromElsewhere(db.mine[key]) and Org.After(db.mine[key]) or serverNow(), off = true }
    if AmazingHub.OrgAlts then AmazingHub.OrgAlts.Off(rec) end   -- all characters of the player
    db.mine[key] = rec
    pcall(Org.Mirror, key, rec)
    Org.Store(key, rec, "own", shortName(key))
    if AmazingHub.CommSystem and AmazingHub.CommSystem.BroadcastMyData then
        pcall(AmazingHub.CommSystem.BroadcastMyData, AmazingHub.CommSystem, true)
    end
    if guest() then guest().Stamped(rec) end
    return rec
end

-- What this character adds to its member data: its own sign-up, past dates dropped; nil when it has none.
function Org.Outgoing()
    if guest() then return nil end
    local mine = Org.Mine()
    if type(mine) ~= "table" then return nil end
    local out = {}
    for k, v in pairs(mine) do out[k] = v end
    if out.d then out.d = Org.DropPast(out.d, Org.Today()) end
    return out
end

-- "Saved. Received by Kiwi, 21:04 server time." and the like, for the own sign-up.
function Org.StatusLine()
    if guest() then return guest().StatusLine() end
    local mine, key = Org.Mine()
    if not mine then return "Not signed up yet." end
    local day = Org.FromElsewhere(mine) and Org.DateKey(mine.at)
    local when = day and string.format("%s.%s.", day:sub(7, 8), day:sub(5, 6))
    if mine.x and mine.off then
        return string.format("Officer %s removed your sign-up on %s Go through the steps to sign up again.", mine.x, when)
    elseif mine.x then
        return string.format("Officer %s changed your sign-up on %s If something is wrong, change it.", mine.x, when)
    elseif mine.web and mine.off then
        return string.format("Withdrawn on the website on %s Go through the steps to sign up again.", when)
    elseif mine.web then
        return string.format("Changed on the website on %s The newest counts: change it here or there.", when)
    end
    if mine.off then return "Withdrawn. Officers will not plan you until you sign up again." end
    local r = Org.DB().receipts[key]
    -- the player's other characters were saved in the same moment and name this one
    for _, other in ipairs(AmazingHub.OrgAlts and AmazingHub.OrgAlts.Group(key) or {}) do
        local o = Org.DB().receipts[other]
        if not (r and r.at == mine.at) and o and o.at == mine.at then r = o end
    end
    if r and r.at == mine.at then
        if r.by == "you" then return "Saved. You are an officer: your sign-up is in your own list." end
        return string.format("Saved. Received by %s, %s server time.", r.by, Org.ServerClock(r.t))
    end
    return "Saved. Not received by an officer yet: it is passed on when you and an officer are online together."
end

----------------------------------------------------------------------
-- Receiving: member data, relays, receipts
----------------------------------------------------------------------
-- A sign-up arriving with `sender`'s member data. `level` is the broadcast's own, used while the roster loads.
function Org.ReceiveOwn(key, rec, level)
    if type(rec) ~= "table" then return false end
    if rec.off ~= true then
        local m = Org.Roster()[key]
        local lv = (m and m.level) or level
        if type(lv) ~= "number" or lv < Org.Cfg().minLevel then return false end
    end
    if AmazingHub.OrgFix then AmazingHub.OrgFix.Heard(key, rec) end   -- they missed an officer's change
    return Org.Store(key, rec, "own", shortName(key))
end

local function publish(action, data, priority)
    local SS = AmazingHub.SyncService
    if SS and SS.Publish then
        local ok, id = pcall(SS.Publish, SS, "org", action, data, { priority = priority or "BULK" })
        return ok and id
    end
end

local function onRelay(env, sender)
    if AmazingHub.OrgFix then AmazingHub.OrgFix.Take(env, sender) end   -- an officer changed one of my own
    if not (AmazingHub.IsOfficer and AmazingHub:IsOfficer()) then return end   -- members wait for O3
    local list = type(env.data) == "table" and env.data.l
    if type(list) ~= "table" then return end
    local by = shortName(sender)
    for i = 1, math.min(#list, Org.RELAY_MAX) do
        local e = list[i]
        if type(e) == "table" and type(e.k) == "string" then
            local key = AmazingHub:LocalMemberKey(e.k)
            local rec = e.r
            if type(rec) == "table" and rec.off ~= true then
                local m = Org.Roster()[key]
                if m and type(m.level) == "number" and m.level < Org.Cfg().minLevel then rec = nil end
            end
            if rec then Org.Store(key, rec, "relay", by) end
        end
    end
end

local function onSeen(env, sender)
    local list = type(env.data) == "table" and env.data.l
    local db = Org.DB()
    if type(list) ~= "table" or not db then return end
    local changed = false
    for i = 1, math.min(#list, Org.SEEN_MAX) do
        local e = list[i]
        if type(e) == "table" and type(e.k) == "string" and type(e.a) == "number" then
            local key = AmazingHub:LocalMemberKey(e.k)
            local mine = db.mine[key]
            if mine and mine.at == e.a then
                db.receipts[key] = { at = e.a, by = shortName(sender), t = serverNow() }
                changed = true
            end
        end
    end
    if changed and Org.OnChanged then pcall(Org.OnChanged) end
end

----------------------------------------------------------------------
-- Officers' documents (O3): the settings (cfg) and the approved leads (leads). A document is
-- { rev, at, by, v }: the higher revision wins, then the later time, then the name, so two officers who changed
-- the same thing while apart still end with one answer on every client (ORG_AUDIT item 4, NextRevision).
----------------------------------------------------------------------
Org.LEADS_MAX = 200
Org.WANT_GAP = 300        -- a client asks for the same thing at most every 5 minutes
Org.ANSWER_GAP = 60       -- an officer answers the same thing at most once a minute
Org.WANT_MAX = 6          -- things asked for in one message
Org.KINDS = { cfg = true, leads = true, guests = true, stats = true, su = true }   -- and "p<week>", a published plan (OrgPlan.lua), "n<week>", its raids' records (OrgRecord.lua)
Org.DAYS = { "Wed", "Thu", "Fri", "Sat", "Sun", "Mon", "Tue" }   -- the raid week from the reset day
-- Filled by OrgPlan.lua: digest parts and checks, answerers for "p<week>", handlers for more actions, and what
-- an officer does after answering a request for data.
Org.DocKinds = {}         -- [kind] = validate(v): one more officers' document, kept as `<kind>Doc` (LootLead.lua)
Org.DigestParts, Org.DigestChecks, Org.Answerers, Org.Handlers, Org.AfterAnswer = {}, {}, {}, {}, {}

function Org.ValidKind(kind)
    return type(kind) == "string" and (Org.KINDS[kind] or kind:match("^[pn]%d+$") ~= nil) or false
end

function Org.DocNewer(held, doc)
    if type(doc) ~= "table" or not whole(doc.rev, 1, 1e9) or not whole(doc.at, 1500000000, 4000000000) then return false end
    if type(held) ~= "table" then return true end
    if doc.rev ~= held.rev then return doc.rev > held.rev end
    if doc.at ~= held.at then return doc.at > held.at end
    return tostring(doc.by) > tostring(held.by)
end

-- A cfg as it may travel: known keys in range, switches as booleans, seats that fit their raid.
function Org.ValidateCfg(v)
    if type(v) ~= "table" then return nil, "settings" end
    local out = {}
    for k, def in pairs(Org.DEFAULTS) do
        local x = v[k]
        if x ~= nil then
            if type(def) == "boolean" then
                if type(x) ~= "boolean" then return nil, k end
            else
                local range = Org.CFG_RANGE[k]
                if not range or not whole(x, range[1], range[2]) then return nil, k end
            end
            out[k] = x
        end
    end
    local function get(k) if out[k] ~= nil then return out[k] end return Org.DEFAULTS[k] end
    for _, size in ipairs({ 10, 20, 40 }) do
        local tmin, tmax, heal = get("t" .. size .. "min"), get("t" .. size .. "max"), get("h" .. size)
        if tmin > tmax then return nil, "tanks " .. size end
        if tmax + heal > size then return nil, "seats " .. size end
    end
    if get("seatLevel") < get("minLevel") then return nil, "levels" end
    return out
end

function Org.ValidateLeads(v)
    if type(v) ~= "table" then return nil end
    local out, n = {}, 0
    for k, on in pairs(v) do
        n = n + 1
        if n > Org.LEADS_MAX or type(k) ~= "string" or #k > 80 or k:find("%c") or on ~= true then return nil end
        out[k] = true
    end
    return out
end

local function myShort() return shortName(Org.MyKey()) end
local function isOfficer() return AmazingHub.IsOfficer and AmazingHub:IsOfficer() or false end
local function officerSender(sender)
    return AmazingHub.IsOfficerByName and AmazingHub:IsOfficerByName(sender) or false
end

local heard = {}          -- [kind] = server time another officer last sent it (an answer pending stands down)
local heardWant = {}      -- [kind] = server time somebody last asked for it
local lastWant = {}       -- [kind] = when this client last asked
local pendingWant, wantQueued = {}, false
local pendingAnswer, answeredAt = {}, {}

local function leadsDoc()
    local db = Org.DB()
    local doc = db and db.leadsDoc
    return (type(doc) == "table" and type(doc.v) == "table") and doc.v or {}
end
-- { [key] = true }: every character of an approved player (OrgAlts.lua).
function Org.Leads()
    local A = AmazingHub.OrgAlts
    return A and A.Spread(leadsDoc(), A.Links()) or leadsDoc()
end

-- The guests the officers accepted (players outside the guild, Guest.lua): { [key] = true }, checked as leads are.
function Org.Guests()
    local db = Org.DB()
    local doc = db and db.guestsDoc
    return (type(doc) == "table" and type(doc.v) == "table") and doc.v or {}
end

local function writeDoc(kind, v)
    return Org.WriteDoc(kind, v)
end
-- Officers: a new revision of an officers' document (cfg, leads, stats), kept and sent.
function Org.WriteDoc(kind, v)
    local db = Org.DB()
    if not db then return nil end
    local field = kind .. "Doc"
    local held = db[field]
    local doc = { rev = ((type(held) == "table" and held.rev) or 0) + 1, at = serverNow(), by = myShort(), v = v }
    db[field] = doc
    heard[kind] = serverNow()
    publish(kind, doc, "NORMAL")
    if Org.OnChanged then pcall(Org.OnChanged) end
    return doc
end

-- Officers: change the settings. Returns the document, or nil and a sentence.
function Org.SetCfg(values)
    if not isOfficer() then return nil, "Only officers can change the settings." end
    local clean, why = Org.ValidateCfg(values)
    if not clean then return nil, "Not saved: check \"" .. tostring(why) .. "\"." end
    if type(clean.hours) == "number" and clean.hours < Org.MIN_HOURS then clean.hours = Org.MIN_HOURS end   -- see Org.Cfg
    return writeDoc("cfg", clean)
end

-- Officers: approve a raider's offer to lead, or take it back.
function Org.SetLead(key, on)
    if not isOfficer() then return nil, "Only officers can approve leads." end
    if type(key) ~= "string" then return nil end
    local list = {}
    for k in pairs(leadsDoc()) do list[k] = true end
    list[key] = on and true or nil
    if not on and AmazingHub.OrgAlts then for _, k in ipairs(AmazingHub.OrgAlts.Group(key)) do list[k] = nil end end
    return writeDoc("leads", list)
end

-- Officers: accept a guest, or take it back (they are "waiting" again).
function Org.SetGuest(key, on)
    if not isOfficer() then return nil, "Only officers can accept guests." end
    if type(key) ~= "string" then return nil end
    local list, n = {}, 0
    for k in pairs(Org.Guests()) do list[k] = true; n = n + 1 end
    if on and n >= Org.LEADS_MAX then return nil, "The guest list is full: remove someone first." end
    list[key] = on and true or nil
    local doc, why = writeDoc("guests", list)
    if doc and AmazingHub.Guest and AmazingHub.Guest.Push then AmazingHub.Guest.Push(key) end
    return doc, why
end

local function onDoc(kind, env, sender)
    if not officerSender(sender) then return end   -- only officers write cfg, leads, stats (also SyncService's check)
    local doc, db = env.data, Org.DB()
    if type(doc) ~= "table" or not db then return end
    heard[kind] = serverNow()
    local v
    if kind == "cfg" then
        v = Org.ValidateCfg(doc.v)
    elseif kind == "stats" then
        v = Org.ValidateStats and Org.ValidateStats(doc.v)   -- OrgNight.lua
    elseif Org.DocKinds[kind] then
        v = Org.DocKinds[kind](doc.v)
    else
        local raw = Org.ValidateLeads(doc.v)
        if raw then
            v = {}
            for k in pairs(raw) do v[AmazingHub:LocalMemberKey(k)] = true end
        end
    end
    if not v then return end
    local field = kind .. "Doc"
    if Org.DocNewer(db[field], doc) then
        db[field] = { rev = doc.rev, at = doc.at, by = type(doc.by) == "string" and doc.by:sub(1, 48) or shortName(sender), v = v }
        if Org.OnChanged then pcall(Org.OnChanged) end
        -- Settings that still say 2 hours (or none): an officer's client of this version writes 3 for the guild,
        -- so clients of 0.10.0 show 3 hours too (Org.HoursToThree, once per character).
        if kind == "cfg" and not db.hours3 and (v.hours == nil or v.hours < Org.MIN_HOURS) and isOfficer()
            and compat().After and Org.HoursToThree then
            compat().After(15 + math.random() * 15, function() AmazingHub:SafeCall(Org.HoursToThree) end)
        end
    end
end

-- The sign-ups held, as a count and an order-free checksum of key and time.
local function hash(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 2147483647 end
    return h
end
function Org.SignupSum()
    local db = Org.DB()
    local n, h = 0, 0
    for key, e in pairs(db and db.signups or {}) do
        if type(e) == "table" and type(e.rec) == "table" then
            n = n + 1
            h = (h + hash(key .. ":" .. tostring(e.rec.at))) % 2147483647
        end
    end
    return n, h
end

local function rev(kind)
    local db = Org.DB()
    local doc = db and db[kind .. "Doc"]
    return type(doc) == "table" and doc.rev or 0
end

-- Officers: what they hold, small (section 8 F). Plans and counts join in O4 and O5.
function Org.Digest()
    local n, h = Org.SignupSum()
    local d = { cfg = rev("cfg"), leads = rev("leads"), guests = rev("guests"), stats = rev("stats"), su = { n = n, h = h } }
    for _, part in ipairs(Org.DigestParts) do pcall(part, d) end   -- the plans (OrgPlan.lua)
    return d
end

function Org.SendDigest()
    if not isOfficer() then return nil end
    return publish("digest", Org.Digest(), "BULK")
end

local function rand(lo, hi) return lo + math.random() * (hi - lo) end

-- Ask for what a digest names and this client lacks, 1 to 5 s later, unless somebody asked or answered meanwhile.
function Org.FireWant()
    wantQueued = false
    local now, list = serverNow(), {}
    for kind, since in pairs(pendingWant) do
        local skip = (heardWant[kind] and heardWant[kind] >= since) or (heard[kind] and heard[kind] >= since)
            or (lastWant[kind] and now - lastWant[kind] < Org.WANT_GAP)
        if not skip then list[#list + 1] = kind; lastWant[kind] = now end
    end
    pendingWant = {}
    table.sort(list)
    for i = 1, #list, Org.WANT_MAX do   -- a receiver reads WANT_MAX names of one message
        local part = {}
        for j = i, math.min(i + Org.WANT_MAX - 1, #list) do part[#part + 1] = list[j] end
        publish("want", { l = part }, "BULK")
    end
    return list
end

function Org.QueueWant(kinds)
    local now = serverNow()
    for kind in pairs(kinds) do if not pendingWant[kind] then pendingWant[kind] = now end end
    if wantQueued or not next(pendingWant) then return end
    local C = compat()
    if not C.After then return end
    wantQueued = true
    C.After(rand(1, 5), function() AmazingHub:SafeCall(Org.FireWant) end)
end

local function onDigest(env, sender)
    if not officerSender(sender) then return end
    local d = env.data
    if type(d) ~= "table" then return end
    local lack = {}
    if type(d.cfg) == "number" and d.cfg > rev("cfg") then lack.cfg = true end
    if type(d.leads) == "number" and d.leads > rev("leads") then lack.leads = true end
    if type(d.stats) == "number" and d.stats > rev("stats") then lack.stats = true end
    if isOfficer() and type(d.guests) == "number" and d.guests > rev("guests") then lack.guests = true end
    if isOfficer() and type(d.su) == "table" then
        local n, h = Org.SignupSum()
        if d.su.n ~= n or d.su.h ~= h then lack.su = true end
    end
    for _, f in ipairs(Org.DigestChecks) do pcall(f, d, lack) end
    if next(lack) then Org.QueueWant(lack) end
end

-- Send every sign-up held, ≤ RELAY_MAX per message (the answer to a "want su").
function Org.SendAllSignups()
    local db = Org.DB()
    if not db then return 0 end
    local list, sent = {}, 0
    for key, e in pairs(db.signups) do
        if type(e) == "table" and type(e.rec) == "table" then
            list[#list + 1] = { k = key, r = e.rec }
            if #list >= Org.RELAY_MAX then publish("relay", { l = list, all = true }); sent = sent + #list; list = {} end
        end
    end
    if #list > 0 then publish("relay", { l = list, all = true }); sent = sent + #list end
    return sent
end

function Org.FireAnswer(kind)
    local since = pendingAnswer[kind]
    pendingAnswer[kind] = nil
    if not since or (heard[kind] and heard[kind] >= since) then return false end   -- another officer answered
    local db = Org.DB()
    if not db then return false end
    if kind:match("^p%d+$") then
        if not (Org.Answerers.p and Org.Answerers.p(kind)) then return false end
    elseif kind:match("^n%d+$") then
        if not (Org.Answerers.n and Org.Answerers.n(kind)) then return false end
    elseif kind == "su" then
        Org.SendAllSignups()
    elseif Org.Answerers[kind] then
        if not Org.Answerers[kind](kind) then return false end
    else
        local doc = db[kind .. "Doc"]
        if type(doc) ~= "table" then return false end
        publish(kind, doc, "NORMAL")
    end
    answeredAt[kind] = serverNow()
    heard[kind] = serverNow()
    return true
end

-- Officers: answer a want once, 1 to 5 s later, unless another officer answers first; one answer serves every
-- asker (they all hear it).
function Org.QueueAnswer(kind)
    if pendingAnswer[kind] then return false end
    local now = serverNow()
    if answeredAt[kind] and now - answeredAt[kind] < Org.ANSWER_GAP then return false end
    pendingAnswer[kind] = now
    local C = compat()
    if C.After then C.After(rand(1, 5), function() AmazingHub:SafeCall(Org.FireAnswer, kind) end) end
    return true
end

local function onWant(env, sender)
    local l = type(env.data) == "table" and env.data.l
    if type(l) ~= "table" then return end
    local now, db = serverNow(), Org.DB()
    for i = 1, math.min(#l, Org.WANT_MAX) do
        local kind = l[i]
        if Org.ValidKind(kind) then
            heardWant[kind] = now
            if isOfficer() and db then
                local have
                if kind == "su" then have = next(db.signups) ~= nil
                elseif Org.Answerers[kind] then have = true   -- "pts": Features/Loot/PointsSync.lua
                elseif kind:match("^n") then have = Org.Answerers.n ~= nil
                elseif Org.KINDS[kind] then have = type(db[kind .. "Doc"]) == "table"
                else
                    local w = tonumber(kind:match("^p(%d+)$"))
                    have = type(db.plans) == "table" and type(db.plans[w]) == "table"
                end
                if have then Org.QueueAnswer(kind) end
            end
        end
    end
end

function Org.OnSync(env, sender)
    if type(env) ~= "table" then return end
    local act = env.act
    if act == "relay" then
        if type(env.data) == "table" and env.data.all then heard.su = serverNow() end
        onRelay(env, sender)
    elseif act == "seen" then onSeen(env, sender)
    elseif act == "cfg" or act == "leads" or act == "guests" or act == "stats" or Org.DocKinds[act] then onDoc(act, env, sender)
    elseif act == "digest" then onDigest(env, sender)
    elseif act == "want" then onWant(env, sender)
    elseif Org.Handlers[act] then Org.Handlers[act](env, sender) end
end

-- Another officer sent `kind`: a pending answer for it stands down (OrgPlan.lua calls this for plans).
function Org.NoteHeard(kind) heard[kind] = serverNow() end

-- The window's Sync button (CommSystem:FullSync): what was asked for lately may be asked for again, and an officer also
-- says what they hold, so whoever lacks it asks and whoever has more sends it. At most every 30 seconds.
Org.SYNC_GAP = 30
local syncedAt = -1e9
function Org.SyncNow()
    local now, C = serverNow(), compat()
    if now - syncedAt < Org.SYNC_GAP then return false end
    syncedAt = now
    lastWant = {}
    if AmazingHub.PointsSync then AmazingHub.PointsSync.AskAgain() end
    if isOfficer() and C.After then C.After(6, function() AmazingHub:SafeCall(Org.SendDigest) end) end
    return true
end

-- Tests only: forget the timers' state between cases.
function Org._ResetSync()
    heard, heardWant, lastWant, pendingWant, wantQueued, pendingAnswer, answeredAt = {}, {}, {}, {}, false, {}, {}
end

-- Officers: one receipt a minute at most, ≤ 20 keys each (shared/schema.md 5b).
function Org.FlushSeen()
    seenQueued = false
    local list = {}
    for key, at in pairs(pendingSeen) do
        if #list >= Org.SEEN_MAX then break end
        list[#list + 1] = { k = key, a = at }
    end
    for _, e in ipairs(list) do pendingSeen[e.k] = nil end
    if #list > 0 then publish("seen", { l = list }) end
    if next(pendingSeen) then Org.QueueSeen() end
    return #list
end

function Org.QueueSeen()
    if seenQueued then return end
    local C = compat()
    if not C.After then return end
    seenQueued = true
    C.After(Org.SEEN_EVERY, function() AmazingHub:SafeCall(Org.FlushSeen) end)
end

-- Officers: the sign-ups stored in the last 3 days, newest first, at most every 10 minutes (interim until the
-- digest of O3; organisation-instructions 8 B).
local lastRelay = -1e9
function Org.SendRelay(force)
    if not (AmazingHub.IsOfficer and AmazingHub:IsOfficer()) then return 0 end
    local now = serverNow()
    if not force and now - lastRelay < Org.RELAY_EVERY then return 0 end
    local db = Org.DB()
    if not db then return 0 end
    local rows = {}
    for key, e in pairs(db.signups) do
        if type(e) == "table" and type(e.rec) == "table" and (e.got or 0) >= now - Org.RELAY_DAYS * 86400 then
            rows[#rows + 1] = { k = key, r = e.rec, got = e.got }
        end
    end
    if #rows == 0 then return 0 end
    table.sort(rows, function(a, b) return a.got > b.got end)
    local list = {}
    for i = 1, math.min(#rows, Org.RELAY_MAX) do list[i] = { k = rows[i].k, r = rows[i].r } end
    lastRelay = now
    publish("relay", { l = list })
    return #list
end

----------------------------------------------------------------------
-- Into the hub: the sync domain here; the hub's own functions call the steps below by name (each guarded)
----------------------------------------------------------------------
local function wire()
    local SS = AmazingHub.SyncService
    if SS then
        if type(SS.OFFICER_DOMAINS) == "table" then SS.OFFICER_DOMAINS.org = true end
        if type(SS.MEMBER_ACTIONS) == "table" then SS.MEMBER_ACTIONS.org = { answer = true, want = true, lootaward = true } end
        if SS.On then SS:On("org", Org.OnSync) end
    end
end
wire()

-- The hub's member data carries my sign-ups: DataCollector:GetBroadcastData ends with Org.Broadcasting(clean), and
-- DataCollector:StoreReceivedData runs its body through Org.Storing (cleanup C4b, Raids; wrapped before). The
-- payload is the same as before: `org` on the member data, taken off before the hub stores the rest.
function Org.Broadcasting(clean)
    if type(clean) == "table" then
        local ok, org = pcall(Org.Outgoing)
        if ok then clean.org = org end
    end
    return clean
end
function Org.Storing(body, dc, playerKey, data, ...)
    local org
    if type(data) == "table" then org, data.org = data.org, nil end
    local stored, why = body(dc, playerKey, data, ...)
    if stored and org ~= nil then
        AmazingHub:SafeCall(Org.ReceiveOwn, playerKey, org, type(data) == "table" and data.level or nil)
    end
    return stored, why
end

-- An officer answering a member's request (CommSystem:_Answer ends with this): the relay, the digest and the
-- others' answers about 10 seconds later.
-- Raids last 3 hours (admin, 2026-12-15; were 2): an officer's client changes the officers' settings once, when
-- they say less than 3 or name no length (a 0.10.0 client's default is 2), so clients of 0.10.0 follow too. It runs
-- when such settings arrive (onDoc) and after answering a member. Only once the officers' settings have arrived:
-- a fresh document would replace theirs. Officers may set a longer raid later, not a shorter one (Org.MIN_HOURS).
function Org.HoursToThree()
    local db = Org.DB()
    if not db or db.hours3 or not isOfficer() then return false end
    if not (type(IsInGuild) == "function" and IsInGuild()) then return false end
    local doc = db.cfgDoc
    if not (type(doc) == "table" and type(doc.v) == "table") then return false end   -- not arrived yet: try later
    if type(doc.v.hours) == "number" and doc.v.hours >= Org.MIN_HOURS then db.hours3 = true; return false end
    local values = {}
    for k, v in pairs(doc.v) do values[k] = v end
    values.hours = Org.MIN_HOURS
    if Org.SetCfg(values) == nil then return false end
    db.hours3 = true
    return true
end

function Org.Answered()
    if AmazingHub.IsOfficer and AmazingHub:IsOfficer() and compat().After then
        compat().After(9 + math.random() * 2, function()
            AmazingHub:SafeCall(Org.HoursToThree)
            AmazingHub:SafeCall(Org.SendRelay)
            AmazingHub:SafeCall(Org.SendDigest)
            for _, f in ipairs(Org.AfterAnswer) do AmazingHub:SafeCall(f) end
        end)
    end
end

-- Sub-tabs the pack hides (read by the patch in Features/Roster/RosterFrame.lua when the Raids tab is built; the officers'
-- settings can show Cores and Raiders again, after a /reload).
-- Sessions always (admin, 2026-12-09): the recording behind it goes on, it pays the raid-night points.
Org.HIDDEN_SUBS = { cores = true, raiders = true, signup = true, sessions = true }
function AmazingHub.RaidSubsHidden()
    if guest() then return guest().RaidSubs() end
    local ok, cfg = pcall(Org.Cfg)
    if not ok then return Org.HIDDEN_SUBS end
    return { cores = not cfg.showCores, raiders = not cfg.showRaiders, signup = not cfg.showCores, sessions = true }
end

do
    local UI = AmazingHub.UI
    local def = UI and UI.GetFeature and UI:GetFeature("raids")
    if type(def) == "table" and type(def.subs) == "table" then
        for i = #def.subs, 1, -1 do
            if Org.HIDDEN_SUBS[def.subs[i]] then table.remove(def.subs, i) end
        end
        for i, key in ipairs({ "mine", "week", "wishes", "planning", "draft", "night" }) do table.insert(def.subs, i, key) end
    end
end
