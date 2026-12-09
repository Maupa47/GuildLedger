----------------------------------------------------------------------
-- Amazing Hub - fixes for raids on WoW: Forever (Amazing Forever Guild Pack; our own file, not upstream)
--   Tooltips: in a fight the client keeps some spells, items and units secret. Upstream passed them on to
--   code that looks them up in a table, which raises. Here a secret answer is no answer.
--   Loot trades: UnitName gives the first name (the surname apart, or not at all), awards carry the whole
--   name, so upstream never recognised the winner in the trade window.
-- Copied in by tools/rebrand-hub.py from addon/hub-extra/; edit it there.
----------------------------------------------------------------------
local Compat = AmazingHub.Compat
local LM = AmazingHub.LootMaster

for _, fn in ipairs({ "TooltipItem", "TooltipSpell", "TooltipUnit" }) do
    local read = Compat[fn]
    if read then
        Compat[fn] = function(tooltip)
            local name, what = read(tooltip)
            if Compat.IsSecret(name, what) then return nil end
            return name, what
        end
    end
end

-- The second answer is the surname there, not a realm (as Compat.GroupRoster reads it).
if Compat.TradePartner and AmazingHub.Client.has.surnames then
    local partner = Compat.TradePartner
    function Compat.TradePartner()
        local name, second = partner()
        if not name then return nil end
        if type(second) == "string" and second ~= "" and not name:find(" ", 1, true) then name = name .. " " .. second end
        return name
    end
end

if not LM then return end

local function idOf(link) return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil end

-- The player of the waiting items whom the trade partner is, or nil. A bare first name two winners share
-- could be either: then nobody, and the loot master puts the item in by hand.
local function winnerIn(partner)
    if not partner then return nil end
    local found
    for _, p in ipairs(LM.pendingTrades or {}) do
        if p.player == partner then return p.player end
        if AmazingHub.Client.has.surnames and LM:WholeRollerName(p.player, partner) then
            if found and found ~= p.player then return nil end
            found = p.player
        end
    end
    return found
end

-- The item into a free slot of my side. Picked up and dropped, never "used": using an item when the trade has
-- just closed would equip it, and bind it.
local function putIn(itemId, tradeSlot)
    for _, bag in ipairs(Compat.BagIDs()) do
        for slot = 1, Compat.GetContainerNumSlots(bag) or 0 do
            local info = Compat.GetContainerItemInfo(bag, slot)
            if info and info.itemID == itemId and not info.isLocked then
                Compat.PickupContainerItem(bag, slot)
                Compat.ClickTradeButton(tradeSlot)
                if Compat.CursorHasItem() then Compat.ClearCursor() end
                return true
            end
        end
    end
    return false
end

function LM:OnTradeShow()
    local winner = winnerIn(Compat.TradePartner())
    self.packTradeWith = winner
    if not winner or Compat.CursorHasItem() then return end   -- what the player holds is theirs to place
    local free, n = Compat.TradeFreeSlots(), 0
    for _, p in ipairs(self.pendingTrades) do
        if p.player == winner and free[n + 1] and putIn(p.itemId, free[n + 1]) then
            n = n + 1
            AmazingHub:Print(string.format(AmazingHub.L["|cff00ff00Auto-added:|r %s to trade."], p.link))
        end
    end
end

-- Both accepted: what I handed over, put in by the hub or by hand, is delivered.
function LM:OnTradeAcceptUpdate(mine, theirs)
    local winner = self.packTradeWith
    if not winner or Compat.IsSecret(mine, theirs) or mine ~= 1 or theirs ~= 1 then return end
    local given = {}
    for _, link in ipairs(Compat.TradeItemLinks()) do
        local id = idOf(link)
        if id then given[id] = (given[id] or 0) + 1 end
    end
    local history = AmazingHub.CoreManager and AmazingHub.CoreManager:GetAwardHistory()
        or (AmazingHub.db.lootMaster and AmazingHub.db.lootMaster.awardHistory) or {}
    for i = #self.pendingTrades, 1, -1 do
        local p = self.pendingTrades[i]
        if p.player == winner and (given[p.itemId] or 0) > 0 then
            given[p.itemId] = given[p.itemId] - 1
            for _, a in ipairs(history) do
                if a.itemId == p.itemId and a.player == p.player and not a.received then a.received = true; break end
            end
            AmazingHub:Print(string.format(AmazingHub.L["|cff00ff00Trade complete:|r %s delivered to %s."], p.link, p.player))
            table.remove(self.pendingTrades, i)
        end
    end
end
