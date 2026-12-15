----------------------------------------------------------------------
-- Amazing Hub - raid organisation, the solver (Amazing Forever Guild Pack; our own file, not upstream)
-- docs/dev/archive/organisation-instructions.md section 7, phase O1. A port of tools/roster-sim/solver.py, function by
-- function and with its names; where the two differ, the prototype is right. Not ported: the weight `stay` and
-- `old_gids` (kept groups replaced them). New here: the level reason, pinning a raider to a raid and role or
-- out of one, a raid kept whole (pins.locked: its members are busy that night and in that size, its number is
-- taken; the raid itself is not in the result, the draft puts it back), and running the tries one at a time
-- (OrgSolver.Start / run:Step) so the window stays usable.
-- Pure: plain tables in, plain tables out; no game call, no frame, no saved data, no global but the module.
----------------------------------------------------------------------
local S = {}
if type(AmazingHub) == "table" then AmazingHub.OrgSolver = S end   -- tests take the file's return value

local floor = math.floor

S.CLASS_CUT = 5     -- a 10 wants this many classes (admin, 2026-12-09; the prototype: 6)
S.DAYS = { "Wed", "Thu", "Fri", "Sat", "Sun", "Mon", "Tue" }
S.ORDER = { 40, 20, 10 }   -- decision 9

-- Seats per raid size (decision 8). Tanks are a range; the rest is damage.
S.TEMPLATES = {
    [40] = { tmin = 4, tmax = 6, heal = 8 },
    [20] = { tmin = 3, tmax = 4, heal = 4 },
    [10] = { tmin = 2, tmax = 2, heal = 2 },
}
S.WEIGHTS = {
    want = 10,            -- seated on a day marked "want"
    can = 3,              -- seated on a day marked "can"
    role = { 4, 2, 0 },   -- first, second, third choice of role
    satout = 8,           -- sat out last week: placed first
    buddy = 5,            -- "I'd like to raid with ..." is in the group
    class_missing = 20,   -- a new class while a 10 has fewer than CLASS_CUT classes
    class_extra = 3,      -- a new class above six
    scarce = 6,           -- a possible tank or healer used up as damage while those are short
    seat_missing = 15,    -- an empty tank or healer seat
    lead_missing = 25,    -- a raid without a lead, in the week's value (not in the prototype: there it was no raid)
    lead_reserve = 10,    -- a raid led by a reserve lead
}
S.MIN_FILL = { [40] = 0.6, [20] = 0.9, [10] = 0.9 }   -- decision 10
S.TRIES, S.JITTER, S.SEAT_LEVEL = 30, 4, 60

S.REASONS = {
    level = "not level 60 yet",
    nights = "maximum nights reached",
    free = "no free night left",
    none = "no raid on your nights",
    roles = "no seat in your roles",
    fault = "seat open, not filled",   -- the prototype's own check: a solver fault if it ever shows
}

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------
-- Python's round(): halves go to the even neighbour (the prototype's scarcity uses it).
local function pyround(x)
    local f = floor(x)
    local d = x - f
    if d > 0.5 then return f + 1 end
    if d < 0.5 then return f end
    return (f % 2 == 0) and f or f + 1
end
S.pyround = pyround

local function indexOf(list, v)
    for i = 1, #list do if list[i] == v then return i end end
    return nil
end

local function hasRole(p, role) return indexOf(p.roles, role) ~= nil end

-- A seeded generator (Park-Miller, exact in doubles): the same seed gives the same week on every client.
function S.NewRandom(seed)
    local x = floor(tonumber(seed) or 1) % 2147483647
    if x <= 0 then x = x + 2147483646 end
    return function()
        x = (x * 48271) % 2147483647
        return x / 2147483647
    end
end

----------------------------------------------------------------------
-- Players: the solver's own copies, with solve state (nights, placed)
----------------------------------------------------------------------
-- In: { id, cls, roles = {"T","D"}, lead, sizes = {10, 20}, max_nights, avail = "WCNNWCB", ilvl, satout,
--       buddy = id, level }. Unknown or bad fields fall back to harmless values.
local function makePlayer(src)
    local p = {
        id = src.id, cls = src.cls or "?", roles = {}, lead = src.lead and true or false,
        reserve = src.reserve and not src.lead and true or false, sizes = {},
        max_nights = tonumber(src.max_nights) or 0, avail = {}, ilvl = tonumber(src.ilvl) or 0,
        satout = src.satout and true or false, buddy = src.buddy, level = tonumber(src.level),
        signed = tonumber(src.signed), nights = {}, nightCount = 0, placed = {}, out = {},
    }
    for _, r in ipairs(src.roles or {}) do
        if (r == "T" or r == "H" or r == "D") and not indexOf(p.roles, r) then p.roles[#p.roles + 1] = r end
    end
    for _, s in ipairs(src.sizes or {}) do p.sizes[s] = true end
    local w = type(src.avail) == "string" and src.avail or ""
    for n = 1, 7 do
        local c = w:sub(n, n)
        p.avail[n] = (c == "W" or c == "C" or c == "B") and c or "N"
    end
    return p
end

local function addNight(p, n)
    if not p.nights[n] then p.nights[n] = true; p.nightCount = p.nightCount + 1 end
end
local function dropNight(p, n)
    if p.nights[n] then p.nights[n] = nil; p.nightCount = p.nightCount - 1 end
end

local function reset(players)
    for _, p in ipairs(players) do p.nights, p.nightCount, p.placed = {}, 0, {} end
end

-- A raid kept whole (admin, 2026-12-15): its members count as seated that night and in that size before
-- anything else is formed, so the rest of the week is planned around them.
local function applyLocked(ctx)
    for _, lk in ipairs(ctx.locked) do
        for _, m in ipairs(lk.members) do
            local p, role = m[1], m[2]
            addNight(p, lk.night)
            p.placed[lk.size] = { lk.gid, lk.night, role }
        end
    end
end

----------------------------------------------------------------------
-- Roster: one raid being built
----------------------------------------------------------------------
local Roster = {}
Roster.__index = Roster

local function newRoster(ctx, size, night, gid)
    return setmetatable({ ctx = ctx, size = size, night = night, gid = gid, members = {}, ids = {}, classes = {},
        nclasses = 0, count = { T = 0, H = 0, D = 0 }, has_lead = false, has_reserve = false, score = 0 }, Roster)
end

function Roster:add(p, role, s)
    self.members[#self.members + 1] = { p, role }
    self.ids[p.id] = true
    if not self.classes[p.cls] then self.classes[p.cls] = true; self.nclasses = self.nclasses + 1 end
    self.count[role] = self.count[role] + 1
    self.has_lead = self.has_lead or p.lead
    self.has_reserve = self.has_reserve or p.reserve
    self.score = self.score + s
end

function Roster:_flex_left()
    -- Seats that are neither reserved for the minimum of tanks nor for the healers.
    local t = self.ctx.T[self.size]
    local extra = math.max(0, self.count.T - t.tmin)
    return self.size - t.tmin - t.heal - self.count.D - extra
end

function Roster:room(role)
    local t = self.ctx.T[self.size]
    if #self.members >= self.size then return false end
    if role == "T" then
        return (self.count.T < t.tmax and self:_flex_left() > 0) or self.count.T < t.tmin
    end
    if role == "H" then return self.count.H < t.heal end
    return self:_flex_left() > 0
end

function Roster:open_seats()
    local t = self.ctx.T[self.size]
    local mt = math.max(0, t.tmin - self.count.T)
    local mh = math.max(0, t.heal - self.count.H)
    return { T = mt, H = mh, D = self.size - #self.members - mt - mh }
end

function Roster:viable()
    return #self.members >= self.ctx.minFill[self.size] * self.size - 1e-9
        and self.count.T >= 1 and self.count.H >= 1
end

function Roster:complete() return #self.members == self.size end

----------------------------------------------------------------------
-- The prototype's functions
----------------------------------------------------------------------
local function eligible(p, size, night, gid)
    if not p.sizes[size] or p.placed[size] then return false end
    local a = p.avail[night]
    if a ~= "W" and a ~= "C" then return false end
    if p.nights[night] or p.nightCount >= p.max_nights then return false end
    if gid ~= nil and p.out[size] and p.out[size][gid] then return false end   -- kept out of this raid (pin)
    return true
end
S.eligible = eligible

local function seat_score(ctx, p, role, r, scarce)
    local W = ctx.W
    local s = (p.avail[r.night] == "W") and W.want or W.can
    s = s + W.role[indexOf(p.roles, role)]
    if p.satout then s = s + W.satout end
    if not r.classes[p.cls] then
        if r.size == 10 then
            s = s + ((r.nclasses < r.ctx.classCut) and W.class_missing or W.class_extra)
        else
            s = s + 1
        end
    end
    if p.buddy ~= nil and r.ids[p.buddy] then s = s + W.buddy end
    if role == "D" and scarce then
        if hasRole(p, "T") and scarce.T then s = s - W.scarce end
        if hasRole(p, "H") and scarce.H then s = s - W.scarce end
    end
    if ctx.jitter and ctx.jitter > 0 then s = s + ctx.rng() * ctx.jitter end
    return s
end

local function build_roster(ctx, players, size, night, gid, scarce, keep)
    if ctx.pause then ctx.pause() end   -- a frame's time is up: go on next frame (S.Start)
    local cands = {}
    for _, p in ipairs(players) do
        if eligible(p, size, night, gid) then cands[#cands + 1] = p end
    end
    if #cands == 0 then return nil end
    local t = ctx.T[size]
    local r = newRoster(ctx, size, night, gid)
    -- kept members (keep groups) and pinned raiders take their seat first when they can still come
    for _, kr in ipairs(keep or {}) do
        local p, role = kr[1], kr[2]
        if not r.ids[p.id] and eligible(p, size, night, gid) and hasRole(p, role) and r:room(role) then
            r:add(p, role, seat_score(ctx, p, role, r, scarce))
        end
    end

    local function best(roles, pool)
        local top, top_s, top_role
        for _, p in ipairs(pool) do
            if not r.ids[p.id] then
                for _, role in ipairs(roles) do
                    if hasRole(p, role) and r:room(role) then
                        local s = seat_score(ctx, p, role, r, scarce)
                        if top_s == nil or s > top_s then top, top_s, top_role = p, s, role end
                    end
                end
            end
        end
        return top, top_s, top_role
    end

    -- 1. the raid lead, in the role they like best
    if not r.has_lead then
        local leads = {}
        for _, c in ipairs(cands) do if c.lead then leads[#leads + 1] = c end end
        local p, s, role = best({ "T", "H", "D" }, leads)
        if p == nil and not r.has_reserve then   -- a reserve lead; else the raid is planned without one (admin, 2026-12-09)
            local spare = {}
            for _, c in ipairs(cands) do if c.reserve then spare[#spare + 1] = c end end
            p, s, role = best({ "T", "H", "D" }, spare)
        end
        if p == nil and ctx.needLead then return nil end   -- the prototype's rule (tests)
        if p ~= nil then r:add(p, role, s) end
    end
    -- 2. the scarce seats first: tanks to the minimum, then healers
    while r.count.T < t.tmin do
        local p, s, role = best({ "T" }, cands)
        if p == nil then break end
        r:add(p, role, s)
    end
    while r.count.H < t.heal do
        local p, s, role = best({ "H" }, cands)
        if p == nil then break end
        r:add(p, role, s)
    end
    -- 3. everybody else: damage, or one more tank up to the maximum for those who tank first
    while #r.members < size do
        local top, top_s, top_role
        for _, p in ipairs(cands) do
            if not r.ids[p.id] then
                local options = {}
                if hasRole(p, "D") and r:room("D") then options[#options + 1] = "D" end
                if p.roles[1] == "T" and r.count.T >= t.tmin and r:room("T") then options[#options + 1] = "T" end
                for _, role in ipairs(options) do
                    local s = seat_score(ctx, p, role, r, scarce)
                    if top_s == nil or s > top_s then top, top_s, top_role = p, s, role end
                end
            end
        end
        if top == nil then break end
        r:add(top, top_role, top_s)
    end
    local o = r:open_seats()
    -- an empty tank seat costs more than a healer's: tanks are the hardest to find (admin, 2026-12-09)
    r.score = r.score - (ctx.W.tank_missing or ctx.W.seat_missing) * o.T - ctx.W.seat_missing * o.H
    -- raids with a lead are formed first, then those with a reserve lead
    if not r.has_lead then r.score = r.score - (r.has_reserve and 10000 or 20000) end
    return r
end

local function scarcity(ctx, players, size)
    local n, tanks, heals = 0, 0, 0
    for _, p in ipairs(players) do
        if p.sizes[size] then
            n = n + 1
            if hasRole(p, "T") then tanks = tanks + 1 end
            if hasRole(p, "H") then heals = heals + 1 end
        end
    end
    local groups = math.max(1, pyround(n / size))
    if groups <= 1 then return {} end
    local t = ctx.T[size]
    return { T = tanks < 1.5 * t.tmin * groups, H = heals < 1.5 * t.heal * groups }
end

local function commit(r)
    for _, m in ipairs(r.members) do
        local p, role = m[1], m[2]
        addNight(p, r.night)
        p.placed[r.size] = { r.gid, r.night, role }
    end
end

-- Builds raids of one size, best first, until no further raid meets its minimum. `todo` = the raids that
-- already carry a number (pins); `pinned[gid]` = the only night tried for that raid; `keep[gid]` = raiders
-- pinned to it.
local function solve_size(ctx, players, size, todo, pinned, keep, first_gid)
    local scarce = scarcity(ctx, players, size)
    local rosters = {}
    local left, next_gid = {}, 0
    for _, g in ipairs(todo or {}) do
        left[#left + 1] = g
        if g + 1 > next_gid then next_gid = g + 1 end
    end
    if first_gid ~= nil and first_gid > next_gid then next_gid = first_gid end
    while true do
        local best
        -- Raids that carry a pin are formed first, then new ones (the prototype let a new raid outbid a pinned
        -- one, so a pinned night could vanish from the draft; without pins nothing changes).
        for i = 1, #left do
            local gid = left[i]
            local nights = (pinned and pinned[gid]) and { pinned[gid] } or { 1, 2, 3, 4, 5, 6, 7 }
            for _, night in ipairs(nights) do
                local r = build_roster(ctx, players, size, night, gid, scarce, keep and keep[gid] or nil)
                if r and r:viable() and (best == nil or r.score > best.score) then best = r end
            end
        end
        if best == nil then   -- no pinned raid left to form: a new raid on its best night
            for night = 1, 7 do
                local r = build_roster(ctx, players, size, night, nil, scarce, nil)
                if r and r:viable() and (best == nil or r.score > best.score) then best = r end
            end
        end
        if best == nil then break end
        if best.gid == nil then
            local taken = ctx.lockedGids[size]
            while taken and taken[next_gid] do next_gid = next_gid + 1 end
            best.gid = next_gid
            next_gid = next_gid + 1
        else
            for i = #left, 1, -1 do if left[i] == best.gid then table.remove(left, i) end end
        end
        commit(best)
        rosters[#rosters + 1] = best
    end
    return rosters
end

local function mean_ilvl(r)
    local sum = 0
    for _, m in ipairs(r.members) do sum = sum + m[1].ilvl end
    return sum / #r.members
end
S.mean_ilvl = mean_ilvl

local RANK = { W = 2, C = 1, B = 0, N = 0 }

local function classesWithout(r, k, extra)
    local set, n = {}, 0
    for i, m in ipairs(r.members) do
        if i ~= k and not set[m[1].cls] then set[m[1].cls] = true; n = n + 1 end
    end
    if not set[extra] then set[extra] = true; n = n + 1 end
    return set, n
end

-- Swaps two raiders of the same role between two raids of one size when that brings the raids' gear closer
-- and costs nothing: both free on the other night in the same state or a better one, no lead, no wished-for
-- pair, no 10 falling under six classes.
local function balance(rosters, max_steps)
    max_steps = max_steps or 400
    local steps, improved = 0, true
    while improved and steps < max_steps do
        improved = false
        for _, a in ipairs(rosters) do
            for _, b in ipairs(rosters) do
                if a ~= b and a.size == b.size then
                    if a.ctx.pause then a.ctx.pause() end
                    local gap = math.abs(mean_ilvl(a) - mean_ilvl(b))
                    local swapped = false
                    for i = 1, #a.members do
                        local p, rp = a.members[i][1], a.members[i][2]
                        for j = 1, #b.members do
                            local q, rq = b.members[j][1], b.members[j][2]
                            local fixed = a.ctx.fixed
                            local skip = rp ~= rq or p.lead or q.lead
                                or (fixed and (fixed[a.size .. ":" .. a.gid .. ":" .. tostring(p.id)]
                                    or fixed[b.size .. ":" .. b.gid .. ":" .. tostring(q.id)]))
                                or (p.reserve and not a.has_lead) or (q.reserve and not b.has_lead)
                                or (p.buddy ~= nil and a.ids[p.buddy]) or (q.buddy ~= nil and b.ids[q.buddy])
                            if not skip and a.night ~= b.night then
                                if p.nights[b.night] or q.nights[a.night] then
                                    skip = true
                                elseif RANK[p.avail[b.night]] < RANK[p.avail[a.night]] or RANK[p.avail[b.night]] == 0 then
                                    skip = true
                                elseif RANK[q.avail[a.night]] < RANK[q.avail[b.night]] or RANK[q.avail[a.night]] == 0 then
                                    skip = true
                                end
                            end
                            if not skip then
                                local ca, nca = classesWithout(a, i, q.cls)
                                local cb, ncb = classesWithout(b, j, p.cls)
                                if nca < math.min(a.ctx.classCut, a.nclasses) or ncb < math.min(b.ctx.classCut, b.nclasses) then skip = true end
                                if not skip then
                                    local na = mean_ilvl(a) + (q.ilvl - p.ilvl) / #a.members
                                    local nb = mean_ilvl(b) + (p.ilvl - q.ilvl) / #b.members
                                    if math.abs(na - nb) < gap - 0.05 then
                                        a.members[i], b.members[j] = { q, rp }, { p, rq }
                                        a.ids[p.id] = nil; a.ids[q.id] = true; b.ids[q.id] = nil; b.ids[p.id] = true
                                        a.classes, a.nclasses, b.classes, b.nclasses = ca, nca, cb, ncb
                                        dropNight(p, a.night); dropNight(q, b.night)
                                        addNight(p, b.night); addNight(q, a.night)
                                        p.placed[a.size] = { b.gid, b.night, rp }
                                        q.placed[a.size] = { a.gid, a.night, rq }
                                        gap = math.abs(na - nb)
                                        improved = true
                                        steps = steps + 1
                                        swapped = true
                                    end
                                end
                            end
                            if swapped then break end
                        end
                        if swapped then break end
                    end
                end
            end
        end
    end
    return steps
end
S.balance = balance

-- One plain reason for a player who wanted a raid of this size and got none.
local function why_not(ctx, p, size, rosters)
    if p.level ~= nil and p.level < ctx.seatLevel then return S.REASONS.level end
    if p.nightCount >= p.max_nights then return S.REASONS.nights end
    local free = {}
    local any = false
    for n = 1, 7 do
        if (p.avail[n] == "W" or p.avail[n] == "C") and not p.nights[n] then free[n] = true; any = true end
    end
    if not any then return S.REASONS.free end
    local mine = {}
    for _, r in ipairs(rosters) do
        if r.size == size and free[r.night] then mine[#mine + 1] = r end
    end
    if #mine == 0 then return S.REASONS.none end
    for _, r in ipairs(mine) do
        for _, role in ipairs(p.roles) do
            if r:room(role) then return S.REASONS.fault end
        end
    end
    return S.REASONS.roles
end

local function plan_value(ctx, plan)
    local W, v = ctx.W, 0
    for _, size in ipairs(ctx.order) do
        for _, r in ipairs(plan[size] or {}) do
            local o = r:open_seats()
            v = v - (W.tank_missing or W.seat_missing) * o.T - W.seat_missing * o.H
            if not r.has_lead then
                v = v - (r.has_reserve and (W.lead_reserve or S.WEIGHTS.lead_reserve) or (W.lead_missing or S.WEIGHTS.lead_missing))
            end
            for _, m in ipairs(r.members) do
                local p, role = m[1], m[2]
                v = v + ((p.avail[r.night] == "W") and W.want or W.can) + W.role[indexOf(p.roles, role)]
                if p.satout then v = v + W.satout end
            end
        end
    end
    return v
end

----------------------------------------------------------------------
-- A week
----------------------------------------------------------------------
-- The input, checked once: { players, templates, weights, minFill, order, seatLevel, mode = "fresh"|"keep",
-- last = { [size] = { { gid, night, members = { { id, role } } } } }, pins = { nights = { [size] = { [gid] = night } },
-- seats = { { id, size, gid, role } }, out = { { id, size, gid } }, locked = { { size, gid, night, members = { { id,
-- role } } } } }, tries, jitter, seed, balance }
local function prepare(input)
    local ctx = {
        T = input.templates or S.TEMPLATES, W = input.weights or S.WEIGHTS, minFill = input.minFill or S.MIN_FILL,
        order = input.order or S.ORDER, seatLevel = input.seatLevel or S.SEAT_LEVEL,
        needLead = input.needLead == true, classCut = tonumber(input.classCut) or S.CLASS_CUT,
        mode = input.mode == "keep" and "keep" or "fresh", balance = input.balance ~= false,
        tries = input.tries or S.TRIES, jitterOf = input.jitter or S.JITTER, rng = S.NewRandom(input.seed or 1),
    }
    local all, seatable, byId = {}, {}, {}
    for _, src in ipairs(input.players or {}) do
        if src.id ~= nil and not byId[src.id] then
            local p = makePlayer(src)
            all[#all + 1] = p
            byId[p.id] = p
            if p.level == nil or p.level >= ctx.seatLevel then seatable[#seatable + 1] = p end
        end
    end
    ctx.all, ctx.players, ctx.byId = all, seatable, byId
    -- pins
    local pins = input.pins or {}
    ctx.pinNights, ctx.keep, ctx.todo, ctx.fixed = {}, {}, {}, {}
    ctx.locked, ctx.lockedGids = {}, {}
    for _, lk in ipairs(pins.locked or {}) do
        if type(lk) == "table" and lk.size and lk.gid ~= nil and tonumber(lk.night) then
            local members = {}
            for _, m in ipairs(lk.members or {}) do
                local p = byId[m[1] or m.id]
                if p then members[#members + 1] = { p, m[2] or m.role } end
            end
            ctx.locked[#ctx.locked + 1] = { size = lk.size, gid = lk.gid, night = tonumber(lk.night), members = members }
            ctx.lockedGids[lk.size] = ctx.lockedGids[lk.size] or {}
            ctx.lockedGids[lk.size][lk.gid] = true
        end
    end
    local function noteGid(size, gid)
        ctx.todo[size] = ctx.todo[size] or {}
        if not indexOf(ctx.todo[size], gid) then table.insert(ctx.todo[size], gid) end
    end
    for size, map in pairs(pins.nights or {}) do
        ctx.pinNights[size] = {}
        for gid, night in pairs(map) do ctx.pinNights[size][gid] = night; noteGid(size, gid) end
    end
    for _, s in ipairs(pins.seats or {}) do
        local p = byId[s.id]
        if p and s.size and s.gid ~= nil and s.role then
            ctx.keep[s.size] = ctx.keep[s.size] or {}
            ctx.keep[s.size][s.gid] = ctx.keep[s.size][s.gid] or {}
            table.insert(ctx.keep[s.size][s.gid], { p, s.role })
            ctx.fixed[s.size .. ":" .. s.gid .. ":" .. tostring(p.id)] = true   -- balance() leaves a pinned raider
            noteGid(s.size, s.gid)
        end
    end
    for _, o in ipairs(pins.out or {}) do
        local p = byId[o.id]
        if p and o.size and o.gid ~= nil then
            p.out[o.size] = p.out[o.size] or {}
            p.out[o.size][o.gid] = true
            noteGid(o.size, o.gid)   -- the raid keeps its number, so "kept out of it" can apply
        end
    end
    for size, list in pairs(ctx.todo) do   -- a kept raid's number is not formed again
        for i = #list, 1, -1 do
            if ctx.lockedGids[size] and ctx.lockedGids[size][list[i]] then table.remove(list, i) end
        end
        table.sort(list)
    end
    -- last week's raids, as players of this pool (keep groups)
    ctx.last = {}
    for size, raids in pairs(input.last or {}) do
        ctx.last[size] = {}
        for _, old in ipairs(raids) do
            local members = {}
            for _, m in ipairs(old.members or {}) do
                local p = byId[m[1] or m.id]
                if p then members[#members + 1] = { p, m[2] or m.role } end
            end
            table.insert(ctx.last[size], { gid = old.gid, night = old.night, members = members })
        end
        table.sort(ctx.last[size], function(x, y) return x.gid < y.gid end)
    end
    return ctx
end

local function solve(ctx)
    reset(ctx.players)
    applyLocked(ctx)
    local out = {}
    for _, size in ipairs(ctx.order) do
        local rosters = solve_size(ctx, ctx.players, size, ctx.todo[size], ctx.pinNights[size], ctx.keep[size])
        if ctx.balance and #rosters > 1 then balance(rosters) end
        out[size] = rosters
    end
    return out
end

-- Keep groups: last week's raids keep their night and everybody who can still come; only the holes are
-- filled. New raids are formed from whoever is left.
local function solve_repair(ctx)
    reset(ctx.players)
    applyLocked(ctx)
    local out = {}
    for _, size in ipairs(ctx.order) do
        local scarce = scarcity(ctx, ctx.players, size)
        local rosters, top = {}, -1
        local lastGids = {}
        for _, old in ipairs(ctx.last[size] or {}) do
            if old.gid > top then top = old.gid end
            lastGids[old.gid] = true
            -- a raid kept whole in the draft: last week's group with that number is not formed again
            if not (ctx.lockedGids[size] and ctx.lockedGids[size][old.gid]) then
                local keep = {}
                for _, m in ipairs((ctx.keep[size] or {})[old.gid] or {}) do keep[#keep + 1] = m end
                for _, m in ipairs(old.members) do keep[#keep + 1] = m end
                local r = build_roster(ctx, ctx.players, size, old.night, old.gid, scarce, keep)
                if r and r:viable() then
                    commit(r)
                    rosters[#rosters + 1] = r
                end
            end
        end
        for gid in pairs(ctx.lockedGids[size] or {}) do if gid > top then top = gid end end
        -- new raids that carry a pin (a night or a seat) keep it here too (it was dropped in keep groups)
        local todo = {}
        for _, gid in ipairs(ctx.todo[size] or {}) do
            if not lastGids[gid] then todo[#todo + 1] = gid end
        end
        local more = solve_size(ctx, ctx.players, size, todo, ctx.pinNights[size], ctx.keep[size], top + 1)
        for _, r in ipairs(more) do rosters[#rosters + 1] = r end
        out[size] = rosters
    end
    return out
end

local function snapshot(players)
    local snap = {}
    for _, p in ipairs(players) do
        local nights, placed = {}, {}
        for n in pairs(p.nights) do nights[n] = true end
        for k, v in pairs(p.placed) do placed[k] = v end
        snap[p.id] = { nights, p.nightCount, placed }
    end
    return snap
end

local function restore(players, snap)
    for _, p in ipairs(players) do
        local s = snap[p.id]
        p.nights, p.nightCount, p.placed = s[1], s[2], s[3]
    end
end

-- First come, first served (admin, 2026-12-08; not in the prototype, idle for players without `signed`). On the
-- finished week, somebody without a seat takes the same role's seat from whoever comes after them: those who sat
-- out last week first (decision 15), then by the time of the sign-up. Never from a lead, a pinned raider or, in
-- keep groups, a member of last week's group; never when a 10 would fall under six classes.
local function before(a, b)
    if not a.signed or not b.signed then return false end
    if a.satout ~= b.satout then return a.satout end
    return a.signed < b.signed
end

local function firstCome(ctx, plan)
    local fixed = {}
    local function fix(size, gid, members)
        for _, m in ipairs(members) do fixed[size .. ":" .. gid .. ":" .. tostring(m[1].id)] = true end
    end
    for size, map in pairs(ctx.keep) do
        for gid, members in pairs(map) do fix(size, gid, members) end
    end
    if ctx.mode == "keep" then
        for size, raids in pairs(ctx.last) do
            for _, old in ipairs(raids) do fix(size, old.gid, old.members) end
        end
    end
    local line = {}
    for _, p in ipairs(ctx.players) do if p.signed then line[#line + 1] = p end end
    table.sort(line, function(a, b)
        if before(a, b) then return true end
        if before(b, a) then return false end
        return tostring(a.id) < tostring(b.id)
    end)
    local function swapOne()
        for _, size in ipairs(ctx.order) do
            for _, p in ipairs(line) do
                local roster, at, last
                for _, r in ipairs(plan[size] or {}) do
                    if eligible(p, size, r.night, r.gid) then
                        for k, m in ipairs(r.members) do
                            local q = m[1]
                            if before(p, q) and hasRole(p, m[2]) and not q.lead
                                and not (q.reserve and not r.has_lead)
                                and not fixed[size .. ":" .. r.gid .. ":" .. tostring(q.id)]
                                and (last == nil or before(last, q)) then
                                local _, n = classesWithout(r, k, p.cls)
                                if size ~= 10 or n >= ctx.classCut or n >= r.nclasses then roster, at, last = r, k, q end
                            end
                        end
                    end
                end
                if roster then
                    local role = roster.members[at][2]
                    roster.classes, roster.nclasses = classesWithout(roster, at, p.cls)
                    roster.members[at] = { p, role }
                    roster.ids[last.id], roster.ids[p.id] = nil, true
                    roster.has_lead = roster.has_lead or p.lead
                    roster.has_reserve = roster.has_reserve or p.reserve
                    dropNight(last, roster.night); last.placed[size] = nil
                    addNight(p, roster.night); p.placed[size] = { roster.gid, roster.night, role }
                    return true
                end
            end
        end
    end
    local swaps = 0
    while swaps < 2000 and swapOne() do swaps = swaps + 1 end
    if swaps == 0 then return false end
    -- whoever lost a seat may still fit an open one
    for _, size in ipairs(ctx.order) do
        for _, p in ipairs(line) do
            for _, r in ipairs(plan[size] or {}) do
                if eligible(p, size, r.night, r.gid) then
                    for _, role in ipairs(p.roles) do
                        if r:room(role) then
                            r:add(p, role, 0)
                            addNight(p, r.night); p.placed[size] = { r.gid, r.night, role }
                            break
                        end
                    end
                end
            end
        end
    end
    return true
end

-- The plan as plain tables: raids, reasons, backups, value.
local function result(ctx, plan, value)
    local raids, flat = {}, {}
    for _, size in ipairs(ctx.order) do
        for _, r in ipairs(plan[size] or {}) do
            flat[#flat + 1] = r
            local seats, lead, spare = {}, nil, nil
            for _, m in ipairs(r.members) do
                seats[#seats + 1] = { id = m[1].id, role = m[2] }
                if lead == nil and m[1].lead then lead = m[1].id end
                if spare == nil and m[1].reserve then spare = m[1].id end
            end
            raids[#raids + 1] = { size = size, gid = r.gid, night = r.night, seats = seats, open = r:open_seats(),
                full = r:complete(), lead = lead or spare, classes = r.nclasses }
        end
    end
    local reasons = {}
    for _, p in ipairs(ctx.all) do
        for _, size in ipairs(ctx.order) do
            if p.sizes[size] and not p.placed[size] then
                reasons[p.id] = reasons[p.id] or {}
                reasons[p.id][size] = why_not(ctx, p, size, flat)
            end
        end
    end
    -- Backups per night: free that night (want, can or backup only), no seat that night; best state first.
    local backups = {}
    for n = 1, 7 do
        local list = {}
        for _, p in ipairs(ctx.players) do
            local a = p.avail[n]
            if (a == "W" or a == "C" or a == "B") and not p.nights[n] then
                list[#list + 1] = { id = p.id, state = a, roles = p.roles, signed = p.signed or math.huge }
            end
        end
        table.sort(list, function(x, y)
            if RANK[x.state] ~= RANK[y.state] then return RANK[x.state] > RANK[y.state] end   -- W, C, then B
            if x.signed ~= y.signed then return x.signed < y.signed end
            return tostring(x.id) < tostring(y.id)
        end)
        backups[n] = list
    end
    return { raids = raids, reasons = reasons, backups = backups, value = value, mode = ctx.mode }
end

local function solveOnce(ctx)
    if ctx.mode == "keep" then return solve_repair(ctx) end
    return solve(ctx)
end

-- Runs the tries one at a time: run:Step() does one solve and returns true when all are done.
-- run:Step(timeUp) also pauses inside a solve whenever timeUp() returns true, and goes on at the next Step: the
-- game passes a clock check so no frame does more than its share (O1-2: one solve of 150 raiders took 113 ms in
-- the game). The pause is a coroutine; the solver still makes no game call.
function S.Start(input)
    local ctx = prepare(input)
    local run = { ctx = ctx, done = 0, total = 1 + ((ctx.mode == "keep") and 0 or ctx.tries) }
    ctx.pause = function()
        if ctx.timeUp and coroutine.running() and ctx.timeUp() then coroutine.yield(false) end
    end
    local co = coroutine.create(function()
        while run.done < run.total do
            ctx.jitter = (run.done > 0) and ctx.jitterOf or nil
            local plan = solveOnce(ctx)
            local v = plan_value(ctx, plan)
            if run.best == nil or v > run.bestValue then
                run.best, run.bestValue, run.bestSnap = plan, v, snapshot(ctx.players)
            end
            run.done = run.done + 1
            coroutine.yield(run.done >= run.total)
        end
        return true
    end)
    function run:Step(timeUp)
        if self.done >= self.total then return true end
        ctx.timeUp = timeUp
        local ok, finished = coroutine.resume(co)
        ctx.timeUp = nil
        if not ok then error(finished, 0) end
        return self.done >= self.total
    end
    function run:Result()
        if not self.best then return nil end
        restore(self.ctx.players, self.bestSnap)
        if firstCome(self.ctx, self.best) then self.bestValue = plan_value(self.ctx, self.best) end
        return result(self.ctx, self.best, self.bestValue)
    end
    return run
end

-- The whole solve at once: the plain solve, then `tries` more with a little chance in each choice; the best
-- week is kept (solve_best_of). Keep groups runs once.
function S.Solve(input)
    local run = S.Start(input)
    while not run:Step() do end
    return run:Result()
end

-- The plain solve only (no tries): what tools/roster-sim/solver.py's solve() gives, for the tests.
function S.SolvePlain(input)
    local copy = {}
    for k, v in pairs(input) do copy[k] = v end
    copy.tries = 0
    return S.Solve(copy)
end

return S
