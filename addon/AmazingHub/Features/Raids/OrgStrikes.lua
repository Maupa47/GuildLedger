----------------------------------------------------------------------
-- Amazing Hub - raid organisation, strikes: what declines and no-shows cost (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-26: every decline between publishing and the raid's start counts; right after publishing and shortly
--   before the raid cost most ("Both ends"), and the more often, the worse. Read from the record (OrgRecord.lua), kept
--   nowhere: a corrected record corrects the strikes. Per player, not per character. The website works them out the same
--   way (web/amazing_web/reliability.py); addon/tests/strikes_cases.json holds the cases both must pass.
----------------------------------------------------------------------
local Org, Record = AmazingHub.Org, AmazingHub.OrgRecord
local Strikes = {}
AmazingHub.OrgStrikes = Strikes

local DAY, HOUR = 86400, 3600
Strikes.WEEKS = 8                       -- a raid older than this counts no more
Strikes.NOSHOW = 4
Strikes.HIGH, Strikes.LOW = 3, 1        -- a decline: HIGH at publishing, falling to LOW over a day; HIGH again at the end
Strikes.EARLY, Strikes.END = DAY, 12 * HOUR
Strikes.STEP, Strikes.MOST = 0.5, 3     -- each further one within WEEKS costs half as much again, three times at most
Strikes.CAME = 1                        -- a raid attended takes this away

local function serverNow() return type(GetServerTime) == "function" and GetServerTime() or time() end
local function owner(key)
    local LP = AmazingHub.LootPack
    return LP and LP.Owner and LP.Owner(key) or key
end

-- What one decline costs by itself. `d` = Record.Result's { at, after }; without them (an officer's word, or a plan from
-- before the record) only what is known counts.
function Strikes.Decline(rec, d)
    local cost = Strikes.LOW
    if d.after and d.after < Strikes.EARLY then
        cost = Strikes.HIGH - (Strikes.HIGH - Strikes.LOW) * d.after / Strikes.EARLY
    end
    if d.at and rec.st - d.at <= Strikes.END then cost = Strikes.HIGH end
    return cost
end

local function round(x) return math.floor(x * 10 + 0.5) / 10 end

-- { [player's key] = { key, seats, came, late, left, declined, noshow, excused, strikes, bad (what counts now), last, list } }.
-- seats = came + declined + noshow + excused; last = the newest raid with a seat; list = every raid, oldest first:
-- { rec, row, key (the character), what, d, cost (its part of the strikes, nil when none) }.
function Strikes.Of(nights, now)
    local out, recs = {}, {}
    for _, rec in pairs(nights or {}) do recs[#recs + 1] = rec end
    table.sort(recs, function(a, b) if a.st ~= b.st then return a.st < b.st end return a.id < b.id end)
    for _, rec in ipairs(recs) do
        local keys = {}
        for k in pairs(rec.r) do keys[#keys + 1] = k end
        table.sort(keys)
        for _, k in ipairs(keys) do
            local what, d = Record.Result(rec, rec.r[k], now)
            if what then
                local who = owner(k)
                local p = out[who]
                if not p then
                    p = { key = who, seats = 0, came = 0, late = 0, left = 0, declined = 0, noshow = 0, excused = 0,
                        strikes = 0, bad = 0, list = {} }
                    out[who] = p
                end
                local e = { rec = rec, row = rec.r[k], key = k, what = what, d = d }
                p.list[#p.list + 1] = e
                if p[what] then   -- not: moved, extra, pending, unknown
                    p[what] = p[what] + 1
                    p.seats = p.seats + 1
                    p.last = rec.st
                end
                if d.late then p.late = p.late + 1 end
                if d.left then p.left = p.left + 1 end
                if rec.st > now - Strikes.WEEKS * 7 * DAY then
                    local cost = what == "noshow" and Strikes.NOSHOW or what == "declined" and Strikes.Decline(rec, d)
                    if cost then
                        cost = cost * math.min(Strikes.MOST, 1 + Strikes.STEP * p.bad)
                        p.bad = p.bad + 1
                        e.cost = cost
                        p.strikes = p.strikes + cost
                    elseif what == "came" or what == "extra" then
                        local off = math.min(p.strikes, Strikes.CAME)   -- never below nothing: coming is no credit for later
                        if off > 0 then e.cost = -off end
                        p.strikes = p.strikes - off
                    end
                end
            end
        end
    end
    for _, p in pairs(out) do p.strikes = round(p.strikes) end
    return out
end

function Strikes.Now() return Strikes.Of(Record.Nights(), serverNow()) end

-- "2 declines, 1 no-show in 8 weeks", or nil when nothing counts.
function Strikes.Line(p)
    local n = { declined = 0, noshow = 0 }
    for _, e in ipairs(p and p.list or {}) do if e.cost and e.cost > 0 then n[e.what] = n[e.what] + 1 end end
    local parts = {}
    if n.declined > 0 then parts[1] = n.declined .. (n.declined == 1 and " decline" or " declines") end
    if n.noshow > 0 then parts[#parts + 1] = n.noshow .. (n.noshow == 1 and " no-show" or " no-shows") end
    return #parts > 0 and table.concat(parts, ", ") .. " in " .. Strikes.WEEKS .. " weeks" or nil
end

local function span(s)
    if s < HOUR then return math.max(1, math.floor(s / 60)) .. " min" end
    if s < 2 * DAY then return math.floor(s / HOUR) .. " h" end
    return math.floor(s / DAY) .. " days"
end

-- One raid's result in words, for the Data tab and its export.
function Strikes.Words(e)
    local d, rec, what = e.d or {}, e.rec, e.what
    if what == "came" then
        return "Came" .. (d.late and ", late" or "") .. (d.left and ", left early" or "")
    elseif what == "declined" then
        local t = "Declined"
        if d.after then t = t .. " " .. span(d.after) .. " after publishing" end
        if d.at and rec.st - d.at <= Strikes.END then t = t .. ", " .. span(math.max(60, rec.st - d.at)) .. " before the raid" end
        local why = e.row.y and Record.WHY[e.row.y.s]
        return t .. (why and " (" .. why .. ")" or "") .. (d.by and " (" .. d.by .. ")" or "")
    elseif what == "noshow" then
        return "No-show" .. (d.online and ", was online" or "") .. (d.by and " (" .. d.by .. ")" or "")
    elseif what == "excused" then
        return "Excused by " .. tostring(d.by)
    end
    return ({ moved = "Seat taken back by an officer", extra = "Came without a seat", pending = "Not over yet",
        unknown = "Raid not recorded" })[what] or what
end

return Strikes
