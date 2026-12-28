----------------------------------------------------------------------
-- Amazing Hub - unusual sign-ups (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-28: "customized notifications for unusual signup behaviour", with four kinds: many a "no" after the raids
-- were set, regulars who stop signing up, no answer a day before the raid, and "people that said no on every day".
--   The player sees a friendly line on the raid news card (RaidNews.lua): their own hub works it out from what it holds,
--   nothing is sent. The officers see who it is under Leadership > Data > Unusual (DataPanel.lua).
----------------------------------------------------------------------
local Org, Plan = AmazingHub.Org, AmazingHub.OrgPlan
local Unusual = {}
AmazingHub.OrgUnusual = Unusual

local DAY = 86400
Unusual.LATE_DAYS, Unusual.LATE = 28, 3        -- this many a "no" for a set raid within so many days
Unusual.REGULAR_DAYS, Unusual.REGULAR = 56, 3  -- raids attended within so many days: a regular
Unusual.SOON = DAY                             -- no answer this short before the raid
Unusual.AGAIN = 14 * DAY                       -- the same friendly line at most this often

local function now() return GetServerTime() end
local function short(k) return k:match("^([^-]+)") or k end
local function day(at) return AmazingHub:LocalDate("%d %b", at) end

-- The first raid week that is not published yet (as the two-day reminder asks for it).
function Unusual.NextWeek()
    local week = Org.WeekNum(now()) + 1
    if Plan.Published(week) then week = week + 1 end
    return week
end

-- Signed up, but "no" on every day of that week.
function Unusual.AllNo(rec, week)
    if type(rec) ~= "table" or rec.off or type(rec.w) ~= "string" then return false end
    local keys = Org.WeekKeys(week)
    for i = 1, 7 do if Org.StateOn(rec, i, keys[i]) ~= "N" then return false end end
    return true
end

-- The seats of raids that start within SOON and have no answer: { { key, raid, st } }.
function Unusual.Unanswered()
    local out, at, cfg = {}, now(), Org.Cfg()
    for _, w in ipairs(Plan.WeeksNow()) do
        local plan, answers = Plan.Published(w), Plan.Answers(w)
        for _, raid in ipairs(plan and plan.raids or {}) do
            local st = Plan.When(w, raid.night, cfg, raid)
            if st > at and st - at <= Unusual.SOON then
                for _, s in ipairs(raid.seats) do
                    if not (answers[raid.id] and answers[raid.id][s.k]) then out[#out + 1] = { key = s.k, raid = raid, st = st } end
                end
            end
        end
    end
    return out
end

----------------------------------------------------------------------
-- The officers' list: { { id, name, class, what, last, seen, show } }, a row per player and kind
----------------------------------------------------------------------
-- `players` = the rows of the Data tab's Sign-ups page (one per player: state, order, seen).
function Unusual.Rows(players)
    local out, at = {}, now()
    local by, db = {}, Org.DB()
    for _, p in ipairs(players) do by[p.id] = p end
    local LP = AmazingHub.LootPack
    local function add(key, kind, what, last)
        local name = short(LP and LP.Owner and LP.Owner(key) or key)
        local p = by[name] or by[short(key)]
        local m = Org.Roster()[key]
        out[#out + 1] = { id = name .. "|" .. kind, name = name, class = p and p.class or m and m.class, what = what, last = last or 0,
            seen = p and p.seen or 0, show = { last = last and day(last) or "",
                seen = p and p.seen > 0 and (p.seen >= at - 300 and "online" or day(p.seen)) or "" } }
    end
    for key, p in pairs(AmazingHub.OrgStrikes.Now()) do
        local no, late, came, last, lastNo = 0, 0, 0, nil, nil
        for _, e in ipairs(p.list) do
            if e.what == "declined" and e.rec.st > at - Unusual.LATE_DAYS * DAY then
                no, lastNo = no + 1, e.rec.st
                if e.d.at and e.rec.st - e.d.at <= DAY then late = late + 1 end
            elseif (e.what == "came" or e.what == "extra") and e.rec.st > at - Unusual.REGULAR_DAYS * DAY then
                came, last = came + 1, e.rec.st
            end
        end
        if no >= Unusual.LATE then
            add(key, "late", string.format("Said no to %d set raids in 4 weeks%s", no, late > 0 and ", " .. late .. " on the last day" or ""), lastNo)
        end
        local s = by[short(key)]
        if came >= Unusual.REGULAR and s and s.order < 4 then
            add(key, "gone", string.format("Came to %d raids in 8 weeks; sign-up: %s", came, s.state:lower()), last)
        end
    end
    local week, done = Unusual.NextWeek(), {}
    for key, e in pairs(db and db.signups or {}) do
        local rec = type(e) == "table" and e.rec
        local m = Org.Roster()[key]
        local id = short(LP and LP.Owner and LP.Owner(key) or key)
        if m and not done[id] and Unusual.AllNo(rec, week) and not Org.IsStale(rec, at, m.seen, Org.Cfg()) then
            done[id] = true
            add(key, "allno", "Signed up, but no on every day of the week from " .. day(Plan.When(week, 1, Org.Cfg())), rec.ok or rec.at)
        end
    end
    for _, u in ipairs(Unusual.Unanswered()) do
        add(u.key, "silent" .. u.raid.id, "No answer yet: " .. Plan.Title(u.raid) .. ", " .. day(u.st), u.st)
    end
    return out
end

----------------------------------------------------------------------
-- The player's own friendly lines
----------------------------------------------------------------------
-- Raids of the last weeks as this client holds them: how often this character said no to a set raid, and how often they
-- were in a guild raid.
local function mine()
    local me, at, no, came = Org.MyKey(), now(), 0, 0
    local cfg, this = Org.Cfg(), Org.WeekNum(now())
    for w = this - 5, this + 1 do
        local plan = Plan.Published(w)
        for _, raid in ipairs(plan and plan.raids or {}) do
            local st = Plan.When(w, raid.night, cfg, raid)
            local a = (Plan.Answers(w)[raid.id] or {})[me]
            if a and a.a == "no" and st > at - Unusual.LATE_DAYS * DAY and a.t <= st then no = no + 1 end
        end
    end
    local RT = AmazingHub.db and AmazingHub.db.raidTracker
    for _, s in pairs(RT and RT.sessions or {}) do
        if type(s) == "table" and s.isGuildRaid and type(s.players) == "table" and s.players[me]
            and (tonumber(s.startTime) or 0) > at - Unusual.REGULAR_DAYS * DAY then came = came + 1 end
    end
    return no, came
end

-- The lines for this character, and what to remember once they were seen: { { id, text, view } }. `m` = RaidNews' memory.
function Unusual.Mine(m)
    local G = AmazingHub.Guest
    local out, at = {}, now()
    if G and G.Is and G.Is() then return out end
    m.notes = type(m.notes) == "table" and m.notes or {}
    local function add(id, text, view, again)
        local last = m.notes[id]
        if not last or (again and at - last >= again) then out[#out + 1] = { id = id, text = text, view = view } end
    end
    local me = Org.MyKey()
    for _, u in ipairs(Unusual.Unanswered()) do
        if u.key == me then
            add("soon|" .. u.raid.id, Plan.Title(u.raid) .. " starts in less than a day and the group is counting on you. Can you make it? One click under This week is enough.", "week")
        end
    end
    local rec = Org.Mine()
    local no, came = mine()
    if type(rec) == "table" and not rec.off then
        local week = Unusual.NextWeek()
        if Unusual.AllNo(rec, week) then
            add("allno|" .. week, "Your sign-up says no on every day of the next raid week. If that is right, all is well, enjoy the break! If not, open it and pick your days.", "mine")
        end
        if no >= Unusual.LATE then
            add("late", string.format("You had to say no to %d raids after they were set. That happens! If your days have changed, please correct them in your sign-up, so you get raids that suit you.", no), "mine", Unusual.AGAIN)
        end
    end
    local signed = AmazingHub.OrgAlts and AmazingHub.OrgAlts.Signed()
    if came >= Unusual.REGULAR and not m.noraid and not signed and (type(rec) ~= "table" or rec.off) then
        add("gone", "We miss you in the raids! You were with us often, and you are not signed up any more. If you would like to come again, one minute under My sign-up is enough.", "mine", Unusual.AGAIN)
    end
    return out
end

-- They were seen.
function Unusual.Seen(m, notes)
    m.notes = type(m.notes) == "table" and m.notes or {}
    for id, t in pairs(m.notes) do if now() - t > 60 * DAY then m.notes[id] = nil end end
    for _, n in ipairs(notes) do m.notes[n.id] = now() end
end

return Unusual
