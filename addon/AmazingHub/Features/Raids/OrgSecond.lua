----------------------------------------------------------------------
-- Amazing Hub - a second night with the same group (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-28: "keep the roster of the first night and do a second night with the same group, if needed shift the
-- days around so it fits most (if a roster is fixed on a date, having the extend option to copy the roster and add
-- another day)". The list "Extend: add a second night ..." on each raid of the draft and of the published plan
-- (OrgDraft.lua) offers the days, best first; a click copies the roster (Plan.AddRaid). While a raid is not published,
-- it also offers to move the first night, when two other days suit more of the group.
----------------------------------------------------------------------
local Plan = AmazingHub.OrgPlan
local Second = {}
AmazingHub.OrgSecond = Second

-- Which seats of `raid` can come on which night: free (want or can) and in no other raid then, on any of the player's
-- characters. Returns { [night] = { [seat key] = true } }.
function Second.Free(plan, raid, pool)
    local byId, busy, out = {}, {}, {}
    for _, p in ipairs(pool) do byId[p.id] = p end
    local function who(k) return byId[k] and byId[k].player or k end
    for _, r in ipairs(plan.raids) do
        if r.id ~= raid.id then for _, s in ipairs(r.seats) do busy[r.night .. "|" .. who(s.k)] = true end end
    end
    for n = 1, 7 do
        out[n] = {}
        for _, s in ipairs(raid.seats) do
            local st = byId[s.k] and byId[s.k].avail:sub(n, n)
            if (st == "W" or st == "C") and not busy[n .. "|" .. who(s.k)] then out[n][s.k] = true end
        end
    end
    return out
end

local function count(a, b)
    local n = 0
    for k in pairs(a) do if not b or b[k] then n = n + 1 end end
    return n
end

-- The later nights for a second one, best first: { { night, free, of } }. And, when `move`, the pair of nights that
-- suits most of the group if it beats the best of them with the first night as it is: { first, night, free, of }.
function Second.Nights(plan, raid, pool, move)
    local free, of, list, pair = Second.Free(plan, raid, pool), #raid.seats, {}, nil
    for n = raid.night + 1, 7 do list[#list + 1] = { night = n, free = count(free[n]), of = of } end
    table.sort(list, function(a, b)
        if a.free ~= b.free then return a.free > b.free end
        return a.night < b.night
    end)
    if move and of > 0 then
        local best = list[1] and count(free[raid.night], free[list[1].night]) or -1
        for _, l in ipairs(list) do best = math.max(best, count(free[raid.night], free[l.night])) end
        for a = 1, 6 do
            for b = a + 1, 7 do
                local n = count(free[a], free[b])
                if n > best and a ~= raid.night then best, pair = n, { first = a, night = b, free = n, of = of } end
            end
        end
    end
    return list, pair
end

-- What the list offers: { { value, text } }; nil when the raid cannot get a second night.
function Second.Options(plan, raid, pool, move, dayText)
    if raid.second or Plan.RaidOf(plan, raid.id .. "-2") or #raid.seats == 0 then return nil end
    local list, pair = Second.Nights(plan, raid, pool, move)
    local out = {}
    if pair then
        out[1] = { value = "pair:" .. pair.first .. ":" .. pair.night, text = string.format("Move it to %s, second night %s: %d of %d can on both",
            dayText(pair.first), dayText(pair.night), pair.free, pair.of) }
    end
    for _, n in ipairs(list) do
        out[#out + 1] = { value = "second:" .. n.night, text = string.format("%s: %d of %d can come", dayText(n.night), n.free, n.of) }
    end
    if #out == 0 then return nil end
    return out
end

-- The click: the roster copied to the day (and the first night moved, for a pair), in the week's draft. Returns what to
-- say to the officer.
function Second.Pick(week, raidId, value, pool, cfg, leads, dayText)
    local draft = Plan.StartDraft(week)
    if not draft then return "The guild's data is not loaded yet." end
    local first, night = value:match("^pair:(%d):(%d)$")
    night = tonumber(night or value:match("^second:(%d)$"))
    if not night then return "" end
    if first then
        -- not before the second night is known to fit: AddRaid refuses a week that is full
        if #draft.raids >= Plan.MAX_RAIDS then return "A week has at most " .. Plan.MAX_RAIDS .. " raids." end
        Plan.SetNight(draft, raidId, tonumber(first), true)
    end
    local raid, left = Plan.AddRaid(draft, { second = raidId, night = night, same = true }, pool, cfg, leads)
    if not raid then return left or "" end
    local text = string.format("%s on %s: %d of the group are in.", Plan.Title(raid, draft), dayText(night), #raid.seats)
    if left > 0 then text = text .. string.format(" %d cannot come that day: fill their seats with + tank, + healer and + damage.", left) end
    return text .. " Press Publish when it is right."
end

return Second
