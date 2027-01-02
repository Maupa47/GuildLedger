----------------------------------------------------------------------
-- Amazing Hub - guests' soft reserves from softres.it (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-31: an import from softres.it, only for players outside the guild; members keep the two on their wishlist
-- (Features/Wishes/Reserves.lua). An officer makes the sheet on the website, guests reserve there, and the master looter
-- pastes its "Gargul" export here. From then on LootReserves.lua treats those guests like members who reserved: LV.Names
-- asks GR.Names, and the raid's addons hear them in the same RES message. The sheet stays on this PC; nothing sends it.
--   Names are typed by hand on the website: they are compared without capitals, a missing surname is fine as long as only
--   one player in the raid can be meant, and the master looter can say who somebody is (GR.Assign).
-- The window: LootDesk.lua. The export's format: SoftRes.Read (SoftResSystem.lua).
----------------------------------------------------------------------
local GR = {}
AmazingHub.GuestReserves = GR
local LV, LP, R = AmazingHub.LootReserves, AmazingHub.LootPack, AmazingHub.Reserves
if not (LV and LP and R and R.PER_RAID and AmazingHub.SoftRes) then return end

GR.AFTER = 12 * 3600       -- a sheet counts until so long after its raid's start
GR.KEEP = 48 * 3600        -- without a start in the export: so long after the import
GR.MAX = 200               -- players on a sheet

local function now() return GetServerTime() end

-- db.guestReserves = { at, till, guests = { { name, items = { id, ... }, as = who it is in the raid, won = { [id] = true } }, ... } }
function GR.Sheet()
    local s = AmazingHub.db and AmazingHub.db.guestReserves
    if type(s) ~= "table" or type(s.guests) ~= "table" or now() > (tonumber(s.till) or 0) then return nil end
    return s
end

function GR.Clear() if AmazingHub.db then AmazingHub.db.guestReserves = nil end end

-- "Kim-Realm " as "Kim"; nil for what is no name.
local function plain(name)
    name = type(name) == "string" and name:gsub("%-.*$", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "") or ""
    if name == "" or #name > 64 or name:find("[%c|,]") then return nil end
    return name
end

-- The export's text. True, or false and the reason; then the sheet before it stays.
function GR.Import(raw)
    if not LP.Officer() then return false, "Only officers and raid loot leaders can import reserves." end
    local items, kind, meta = AmazingHub.SoftRes.Read(raw)
    if not items then return false, kind end
    local by, guests, ids = {}, {}, {}
    for item in pairs(items) do ids[#ids + 1] = item end
    table.sort(ids)
    for _, item in ipairs(ids) do
        for _, e in ipairs(items[item]) do
            local name = plain(e.name)
            local key = name and AmazingHub.FoldCase(name)
            if key and not by[key] and #guests < GR.MAX then
                by[key] = { name = name, items = {}, won = {} }
                guests[#guests + 1] = by[key]
            end
            local g = key and by[key]
            if g and not g[item] then
                g[item] = true
                g.items[#g.items + 1] = item
            end
        end
    end
    if #guests == 0 then return false, "Nobody has reserved anything in this export." end
    for _, g in ipairs(guests) do
        for _, item in ipairs(g.items) do g[item] = nil end
        g.items, g.over = R.Cap(g.items)
        if g.over == 0 then g.over = nil end
    end
    table.sort(guests, function(a, b) return AmazingHub.FoldCase(a.name) < AmazingHub.FoldCase(b.name) end)
    -- The same sheet again (somebody added a reserve): what was won and who is who stays.
    local before = GR.Sheet()
    for _, old in ipairs(before and before.guests or {}) do
        local g = by[AmazingHub.FoldCase(old.name)]
        if g then g.as, g.won = old.as, type(old.won) == "table" and old.won or {} end
    end
    local start = tonumber(meta and meta.raidStartsAt) or 0
    local till = start + GR.AFTER
    if till <= now() or start > now() + 30 * 86400 then till = now() + GR.KEEP end
    AmazingHub.db.guestReserves = { at = now(), till = till, guests = guests }
    return true
end

----------------------------------------------------------------------
-- Who is who
----------------------------------------------------------------------
-- Everybody in my raid, by their whole name.
function GR.Raid()
    local out = {}
    for i = 1, IsInRaid() and GetNumGroupMembers() or 0 do
        local name, second = AmazingHub.Compat.UnitIdentity("raid" .. i)
        if type(name) == "string" and not AmazingHub.Compat.IsSecret(name, second) then
            if AmazingHub.Client.has.surnames and type(second) == "string" and second ~= "" and not name:find(" ", 1, true) then
                name = name .. " " .. second
            end
            out[#out + 1] = name
        end
    end
    table.sort(out)
    return out
end

local function first(name) return name:match("^%S+") end
-- The one in the raid whom the sheet's `name` can be, or nil; and whether there are several.
local function find(name, raid)
    name = AmazingHub.FoldCase(name)
    local found
    for _, n in ipairs(raid) do
        local other = AmazingHub.FoldCase(n)
        if other == name then return n end
        if first(other) == first(name) and not (other:find(" ", 1, true) and name:find(" ", 1, true)) then
            if found then return nil, true end
            found = n
        end
    end
    return found
end

-- Everybody on the sheet: { guest, as = their name in the raid, state }. States: "raid" (here, their reserves count),
-- "away" (nobody in the raid has this name), "unclear" (several could be meant), "member" (their wishlist counts
-- instead), "own" (a guest who has the addon and reserved there: that counts instead).
function GR.Rows()
    local s, raid, out, here = GR.Sheet(), GR.Raid(), {}, {}
    for _, n in ipairs(raid) do here[n] = true end
    for _, g in ipairs(s and s.guests or {}) do
        local as, several
        if g.as and here[g.as] then as = g.as else as, several = find(g.name, raid) end
        local state = as and "raid" or several and "unclear" or "away"
        if state ~= "unclear" and LP.InGuild(as or g.name) then state = "member" end
        if (state == "raid" or state == "away") and R.GuestHas(as or g.name) then state = "own" end
        out[#out + 1] = { guest = g, as = as, state = state }
    end
    return out
end

-- Players of my raid from outside the guild whom no name on the sheet is: whom an "away" one can be.
function GR.Free(rows)
    local taken, out = {}, {}
    for _, r in ipairs(rows or GR.Rows()) do if r.as then taken[r.as] = true end end
    for _, n in ipairs(GR.Raid()) do if not taken[n] and not LP.InGuild(n) then out[#out + 1] = n end end
    return out
end
function GR.Assign(guest, name) guest.as = name end

----------------------------------------------------------------------
-- What LootReserves.lua asks
----------------------------------------------------------------------
local function has(g, item)
    for _, i in ipairs(g.items) do if i == item then return not g.won[item] end end
    return false
end

-- The guests in the raid who reserved `item` and did not win it yet, as the loot table names them.
function GR.Names(lm, item)
    local out, seen = {}, {}
    for _, r in ipairs(GR.Sheet() and GR.Rows() or {}) do
        local name = r.state == "raid" and has(r.guest, item) and lm:RaidRollerName(r.as)
        if name and not seen[name] then
            seen[name] = true
            out[#out + 1] = name
        end
    end
    return out
end

-- By the master looter's click on Open Roll: guests may be without the addon, so the raid's chat tells them.
function GR.Say(lm, loot)
    local names = GR.Names(lm, loot.itemId)
    if #names == 0 then return end
    lm:SafeSendChat(string.format("[Reserved] %s: you reserved this on softres.it, type /roll to go for it.", LV.List(names, 5)), "RAID")
end

-- `name` won a reserved item (`won` true), or it was taken back (nil).
function GR.Won(name, item, won)
    for _, r in ipairs(GR.Sheet() and GR.Rows() or {}) do
        if r.state == "raid" and LV.Same(r.as, name) then r.guest.won[item] = won end
    end
end

-- For the tooltip: the sheet's names (nobody whose wishlist counts) with `item`.
function GR.Reserved(item)
    local out = {}
    for _, r in ipairs(GR.Sheet() and GR.Rows() or {}) do
        if r.state ~= "member" and r.state ~= "own" and has(r.guest, item) then out[#out + 1] = r.as or r.guest.name end
    end
    return out
end
