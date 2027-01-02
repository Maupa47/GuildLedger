----------------------------------------------------------------------
-- Amazing Hub - raid organisation, the week's plan (Amazing Forever Guild Pack; our own file, not upstream)
-- docs/dev/archive/organisation-instructions.md sections 8 D/H and 9, phase O4: a draft from the solver, edits by hand,
-- the hard rules checked on every change, Publish (the plan to the guild and one calendar event per raid),
-- the seated raiders' answers, open seats with their backups, and Put in.
--   A draft lives only on the proposing officer's PC (db.org.drafts[week]). A published plan is an officers'
--   document like cfg (Org.DocNewer): db.org.plans[week] = { rev, at, by, v = plan }. Answers are the seat
--   holders' own (domain "org", member action "answer"), kept per week and raid, newest per raider.
----------------------------------------------------------------------
local Org = AmazingHub.Org
local Plan = {}
AmazingHub.OrgPlan = Plan

local floor = math.floor
Plan.MAX_RAIDS = 20
Plan.NOTE_MAX, Plan.TITLE_MAX = 500, 60   -- the hub's event editor cuts longer ones (ORG_AUDIT item 5)
Plan.LATE_NO = 12 * 3600                  -- "no" less than 12 hours before the raid (counted in O5)
Plan.CANNOT = "said they cannot make it"   -- the reason of a seat given back; the website's planner.py reads the same words
Plan.RESEND_EVERY = 600                   -- officers re-send the plan's calendar events at most every 10 min
Plan.ROLE_NAMES = { T = "tank", H = "healer", D = "damage" }
Plan.ROLE_PLURAL = { T = "Tanks", H = "Healers", D = "Damage" }

local function serverNow() return type(GetServerTime) == "function" and GetServerTime() or time() end
-- The record of every raid night (OrgRecord.lua) hears of each published week and each answer.
local function record(what, ...)
    local R = AmazingHub.OrgRecord
    if R then AmazingHub:SafeCall(R[what], ...) end
end
local function short(key) return type(key) == "string" and (key:match("^([^-]+)") or key) or "?" end
Plan.short = short
local function isOfficer() return AmazingHub.IsOfficer and AmazingHub:IsOfficer() or false end

local function raidName(size)
    for _, r in ipairs(Org.RAIDS) do if r.size == size then return r.name end end
    return tostring(size)
end
Plan.raidName = raidName

function Plan.RaidId(week, size, gid) return string.format("%d-%d-%d", week, size, gid) end

local function templateOf(cfg, size)
    return { tmin = cfg["t" .. size .. "min"], tmax = cfg["t" .. size .. "max"], heal = cfg["h" .. size],
        fill = cfg["fill" .. size] / 100 }
end

----------------------------------------------------------------------
-- Pure: a plan from a solver result, counts, the rule check, the calendar note
----------------------------------------------------------------------
-- result = OrgSolver's; returns the plan table (8 H) for `week`.
function Plan.FromResult(result, week, mode)
    local plan = { week = week, mode = mode or "fresh", raids = {}, reasons = {} }
    for _, r in ipairs(result.raids or {}) do
        local seats = {}
        for _, s in ipairs(r.seats) do seats[#seats + 1] = { k = s.id, r = s.role } end
        plan.raids[#plan.raids + 1] = { id = Plan.RaidId(week, r.size, r.gid), size = r.size, gid = r.gid,
            night = r.night, lead = r.lead, seats = seats }
    end
    for key, bySize in pairs(result.reasons or {}) do
        plan.reasons[key] = {}
        for size, why in pairs(bySize) do plan.reasons[key][size] = why end
    end
    Plan.SortRaids(plan.raids)
    return plan
end

function Plan.Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = Plan.Copy(v) end
    return out
end

-- A raid's seats by role, and its open seats against the template; a seat whose holder said "no" is open.
function Plan.Counts(raid, cfg, answers)
    local t = templateOf(cfg, raid.size)
    local n, taken = { T = 0, H = 0, D = 0 }, 0
    for _, s in ipairs(raid.seats) do
        local a = answers and answers[s.k]
        if not (a and a.a == "no") then
            n[s.r] = (n[s.r] or 0) + 1
            taken = taken + 1
        end
    end
    local oT = math.max(0, t.tmin - n.T)
    local oH = math.max(0, t.heal - n.H)
    return n, { T = oT, H = oH, D = math.max(0, raid.size - taken - oT - oH) }, taken
end

local function hasRole(roles, r)
    for _, x in ipairs(roles or {}) do if x == r then return true end end
    return false
end

-- The player behind each character of `pool`; a character without an entry stands for itself.
local function whoOf(pool)
    local who = {}
    for _, p in ipairs(pool or {}) do who[p.id] = p.player end
    return function(key) return who[key] or key end
end

-- Every broken hard rule (section 7) of a plan, by raid id, in plain words; `pool` = OrgPool's entries.
function Plan.Check(plan, pool, cfg, leads)
    local byId, who = {}, whoOf(pool)
    for _, p in ipairs(pool or {}) do byId[p.id] = p end
    local problems, total = {}, 0
    local function add(id, text)
        problems[id] = problems[id] or {}
        table.insert(problems[id], text)
        total = total + 1
    end
    local nightsOf, sizesOf = {}, {}
    local closed = plan.week and Plan.Closed(plan.week) or {}
    for _, raid in ipairs(plan.raids) do
        if closed[raid.night] then add(raid.id, "the night is closed") end
        local t = templateOf(cfg, raid.size)
        local day = Org.DAYS and Org.DAYS[raid.night] or ("night " .. raid.night)
        local n, lead, guild = { T = 0, H = 0, D = 0 }, false, 0
        for _, s in ipairs(raid.seats) do
            local p, name = byId[s.k], short(s.k)
            n[s.r] = (n[s.r] or 0) + 1
            if not (p and p.guest) then guild = guild + 1 end   -- guests do not fill the guild's minimum
            if not p then
                add(raid.id, name .. " has no valid sign-up")
            else
                local state = p.avail:sub(raid.night, raid.night)
                if state ~= "W" and state ~= "C" then add(raid.id, name .. " is not free on " .. day) end
                if not hasRole(p.roles, s.r) then add(raid.id, name .. " did not name " .. Plan.ROLE_NAMES[s.r]) end
                if not hasRole(p.sizes, raid.size) then add(raid.id, name .. " did not ask for the " .. raid.size) end
                if type(p.level) == "number" and p.level < cfg.seatLevel then
                    add(raid.id, name .. " is not level " .. cfg.seatLevel .. " yet")
                end
                if (p.lead and (leads == nil or leads[s.k])) or p.reserve then lead = true end
            end
            local me = who(s.k)   -- one seat a night for the player, whichever character
            nightsOf[me] = nightsOf[me] or {}
            sizesOf[s.k] = sizesOf[s.k] or {}
            if nightsOf[me][raid.night] then add(raid.id, name .. " is in two raids on " .. day) end
            -- a second night (decision 20) is the same raid again: not a second raid of that size or a night more; a
            -- group an officer added by hand may hold players of another one (admin, 2026-12-16)
            if not raid.second and not raid.hand then
                if sizesOf[s.k][raid.size] then add(raid.id, name .. " is in two " .. raid.size .. "s") end
                sizesOf[s.k][raid.size] = true
            end
            nightsOf[me][raid.night] = raid.second and "second" or true
        end
        if #raid.seats > raid.size then add(raid.id, "more seats than a " .. raid.size .. " has") end
        if n.T > t.tmax then add(raid.id, "more than " .. t.tmax .. " tanks") end
        if n.H > t.heal then add(raid.id, "more than " .. t.heal .. " healers") end
        if n.T < 1 then add(raid.id, "no tank") end
        if n.H < 1 then add(raid.id, "no healer") end
        if not lead then add(raid.id, "no raid lead yet") end
        local need = math.ceil(t.fill * raid.size - 1e-9)
        if guild < need then add(raid.id, string.format("only %d of the %d guild seats it needs", guild, need)) end
    end
    local most = {}
    for _, p in ipairs(pool or {}) do most[who(p.id)] = math.max(most[who(p.id)] or 0, p.max_nights) end
    for me, nights in pairs(nightsOf) do
        local c = 0
        for _, kind in pairs(nights) do if kind == true then c = c + 1 end end
        if most[me] and c > most[me] then
            for _, raid in ipairs(plan.raids) do
                for _, s in ipairs(raid.seats) do
                    if who(s.k) == me then add(raid.id, short(s.k) .. " is over their " .. most[me] .. " nights a week") end
                end
            end
        end
    end
    return problems, total
end

-- The calendar event's note: what a member on an older pack reads (section 9). Lead, tanks, healers and open
-- seats in full; damage by name while it fits in 500 letters.
function Plan.Note(raid, cfg)
    local by = { T = {}, H = {}, D = {} }
    for _, s in ipairs(raid.seats) do table.insert(by[s.r] or by.D, short(s.k)) end
    for _, list in pairs(by) do table.sort(list) end
    local _, open = Plan.Counts(raid, cfg)
    local parts = {}
    parts[#parts + 1] = "Lead: " .. (raid.lead and short(raid.lead) or "none") .. "."
    parts[#parts + 1] = "Tanks: " .. (#by.T > 0 and table.concat(by.T, ", ") or "none") .. "."
    parts[#parts + 1] = "Healers: " .. (#by.H > 0 and table.concat(by.H, ", ") or "none") .. "."
    local openText = {}
    for _, r in ipairs({ "T", "H", "D" }) do
        if open[r] > 0 then openText[#openText + 1] = open[r] .. " " .. Plan.ROLE_NAMES[r] end
    end
    local tail = (#openText > 0 and ("Open: " .. table.concat(openText, ", ") .. ". ") or "")
        .. "Answers and changes: Raids > This week."
    local head = table.concat(parts, " ") .. " Damage: "
    local dmg, shown = {}, 0
    for i, name in ipairs(by.D) do
        local more = #by.D - i
        local rest = more > 0 and (", +" .. more .. " more") or ""
        local try = head .. table.concat(dmg, ", ") .. (#dmg > 0 and ", " or "") .. name .. rest .. ". " .. tail
        if #try > Plan.NOTE_MAX then break end
        dmg[#dmg + 1] = name
        shown = i
    end
    local left = #by.D - shown
    local damage = #by.D == 0 and "none" or (table.concat(dmg, ", ") .. (left > 0 and ((#dmg > 0 and ", " or "") .. "+" .. left .. " more") or ""))
    local note = head .. damage .. ". " .. tail
    if #note > Plan.NOTE_MAX then note = note:sub(1, Plan.NOTE_MAX) end
    return note
end

-- The number shown for a raid (admin, 2026-12-28): one count for the whole week, by start, so the first raid is raid 1;
-- of two at the same time the bigger one first. A second night shares its first night's number. `gid` and the raid's id
-- stay what they were: the calendar, the answers and "keep the groups" hang on them. Returns { [raid id] = number }.
-- The bot (raidpost.py `numbers`) and the website (raidweek.py `numbers`) count the same way.
function Plan.Numbers(plan)
    local list, group, out, n = {}, {}, {}, 0
    local function root(r) return r.second and (r.of or tostring(r.id):gsub("%-2$", "")) or r.id end
    for i, r in ipairs(plan and plan.raids or {}) do list[i] = r end
    for _, r in ipairs(Plan.SortRaids(list)) do
        local id = root(r)
        if not group[id] then n = n + 1; group[id] = n end
        out[r.id] = group[id]
    end
    return out
end

-- The plan a raid of ours is in: a published week or a draft.
local function planOf(raid)
    local o = Org.DB and Org.DB()
    for _, kind in ipairs({ "plans", "drafts" }) do
        for _, doc in pairs(o and type(o[kind]) == "table" and o[kind] or {}) do
            local plan = type(doc) == "table" and (doc.v or doc)
            for _, r in ipairs(type(plan) == "table" and type(plan.raids) == "table" and plan.raids or {}) do
                if r == raid then return plan end
            end
        end
    end
end

-- "raid 2", or "raid 2, second night". `plan` = the week it is in; without it the plan is looked up.
function Plan.Label(raid, plan)
    local n = Plan.Numbers(plan or planOf(raid) or { raids = { raid } })[raid.id] or 1
    return "raid " .. n .. (raid.second and ", second night" or "")
end

function Plan.Title(raid, plan)
    local t = string.format("%s \194\183 %s", raidName(raid.size), Plan.Label(raid, plan))
    return #t > Plan.TITLE_MAX and t:sub(1, Plan.TITLE_MAX) or t
end

-- The raid's start hour: its own window (raid.st, admin 2026-12-15) or the guild's slotHour.
function Plan.StartHour(cfg, raid)
    local st = type(raid) == "table" and raid.st
    if type(st) == "number" and st >= 0 and st <= 23 then return st end
    return cfg.slotHour
end

-- The night's start as UTC: the night's server date at the raid's start hour (slotHour without one) and slotMinute.
-- The start hour says which day it is (admin, 2026-12-15): a raid's day runs from 10:00 to 09:59 (Org.DAY_START), so an
-- earlier start than that is the night after it.
function Plan.When(week, night, cfg, raid)
    local hour = Plan.StartHour(cfg, raid)
    local days = Org.WeekFirstDay(week) + night - 1
    if hour < Org.DAY_START and cfg.slotHour >= Org.DAY_START then days = days + 1 end
    local y, m, d = Org.CivilFromDays(days)
    local C = AmazingHub.Compat
    if C and C.EpochOfRealm then
        return C.EpochOfRealm({ year = y, month = m, day = d, hour = hour, minute = cfg.slotMinute })
    end
    return days * 86400 + hour * 3600 + cfg.slotMinute * 60
end

-- Raid hours (admin, 2026-12-15): after seating, the raid's `cfg.hours` window goes where the most of its members
-- can come; the hours never decide who is seated. A member without hours in the sign-up fits only the guild's own
-- time (slotHour). Ties go to the start nearest slotHour. `byId` = pool entries by key (their `rec.h`).
-- Returns { st = start hour, fit = members who can come, total = seats, xt = hours it could run longer with all
-- of them (0 to Plan.EXTRA_MAX), at = function(hour) -> members who can come then }. `start`: that hour, not the best.
Plan.EXTRA_MAX = 3
function Plan.Window(raid, byId, cfg, start)
    local L, D = cfg.hours, cfg.slotHour
    local spans = {}
    for _, s in ipairs(raid.seats or {}) do
        local p = byId and byId[s.k]
        local from, len = Org.HoursOf(p and p.rec and p.rec.h)
        spans[#spans + 1] = from and { from, len } or false
    end
    local function fits(span, st, len)
        if not span then return st == D and len <= L end
        return (st - span[1]) % 24 + len <= span[2]
    end
    local function count(st, len)
        local n = 0
        for _, span in ipairs(spans) do if fits(span, st, len) then n = n + 1 end end
        return n
    end
    local function dist(h) local x = math.abs(h - D) % 24; return math.min(x, 24 - x) end
    local best, bestN = D, count(D, L)
    for h = 0, 23 do
        local n = count(h, L)
        if n > bestN or (n == bestN and (dist(h) < dist(best) or (dist(h) == dist(best) and h < best))) then
            best, bestN = h, n
        end
    end
    if start then best, bestN = start, count(start, L) end
    local xt = 0
    if bestN > 0 then
        while xt < Plan.EXTRA_MAX and count(best, L + xt + 1) == bestN do xt = xt + 1 end
    end
    return { st = best, fit = bestN, total = #spans, xt = xt, at = function(h) return count(h, L) end }
end

-- Every raid of a plan gets its window (Propose, and each look at the draft, as seats change by hand). A raid whose time
-- is fixed (`raid.fix`, a draft's own mark: "hand" = an officer set it, "pub" = it is published already) keeps its start
-- (admin, 2027-01-01).
function Plan.SetWindows(plan, byId, cfg)
    for _, raid in ipairs(plan.raids or {}) do
        local w = Plan.Window(raid, byId, cfg, raid.fix and Plan.StartHour(cfg, raid) or nil)
        raid.st = w.st ~= cfg.slotHour and w.st or nil   -- the guild's own time needs no field
        raid.xt = w.xt > 0 and w.xt or nil
    end
end

----------------------------------------------------------------------
-- Draft edits (pure on the draft table): each returns true when it changed something
----------------------------------------------------------------------
-- Raids in date order (admin, 2026-12-10): night, then the bigger raid, then the group. In place; returns the list.
function Plan.SortRaids(list)
    if type(list) ~= "table" then return list end
    local cfg = Org.Cfg()
    local function start(r)   -- hours into the week; a raid's day runs past midnight
        local hour = Plan.StartHour(cfg, r)
        if hour < Org.DAY_START and cfg.slotHour >= Org.DAY_START then hour = hour + 24 end
        return (r.night or 0) * 24 + hour
    end
    table.sort(list, function(a, b)
        local sa, sb = start(a), start(b)
        if sa ~= sb then return sa < sb end
        if (a.size or 0) ~= (b.size or 0) then return (a.size or 0) > (b.size or 0) end
        if (a.gid or 0) ~= (b.gid or 0) then return (a.gid or 0) < (b.gid or 0) end
        return tostring(a.id) < tostring(b.id)
    end)
    return list
end

local function raidOf(plan, id)
    for i, r in ipairs(plan.raids) do if r.id == id then return r, i end end
end
Plan.RaidOf = raidOf

local function seatIndex(raid, key)
    for i, s in ipairs(raid.seats) do if s.k == key then return i end end
end

-- A reserve lead leads only when nobody approved is in the raid; needs no approval (admin, 2026-12-09).
function Plan.IsReserve(key)
    local o = Plan.DB and Plan.DB()
    local e = o and type(o.signups) == "table" and o.signups[key]
    local A = AmazingHub.OrgAlts
    if A and o and type(o.signups) == "table" then e = { rec = A.RecOf(o.signups, key) } end
    return type(e) == "table" and type(e.rec) == "table" and e.rec.e == true and not e.rec.off and not e.rec.gc
end

local function refreshLead(raid, leads)
    raid.lead = nil
    for _, s in ipairs(raid.seats) do
        if leads and leads[s.k] then raid.lead = s.k; return end
    end
    for _, s in ipairs(raid.seats) do
        if Plan.IsReserve(s.k) then raid.lead = s.k; return end
    end
end
Plan.RefreshLead = refreshLead

function Plan.TakeOut(draft, raidId, key, leads)
    local raid = raidOf(draft, raidId)
    local i = raid and seatIndex(raid, key)
    if not i then return false end
    table.remove(raid.seats, i)
    Plan.Unpin(draft, raidId, key)
    draft.reasons[key] = draft.reasons[key] or {}
    draft.reasons[key][raid.size] = draft.reasons[key][raid.size] or "taken out by an officer"
    refreshLead(raid, leads)
    return true
end

function Plan.Add(draft, raidId, key, role, leads)
    local raid = raidOf(draft, raidId)
    if not raid or seatIndex(raid, key) then return false end
    table.insert(raid.seats, { k = key, r = role })
    if draft.reasons[key] then draft.reasons[key][raid.size] = nil end
    refreshLead(raid, leads)
    return true
end

function Plan.Move(draft, fromId, key, toId, leads)
    local a = raidOf(draft, fromId)
    local i = a and seatIndex(a, key)
    local b = raidOf(draft, toId)
    if not i or not b or a == b or seatIndex(b, key) then return false end
    local seat = table.remove(a.seats, i)
    table.insert(b.seats, seat)
    Plan.Unpin(draft, fromId, key)
    refreshLead(a, leads); refreshLead(b, leads)
    return true
end

function Plan.Swap(draft, idA, keyA, idB, keyB, leads)
    local a, b = raidOf(draft, idA), raidOf(draft, idB)
    local i, j = a and seatIndex(a, keyA), b and seatIndex(b, keyB)
    if not i or not j or a == b then return false end
    a.seats[i].k, b.seats[j].k = keyB, keyA
    Plan.Unpin(draft, idA, keyA); Plan.Unpin(draft, idB, keyB)
    refreshLead(a, leads); refreshLead(b, leads)
    return true
end

function Plan.SetNight(draft, raidId, night, pin)
    local raid = raidOf(draft, raidId)
    if not raid or night < 1 or night > 7 then return false end
    raid.night = night
    raid.pin = pin and true or nil
    Plan.SortRaids(draft.raids)
    return true
end

function Plan.DropRaid(draft, raidId, leads)
    local raid, i = raidOf(draft, raidId)
    if not raid then return false end
    for _, s in ipairs(Plan.Copy(raid.seats)) do Plan.TakeOut(draft, raidId, s.k, leads) end
    table.remove(draft.raids, i)
    return true
end

-- Pins: a seat stays when the officer proposes again; a raid's night likewise (raid.pin).
function Plan.Pin(draft, raidId, key)
    local raid = raidOf(draft, raidId)
    local i = raid and seatIndex(raid, key)
    if not i then return false end
    draft.pins = draft.pins or {}
    draft.pins[raidId .. "|" .. key] = { id = key, size = raid.size, gid = raid.gid, role = raid.seats[i].r }
    raid.seats[i].pin = true
    return true
end

function Plan.Unpin(draft, raidId, key)
    if draft.pins then draft.pins[raidId .. "|" .. key] = nil end
    local raid = raidOf(draft, raidId)
    local i = raid and seatIndex(raid, key)
    if i then raid.seats[i].pin = nil end
end

-- A raid kept whole (admin, 2026-12-15): Propose again leaves its night and its members as they are and plans
-- the rest around it; officers still change it by hand. Kept in the draft only (raid.lock), like the pins.
function Plan.SetLock(draft, raidId, on)
    local raid = raidOf(draft, raidId)
    if not raid then return false end
    raid.lock = on and true or nil
    return true
end

-- The solver's pins from a draft (Propose again keeps them). A kept raid needs none: Plan.ApplyLocks.
function Plan.SolverPins(draft)
    local pins = { nights = {}, seats = {} }
    if type(draft) ~= "table" then return pins end
    local locked = {}
    for _, raid in ipairs(draft.raids or {}) do
        if raid.lock then
            locked[raid.id] = true
        elseif raid.pin then
            pins.nights[raid.size] = pins.nights[raid.size] or {}
            pins.nights[raid.size][raid.gid] = raid.night
        end
    end
    for id, p in pairs(draft.pins or {}) do
        if not locked[tostring(id):match("^(.-)|") or ""] then pins.seats[#pins.seats + 1] = Plan.Copy(p) end
    end
    return pins
end

-- Raids kept whole, before the solver: their members are busy that night and have that size, so the solver plans
-- the rest around them (it never sees the kept raids; Propose puts them back). In keep groups, last week's group
-- with a kept raid's number is not formed again. Changes `input` (players copied, never the pool's own entries);
-- returns the kept numbers { [size] = { [gid] = true } } for Plan.Renumber.
-- A second night takes only that night from its players: their first one counts for the rest. Another character of
-- somebody in a kept raid may still get that raid size, for a seat that stays open (`held`, OrgSeats.lua).
function Plan.ApplyLocks(input, draft)
    local busy, gids, who = {}, {}, whoOf(input.players)
    local function of(key)
        local me = who(key)
        busy[me] = busy[me] or { nights = {}, sizes = {}, own = {}, n = 0 }
        return busy[me]
    end
    for _, raid in ipairs(type(draft) == "table" and draft.raids or {}) do
        if raid.lock and raid.second then
            for _, s in ipairs(raid.seats) do
                local b = of(s.k)
                b.nights[raid.night] = b.nights[raid.night] or "second"
            end
        elseif raid.lock then
            gids[raid.size] = gids[raid.size] or {}
            gids[raid.size][raid.gid] = true
            for _, s in ipairs(raid.seats) do
                local b = of(s.k)
                if b.nights[raid.night] ~= true then b.nights[raid.night], b.n = true, b.n + 1 end
                b.sizes[raid.size], b.own[s.k .. raid.size] = true, true
            end
        end
    end
    if not next(gids) and not next(busy) then return gids end
    local players = {}
    for i, p in ipairs(input.players or {}) do
        local b = busy[who(p.id)]
        if b then
            local c, a, sizes, held = {}, {}, {}, {}
            for k, v in pairs(p) do c[k] = v end
            for n = 1, 7 do a[n] = b.nights[n] and "N" or p.avail:sub(n, n) end
            for _, size in ipairs(p.sizes or {}) do if not b.own[p.id .. size] then sizes[#sizes + 1] = size end end
            for size in pairs(b.sizes) do held[#held + 1] = size end
            c.held = held
            c.avail, c.sizes, c.max_nights = table.concat(a), sizes, math.max(0, (p.max_nights or 0) - b.n)
            p = c
        end
        players[i] = p
    end
    input.players = players
    for size, list in pairs(input.last or {}) do
        for i = #list, 1, -1 do
            if gids[size] and gids[size][list[i].gid] then table.remove(list, i) end
        end
    end
    return gids
end

-- A solver raid that took a kept raid's number gets the next free one.
function Plan.Renumber(result, gids)
    for size, taken in pairs(gids or {}) do
        local used = {}
        for g in pairs(taken) do used[g] = true end
        for _, r in ipairs(result.raids or {}) do if r.size == size and not taken[r.gid] then used[r.gid] = true end end
        for _, r in ipairs(result.raids or {}) do
            if r.size == size and taken[r.gid] then
                local g = 0
                while used[g] do g = g + 1 end
                r.gid, used[g] = g, true
            end
        end
    end
    return result
end

-- Who can still take a seat in `raid`: free that night (want, can, backup only), no seat that night or in that size,
-- asked for that size. A second night and a group added by hand also take players who have a seat in that size:
-- `also` names it. So may another character of somebody who has that raid (`second`): one seat a night for the player.
-- Returns { { p = pool entry, state, also, second } }.
function Plan.FreeFor(plan, raid, pool, cfg, answers)
    local seated, sizeSeated, sizeWho, who = {}, {}, {}, whoOf(pool)
    local nos = Plan.Numbers(plan)
    for _, r in ipairs(plan.raids) do
        for _, s in ipairs(r.seats) do
            local a = answers and answers[r.id] and answers[r.id][s.k]
            if not (a and a.a == "no") then
                if r.night == raid.night then seated[who(s.k)] = true end
                if r.size == raid.size then sizeWho[who(s.k)] = "raid " .. (nos[r.id] or 1) .. " as " .. short(s.k) end
                if r.size == raid.size and r.id ~= raid.id then sizeSeated[s.k] = "raid " .. (nos[r.id] or 1)
                elseif r.size == raid.size then sizeSeated[s.k] = true end
            end
        end
    end
    local extra, out = raid.second or raid.hand, {}
    for _, p in ipairs(pool) do
        local state, held = p.avail:sub(raid.night, raid.night), sizeSeated[p.id]
        local tooLow = type(p.level) == "number" and p.level < cfg.seatLevel
        if (state == "W" or state == "C" or state == "B") and not tooLow and not seated[who(p.id)]
            and (not held or extra and held ~= true) and hasRole(p.sizes, raid.size) then
            local other = not held and sizeWho[who(p.id)] or nil
            out[#out + 1] = { p = p, state = state, also = held or other, second = other and true or nil }
        end
    end
    return out
end

-- Backups for a raid (Plan.FreeFor), one line per player, best fit first (state, then the first role the raid still
-- needs). The draft's lists show every role of a player: Plan.Choices (OrgEdit.lua).
function Plan.Candidates(plan, raid, pool, cfg, answers)
    local _, open = Plan.Counts(raid, cfg, answers and answers[raid.id])
    local rank = { W = 3, C = 2, B = 1 }
    local out = {}
    for _, f in ipairs(Plan.FreeFor(plan, raid, pool, cfg, answers)) do
        local p, state = f.p, f.state
        local role, fit = p.roles[1], 0
        for i, r in ipairs(p.roles) do
            if open[r] and open[r] > 0 then role = r; fit = (r ~= "D" and 2 or 1) * (4 - i); break end
        end
        out[#out + 1] = { key = p.id, name = p.name, role = role, state = state, score = rank[state] * 10 + fit - (p.guest and 100 or 0) - (f.second and 50 or 0) - ((p.prio or 1) - 1) * 0.1,   -- guild members first
            roles = p.roles, guest = p.guest, signed = p.signed or math.huge }
    end
    table.sort(out, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        if a.signed ~= b.signed then return a.signed < b.signed end   -- first come, first served
        return a.name < b.name
    end)
    return out
end

-- Who the plan leaves out (admin, 2026-12-09: everyone should raid at least once a week, and who gets no 10 or no
-- 20 looks for a group). pool = Pool.Build's all; a seat answered "no" counts as no seat. Returns
-- { none = { { key, name, guest, why } }, missing = { [size] = same } }: none = asked for raids and has no seat at
-- all; missing[size] = asked for that size and has no seat in one. why = the plan's reason(s), or "". A player counts once,
-- as the character they like best.
function Plan.Coverage(plan, pool, answers)
    local seats, who, face = {}, whoOf(pool), {}
    for _, p in ipairs(pool or {}) do
        local f = face[who(p.id)]
        if not f or (p.prio or 1) < (f.prio or 1) then face[who(p.id)] = p end
    end
    for _, r in ipairs(plan.raids or {}) do
        for _, s in ipairs(r.seats) do
            local a = answers and answers[r.id] and answers[r.id][s.k]
            if not (a and a.a == "no") then
                seats[who(s.k)] = seats[who(s.k)] or {}
                seats[who(s.k)][r.size] = true
            end
        end
    end
    local out = { none = {}, missing = {} }
    for _, p in ipairs(pool or {}) do
        if #(p.sizes or {}) > 0 and face[who(p.id)] == p then
            local mine, why = seats[who(p.id)], (plan.reasons or {})[p.id] or {}
            local sizes = {}
            for _, size in ipairs(p.sizes) do sizes[#sizes + 1] = size end
            table.sort(sizes, function(a, b) return a > b end)
            local whyAll = {}
            for _, size in ipairs(sizes) do
                if not (mine and mine[size]) then
                    out.missing[size] = out.missing[size] or {}
                    table.insert(out.missing[size], { key = p.id, name = p.name, guest = p.guest, why = why[size] or "" })
                    if why[size] then whyAll[#whyAll + 1] = string.format("%s (the %d)", why[size], size) end
                end
            end
            if not mine then
                out.none[#out.none + 1] = { key = p.id, name = p.name, guest = p.guest, why = table.concat(whyAll, ", ") }
            end
        end
    end
    local byName = function(a, b) return a.name < b.name end
    table.sort(out.none, byName)
    for _, list in pairs(out.missing) do table.sort(list, byName) end
    return out
end

-- Guests (Guest.lua) into the seats the guild left open, after the solver (decision of 2026-12-05): never a raid
-- of their own, never a member's seat. Want before can, the first role before the second. A pinned guest
-- (draft.pins) returns to their raid first. Returns how many were seated.
function Plan.FillGuests(draft, guests, cfg)
    local nights, count, sizes, seated = {}, {}, {}, 0
    for _, r in ipairs(draft.raids) do
        for _, s in ipairs(r.seats) do
            nights[s.k .. r.night], sizes[s.k .. ":" .. r.size] = true, true
            count[s.k] = (count[s.k] or 0) + 1
        end
    end
    local function fits(p, r, role)
        local state = p.avail:sub(r.night, r.night)
        return (state == "W" or state == "C") and hasRole(p.roles, role) and hasRole(p.sizes, r.size)
            and (p.level or 0) >= cfg.seatLevel and not nights[p.id .. r.night] and not sizes[p.id .. ":" .. r.size]
            and (count[p.id] or 0) < p.max_nights and state
    end
    local function seat(p, r, role, pin)
        table.insert(r.seats, { k = p.id, r = role, pin = pin })
        nights[p.id .. r.night], sizes[p.id .. ":" .. r.size] = true, true
        count[p.id] = (count[p.id] or 0) + 1
        seated = seated + 1
    end
    for id, pin in pairs(draft.pins or {}) do
        for _, r in ipairs(draft.raids) do
            if id == r.id .. "|" .. pin.id then
                for _, p in ipairs(guests) do
                    local _, open = Plan.Counts(r, cfg)
                    if p.id == pin.id and open[pin.role] > 0 and fits(p, r, pin.role) then seat(p, r, pin.role, true) end
                end
            end
        end
    end
    for _, r in ipairs(draft.raids) do
        for _, role in ipairs(r.lock and {} or { "T", "H", "D" }) do   -- a kept raid keeps its members as they are
            while true do
                local _, open = Plan.Counts(r, cfg)
                if open[role] <= 0 then break end
                local best, score
                for _, p in ipairs(guests) do
                    local state = fits(p, r, role)
                    if state then
                        local sc = state == "W" and 10 or 0
                        for i, x in ipairs(p.roles) do if x == role then sc = sc - i end end
                        if not best or sc > score or (sc == score and (p.signed or math.huge) < (best.signed or math.huge)) then best, score = p, sc end
                    end
                end
                if not best then break end
                seat(best, r, role)
            end
        end
    end
    return seated
end

----------------------------------------------------------------------
-- Saved data
----------------------------------------------------------------------
local function db()
    local o = Org.DB()
    if not o then return nil end
    o.drafts = o.drafts or {}
    o.plans = o.plans or {}
    o.answers = o.answers or {}
    o.events = o.events or {}   -- [raidId] = calendar event id
    return o
end
Plan.DB = db

-- Nights an officer closed for a week (the raid is not open yet, a holiday): no raid is proposed on them. Kept on
-- this PC with the drafts; { [night] = true }.
function Plan.Closed(week)
    local o = db()
    if not o then return {} end
    o.closed = type(o.closed) == "table" and o.closed or {}
    local now = Org.WeekNum(serverNow())
    for w in pairs(o.closed) do if type(w) ~= "number" or w < now then o.closed[w] = nil end end
    o.closed[week] = type(o.closed[week]) == "table" and o.closed[week] or {}
    return o.closed[week]
end

-- The pool as the solver sees it: nobody is free on a closed night.
function Plan.WithoutClosed(list, closed)
    if not next(closed) then return list end
    local out = {}
    for i, p in ipairs(list) do
        local c = {}
        for k, v in pairs(p) do c[k] = v end
        local a = {}
        for n = 1, 7 do a[n] = closed[n] and "N" or p.avail:sub(n, n) end
        c.avail = table.concat(a)
        out[i] = c
    end
    return out
end

function Plan.Published(week)
    local o = db()
    local doc = o and o.plans[week]
    return type(doc) == "table" and doc.v or nil, doc
end

function Plan.Answers(week)
    local o = db()
    if not o then return {} end
    o.answers[week] = o.answers[week] or {}
    return o.answers[week]
end

-- Who sat out last week: asked for a raid in last week's plan and got none (decision 15). Whoever had a seat of that
-- size and gave it back did not sit out, whether a backup was put in or an officer took them out by hand.
function Plan.SatOut(week)
    local last = Plan.Published(week - 1)
    local out = {}
    if not last then return out end
    local gaveBack = {}   -- ["key|size"], from the answers; a raid's id is "week-size-group"
    for id, byKey in pairs(Plan.Answers(week - 1)) do
        local size = tostring(id):match("^%d+%-(%d+)%-")
        for key, a in pairs(byKey) do if size and a.a == "no" then gaveBack[key .. "|" .. size] = true end end
    end
    for key, bySize in pairs(last.reasons or {}) do
        for size, why in pairs(bySize) do
            if why ~= Plan.CANNOT and not gaveBack[key .. "|" .. size] then out[key] = true end
        end
    end
    return out
end

-- Keep groups: last week's raids as the solver takes them.
function Plan.LastForSolver(week)
    local last = Plan.Published(week - 1)
    if not last then return nil end
    local out = {}
    for _, r in ipairs(last.raids) do
        if not r.second then   -- a second night is the same group again
            out[r.size] = out[r.size] or {}
            local members = {}
            for _, s in ipairs(r.seats) do members[#members + 1] = { s.k, s.r } end
            table.insert(out[r.size], { gid = r.gid, night = r.night, members = members })
        end
    end
    return out
end

----------------------------------------------------------------------
-- Publish, answers, Put in (game side)
----------------------------------------------------------------------
local function publish(action, data, priority)
    local SS = AmazingHub.SyncService
    if SS and SS.Publish then
        local ok, id = pcall(SS.Publish, SS, "org", action, data, { priority = priority or "NORMAL" })
        return ok and id
    end
end

-- One calendar event per raid: created, updated, or cancelled when the raid is gone (section 9). `idOf` names a new
-- event (Plan.FromWebsite); without it the calendar does.
function Plan.SyncEvents(plan, oldPlan, cfg, idOf)
    local Cal, o = AmazingHub.Calendar, db()
    if not Cal or not o then return 0 end
    local events, done, keep = Cal.GetEvents and Cal:GetEvents() or {}, 0, {}
    for _, raid in ipairs(plan.raids) do
        local title, when, note = Plan.Title(raid, plan), Plan.When(plan.week, raid.night, cfg, raid), Plan.Note(raid, cfg)
        local id = o.events[raid.id]
        local e = id and events[id]
        if e and not e.canceled then
            pcall(Cal.Update, Cal, id, title, when, raid.size, note, "RAID")
        else
            local ok, made = pcall(Cal.Create, Cal, title, when, raid.size, note, "RAID", nil, idOf and idOf(raid))
            if ok and type(made) == "table" then o.events[raid.id] = made.id end
        end
        keep[raid.id] = true
        done = done + 1
    end
    for _, raid in ipairs(oldPlan and oldPlan.raids or {}) do
        local id = o.events[raid.id]
        if not keep[raid.id] and id then
            pcall(Cal.Cancel, Cal, id)
            o.events[raid.id] = nil
        end
    end
    return done
end

-- The calendar events of a new plan. Their ids travel with it, so another officer can update the same events.
local function withEvents(o, doc, held, idOf)
    local v = doc.v
    v.ev = {}
    Plan.SyncEvents(v, held and held.v, Org.Cfg(), idOf)
    for _, r in ipairs(v.raids) do v.ev[r.id] = o.events[r.id] end
end
local function sendPlan(week, doc)
    publish("plan", { rev = doc.rev, at = doc.at, by = doc.by, v = doc.v, ans = Plan.Answers(week) }, "NORMAL")
end

-- Officers: publish a plan (a draft, or a changed published plan). Returns the document.
function Plan.Publish(plan)
    if not isOfficer() then return nil, "Only officers can publish." end
    local o = db()
    if not o then return nil, "The guild's data is not loaded yet." end
    local week = plan.week
    local held = o.plans[week]
    local clean = Plan.Copy(plan)
    clean.pins = nil
    for _, r in ipairs(clean.raids) do
        r.lock, r.fix = nil, nil   -- a draft's own marks, not sent
        for _, s in ipairs(r.seats) do s.pin = nil end
    end
    local doc = { rev = ((type(held) == "table" and held.rev) or 0) + 1, at = serverNow(),
        by = short(Org.MyKey()), v = clean }
    o.plans[week] = doc
    record("Plan", week, doc)
    withEvents(o, doc, held)
    sendPlan(week, doc)
    o.drafts[week] = nil
    if Org.OnChanged then pcall(Org.OnChanged) end
    -- guest mode tells the guests at once (Features/Roster/Guest.lua; cleanup C4b, it wrapped this before)
    if AmazingHub.Guest and AmazingHub.Guest.Published then AmazingHub.Guest.Published() end
    return doc
end

-- Who a new publish changes for, against the plan published before (admin, 2026-12-15: the moved players learn it
-- from their Raid News card; officers see the list before they confirm). Returns { moved = { { key, from, to } },
-- out = { key }, new = { key } }; from/to = "Wed 10 raid 1 (tank)" style labels. Empty without an old plan.
function Plan.Changes(old, new)
    local out = { moved = {}, out = {}, new = {} }
    if type(old) ~= "table" or type(new) ~= "table" then return out end
    local nosOf = { [old] = Plan.Numbers(old), [new] = Plan.Numbers(new) }
    local function label(plan, r, role)
        local day = Org.DAYS and Org.DAYS[r.night] or ("night " .. tostring(r.night))
        return string.format("%s %d raid %d%s (%s)", day, r.size, nosOf[plan][r.id] or 1, r.second and ", second night" or "",
            Plan.ROLE_NAMES[role] or "?")
    end
    local function seatsOf(plan)
        local m = {}
        for _, r in ipairs(plan.raids or {}) do
            for _, s in ipairs(r.seats or {}) do
                m[s.k] = m[s.k] or {}
                m[s.k][r.size] = m[s.k][r.size] or {}   -- more than one with a second night or a group added by hand
                table.insert(m[s.k][r.size], { id = r.id, night = r.night, role = s.r, text = label(plan, r, s.r) })
            end
        end
        for _, bySize in pairs(m) do
            for _, list in pairs(bySize) do
                table.sort(list, function(x, y)
                    if x.night ~= y.night then return x.night < y.night end
                    return x.id < y.id
                end)
            end
        end
        return m
    end
    local a, b = seatsOf(old), seatsOf(new)
    local keys, seen = {}, {}
    for k in pairs(a) do if not seen[k] then seen[k] = true; keys[#keys + 1] = k end end
    for k in pairs(b) do if not seen[k] then seen[k] = true; keys[#keys + 1] = k end end
    table.sort(keys)
    for _, k in ipairs(keys) do
        for _, size in ipairs({ 40, 20, 10 }) do
            local was, is = a[k] and a[k][size] or {}, b[k] and b[k][size] or {}
            local pairsOf = {}   -- the same raid first, then what is left in the order of the nights
            for i = #was, 1, -1 do
                for j = #is, 1, -1 do
                    if was[i] and was[i].id == is[j].id then
                        table.insert(pairsOf, 1, { table.remove(was, i), table.remove(is, j) })
                    end
                end
            end
            while #was > 0 and #is > 0 do pairsOf[#pairsOf + 1] = { table.remove(was, 1), table.remove(is, 1) } end
            for _, xy in ipairs(pairsOf) do
                local x, y = xy[1], xy[2]
                if x.id ~= y.id or x.night ~= y.night or x.role ~= y.role then
                    out.moved[#out.moved + 1] = { key = k, from = x.text, to = y.text }
                end
            end
            for _, x in ipairs(was) do out.out[#out.out + 1] = { key = k, from = x.text } end
            for _, y in ipairs(is) do out.new[#out.new + 1] = { key = k, to = y.text } end
        end
    end
    return out
end

-- The publish dialog's lines about Plan.Changes, at most `max` names per kind ("" when nothing changes).
function Plan.ChangesText(ch, max)
    max = max or 8
    local lines = {}
    local function names(list, fmt)
        if #list == 0 then return end
        local parts = {}
        for i = 1, math.min(#list, max) do parts[#parts + 1] = fmt(list[i]) end
        if #list > max then parts[#parts + 1] = string.format("+%d more", #list - max) end
        return table.concat(parts, ", ")
    end
    local m = names(ch.moved, function(e) return short(e.key) .. ": " .. e.from .. " -> " .. e.to end)
    local o = names(ch.out, function(e) return short(e.key) end)
    local n = names(ch.new, function(e) return short(e.key) end)
    if m then lines[#lines + 1] = string.format("Moved (%d): %s", #ch.moved, m) end
    if o then lines[#lines + 1] = string.format("No longer seated (%d): %s", #ch.out, o) end
    if n then lines[#lines + 1] = string.format("Newly seated (%d): %s", #ch.new, n) end
    if #lines == 0 then return "" end
    return table.concat(lines, "\n") .. "\nThey see it on their Raid News card."
end

-- A plan as it may travel: checked shape and caps; nil when anything is off.
function Plan.Validate(v)
    if type(v) ~= "table" or type(v.week) ~= "number" or type(v.raids) ~= "table" or #v.raids > Plan.MAX_RAIDS then return nil end
    local out = { week = v.week, mode = v.mode == "keep" and "keep" or "fresh", raids = {}, reasons = {}, ev = {} }
    for _, r in ipairs(v.raids) do
        if type(r) ~= "table" or type(r.id) ~= "string" or (r.size ~= 10 and r.size ~= 20 and r.size ~= 40)
            or type(r.night) ~= "number" or r.night < 1 or r.night > 7 or type(r.gid) ~= "number"
            or type(r.seats) ~= "table" or #r.seats > r.size then return nil end
        local seats = {}
        for _, s in ipairs(r.seats) do
            if type(s) ~= "table" or type(s.k) ~= "string" or #s.k > 80 or not Org.ROLE_KEYS[s.r] then return nil end
            seats[#seats + 1] = { k = AmazingHub:LocalMemberKey(s.k), r = s.r }
        end
        out.raids[#out.raids + 1] = { id = r.id, size = r.size, gid = r.gid, night = r.night,
            lead = type(r.lead) == "string" and AmazingHub:LocalMemberKey(r.lead) or nil, seats = seats,
            second = r.second == true or nil, hand = r.hand == true or nil, of = type(r.of) == "string" and r.of or nil,
            -- the raid's own start hour and how much longer it could run (admin, 2026-12-15)
            st = (type(r.st) == "number" and r.st == floor(r.st) and r.st >= 0 and r.st <= 23) and r.st or nil,
            xt = (type(r.xt) == "number" and r.xt == floor(r.xt) and r.xt >= 1 and r.xt <= Plan.EXTRA_MAX) and r.xt or nil }
    end
    if type(v.reasons) == "table" then
        for k, bySize in pairs(v.reasons) do
            if type(k) == "string" and type(bySize) == "table" then
                local m = {}
                for size, why in pairs(bySize) do
                    if (size == 10 or size == 20 or size == 40) and type(why) == "string" and #why <= 60 then m[size] = why end
                end
                out.reasons[AmazingHub:LocalMemberKey(k)] = m
            end
        end
    end
    if type(v.ev) == "table" then
        for id, ev in pairs(v.ev) do if type(id) == "string" and type(ev) == "string" then out.ev[id] = ev end end
    end
    Plan.SortRaids(out.raids)
    return out
end

local function holder(plan, raidId, key)
    local raid = plan and raidOf(plan, raidId)
    if not raid then return nil end
    local i = seatIndex(raid, key)
    return i and raid.seats[i] or nil, raid
end

-- An answer is kept when its sender holds the seat in the plan this client has, and it is newer.
-- `y` = why they cannot (OrgRecord.lua, Record.WHY), when they said it.
local function takeAnswer(week, raidId, key, a, t, y)
    local plan = Plan.Published(week)
    if not holder(plan, raidId, key) then return false end
    if (a ~= "yes" and a ~= "no") or type(t) ~= "number" then return false end
    local ans = Plan.Answers(week)
    ans[raidId] = ans[raidId] or {}
    local held = ans[raidId][key]
    if held and held.t >= t then return false end
    ans[raidId][key] = { a = a, t = t, y = a == "no" and type(y) == "string" and #y == 1 and y or nil }
    record("Answer", raidId, key, a, t, y)
    return true
end
Plan.TakeAnswer = takeAnswer

-- Officers, from OrgInbox.lua: a week published on the website (`doc`, may be nil) and seat answers given there
-- (`answers` = { { id = raid, k = member, a = "yes"|"no", t } }). Kept when newer than what this client has, and then
-- sent once, as a week published here. A draft of this officer stays. Returns whether anything was new.
function Plan.FromWebsite(week, doc, answers)
    local o = db()
    if not isOfficer() or not o or type(week) ~= "number" then return false end
    local held, new = o.plans[week], false
    local v = type(doc) == "table" and Plan.Validate(doc.v) or nil
    if v and v.week == week and Org.DocNewer(held, doc) and not (type(held) == "table" and held.at >= doc.at) then
        for id, ev in pairs(v.ev) do o.events[id] = o.events[id] or ev end
        local mine = { rev = doc.rev, at = doc.at, by = type(doc.by) == "string" and doc.by:sub(1, 48) or "website", v = v }
        o.plans[week] = mine
        record("Plan", week, mine)
        -- two officers who get the same week before they hear each other make the same events
        withEvents(o, mine, held, function(raid) return ("p%s.%d"):format(raid.id, mine.rev) end)
        new = true
    end
    for _, e in ipairs(type(answers) == "table" and answers or {}) do
        if type(e) == "table" and type(e.id) == "string" and type(e.k) == "string"
            and takeAnswer(week, e.id, AmazingHub:LocalMemberKey(e.k), e.a, e.t) then new = true end
    end
    if not new then return false end
    Org.NoteHeard("p" .. week)
    sendPlan(week, o.plans[week])
    if Org.OnChanged then pcall(Org.OnChanged) end
    if AmazingHub.Guest and AmazingHub.Guest.Published then AmazingHub.Guest.Published() end
    return true
end

local function onPlan(env, sender)
    if not (AmazingHub.IsOfficerByName and AmazingHub:IsOfficerByName(sender)) then return end
    local d, o = env.data, db()
    if type(d) ~= "table" or not o then return end
    local v = Plan.Validate(d.v)
    if not v then return end
    Org.NoteHeard("p" .. v.week)
    -- An older officer passes the same plan on without the raids' own hours (st, xt) or `hand`: at the same revision
    -- and time, the copy that has them wins (admin, 2026-12-15).
    local held = o.plans[v.week]
    local function timed(plan)
        for _, r in ipairs(type(plan) == "table" and plan.raids or {}) do if r.st or r.xt or r.hand then return true end end
        return false
    end
    local sameButTimed = type(held) == "table" and held.rev == d.rev and held.at == d.at and timed(v) and not timed(held.v)
    if Org.DocNewer(held, d) or sameButTimed then
        o.plans[v.week] = { rev = d.rev, at = d.at, by = type(d.by) == "string" and d.by:sub(1, 48) or short(sender), v = v }
        for id, ev in pairs(v.ev or {}) do o.events[id] = ev end
        record("Plan", v.week, o.plans[v.week])
    end
    if type(d.ans) == "table" then
        for raidId, byKey in pairs(d.ans) do
            if type(byKey) == "table" then
                for key, a in pairs(byKey) do
                    -- the record also takes the answer of somebody whose seat went to a backup
                    if type(a) == "table" then record("Answer", raidId, AmazingHub:LocalMemberKey(key), a.a, a.t, a.y) end
                    if type(a) == "table" then takeAnswer(v.week, raidId, AmazingHub:LocalMemberKey(key), a.a, a.t, a.y) end
                end
            end
        end
    end
    if Org.OnChanged then pcall(Org.OnChanged) end
end

local function onAnswer(env, sender)
    local d = env.data
    if type(d) ~= "table" or type(d.w) ~= "number" or type(d.id) ~= "string" then return end
    local key = AmazingHub:LocalMemberKey(sender)
    local new = takeAnswer(d.w, d.id, key, d.a, d.t, d.y)
    if new and AmazingHub.OrgReport then AmazingHub.OrgReport.Heard(d.w, d.id, key, d.a, d.t, d.y) end
    if new and Org.OnChanged then pcall(Org.OnChanged) end
end

-- A seated member: "I'll be there" / "Can't make it". Also the calendar's own answer for the raid's event.
-- `why`: the reason for a "no" said before, one letter; the calendar has the "no" already. `fromCal`: the answer was
-- given in the calendar (Plan.FromCalendar).
function Plan.Answer(week, raidId, yes, why, fromCal)
    local key = Org.MyKey()
    local plan = Plan.Published(week)
    local seat = holder(plan, raidId, key)
    if not seat then return nil, "You hold no seat in that raid." end
    local a, t = yes and "yes" or "no", serverNow()
    local held = (Plan.Answers(week)[raidId] or {})[key]
    if (why or fromCal) and held then t = math.max(t, held.t + 1) end   -- a click in the same second is still the newer answer
    takeAnswer(week, raidId, key, a, t, why)
    publish("answer", { w = week, id = raidId, a = a, t = t, y = why }, "NORMAL")
    if AmazingHub.OrgReport then AmazingHub.OrgReport.Heard(week, raidId, key, a, t, why) end
    local o, Cal = db(), AmazingHub.Calendar
    local ev = o and o.events[raidId]
    if Cal and Cal.Rsvp and ev and not why and not fromCal then pcall(Cal.Rsvp, Cal, ev, a, Org.ROLE_KEYS[seat.r], true) end
    if Org.OnChanged then pcall(Org.OnChanged) end
    -- a guest's answer goes out soon (Features/Roster/Guest.lua; cleanup C4b, it wrapped this before)
    local G = AmazingHub.Guest
    if G and G.Is and G.Is() then G.Soon() end
    return a
end

-- "Going" or "Absent" on a raid's calendar event is the answer for its seat too (admin, 2026-12-28; Calendar:Rsvp).
-- "Tentative" says neither: the seat keeps the answer it has. Nothing for an event of no raid, or without a seat.
function Plan.FromCalendar(eventId, status)
    local o = db()
    if (status ~= "yes" and status ~= "no") or not o or type(o.events) ~= "table" then return nil end
    for raidId, ev in pairs(o.events) do
        local week = ev == eventId and tonumber(tostring(raidId):match("^(%d+)%-"))
        if week then
            local held = Plan.MyAnswer(week, raidId)
            if held and held.a == status then return nil end
            return (Plan.Answer(week, raidId, status == "yes", nil, true))
        end
    end
end

function Plan.MyAnswer(week, raidId)
    local a = Plan.Answers(week)[raidId]
    return a and a[Org.MyKey()] or nil
end

-- Officers: put a backup into the seat of `outKey` (who said no, or an open seat when outKey is nil).
function Plan.PutIn(week, raidId, outKey, inKey, role)
    if not isOfficer() then return nil, "Only officers and raid leads can put a backup in." end
    local plan = Plan.Published(week)
    if not plan then return nil end
    local copy = Plan.Copy(plan)
    local raid = raidOf(copy, raidId)
    if not raid then return nil end
    if outKey then
        local i = seatIndex(raid, outKey)
        if i then role = role or raid.seats[i].r; table.remove(raid.seats, i) end
        copy.reasons[outKey] = copy.reasons[outKey] or {}
        copy.reasons[outKey][raid.size] = Plan.CANNOT
    end
    if seatIndex(raid, inKey) then return nil end
    table.insert(raid.seats, { k = inKey, r = role or "D" })
    if copy.reasons[inKey] then copy.reasons[inKey][raid.size] = nil end
    return Plan.Publish(copy)
end

-- The week's raids for this character: seats (with the answer), backup chances, and reasons. others = the seats of the
-- player's other characters.
function Plan.Mine(week)
    local plan = Plan.Published(week)
    local key = Org.MyKey()
    local out = { seats = {}, backup = {}, reasons = {}, others = {} }
    if not plan or not key then return out end
    local mine = Org.Mine()
    local seatedNights, seatedSizes = {}, {}
    for _, raid in ipairs(plan.raids) do
        local i = seatIndex(raid, key)
        if i then
            out.seats[#out.seats + 1] = { raid = raid, role = raid.seats[i].r, answer = Plan.MyAnswer(week, raid.id) }
            seatedNights[raid.night], seatedSizes[raid.size] = true, true
        end
    end
    local group = AmazingHub.OrgAlts and AmazingHub.OrgAlts.Group(key) or { key }
    for g = 2, #group do
        for _, raid in ipairs(plan.raids) do
            local i = seatIndex(raid, group[g])
            if i then
                out.others[#out.others + 1] = { raid = raid, role = raid.seats[i].r, key = group[g], other = short(group[g]) }
                seatedNights[raid.night], seatedSizes[raid.size] = true, true
            end
        end
    end
    if type(mine) == "table" and not mine.off and mine.p ~= 0 then
        local keys = Org.WeekKeys(week)
        local sizes = AmazingHub.OrgPool and AmazingHub.OrgPool.sizesOf(mine.s) or {}
        for _, raid in ipairs(plan.raids) do
            local state = Org.StateOn(mine, raid.night, keys[raid.night])
            local wants = false
            for _, s in ipairs(sizes) do if s == raid.size then wants = true end end
            if wants and (state == "W" or state == "C" or state == "B") and not seatedNights[raid.night]
                and not seatedSizes[raid.size] then
                out.backup[#out.backup + 1] = raid
            end
        end
    end
    local told = {}   -- the plan names a player's reasons once, for one of the characters
    for _, k in ipairs(group) do
        for size, why in pairs(plan.reasons[k] or {}) do
            if not seatedSizes[size] and not told[size] then
                told[size] = true
                out.reasons[#out.reasons + 1] = { size = size, why = why }
            end
        end
    end
    table.sort(out.others, function(a, b) return a.raid.night < b.raid.night end)
    table.sort(out.seats, function(a, b) return a.raid.night < b.raid.night end)
    Plan.SortRaids(out.backup)
    table.sort(out.reasons, function(a, b) return a.size > b.size end)
    return out
end

----------------------------------------------------------------------
-- Catch-up: the plans in the digest, "want p<week>", and the calendar events re-sent (ORG_AUDIT item 5)
----------------------------------------------------------------------
local function weeksNow()
    local n = Org.WeekNum(serverNow())
    return { n, n + 1 }
end
Plan.WeeksNow = weeksNow

local function answerCount(week)
    local c = 0
    for _, byKey in pairs(Plan.Answers(week)) do for _ in pairs(byKey) do c = c + 1 end end
    return c
end

Org.DigestParts = Org.DigestParts or {}
table.insert(Org.DigestParts, function(d)
    d.p = {}
    for _, w in ipairs(weeksNow()) do
        local _, doc = Plan.Published(w)
        if doc then d.p[tostring(w)] = { r = doc.rev, a = answerCount(w) } end
    end
end)

Org.DigestChecks = Org.DigestChecks or {}
table.insert(Org.DigestChecks, function(d, lack)
    if type(d.p) ~= "table" then return end
    for _, w in ipairs(weeksNow()) do
        local e = d.p[tostring(w)]
        if type(e) == "table" and type(e.r) == "number" then
            local _, doc = Plan.Published(w)
            local myRev = doc and doc.rev or 0
            if e.r > myRev or (e.r == myRev and type(e.a) == "number" and e.a > answerCount(w)) then
                lack["p" .. w] = true
            end
        end
    end
end)

Org.Answerers = Org.Answerers or {}
Org.Answerers.p = function(kind)
    local w = tonumber(kind:match("^p(%d+)$"))
    if not w then return false end
    local _, doc = Plan.Published(w)
    if not doc then return false end
    publish("plan", { rev = doc.rev, at = doc.at, by = doc.by, v = doc.v, ans = Plan.Answers(w) }, "NORMAL")
    return true
end

Org.Handlers = Org.Handlers or {}
Org.Handlers.plan = onPlan
Org.Handlers.answer = onAnswer

-- Officers: the plan's calendar events again, at the revision each already has, so a client that missed one
-- (offline when it was made, or an older pack) gets it; clients that have it drop the copy.
local lastResend = -1e9
function Plan.ResendEvents(force)
    if not isOfficer() then return 0 end
    local now = serverNow()
    if not force and now - lastResend < Plan.RESEND_EVERY then return 0 end
    local Cal, SS, o = AmazingHub.Calendar, AmazingHub.SyncService, db()
    if not (Cal and Cal.GetEvents and SS and SS.GetRevision and o) then return 0 end
    lastResend = now
    local events, sent = Cal:GetEvents(), 0
    for _, w in ipairs(weeksNow()) do
        local plan = Plan.Published(w)
        for _, raid in ipairs(plan and plan.raids or {}) do
            local id = o.events[raid.id]
            local e = id and events[id]
            local ok, rev = pcall(SS.GetRevision, SS, "event", id)
            if e and ok and type(rev) == "number" and rev > 0 then
                SS:Publish("event", e.canceled and "cancel" or "update", e.canceled and { id = id } or { event = {
                    id = e.id, title = e.title, when = e.when, size = e.size, note = e.note, kind = e.kind,
                    author = e.author, createdAt = e.createdAt, shareAlliance = e.shareAlliance, series = e.series,
                } }, { rev = rev })
                sent = sent + 1
            end
        end
    end
    return sent
end
Org.AfterAnswer = Org.AfterAnswer or {}
table.insert(Org.AfterAnswer, Plan.ResendEvents)

-- 2026-12-09 (admin): a planned raid's calendar event is shown only to the players seated in it (any character of
-- this account), officers included; the rest of the guild does not see it and cannot answer it. Raids > This week
-- and the Draft still show every raid. True when `e` is a plan's event and none of my characters has a seat.
function Plan.HideEvent(e)
    local o = db()
    if type(e) ~= "table" or not e.id or not o or type(o.events) ~= "table" then return false end
    local raidId
    for rid, ev in pairs(o.events) do
        if ev == e.id then raidId = rid; break end
    end
    if not raidId then return false end
    local plan = Plan.Published(tonumber(tostring(raidId):match("^(%d+)%-")))
    local raid = plan and raidOf(plan, raidId)
    if not raid then return true end
    return not Plan.HasMySeat(raid)
end

-- Whether one of this account's characters (the one logged in, or any that signed up here) has a seat in `raid`.
function Plan.HasMySeat(raid)
    local o, mine = db(), {}
    local me = Org.MyKey and Org.MyKey()
    if me then mine[me] = true end
    for key in pairs(o and type(o.mine) == "table" and o.mine or {}) do mine[key] = true end
    for _, s in ipairs(type(raid) == "table" and raid.seats or {}) do
        if mine[s.k] then return true end
    end
    return false
end
AmazingHub.OrgHideEvent = function(e) local ok, hide = pcall(Plan.HideEvent, e); return ok and hide or false end

-- The upcoming list (next raid, dashboard, digest) leaves those events out (Calendar:GetUpcoming hands its list to
-- Plan.Upcoming; cleanup C4b, Raids, it wrapped it before); the month view does too (a patch of
-- Features/Raids/CalendarPanel.lua).
function Plan.Upcoming(list)
    local out = {}
    for _, e in ipairs(list) do
        if not AmazingHub.OrgHideEvent(e) then out[#out + 1] = e end
    end
    return out
end

return Plan
