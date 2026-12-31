----------------------------------------------------------------------
-- Amazing Hub - raid lead window: who lacks which buff (Amazing Forever Guild Pack; our own file, not upstream)
local SendChatMessage = function(...) return AmazingHub.Compat.GuardedChat(...) end
-- Admin, 2026-12-31: "post into raidchat who has not gotten buffs, elixirs"; "for the paladin buff [...] count paladins
-- in raid, for each paladin there can be one buff". The window is Window.lua, the spell ids Data/RaidBuffs.lua
-- (tools/build-raid-buffs.py).
--   Read     everybody in my group with their buffs, out of combat only (the game hides them in a fight);
--   Rows     one line per buff somebody in the raid can give, plus flask or elixirs and food: who lacks it. Whoever is
--            dead, offline or too far away is "not readable", never "missing";
--   Lines    a row as lines for the raid's chat. They go out from a click only (Lead.Tell).
----------------------------------------------------------------------
local Lead = {}
AmazingHub.RaidLead = Lead

local Compat = AmazingHub.Compat
Lead.LINE_MAX = 240      -- the game takes 255 bytes a line
Lead.EVERYBODY = 5       -- from this many readable people on, "everybody" instead of all the names

-- Classes with mana: who Arcane Intellect is for.
local MANA = { MAGE = true, PRIEST = true, WARLOCK = true, DRUID = true, PALADIN = true, SHAMAN = true, HUNTER = true }
-- The blessings Forever has, and those of use to a class: all three unless named here.
local BLESSINGS = { { "kings", "Kings" }, { "might", "Might" }, { "wisdom", "Wisdom" } }
local NO_MIGHT, NO_WISDOM = { kings = true, wisdom = true }, { kings = true, might = true }
local USEFUL = { MAGE = NO_MIGHT, PRIEST = NO_MIGHT, WARLOCK = NO_MIGHT, WARRIOR = NO_WISDOM, ROGUE = NO_WISDOM }
local ALL = { kings = true, might = true, wisdom = true }
local PLURAL = { WARRIOR = "warriors", ROGUE = "rogues", MAGE = "mages", PRIEST = "priests", WARLOCK = "warlocks",
    DRUID = "druids", PALADIN = "paladins", SHAMAN = "shamans", HUNTER = "hunters" }

-- What the window asks for besides the class buffs; the raid lead's own choice, kept on this PC.
Lead.NEEDS = {
    { value = "full", text = "Flask or 2 elixirs, food", flask = true, elixirs = 2, food = true },
    { value = "flask", text = "Flask and food", flask = true, food = true },
    { value = "food", text = "Food only", food = true },
    { value = "none", text = "Class buffs only" },
}

function Lead.Store()
    local db = AmazingHub.db
    if not db then return {} end
    if type(db.raidLead) ~= "table" then db.raidLead = {} end
    return db.raidLead
end

function Lead.Need()
    local want = Lead.Store().need
    for _, n in ipairs(Lead.NEEDS) do if n.value == want then return n end end
    return Lead.NEEDS[1]
end

----------------------------------------------------------------------
-- Pure: people = { { name, class, group, buffs = { [spell id] = true } or nil, partial, why } }
----------------------------------------------------------------------
local function lists() return AmazingHubRaidBuffs or {} end

-- How many different spells of `list` somebody has.
local function count(person, list)
    local n = 0
    for id in pairs(list or {}) do if person.buffs[id] then n = n + 1 end end
    return n
end

-- One row: `lacks(person)` answers nil (fine), true, or a few words about what is there ("1 elixir"). Somebody whose
-- buffs were read only in part can be fine but never missing.
local function row(key, label, chat, people, lacks)
    local r = { key = key, label = label, chat = chat, missing = {}, asked = 0 }
    for _, p in ipairs(people) do
        if p.buffs then
            local what = lacks(p)
            if what == nil or not p.partial then r.asked = r.asked + 1 end
            if what and not p.partial then
                r.missing[#r.missing + 1] = { name = p.name, class = p.class, group = p.group,
                    has = type(what) == "string" and what or nil }
            end
        end
    end
    return r
end

-- How many paladins (or priests...) could give their buff: offline ones cannot.
local function classCount(people)
    local n = {}
    for _, p in ipairs(people) do
        if p.class and p.why ~= "offline" then n[p.class] = (n[p.class] or 0) + 1 end
    end
    return n
end

-- How many blessings a class should have with that many paladins: one from each, and no more than are of use to it.
function Lead.BlessingsFor(class, paladins)
    local n = 0
    for _ in pairs(USEFUL[class] or ALL) do n = n + 1 end
    return math.min(n, paladins)
end

function Lead.Rows(people, need)
    local B, have, rows = lists(), classCount(people), {}
    local function buff(class, key, label, whom)
        if not have[class] then return end
        rows[#rows + 1] = row(key, label, "Missing " .. label, people, function(p)
            if whom and not whom[p.class] then return nil end
            return count(p, B[key]) == 0 or nil
        end)
    end
    buff("PRIEST", "fort", "Fortitude")
    buff("DRUID", "motw", "Mark of the Wild")
    buff("MAGE", "ai", "Arcane Intellect", MANA)
    local paladins = have.PALADIN or 0
    if paladins > 0 then
        local each = math.min(#BLESSINGS, paladins)
        rows[#rows + 1] = row("bless", "Blessings: " .. each .. " each",
            "Missing blessings (" .. paladins .. (paladins == 1 and " paladin" or " paladins") .. ")", people, function(p)
                local useful, got = USEFUL[p.class] or ALL, {}
                for _, b in ipairs(BLESSINGS) do
                    if useful[b[1]] and count(p, B[b[1]]) > 0 then got[#got + 1] = b[2] end
                end
                if #got >= Lead.BlessingsFor(p.class, paladins) then return nil end
                return #got == 0 or "only " .. table.concat(got, ", ")
            end)
    end
    if need.flask then
        local two = need.elixirs
        rows[#rows + 1] = row("flask", two and "Flask or elixirs" or "Flask", "Missing a flask" .. (two and " or 2 elixirs" or ""),
            people, function(p)
                if count(p, B.flask) > 0 then return nil end
                local n = two and count(p, B.elixir) or 0
                if two and n >= two then return nil end
                return n == 0 or "only 1 elixir"
            end)
    end
    if need.food then
        rows[#rows + 1] = row("food", "Food", "Missing food", people, function(p) return count(p, B.food) == 0 or nil end)
    end
    return rows
end

local function same(list, field)
    local v = list[1] and list[1][field]
    for _, m in ipairs(list) do if m[field] ~= v then return nil end end
    return v
end

-- A row in few words, for the window: "all", "Testa", "3 missing: group 2", "2 missing: rogues", "nobody has it".
function Lead.Short(r)
    local n = #r.missing
    if n == 0 then return r.asked == 0 and "nobody readable" or "all" end
    if n == 1 then return "1 missing: " .. r.missing[1].name end
    local class, group = same(r.missing, "class"), same(r.missing, "group")
    local where = r.key == "bless" and class and PLURAL[class] or (group and "group " .. group) or (class and PLURAL[class])
    if n == r.asked and n >= Lead.EVERYBODY then return "everybody (" .. n .. ")" end
    return n .. " missing" .. (where and ": " .. where or "")
end

-- Whom the check could not read, in few words: "2 too far away, 1 dead"; nil when it read everybody.
function Lead.Unread(people)
    local n, out = { far = 0, dead = 0, offline = 0, hidden = 0 }, {}
    for _, p in ipairs(people) do
        local why = p.why or p.partial and "hidden"
        if why and n[why] then n[why] = n[why] + 1 end
    end
    for _, w in ipairs({ { "far", " too far away" }, { "dead", " dead" }, { "offline", " offline" }, { "hidden", " hidden by the game" } }) do
        if n[w[1]] > 0 then out[#out + 1] = n[w[1]] .. w[2] end
    end
    return out[1] and table.concat(out, ", ") or nil
end

-- A row for the raid's chat, in as many lines as the names need; none when nobody lacks anything.
function Lead.Lines(r)
    if #r.missing == 0 then return {} end
    local start = r.chat .. ": "
    local bare = true
    for _, m in ipairs(r.missing) do if m.has then bare = false end end
    if bare and #r.missing == r.asked and r.asked >= Lead.EVERYBODY then return { start .. "everybody" } end
    local lines, line = {}, nil
    for _, m in ipairs(r.missing) do
        local one = m.name .. (m.has and " (" .. m.has .. ")" or "")
        if line and #line + #one + 2 > Lead.LINE_MAX then lines[#lines + 1], line = line, nil end
        line = line and (line .. ", " .. one) or (start .. one)
    end
    lines[#lines + 1] = line
    return lines
end

----------------------------------------------------------------------
-- Game side
----------------------------------------------------------------------
-- The units of my group, me among them; alone, just me.
local function units()
    local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
    local out = {}
    if IsInRaid and IsInRaid() then
        for i = 1, n do out[i] = "raid" .. i end
    else
        out[1] = "player"
        for i = 1, n - 1 do out[i + 1] = "party" .. i end
    end
    return out
end

-- Everybody in my group: { unit, name (the first name, whole where two share it), whole, key, class, group, rank }.
-- `rank`: 2 the leader, 1 an assistant, 0 neither, nil when the game does not say (a party, a secret answer).
function Lead.People()
    local out, first = {}, {}
    for i, unit in ipairs(units()) do
        local name, second, class = Compat.UnitIdentity(unit)
        if type(name) == "string" and name ~= "" then
            local whole = name
            if type(second) == "string" and second ~= "" and AmazingHub.Client.has.surnames and not name:find(" ", 1, true) then
                whole = name .. " " .. second
            end
            local p = { unit = unit, whole = whole, class = class, key = AmazingHub:GetPlayerKey(whole) }
            if unit:sub(1, 4) == "raid" and GetRaidRosterInfo then
                local _, rank, group = GetRaidRosterInfo(i)
                if not Compat.IsSecret(rank) then p.rank = tonumber(rank) end
                if not Compat.IsSecret(group) then p.group = tonumber(group) end
            end
            p.name = whole:match("^%S+") or whole
            first[p.name] = (first[p.name] or 0) + 1
            out[#out + 1] = p
        end
    end
    for _, p in ipairs(out) do if first[p.name] > 1 then p.name = p.whole end end
    return out
end

-- Everybody with their buffs; nil in a fight, when the game shows nobody's.
function Lead.Read()
    if Compat.InCombat() then return nil end
    local people = Lead.People()
    for _, p in ipairs(people) do
        p.why = Compat.UnitUnreadable(p.unit)
        if not p.why then
            local ok, ids, complete, none = pcall(Compat.UnitBuffIDs, p.unit)
            if ok and (ids or none == "none") then
                p.buffs, p.partial = {}, ids and not complete or nil
                for _, id in ipairs(ids or {}) do p.buffs[id] = true end
            else
                p.why = "hidden"
            end
        end
    end
    return people
end

-- Says rows in the raid's chat (a party's in a party). Only ever from a click. Returns how many lines, or nil and why not.
function Lead.Tell(rows)
    local raid = IsInRaid and IsInRaid()
    if not raid and ((GetNumGroupMembers and GetNumGroupMembers()) or 0) <= 1 then return nil, "You are not in a group." end
    if not Compat.IsLeaderOrAssist() then return nil, "Only the leader and the assistants tell the raid." end
    if Compat.InChatLockdown and Compat.InChatLockdown() then return nil, "The game blocks chat from addons just now." end
    local n = 0
    for _, r in ipairs(rows) do
        for _, line in ipairs(Lead.Lines(r)) do
            SendChatMessage(line, raid and "RAID" or "PARTY")
            n = n + 1
        end
    end
    return n
end

----------------------------------------------------------------------
-- The planned raid of now, and who of it should be an assistant
----------------------------------------------------------------------
Lead.BEFORE, Lead.AFTER = 6 * 3600, 8 * 3600   -- a raid is "now" from 6 hours before its start to 8 hours after

-- The published raid of now: { week, raid, answers }, or nil. Of several at once, the one most of my group is seated in.
function Lead.Tonight()
    local Org, Plan = AmazingHub.Org, AmazingHub.OrgPlan
    if not (Org and Plan and Plan.WeeksNow and Org.DB and Org.DB()) then return nil end
    local now = type(GetServerTime) == "function" and GetServerTime() or time()
    local members, me, cfg = Compat.GroupRoster(), Org.MyKey(), Org.Cfg()
    local weeks, best = Plan.WeeksNow(), nil
    for _, week in ipairs({ weeks[1] - 1, weeks[1], weeks[2] }) do
        local plan = Plan.Published(week)
        for _, raid in ipairs(plan and plan.raids or {}) do
            local start = Plan.When(week, raid.night, cfg, raid)
            if start and now >= start - Lead.BEFORE and now <= start + Lead.AFTER then
                local here = 0
                for _, s in ipairs(raid.seats) do
                    if s.k == me or Compat.InGroup(members, s.k) then here = here + 1 end
                end
                if not best or here > best.here or (here == best.here and math.abs(start - now) < math.abs(best.start - now)) then
                    best = { week = week, raid = raid, answers = Plan.Answers(week)[raid.id], here = here, start = start }
                end
            end
        end
    end
    return best
end

-- Who in my raid is a planned lead or tank and no assistant yet: people, each with `role` "lead" or "tank".
function Lead.ToPromote(people, raid)
    local want, out = {}, {}
    for _, s in ipairs(raid and raid.seats or {}) do if s.r == "T" then want[s.k] = "tank" end end
    if raid and raid.lead then want[raid.lead] = "lead" end
    for _, p in ipairs(people) do
        if p.rank == 0 and want[p.key] then
            p.role = want[p.key]
            out[#out + 1] = p
        end
    end
    return out
end

return Lead
