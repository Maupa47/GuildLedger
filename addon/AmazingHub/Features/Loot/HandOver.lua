----------------------------------------------------------------------
-- Amazing Hub - what the master looter still has to hand over (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-31: who won what, and how long it can still be traded. The list is LootMaster.pendingTrades (an award adds
-- to it, a finished trade or an undo takes off); kept in the saved data here, so that a /reload does not lose it.
-- Trading by itself is as before (Features/Raids/RaidFixes.lua). The window: LootDesk.lua.
----------------------------------------------------------------------
local HO = {}
AmazingHub.HandOver = HO
local Compat = AmazingHub.Compat

HO.KEEP = 24 * 3600        -- an entry is forgotten after so long
HO.SOON = 20 * 60          -- so little time left is shown in red

-- The saved list, without the old ones: LootMaster:Initialize takes it as its pendingTrades.
function HO.Load()
    local db = AmazingHub.db
    if type(db.handOver) ~= "table" then db.handOver = {} end
    local list = db.handOver
    for i = #list, 1, -1 do
        local e = list[i]
        if type(e) ~= "table" or type(e.player) ~= "string" or type(e.link) ~= "string" or type(e.itemId) ~= "number"
            or GetServerTime() - (tonumber(e.timestamp) or 0) > HO.KEEP then
            table.remove(list, i)
        end
    end
    return list
end

-- { [item] = { { bag, slot }, ... } } of my bags
local function inBags()
    local out = {}
    for _, bag in ipairs(Compat.BagIDs()) do
        for slot = 1, Compat.GetContainerNumSlots(bag) or 0 do
            local info = Compat.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                out[info.itemID] = out[info.itemID] or {}
                table.insert(out[info.itemID], { bag, slot })
            end
        end
    end
    return out
end

local function span(seconds)
    local m = math.max(0, math.floor(seconds / 60))
    return m >= 60 and string.format("%d h %d min", math.floor(m / 60), m % 60) or string.format("%d min", m)
end

-- How long an item can still be handed over, in words, and whether that is urgent.
function HO.TimeText(state, seconds, ago)
    if state == "timed" and seconds then return span(seconds) .. " left", seconds <= HO.SOON end
    if state == "timed" then return "can still be traded", false end
    if state == "free" then return "can be traded any time", false end
    if state == "bound" then return "can't be traded any more", true end
    if state == "gone" then return "not in your bags", false end
    return "given " .. span(ago) .. " ago", false
end

-- What this character still has to hand over, the most urgent first: { entry, text, urgent, here }
function HO.List()
    local LM, me = AmazingHub.LootMaster, Compat.PlayerName()
    local bags, out = nil, {}
    for _, e in ipairs(LM and LM.pendingTrades or {}) do
        if not e.by or e.by == me then
            bags = bags or inBags()
            local at = table.remove(bags[e.itemId] or {}, 1)
            local state, seconds
            if at then state, seconds = Compat.TradeTimeLeft(at[1], at[2]) else state = "gone" end
            local text, urgent = HO.TimeText(state, seconds, GetServerTime() - (e.timestamp or 0))
            out[#out + 1] = { entry = e, text = text, urgent = urgent, here = at ~= nil, left = seconds or math.huge }
        end
    end
    table.sort(out, function(a, b)
        if a.left ~= b.left then return a.left < b.left end
        return (a.entry.timestamp or 0) < (b.entry.timestamp or 0)
    end)
    return out
end

-- Handed over in another way: off the list. The award stays as it is.
function HO.Done(entry)
    local list = AmazingHub.LootMaster.pendingTrades
    for i, e in ipairs(list) do if e == entry then table.remove(list, i) return true end end
    return false
end
