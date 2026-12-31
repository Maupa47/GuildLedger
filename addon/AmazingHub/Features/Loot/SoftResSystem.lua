----------------------------------------------------------------------
-- Amazing Hub — SoftRes System
-- Imports soft reservation data from softres.it.
-- Supports the Gargul export format (base64 → zlib → JSON) and
-- the legacy CSV format (ItemId,Name,Class,Note,Plus).
----------------------------------------------------------------------
-- Not on retail, which is personal loot only (ADR-0026): absent there, as TBC content is elsewhere.
if AmazingHub.Client.isRetail then return end

local SoftRes = {}
AmazingHub.SoftRes = SoftRes

local L = AmazingHub.L
local C = AmazingHub.Colors

----------------------------------------------------------------------
-- Base64 decoder (standard RFC 4648, no external library needed)
----------------------------------------------------------------------
local _B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local _B64MAP = {}
for i = 0, 63 do _B64MAP[_B64:sub(i+1, i+1)] = i end

local function Base64Decode(str)
    str = str:gsub("[^%w+/=]", "")
    local out = {}
    for i = 1, #str, 4 do
        local b0 = _B64MAP[str:sub(i,   i  )] or 0
        local b1 = _B64MAP[str:sub(i+1, i+1)] or 0
        local b2 = _B64MAP[str:sub(i+2, i+2)] or 0
        local b3 = _B64MAP[str:sub(i+3, i+3)] or 0
        out[#out+1] = string.char(b0 * 4 + math.floor(b1 / 16))
        if str:sub(i+2, i+2) ~= "=" then
            out[#out+1] = string.char((b1 % 16) * 16 + math.floor(b2 / 4))
        end
        if str:sub(i+3, i+3) ~= "=" then
            out[#out+1] = string.char((b2 % 4) * 64 + b3)
        end
    end
    return table.concat(out)
end

-- The JSON decoder is Core/Utils.lua's (AmazingHub.JsonDecode): the companion import needs it on
-- retail, where this module is absent (issue #182).
local JsonDecode = AmazingHub.JsonDecode

----------------------------------------------------------------------
-- Initialize: ensure DB keys exist
----------------------------------------------------------------------
function SoftRes:Initialize()
    if not AmazingHub.db then return end
    AmazingHub.db.softRes = AmazingHub.db.softRes or { items = {}, meta = {}, distributed = {} }
    self:HookTooltips()
end

----------------------------------------------------------------------
-- Read: a softres.it export (Gargul's string or the CSV; the format is found out) as
-- { [itemId] = { { name, class, note, plusOnes, hard? }, ... } }, "gargul" or "csv", and its metadata.
-- Nil and the reason when it cannot be read. Nothing is saved: Features/Loot/GuestReserves.lua keeps its own.
----------------------------------------------------------------------
function SoftRes.Read(raw)
    raw = (raw or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if raw == "" then return nil, L["SoftRes: no data to import."] end
    -- CSV detection: header row or first field is a plain number followed by comma
    if raw:match("^ItemId,") or raw:match("^%d+,[^|]") then
        return SoftRes.ReadCSV(raw), "csv"
    end
    local columns = SoftRes.Columns(raw)
    if columns then return columns, "csv" end
    return SoftRes.ReadGargul(raw)
end

-- A CSV whose first line names its columns, in any order ("Item Name,Item ID,From,Raider Name,..." on the Forever site, "Item,ItemId,From,Name,..."
-- before); nil when it is none.
local function cells(line)
    local out, at = {}, 1
    while at <= #line + 1 do
        local quoted, past = line:match('^"(.-)"(),', at)
        if not quoted then quoted, past = line:match('^"(.-)"()$', at) end
        if quoted then
            out[#out + 1], at = quoted, past + 1
        else
            local comma = line:find(",", at, true) or #line + 1
            out[#out + 1], at = line:sub(at, comma - 1), comma + 1
        end
    end
    return out
end
function SoftRes.Columns(raw)
    local at, items
    for line in raw:gmatch("[^\r\n]+") do
        local row = cells(line)
        if not at then
            at, items = {}, {}
            for i, head in ipairs(row) do at[(head:lower():gsub("[^a-z]", ""))] = i end
            at.name, at.class = at.name or at.raidername, at.class or at.raiderclass
            if not (at.itemid and at.name) then return nil end
        else
            local item, name = tonumber(row[at.itemid]), row[at.name]
            if item and name and name ~= "" then
                items[item] = items[item] or {}
                table.insert(items[item], { name = name, class = row[at.class or 0] or "", note = "", plusOnes = 0 })
            end
        end
    end
    return items
end

function SoftRes:Import(raw)
    local items, source, meta = SoftRes.Read(raw)
    if not items then
        AmazingHub:Print(source)
        return false
    end
    return self:LoadItems(items, source, meta)
end

----------------------------------------------------------------------
-- Gargul export: base64 → zlib decompress → JSON
----------------------------------------------------------------------
function SoftRes.ReadGargul(raw)
    local compressed = Base64Decode(raw)
    if not compressed or #compressed == 0 then return nil, L["SoftRes: could not base64-decode import string."] end

    local LibDeflate = LibStub and LibStub("LibDeflate", true)
    if not LibDeflate then return nil, L["SoftRes: LibDeflate not available."] end

    local read, jsonStr = pcall(LibDeflate.DecompressZlib, LibDeflate, compressed)
    if not read or not jsonStr then
        return nil, L["SoftRes: decompression failed. Make sure you copied the full Gargul export."]
    end

    local ok, data = pcall(JsonDecode, jsonStr)
    if not ok or type(data) ~= "table" then
        return nil, L["SoftRes: failed to parse JSON. The import string may be corrupted."]
    end
    return SoftRes.ItemsOf(data), "gargul", type(data.metadata) == "table" and data.metadata or nil
end

----------------------------------------------------------------------
-- Legacy CSV: ItemId,Name,Class,Note,Plus
-- Also accepts a simpler two-column format: ItemId,Name
----------------------------------------------------------------------
function SoftRes.ReadCSV(raw)
    local items = {}
    local first = true
    for line in (raw .. "\n"):gmatch("([^\r\n]*)\r?\n") do
        line = line:gsub("^%s+", ""):gsub("%s+$", "")
        if first and (line:match("^ItemId") or line:match("^itemid")) then
            first = false
        elseif line ~= "" then
            first = false
            local id, name, class, note, plus = line:match("^(%d+),([^,]*),?([^,]*),?([^,]*),?(%d*)")
            if id and name and name ~= "" then
                local itemId = tonumber(id)
                if itemId then
                    items[itemId] = items[itemId] or {}
                    table.insert(items[itemId], {
                        name     = name,
                        class    = class or "",
                        note     = note or "",
                        plusOnes = tonumber(plus) or 0,
                    })
                end
            end
        end
    end
    return items
end

----------------------------------------------------------------------
-- Parse the decoded Gargul JSON structure
----------------------------------------------------------------------
function SoftRes.ItemsOf(data)
    local items = {}

    -- softreserves: each entry has a player name and a list of items: plain IDs, or { id = ... }
    if type(data.softreserves) == "table" then
        for _, sr in ipairs(data.softreserves) do
            local name  = sr.name  or sr.Name  or ""
            local class = sr.class or sr.Class or ""
            local note  = sr.note  or ""
            local plus  = sr.plusOnes or 0
            local list  = sr.Items or sr.items or {}
            if name ~= "" and type(list) == "table" then
                for _, rawId in ipairs(list) do
                    local itemId = tonumber(type(rawId) == "table" and (rawId.id or rawId.Id) or rawId)
                    if itemId then
                        items[itemId] = items[itemId] or {}
                        table.insert(items[itemId], {
                            name     = name,
                            class    = class,
                            note     = note,
                            plusOnes = plus,
                        })
                    end
                end
            end
        end
    end

    -- hardreserves: item reserved for a specific player
    if type(data.hardreserves) == "table" then
        for _, hr in ipairs(data.hardreserves) do
            local itemId = tonumber(hr.id or hr.Id)
            local for_   = hr["for"] or ""
            if itemId and for_ ~= "" then
                items[itemId] = items[itemId] or {}
                table.insert(items[itemId], {
                    name     = for_,
                    class    = "",
                    note     = hr.note or "",
                    plusOnes = 0,
                    hard     = true,
                })
            end
        end
    end

    return items
end

----------------------------------------------------------------------
-- Commit item table to DB and print a summary
----------------------------------------------------------------------
function SoftRes:LoadItems(items, source, meta)
    AmazingHub.db.softRes = {
        items       = items,
        distributed = {},
        meta        = {
            importedAt   = time(),
            raidStartsAt = meta and (meta.raidStartsAt or 0) or 0,
            source       = source or "unknown",
            listId       = meta and (meta.id or "") or "",
        },
    }

    -- Count unique items and players
    local itemCount, playerSeen = 0, {}
    for _, list in pairs(items) do
        itemCount = itemCount + 1
        for _, e in ipairs(list) do
            playerSeen[strlower(e.name or "")] = true
        end
    end
    local playerCount = 0
    for _ in pairs(playerSeen) do playerCount = playerCount + 1 end

    AmazingHub:Print(string.format(L["SoftRes imported: %d items, %d reservations (%s)"],
        itemCount, playerCount, source))

    -- Notify UI to refresh if the SoftRes panel is visible
    if AmazingHub.softResRefresh then AmazingHub.softResRefresh() end

    return true
end

----------------------------------------------------------------------
-- Accessors
----------------------------------------------------------------------
function SoftRes:GetDB()
    return AmazingHub.db and AmazingHub.db.softRes
end

-- The reserves in force: the site's while its raid's night lasts (never copied into db.softRes), else
-- the imported sheet's. Every reader goes through here.
function SoftRes:ActiveItems()
    local site = AmazingHub.SiteLoot and AmazingHub.SiteLoot:Reserves()
    if site then return site.items end
    local db = self:GetDB()
    return db and db.items
end

-- Raw list of reservers for an item (all players, any status)
function SoftRes:GetReserves(itemId)
    if AmazingHub.LootPack then return {} end   -- Amazing Hub: soft reserves give nothing (Features/Loot/LootPack.lua)
    local items = self:ActiveItems()
    return (items and items[itemId]) or {}
end

-- A sheet the site hides from the raiders (R8): the roll and the loot master's window still use it.
function SoftRes:Hidden()
    local site = AmazingHub.SiteLoot and AmazingHub.SiteLoot:Reserves()
    return site ~= nil and site.hidden == true
end

-- Who reads the other players' reserves: everybody unless the site hides the sheet (R8), and then the
-- master looter and the officers. Tooltips and the tab go through here; a RAID-chat line never reveals a
-- hidden sheet at all (it asks Hidden).
function SoftRes:OthersVisible()
    if not self:Hidden() then return true end
    local lm = AmazingHub.LootMaster
    return (AmazingHub.IsOfficer and AmazingHub:IsOfficer() or lm and lm:IsMasterLooter()) and true or false
end

-- `list` cut to the player's own reserves when the others' are not theirs to read, whole otherwise.
function SoftRes:OwnOnly(list)
    if self:OthersVisible() then return list end
    local me = strlower(AmazingHub.Compat.PlayerName() or "")
    local out = {}
    for _, e in ipairs(list) do
        if strlower(e.name or "") == me then out[#out + 1] = e end
    end
    return out
end

-- Returns reservers enriched with an inRaid flag, in-raid players first
function SoftRes:GetReservesForDisplay(itemId)
    local list = self:GetReserves(itemId)
    if #list == 0 then return {} end

    local inRaid = {}
    local numMembers = GetNumGroupMembers and GetNumGroupMembers() or 0
    for i = 1, numMembers do
        local n = AmazingHub.Compat.UnitIdentity("raid" .. i)
        if n then inRaid[strlower(n)] = true end
    end
    -- Solo / test: treat the local player as "in raid"
    local me = AmazingHub.Compat.PlayerName()
    if me then inRaid[strlower(me)] = true end

    local out = {}
    for _, e in ipairs(list) do
        out[#out+1] = {
            name     = e.name,
            class    = e.class,
            note     = e.note,
            plusOnes = e.plusOnes,
            hard     = e.hard,
            inRaid   = inRaid[strlower(e.name or "")] or false,
        }
    end
    table.sort(out, function(a, b)
        if a.inRaid ~= b.inRaid then return a.inRaid end
        return (a.name or "") < (b.name or "")
    end)
    return out
end

-- Only in-raid soft reservers for an item
function SoftRes:GetInRaidReserves(itemId)
    if AmazingHub.LootPack then return {} end   -- Amazing Hub: soft reserves give nothing (Features/Loot/LootPack.lua)
    local out = {}
    for _, e in ipairs(self:GetReservesForDisplay(itemId)) do
        if e.inRaid then out[#out+1] = e end
    end
    return out
end

-- All items that have at least one reservation, sorted by itemId
function SoftRes:GetAllItems()
    local items = self:ActiveItems()
    if not items then return {} end
    local out = {}
    for itemId, list in pairs(items) do
        out[#out+1] = { itemId = itemId, count = #list }
    end
    table.sort(out, function(a, b) return a.itemId < b.itemId end)
    return out
end

-- Mark an item as distributed to a player (so the UI can flag it)
function SoftRes:MarkDistributed(itemId, playerName)
    local db = self:GetDB()
    if not db then return end
    db.distributed = db.distributed or {}
    db.distributed[itemId] = db.distributed[itemId] or {}
    db.distributed[itemId][strlower(playerName)] = true
end

function SoftRes:IsDistributed(itemId, playerName)
    local db = self:GetDB()
    if not db or not db.distributed then return false end
    return db.distributed[itemId] and db.distributed[itemId][strlower(playerName or "")]
end

function SoftRes:Clear()
    if AmazingHub.db then
        AmazingHub.db.softRes = { items = {}, meta = {}, distributed = {} }
    end
    AmazingHub:Print(L["SoftRes data cleared."])
    if AmazingHub.softResRefresh then AmazingHub.softResRefresh() end
end

----------------------------------------------------------------------
-- Tooltip: show soft reservers when hovering an item
----------------------------------------------------------------------
function SoftRes:HookTooltips()
    AmazingHub.Compat.HookTooltip(GameTooltip, "OnTooltipSetItem", function(tt)
        if not AmazingHub:ShowsItemTooltipInfo(tt) then return end
        local _, link = AmazingHub.Compat.TooltipItem(tt)
        if not link then return end
        local itemId = tonumber(link:match("item:(%d+)"))
        if not itemId then return end
        local reserves = SoftRes:OwnOnly(SoftRes:GetReservesForDisplay(itemId))
        if #reserves == 0 then return end

        tt:AddLine(" ")
        tt:AddLine(L["Soft Reserves:"], C.gold.r, C.gold.g, C.gold.b)
        for i, e in ipairs(reserves) do
            if i > 5 then
                tt:AddLine(string.format("  ... +%d %s", #reserves - 5, L["more"]),
                    0.55, 0.55, 0.55)
                break
            end
            local r, g, b = e.inRaid and 0.3 or 0.5, e.inRaid and 1.0 or 0.5, e.inRaid and 0.3 or 0.5
            local label = "  " .. (e.name or "?")
            if e.hard     then label = label .. " [HR]"            end
            if (e.plusOnes or 0) > 0 then label = label .. " (+" .. e.plusOnes .. ")" end
            if e.note and e.note ~= "" then label = label .. "  – " .. e.note end
            tt:AddLine(label, r, g, b)
        end
        tt:Show()
    end)
end
