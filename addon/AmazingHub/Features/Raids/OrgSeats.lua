----------------------------------------------------------------------
-- Amazing Hub - raid organisation, the last steps on the solver's best week (Amazing Forever Guild Pack; our own file)
--   Who signed up first keeps the seat; then the seats still open go to a second character of somebody who has that raid
--   already. Pure, like OrgSolver.lua: run:Result() there calls both. Loads after it.
----------------------------------------------------------------------
local S = AmazingHub.OrgSolver
local P = S.parts
local hasRole, seat, unseat, eligible = P.hasRole, P.seat, P.unseat, P.eligible
local seat_score, classesWithout = P.seat_score, P.classesWithout

-- First come, first served (admin, 2026-12-08; not in the prototype, idle for players without `signed`). On the
-- finished week, somebody without a seat takes the same role's seat from whoever comes after them: those who sat
-- out last week first (decision 15), then by the time of the sign-up. With the weight "reliable" on, strikes come before
-- both (admin, 2026-12-26): sat out and none, then the fewer, then as before. Never from a lead, a pinned raider or, in
-- keep groups, a member of last week's group; never when a 10 would fall under six classes.
local function before(a, b)
    if not a.signed or not b.signed then return false end
    local x, y = a.satout and a.strikes == 0, b.satout and b.strikes == 0
    if x ~= y then return x end
    if a.strikes ~= b.strikes then return a.strikes < b.strikes end
    if a.satout ~= b.satout then return a.satout end
    return a.signed < b.signed
end

function S.FirstCome(ctx, plan)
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
        if a.prio ~= b.prio then return a.prio < b.prio end
        return tostring(a.id) < tostring(b.id)
    end)
    local function swapOne()
        for _, size in ipairs(ctx.order) do
            for _, p in ipairs(line) do if p.prio < 3 then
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
                    roster.who[last.me.id], roster.who[p.me.id] = nil, true
                    roster.has_lead, roster.has_reserve = roster.has_lead or p.lead, roster.has_reserve or p.reserve
                    unseat(last, size, roster.night)
                    seat(p, size, roster.gid, roster.night, role)
                    return true
                end
            end end
        end
    end
    local swaps = 0
    while swaps < 2000 and swapOne() do swaps = swaps + 1 end
    if swaps == 0 then return false end
    -- whoever lost a seat may still fit an open one
    for _, size in ipairs(ctx.order) do
        for last = 0, 1 do   -- who is only there for an empty seat comes last
            for _, p in ipairs(line) do
                for _, r in ipairs((p.prio == 3) == (last == 1) and plan[size] or {}) do
                    if eligible(p, size, r.night, r.gid) and not r.who[p.me.id] then
                        for _, role in ipairs(p.roles) do
                            if r:room(role) then
                                r:add(p, role, 0)
                                seat(p, size, r.gid, r.night, role)
                                break
                            end
                        end
                    end
                end
            end
        end
    end
    return true
end

-- The same raid a second time in the week, on another character: only for the seats still open on the finished week
-- (admin, 2026-12-26). Tanks and healers first, then the best fit. Returns whether anybody was added.
function S.SecondSeats(ctx, plan)
    local any = false
    for _, size in ipairs(ctx.order) do
        for _, r in ipairs(plan[size] or {}) do
            for _, role in ipairs({ "T", "H", "D" }) do
                while r:open_seats()[role] > 0 and r:room(role) do
                    local top, top_s
                    for _, p in ipairs(ctx.players) do
                        if p.me.placed[size] and not r.who[p.me.id] and hasRole(p, role) and eligible(p, size, r.night, r.gid, true) then
                            local s = seat_score(ctx, p, role, r, nil)
                            if top_s == nil or s > top_s then top, top_s = p, s end
                        end
                    end
                    if not top then break end
                    r:add(top, role, top_s)
                    seat(top, size, r.gid, r.night, role)
                    any = true
                end
            end
        end
    end
    return any
end
