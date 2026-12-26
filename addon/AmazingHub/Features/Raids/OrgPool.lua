----------------------------------------------------------------------
-- Amazing Hub - raid organisation, the pool and the planning numbers (Amazing Forever Guild Pack; our own file)
-- docs/dev/archive/organisation-instructions.md sections 3 and 9 (Planning), phase O3. Pure: the caller hands in the
-- sign-ups, the roster, the approved leads, the settings and the week's dates; nothing here calls the game.
----------------------------------------------------------------------
local Pool = {}
if type(AmazingHub) == "table" then AmazingHub.OrgPool = Pool end

local floor = math.floor
local Org   -- the data module, for its pure helpers (StateOn, IsStale); set by Pool.Use or found on AmazingHub
function Pool.Use(org) Org = org end
local function org() return Org or (type(AmazingHub) == "table" and AmazingHub.Org) end

local WORDS = { [0] = "no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten" }
local function word(n) return WORDS[n] or tostring(n) end
Pool.word = word

local function rolesOf(r)
    local out = {}
    for i = 1, #(r or "") do out[i] = r:sub(i, i) end
    return out
end

Pool.WAIT_DAYS = 14   -- a guest nobody accepted drops off the list after this

local function sizesOf(s)
    local out = {}
    for _, raid in ipairs({ { 1, 10 }, { 2, 20 }, { 4, 40 } }) do
        if floor((s or 0) / raid[1]) % 2 == 1 then out[#out + 1] = raid[2] end
    end
    return out
end
Pool.sizesOf = sizesOf

-- signups = db.org.signups ({ [key] = { rec, src, by, got } }); roster = Org.Roster() ({ [key] = { name, level,
-- class, seen } }); members = db.members (gear: avgIlvl); leads = { [key] = true }; keys = the week's 7 dates.
-- accepted = Org.Guests(). links = { [alt] = main }: a player's characters share one sign-up (OrgAlts.lua); each entry
-- names its `player`, its `prio` (1-3) and, with several of theirs raiding, `several`. Returns { pool = entries for the solver (guild members), guests = accepted guests' entries,
-- all = both, waiting, stale, low, gone, withdrawn } (the last lists of { key, name, why }).
function Pool.Build(signups, roster, members, leads, cfg, keys, now, accepted, links)
    local O = org()
    local out = { pool = {}, guests = {}, all = {}, waiting = {}, stale = {}, low = {}, gone = {}, withdrawn = 0 }
    leads, members = leads or {}, members or {}
    local nameToKey = {}
    for key, m in pairs(roster or {}) do
        local short = m.name and (m.name:match("^([^-]+)") or m.name)
        if short then nameToKey[short:lower()] = key end
    end
    local who, lastSeen, live = {}, {}, {}
    local Alts = type(AmazingHub) == "table" and AmazingHub.OrgAlts
    if Alts and links then
        local recs = {}
        for key, e in pairs(signups or {}) do if type(e) == "table" and type(e.rec) == "table" then recs[key] = e.rec end end
        recs, who = Alts.Merge(recs, links, function(name) return nameToKey[name:lower()] end)
        signups = {}
        for key, rec in pairs(recs) do
            signups[key] = { rec = rec }
            if not rec.off and rec.p ~= 0 then live[who[key]] = (live[who[key]] or 0) + 1 end
        end
        -- who plays any of their characters is around
        for key, m in pairs(roster or {}) do
            local id = links[key] or key
            if m.seen then lastSeen[id] = math.max(lastSeen[id] or 0, m.seen) end
        end
    end
    -- the members somebody would like to raid with, by key (admin, 2026-12-15: up to three)
    local function buddiesOf(rec)
        local found
        for _, name in ipairs({ rec.b or false, rec.b2 or false, rec.b3 or false }) do
            local k = name and nameToKey[name:lower()]
            if k then found = found or {}; found[#found + 1] = k end
        end
        return found
    end
    for key, e in pairs(signups or {}) do
        local rec = type(e) == "table" and e.rec
        local m = roster and roster[key]
        local name = m and m.name and (m.name:match("^([^-]+)") or m.name) or (key:match("^([^-]+)") or key)
        if type(rec) ~= "table" or rec.p == 0 and not rec.off then
            -- nothing, or not raiding on this one
        elseif rec.off then
            if not live[who[key]] then out.withdrawn = out.withdrawn + 1 end
        elseif not m and rec.gc and next(roster or {}) then   -- a guest: class and level are in the sign-up
            local entry = { id = key, name = name, cls = rec.gc, roles = rolesOf(rec.r), lead = false, offered = false,
                sizes = sizesOf(rec.s), max_nights = rec.n, ilvl = 0, level = rec.gl, satout = false, rec = rec,
                guest = true, avail = "", signed = O.SignedAt(rec), style = O.StyleOf(rec) }
            for i = 1, 7 do entry.avail = entry.avail .. O.StateOn(rec, i, keys[i]) end
            if accepted and accepted[key] then
                if type(rec.gl) ~= "number" or rec.gl < cfg.minLevel then
                    out.low[#out.low + 1] = { key = key, name = name, why = "level " .. tostring(rec.gl) }
                elseif O.IsStale(rec, now, nil, cfg) then
                    out.stale[#out.stale + 1] = { key = key, name = name, rec = rec, guest = true,
                        why = "guest, not confirmed for " .. cfg.staleDays .. " days" }
                else
                    out.guests[#out.guests + 1] = entry
                end
            elseif now - (rec.ok or rec.at) <= Pool.WAIT_DAYS * 86400 then
                out.waiting[#out.waiting + 1] = entry
            end
        elseif not m then
            out.gone[#out.gone + 1] = { key = key, name = name, why = "not in the guild" }
        elseif type(m.level) == "number" and m.level < cfg.minLevel then
            out.low[#out.low + 1] = { key = key, name = name, why = "level " .. m.level }
        elseif O.IsStale(rec, now, m.seen and lastSeen[who[key]] or m.seen, cfg) then
            local seen = m.seen and lastSeen[who[key]] or m.seen
            local unseen = seen and now - seen > cfg.seenDays * 86400
            out.stale[#out.stale + 1] = { key = key, name = name, rec = rec,
                why = unseen and ("not seen for " .. cfg.seenDays .. " days") or ("not confirmed for " .. cfg.staleDays .. " days") }
        else
            local w = ""
            for i = 1, 7 do w = w .. O.StateOn(rec, i, keys[i]) end
            local mem = members[key]
            out.pool[#out.pool + 1] = {
                id = key, name = name, cls = m.class or "?", roles = rolesOf(rec.r), lead = (rec.l and leads[key]) and true or false,
                offered = rec.l and true or false, reserve = rec.e == true and not rec.l, sizes = sizesOf(rec.s), max_nights = rec.n, avail = w,
                ilvl = (type(mem) == "table" and tonumber(mem.avgIlvl)) or 0, level = m.level, satout = false,
                buddies = buddiesOf(rec), rec = rec, style = O.StyleOf(rec),
                signed = O.SignedAt(rec), player = who[key] or key, prio = rec.p or 1, several = (live[who[key]] or 1) > 1,
            }
        end
    end
    local byName = function(a, b) return a.name < b.name end
    table.sort(out.guests, byName); table.sort(out.waiting, byName)
    table.sort(out.pool, byName); table.sort(out.stale, byName); table.sort(out.low, byName); table.sort(out.gone, byName)
    for _, p in ipairs(out.pool) do out.all[#out.all + 1] = p end
    for _, p in ipairs(out.guests) do out.all[#out.all + 1] = p end
    return out
end

local function has(list, v)
    for _, x in ipairs(list) do if x == v then return true end end
    return false
end

-- One entry per player: their best liked character at the seat level, with what any of theirs can do. `low`: none is there yet.
function Pool.Players(pool, cfg)
    local out, by = {}, {}
    for _, p in ipairs(pool) do
        local low = type(p.level) == "number" and p.level < cfg.seatLevel
        local id = p.player or p.id or p
        local e = by[id]
        if not e then
            e = { low = low, prio = p.prio or 1 }
            for k, v in pairs(p) do e[k] = v end
            by[id], out[#out + 1] = e, e
        elseif e.low and not low or e.low == low then
            local first = e.low and not low or (p.prio or 1) < e.prio
            local a, b = first and p or e, first and e or p
            local roles = {}
            for _, r in ipairs(a.roles) do roles[#roles + 1] = r end
            if e.low == low then for _, r in ipairs(b.roles) do if not has(roles, r) then roles[#roles + 1] = r end end end
            e.roles, e.prio, e.low = roles, a.prio or 1, low
            e.lead, e.offered, e.reserve = e.lead or p.lead, e.offered or p.offered, e.reserve or p.reserve
        end
    end
    return out
end

-- The pool in numbers, and the one line that names what limits the raids most (section 9: "8 can tank: enough
-- for four 10s"). Counts only raiders at the seat level; those below are counted apart.
function Pool.Numbers(built, cfg)
    local n = { signed = 0, stale = #built.stale, low = #built.low, below = 0, first = { T = 0, H = 0, D = 0 },
        tank = 0, heal = 0, leads = 0, offered = 0, reserve = 0, competitive = 0, relaxed = 0, wants = { [10] = 0, [20] = 0, [40] = 0 } }
    for _, p in ipairs(Pool.Players(built.pool, cfg)) do
        if p.low then
            n.below = n.below + 1
        else
            n.signed = n.signed + 1
            local f = p.roles[1]
            if f then n.first[f] = n.first[f] + 1 end
            if has(p.roles, "T") then n.tank = n.tank + 1 end
            if has(p.roles, "H") then n.heal = n.heal + 1 end
            if p.lead then n.leads = n.leads + 1 elseif p.offered then n.offered = n.offered + 1
            elseif p.reserve then n.reserve = n.reserve + 1 end
            if p.style == "C" then n.competitive = n.competitive + 1 elseif p.style == "R" then n.relaxed = n.relaxed + 1 end
            for _, s in ipairs(p.sizes) do n.wants[s] = n.wants[s] + 1 end
        end
    end
    -- how many 10s each scarce part could carry; the smallest names the bottleneck
    local byTank = floor(n.tank / math.max(1, cfg.t10min))
    local byHeal = floor(n.heal / math.max(1, cfg.h10))
    local tens = function(k) return k == 1 and "one 10" or (word(k) .. " 10s") end
    if n.signed == 0 then
        n.line = "Nobody has signed up yet."
    elseif byTank <= byHeal then
        n.line = string.format("%d can tank: enough for %s.", n.tank, tens(byTank))
    else
        n.line = string.format("%d can heal: enough for %s.", n.heal, tens(byHeal))
    end
    -- a raid can be planned without a lead (admin, 2026-12-09), but somebody has to be found
    local lead = n.leads + n.reserve
    if n.signed > 0 and lead < math.min(byTank, byHeal) then
        n.line = n.line .. string.format(" %s can lead (%d in reserve): other raids are planned without a lead.",
            lead == 0 and "Nobody" or tostring(lead), n.reserve)
        if n.offered > 0 then n.line = n.line .. string.format(" %d more offered to lead.", n.offered) end
    end
    return n
end

-- Nights against roles: per night of the week, how many are on want, can and backup only, and of those on want
-- or can, how many can tank, heal, or deal damage.
function Pool.Nights(pool, cfg)
    local rows = {}
    for i = 1, 7 do rows[i] = { W = 0, C = 0, B = 0, T = 0, H = 0, D = 0 } end
    for _, p in ipairs(cfg and Pool.Players(pool, cfg) or pool) do
        if not p.low then
            for i = 1, 7 do
                local s = p.avail:sub(i, i)
                local r = rows[i]
                if r[s] then r[s] = r[s] + 1 end
                if s == "W" or s == "C" then
                    for _, role in ipairs(p.roles) do r[role] = r[role] + 1 end
                end
            end
        end
    end
    return rows
end

-- The list's filter: the text in the name (any case), and "lead offers only".
function Pool.Filter(entries, text, leadsOnly)
    local out, want = {}, (text or ""):lower()
    for _, e in ipairs(entries) do
        if (want == "" or e.name:lower():find(want, 1, true)) and (not leadsOnly or e.offered or e.reserve) then out[#out + 1] = e end
    end
    return out
end

-- The solver's settings from the officers' cfg.
function Pool.SolverSettings(cfg)
    return {
        templates = {
            [10] = { tmin = cfg.t10min, tmax = cfg.t10max, heal = cfg.h10 },
            [20] = { tmin = cfg.t20min, tmax = cfg.t20max, heal = cfg.h20 },
            [40] = { tmin = cfg.t40min, tmax = cfg.t40max, heal = cfg.h40 },
        },
        minFill = { [10] = cfg.fill10 / 100, [20] = cfg.fill20 / 100, [40] = cfg.fill40 / 100 },
        weights = { want = cfg.w_want, can = cfg.w_can, role = { cfg.w_role1, cfg.w_role2, cfg.w_role3 },
            satout = cfg.w_satout, buddy = cfg.w_buddy, class_missing = cfg.w_class_missing,
            class_extra = cfg.w_class_extra, scarce = cfg.w_scarce, seat_missing = cfg.w_seat_missing,
            tank_missing = cfg.w_tank_missing, style = cfg.w_style, reliable = cfg.w_reliable, prio = { cfg.w_prio1, cfg.w_prio2, cfg.w_prio3 } },
        classCut = cfg.classCut,
        tries = cfg.tries, seatLevel = cfg.seatLevel,
    }
end

return Pool
