----------------------------------------------------------------------
-- Amazing Hub - everything that drops in a raid (Amazing Forever Guild Pack 0.13.0; our own file, not upstream)
-- Admin, 2026-12-15: "raid keeps track of all items that get dropped", green (uncommon) and better. The loot history
-- holds only what the loot master awarded; this list holds every item, trash included, and who got it.
-- Two sources, joined so that an item is one row:
--   the loot window this player opens (Features/Crafts/DropSeen.lua hands it over): the item and its boss;
--   the game's own loot lines ("X receives loot: ..."): the item and who got it, also from corpses others opened.
-- Kept on this PC (db.raidDrops, shared/schema.md 8); after a raid without an officer one member's list goes to the officers
-- (Features/Raids/OrgReport.lua). Shown in Loot > History > All drops
-- (LootWindow.lua) and on the raid night's Loot page (Features/Raids/NightLoot.lua). Follows the switch of the loot
-- history (feature "lootTracker"). Loads after DropSeen.lua.
----------------------------------------------------------------------
local R = {}
AmazingHub.RaidDrops = R

local Compat = AmazingHub.Compat
R.MAX = 1500            -- items kept, newest last
R.MIN_QUALITY = 2       -- green
R.HANDOUT = 2 * 3600    -- a dropped item may be handed out this much later (master looter)
R.SAME_WINDOW = 600     -- the same corpse looked at again, also after a /reload

local function now() return GetServerTime() end
local function on()
    return not AmazingHub.IsFeatureEnabled or AmazingHub:IsFeatureEnabled("lootTracker")
end
local function list()
    local db = AmazingHub.db
    if not db then return nil end
    if type(db.raidDrops) ~= "table" then db.raidDrops = {} end
    return db.raidDrops
end

-- The raid this player is in: instance id and name, or nil (DropSeen asks the game).
local function raidHere()
    local D = AmazingHub.DropSeen
    if not (D and D.Where) then return nil end
    local id, name, kind = D.Where()
    if kind ~= "raid" then return nil end
    return id, name
end

-- An item's quality, or nil while the client does not know the item yet.
local function qualityOf(link)
    local _, _, q = Compat.GetItemInfo(link)
    return tonumber(q) or tonumber(type(link) == "string" and link:match("|cnIQ(%d+):") or nil)
end

-- The whole name of who the line names. Forever writes a surname with a hyphen where a space is not allowed (a realm is
-- never in a name there); a first name alone is completed from the group when only one member has it.
local function wholeName(who)
    if not (AmazingHub.Client and AmazingHub.Client.has and AmazingHub.Client.has.surnames) then return who end
    who = who:gsub("%-", " ")
    if who:find(" ", 1, true) or not Compat.GroupRoster then return who end
    local found
    for key in pairs((Compat.GroupRoster())) do
        local name = key:match("^([^-]+)") or key
        if name:sub(1, #who + 1) == who .. " " then
            if found then return who end
            found = name
        end
    end
    return found or who
end

local function add(row)
    local l = list()
    l[#l + 1] = row
    while #l > R.MAX do table.remove(l, 1) end
    if R.onChange then pcall(R.onChange) end
end

----------------------------------------------------------------------
-- The loot window: one entry of packSeen.drops, as DropSeen wrote it
----------------------------------------------------------------------
function R.FromWindow(d)
    if type(d) ~= "table" or d.k ~= "raid" or not on() or not list() then return end
    local open = {}   -- items of this boss still without an owner: the same corpse opened again
    for _, r in ipairs(list()) do
        if not r.w and r.i == d.i and r.e == d.e and d.t - r.t <= R.SAME_WINDOW then open[r.it] = (open[r.it] or 0) + 1 end
    end
    for _, it in ipairs(d.items or {}) do
        if (open[it[1]] or 0) > 0 then
            open[it[1]] = open[it[1]] - 1
        elseif (tonumber(it[2]) or 0) >= R.MIN_QUALITY then
            add({ t = d.t, i = d.i, n = d.n, e = d.e, b = d.b, it = it[1], q = it[2], l = it[3] })
        end
    end
end

----------------------------------------------------------------------
-- The loot lines. The client's own texts say which line is loot (a roll, a craft or a quest reward is another text):
-- the longer "x2" form first, and one's own line has no name in it.
----------------------------------------------------------------------
local FORMS = { { "LOOT_ITEM_SELF_MULTIPLE", true }, { "LOOT_ITEM_SELF", true }, { "LOOT_ITEM_MULTIPLE" }, { "LOOT_ITEM" } }

-- "%s receives loot: %sx%d." as a pattern, and which capture is which argument ("%2$s" in some languages).
local function pattern(text)
    local out, order, at, n = { "^" }, {}, 1, 0
    while true do
        local s, e, pos, kind = text:find("%%(%d*)%$?([sd])", at)
        out[#out + 1] = (text:sub(at, (s or 0) - 1):gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
        if not s then break end
        n = n + 1
        order[n] = tonumber(pos) or n
        out[#out + 1] = kind == "d" and "(%d+)" or "(.-)"
        at = e + 1
    end
    return table.concat(out) .. "$", order
end

-- Who (nil: this player), the item's link and how many; nil when the line is no loot line.
function R.Parse(text)
    for _, form in ipairs(FORMS) do
        local fmt = _G[form[1]]
        if type(fmt) == "string" then
            local pat, order = pattern(fmt)
            local got, v = { text:match(pat) }, {}
            for i, x in ipairs(got) do v[order[i]] = x end
            if #got > 0 then
                local link = form[2] and v[1] or v[2]
                if type(link) == "string" and link:find("item:%d+") then
                    return true, (not form[2]) and v[1] or nil, link, tonumber(form[2] and v[2] or v[3]) or 1
                end
            end
        end
    end
    return nil
end

function R.OnLine(text)
    if Compat.IsSecret(text) or type(text) ~= "string" or not on() or not list() then return end
    local inst, name = raidHere()
    if not inst then return end
    local ok, who, link, count = R.Parse(text)
    if not ok then return end
    local q = qualityOf(link)
    if q and q < R.MIN_QUALITY then return end
    who = who or Compat.PlayerName()
    if type(who) ~= "string" then return end
    who = wholeName(who)
    local id, t = tonumber(link:match("item:(%d+)")), now()
    for _, r in ipairs(list()) do   -- the oldest one that dropped and nobody has yet
        if not r.w and r.it == id and r.i == inst and t - r.t <= R.HANDOUT then
            r.w, r.c = who, count > 1 and count or nil
            if R.onChange then pcall(R.onChange) end
            return
        end
    end
    local enc, boss = AmazingHub.DropSeen.Boss(0, inst, t)
    add({ t = t, i = inst, n = name, e = enc, b = boss, it = id, q = q, l = link:match("|h%[(.-)%]|h"), w = who,
        c = count > 1 and count or nil })
end

----------------------------------------------------------------------
-- A raid report (Features/Raids/OrgReport.lua): what one member's list holds of a raid, and an officer's list taking it
----------------------------------------------------------------------
-- The items of one instance between two times, at most `most`, as they may travel.
function R.Between(inst, from, to, most)
    local out = {}
    for _, r in ipairs(list() or {}) do
        if r.i == inst and r.t >= from and r.t <= to and #out < most then
            out[#out + 1] = { t = r.t, e = r.e, b = r.b, it = r.it, q = r.q, l = r.l, w = r.w, c = r.c }
        end
    end
    return out
end

-- Takes rows somebody reported, `by` = their name. Each of them is one item: one this list has already (the same item in the
-- same raid, a hand-out apart at most, and not somebody else's) only learns who got it; the others are added.
function R.Merge(rows, by)
    local l, used = list(), {}
    if not l or not on() then return 0 end
    local function first(name) return name and (name:match("^([^%-]+)") or name):lower() end
    local function find(x, sameOwner)
        for _, r in ipairs(l) do
            if not used[r] and r.it == x.it and r.i == x.i and math.abs(r.t - x.t) <= R.HANDOUT then
                if sameOwner and r.w and first(r.w) == first(x.w) then return r end
                if not sameOwner and (not r.w or not x.w) then return r end
            end
        end
    end
    local hit, n = {}, 0
    for pass = 1, 2 do   -- the sure ones first
        for _, x in ipairs(rows) do
            local r = not hit[x] and find(x, pass == 1)
            if r then
                hit[x], used[r] = true, true
                r.w, r.c = r.w or x.w, r.c or x.c
            end
        end
    end
    for _, x in ipairs(rows) do
        if not hit[x] then
            x.by = by
            l[#l + 1] = x
            n = n + 1
        end
    end
    if n > 0 then
        table.sort(l, function(a, b) return a.t < b.t end)
        while #l > R.MAX do table.remove(l, 1) end
    end
    if R.onChange then pcall(R.onChange) end
    return n
end

----------------------------------------------------------------------
-- Reading
----------------------------------------------------------------------
-- The raid day of a moment, "20261216": from 10:00 to 09:59 server time, so a night past midnight stays one.
function R.NightOf(t)
    local c = Compat.RealmClock(t - 10 * 3600)
    return string.format("%04d%02d%02d", c.year, c.month, c.day)
end

-- The items, newest first; `night` = only that raid day. What turned out to be below green is dropped for good.
function R.List(night)
    local l, out = list(), {}
    for i = #(l or {}), 1, -1 do
        local r = l[i]
        if not r.q then r.q = qualityOf("item:" .. tostring(r.it)) end
        if r.q and r.q < R.MIN_QUALITY then
            table.remove(l, i)
        elseif not night or R.NightOf(r.t) == night then
            out[#out + 1] = r
        end
    end
    return out
end

-- The raid days there are, newest first: { key, n = items, raid = the raids' names }.
function R.Nights()
    local out, by = {}, {}
    for _, r in ipairs(R.List()) do
        local key = R.NightOf(r.t)
        local e = by[key]
        if not e then
            e = { key = key, n = 0, names = {}, raid = "" }
            by[key] = e
            out[#out + 1] = e
        end
        e.n = e.n + 1
        if r.n and r.n ~= "" and not e.names[r.n] then
            e.names[r.n] = true
            e.raid = e.raid == "" and r.n or (e.raid .. ", " .. r.n)
        end
    end
    return out
end

if type(CreateFrame) == "function" and Compat.RegisterEvent then
    local frame = CreateFrame("Frame")
    Compat.RegisterEvent(frame, "CHAT_MSG_LOOT")
    frame:SetScript("OnEvent", function(_, _, text) AmazingHub:SafeCall(R.OnLine, text) end)
end

return R
