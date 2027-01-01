----------------------------------------------------------------------
-- Amazing Hub - raid organisation, a draft by hand (Amazing Forever Guild Pack 0.13.0; our own file, not upstream)
--   Admin, 2026-12-16: "replacing members on draft roster needs to be more easy, sometimes people with 2 roles dont
--   show up as with both roles" and "manually able add a second night and filling it out as officer".
--   Every role a player named is a choice of its own; a seat is handed to somebody else in one step; a seated player's
--   role changes in place; a raid is added by hand: another group (`hand`), or a second night of a group (`second`,
--   `of`, id "<id>-2", as the Raid night view makes them). These two may hold players who have a seat in that size
--   already (the list says so). Pure on the draft table, but for Plan.StartDraft and Plan.TakeFromDrafts.
-- Adds to OrgPlan's table; screen: OrgDraft.lua. Loads after OrgPlan.lua.
----------------------------------------------------------------------
local Org, Plan = AmazingHub.Org, AmazingHub.OrgPlan

local function named(roles, r)
    for _, x in ipairs(roles or {}) do if x == r then return true end end
    return false
end

-- Who can take a seat in `raid` (Plan.FreeFor), once per role they named: { key, name, role, pref = 1-3 (how much they
-- like it), state, roles, guest, also = "group 1" (a seat in that size already) }. Best night first, then the better
-- liked role, then who signed up first; guests last. `role`: that role only.
function Plan.Choices(plan, raid, pool, cfg, role)
    local out = {}
    local rank = { W = 1, C = 2, B = 3 }
    for _, f in ipairs(Plan.FreeFor(plan, raid, pool, cfg)) do
        local p = f.p
        for i, r in ipairs(p.roles) do
            if role == nil or r == role then
                out[#out + 1] = { key = p.id, name = p.name, role = r, pref = i, state = f.state, roles = p.roles,
                    guest = p.guest, also = f.also, second = f.second, prio = p.prio or 1, signed = p.signed or math.huge }
            end
        end
    end
    table.sort(out, function(a, b)
        if (a.guest and 1 or 0) ~= (b.guest and 1 or 0) then return not a.guest end
        if a.state ~= b.state then return rank[a.state] < rank[b.state] end
        if (a.second and 1 or 0) ~= (b.second and 1 or 0) then return not a.second end
        if a.prio ~= b.prio then return a.prio < b.prio end
        if a.pref ~= b.pref then return a.pref < b.pref end
        if a.signed ~= b.signed then return a.signed < b.signed end
        if a.name ~= b.name then return a.name < b.name end
        return a.role < b.role
    end)
    return out
end

-- "Ana Brook (Want), also damage" in a list; with `sayRole`: "Ana Brook as healer (Want), also damage".
function Plan.ChoiceText(c, sayRole)
    local more = {}
    for _, r in ipairs(c.roles) do if r ~= c.role then more[#more + 1] = Plan.ROLE_NAMES[r] end end
    return c.name .. (c.guest and " [guest]" or "") .. (sayRole and " as " .. Plan.ROLE_NAMES[c.role] or "")
        .. " (" .. (Org.STATE_NAMES[c.state] or c.state) .. ")" .. (#more > 0 and ", also " .. table.concat(more, ", ") or "")
        .. (c.prio and c.prio > 1 and AmazingHub.OrgAlts and ", " .. AmazingHub.OrgAlts.NAMES[c.prio]:lower() or "")
        .. (c.also and ", already in " .. c.also or "")
end

local function seatOf(draft, raidId, key)
    local raid = Plan.RaidOf(draft, raidId)
    for i, s in ipairs(raid and raid.seats or {}) do if s.k == key then return raid, i, s end end
    return raid
end

-- `inKey` takes the seat of `outKey` (in `role`, else the seat's own role).
function Plan.Replace(draft, raidId, outKey, inKey, role, leads)
    local raid, i = seatOf(draft, raidId, outKey)
    if not i or select(2, seatOf(draft, raidId, inKey)) then return false end
    role = role or raid.seats[i].r
    if not Plan.TakeOut(draft, raidId, outKey, leads) then return false end
    draft.reasons[outKey][raid.size] = "replaced by an officer"
    return Plan.Add(draft, raidId, inKey, role, leads)
end

-- A seated player plays another role; a pinned seat stays pinned, in the new role.
function Plan.SetRole(draft, raidId, key, role)
    local _, i, s = seatOf(draft, raidId, key)
    if not i or s.r == role or not Plan.ROLE_NAMES[role] then return false end
    s.r = role
    local pin = draft.pins and draft.pins[raidId .. "|" .. key]
    if pin then pin.role = role end
    return true
end

-- A raid's time set by an officer (admin, 2027-01-01: "add raid also with option to set time manually"): `hour` 0-23 server
-- time, or nil for the time most of its members can come. OrgPlan's SetWindows leaves a fixed one alone.
function Plan.SetStart(draft, raidId, hour, cfg)
    local raid = Plan.RaidOf(draft, raidId)
    if not raid or (hour ~= nil and (type(hour) ~= "number" or hour % 1 ~= 0 or hour < 0 or hour > 23)) then return false end
    raid.fix = hour and "hand" or nil
    raid.st = hour and hour ~= cfg.slotHour and hour or nil   -- the guild's own time needs no field
    return true
end

-- The list of start times: { { value = hour, text } }, first "best" (-1). With `raid`, how many of its members can come.
function Plan.StartOptions(cfg, raid, byId)
    local win = raid and #raid.seats > 0 and Plan.Window(raid, byId, cfg) or nil
    local function clock(h) return string.format("%02d:%02d", h, cfg.slotMinute or 0) end
    local out = { { value = -1, text = win and "When most can come: " .. clock(win.st) or "When most can come" } }
    for _, h in ipairs(Org.DayHours()) do
        out[#out + 1] = { value = h, text = clock(h) .. (h == cfg.slotHour and ", the usual time" or "")
            .. (win and string.format(" (%d of %d can)", win.at(h), win.total) or "") }
    end
    return out
end

-- A raid added by hand. what = { size = 10|20|40, night = 1-7 } for another, empty group; { second = raidId, night,
-- same = true } for a second night of that raid, with `same` its players who can come that night; `start` = its hour (without
-- it the best one; a second night starts when its first one does, if that time is fixed). Both are kept whole
-- when the officer proposes again (raid.lock), a second night's first one too. `pool` = Pool.Build's all. Returns the
-- raid and how many of the first night could not be taken over, or nil and a sentence.
function Plan.AddRaid(draft, what, pool, cfg, leads)
    if #draft.raids >= Plan.MAX_RAIDS then return nil, "A week has at most " .. Plan.MAX_RAIDS .. " raids." end
    local night = what.night
    if type(night) ~= "number" or night < 1 or night > 7 then return nil, "Pick a night first." end
    local raid
    if what.second then
        local base = Plan.RaidOf(draft, what.second)
        if not base or base.second then return nil, "Pick the raid first." end
        if Plan.RaidOf(draft, base.id .. "-2") then return nil, "This raid has its second night already." end
        if base.night == night then return nil, "The first night is on that day: pick another night." end
        base.lock = true
        raid = { id = base.id .. "-2", size = base.size, gid = base.gid, second = true, of = base.id,
            fix = base.fix, st = base.fix and base.st or nil }
    else
        if what.size ~= 10 and what.size ~= 20 and what.size ~= 40 then return nil, "Pick the raid first." end
        local used, gid = {}, 0
        for _, r in ipairs(draft.raids) do if r.size == what.size then used[r.gid] = true end end
        while used[gid] do gid = gid + 1 end
        raid = { id = Plan.RaidId(draft.week, what.size, gid), size = what.size, gid = gid, hand = true }
    end
    raid.night, raid.seats, raid.lock = night, {}, true
    local left = 0
    if what.second and what.same then
        local base, free = Plan.RaidOf(draft, what.second), {}
        for _, f in ipairs(Plan.FreeFor(draft, raid, pool, cfg)) do if f.state ~= "B" then free[f.p.id] = true end end
        for _, s in ipairs(base.seats) do
            if free[s.k] then raid.seats[#raid.seats + 1] = { k = s.k, r = s.r } else left = left + 1 end
        end
        Plan.RefreshLead(raid, leads)
    end
    table.insert(draft.raids, raid)
    if what.start then Plan.SetStart(draft, raid.id, what.start, cfg) end
    Plan.SortRaids(draft.raids)
    return raid, left
end

-- What "Add a raid" offers: { { value, text } }: another group of each size, a second night of each raid without one.
function Plan.AddRaidOptions(draft)
    local out = {}
    for _, size in ipairs({ 10, 20, 40 }) do
        out[#out + 1] = { value = "new:" .. size, text = string.format("Another %d (%s)", size, Plan.raidName(size)) }
    end
    for _, r in ipairs(draft and draft.raids or {}) do
        if not r.second and not Plan.RaidOf(draft, r.id .. "-2") then
            out[#out + 1] = { value = "second:" .. r.id, text = string.format("Second night of %s (%s)",
                Plan.Title(r, draft), Org.DAYS[r.night]) }
        end
    end
    return out
end

-- The week's draft to work on: the one there is, a copy of the published plan, or an empty one. Raids added by hand
-- stay when the officer proposes again.
function Plan.StartDraft(week)
    local o = Plan.DB()
    if not o then return nil end
    if not o.drafts[week] then
        local pub = Plan.Published(week)
        local draft = pub and Plan.Copy(pub) or { week = week, mode = "fresh", raids = {}, reasons = {} }
        draft.reasons = draft.reasons or {}
        for _, r in ipairs(draft.raids) do
            r.fix = "pub"   -- people have answered to this time: it moves only when an officer moves it
            if r.hand or r.second then
                r.lock = true
                local base = r.of and Plan.RaidOf(draft, r.of)
                if base then base.lock = true end
            end
        end
        o.drafts[week] = draft
    end
    return o.drafts[week]
end

-- A player an officer took off the sign-up (OrgFix.lua): out of this officer's drafts. Returns the published raids that
-- still hold them: { "Barrow Deeps · raid 1 (Thu)" }; those change with "Change the published plan".
function Plan.TakeFromDrafts(key)
    local o, out = Plan.DB(), {}
    if not o then return out end
    for _, draft in pairs(o.drafts) do
        for _, raid in ipairs(type(draft) == "table" and draft.raids or {}) do
            Plan.TakeOut(draft, raid.id, key, Org.Leads())
        end
    end
    for _, w in ipairs(Plan.WeeksNow()) do
        local pub = Plan.Published(w)
        for _, raid in ipairs(pub and pub.raids or {}) do
            if select(2, seatOf(pub, raid.id, key)) then
                out[#out + 1] = string.format("%s (%s)", Plan.Title(raid, pub), Org.DAYS[raid.night])
            end
        end
    end
    return out
end

-- How the raid's players like to raid: "5 competitive, 2 relaxed", or nil when nobody named one style.
function Plan.StyleLine(raid, byId)
    local n = { C = 0, R = 0 }
    for _, s in ipairs(raid.seats) do
        local style = byId[s.k] and byId[s.k].style
        if style then n[style] = n[style] + 1 end
    end
    local parts = {}
    if n.C > 0 then parts[1] = n.C .. " competitive" end
    if n.R > 0 then parts[#parts + 1] = n.R .. " relaxed" end
    return #parts > 0 and table.concat(parts, ", ") or nil
end

Plan.HasNamed = named   -- does a player's list of roles hold this one

return Plan
