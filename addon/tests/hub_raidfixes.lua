-- addon/AmazingHub/Features/Raids/RaidFixes.lua: secret tooltips and loot trades by whole name. Synthetic names only.
local function check(c, what) if not c then error("FAIL: " .. what, 0) end end
local SECRET = {}
local shown, tradeWith, bags, cursor, slots, used = {}, {}, {}, nil, {}, 0
AmazingHub = {
  Client = { has = { surnames = true } }, L = setmetatable({}, { __index = function(_, k) return k end }),
  Print = function() end, db = { lootMaster = { awardHistory = {} } },
  Compat = {
    IsSecret = function(...) for i = 1, select("#", ...) do if select(i, ...) == SECRET then return true end end return false end,
    TooltipItem = function() return shown[1], shown[2] end, TooltipSpell = function() return shown[1], shown[2] end,
    TooltipUnit = function() return shown[1], shown[2] end,
    TradePartner = function() return tradeWith[1], tradeWith[2] end,
    BagIDs = function() return { 0 } end, GetContainerNumSlots = function() return #bags end,
    GetContainerItemInfo = function(_, s) return bags[s] end,
    PickupContainerItem = function(_, s) cursor = bags[s].itemID; bags[s].isLocked = true end,
    ClickTradeButton = function(i) slots[i] = cursor; cursor = nil end,
    CursorHasItem = function() return cursor ~= nil end, ClearCursor = function() cursor = nil end,
    UseContainerItem = function() used = used + 1 end,
    TradeFreeSlots = function() local o = {} for i = 1, 6 do if not slots[i] then o[#o + 1] = i end end return o end,
    TradeItemLinks = function() local o = {} for i = 1, 6 do if slots[i] then o[#o + 1] = "|Hitem:" .. slots[i] .. ":|h" end end return o end,
  },
  LootMaster = {},
}
local C, LM = AmazingHub.Compat, AmazingHub.LootMaster
-- upstream's own name matcher
local f = assert(io.open(ADDON .. "/Features/Loot/LootMaster.lua", "rb")); local src = f:read("*a"); f:close()
local a = src:find("function LootMaster:WholeRollerName", 1, true)
local b = select(2, src:find("\nend", a, true))
assert(loadstring("local LootMaster = AmazingHub.LootMaster\n" .. src:sub(a, b)))()
dofile(ADDON .. "/Features/Raids/RaidFixes.lua")
-- the hub's functions hand over to RaidFixes (Core/Compat.lua, LootMaster.lua; cleanup C4b): the fakes do the same
local RF = AmazingHub.RaidFixes
for _, fn in ipairs({ "TooltipItem", "TooltipSpell", "TooltipUnit" }) do
  local read = C[fn]
  C[fn] = function(t) return RF.Readable(read(t)) end
end
do
  local partner = C.TradePartner
  C.TradePartner = function() return RF.WholeName(partner()) end
end
function LM:OnTradeShow() return RF.TradeShow(self) end
function LM:OnTradeAcceptUpdate(a, b) return RF.TradeAccepted(self, a, b) end

for _, fn in ipairs({ "TooltipItem", "TooltipSpell", "TooltipUnit" }) do
  shown = { "Fireball", 133 }; check(select(2, C[fn]({})) == 133, fn .. " passes a plain value")
  shown = { "x", SECRET }; check(select(2, C[fn]({})) == nil, fn .. " hides a secret value")
  shown = { SECRET, 133 }; check(C[fn]({}) == nil, fn .. " hides a secret name")
  shown = {}; check(C[fn]({}) == nil, fn .. " empty")
end

local function trade(first, second) tradeWith, slots, cursor = { first, second }, {}, nil; LM:OnTradeShow() end
local function reset(...)
  LM.pendingTrades, AmazingHub.db.lootMaster.awardHistory, bags = {}, {}, {}
  for _, p in ipairs({ ... }) do
    table.insert(LM.pendingTrades, { player = p[1], itemId = p[2], link = "item" })
    table.insert(AmazingHub.db.lootMaster.awardHistory, { player = p[1], itemId = p[2] })
    table.insert(bags, { itemID = p[2] })
  end
end
for _, who in ipairs({ { "Ann", "Brook" }, { "Ann" }, { "Ann Brook" } }) do
  reset({ "Ann Brook", 11 }, { "Cid Dale", 12 })
  trade(who[1], who[2])
  check(slots[1] == 11 and not slots[2], "the winner's item, only theirs")
  LM:OnTradeAcceptUpdate(1, 0); check(#LM.pendingTrades == 2, "one accepted: nothing yet")
  LM:OnTradeAcceptUpdate(1, 1)
  check(#LM.pendingTrades == 1 and AmazingHub.db.lootMaster.awardHistory[1].received, "delivered")
  check(not AmazingHub.db.lootMaster.awardHistory[2].received, "the other is not")
end
reset({ "Ann Brook", 11 }, { "Ann Cole", 12 })
trade("Ann"); check(not slots[1], "a shared first name is nobody")
trade("Ann", "Cole"); check(slots[1] == 12, "the whole name decides")
reset({ "Ann Brook", 11 }); trade("Ann", "Other"); check(not slots[1], "a stranger with the same first name")
reset({ "Ann Brook", 11 }); trade(nil); LM:OnTradeAcceptUpdate(1, 1); check(#LM.pendingTrades == 1, "a hidden partner is nobody")
reset({ "Ann Brook", 11 }); bags[1].isLocked = true; trade("Ann", "Brook")
check(not slots[1], "a locked item stays"); slots[3] = 11; LM:OnTradeAcceptUpdate(1, 1)
check(#LM.pendingTrades == 0, "put in by hand counts")
reset({ "Ann Brook", 11 }, { "Ann Brook", 11 }); trade("Ann", "Brook"); check(slots[1] == 11 and slots[2] == 11, "two of one item")
LM:OnTradeAcceptUpdate(1, 1); check(#LM.pendingTrades == 0, "both delivered")
check(used == 0, "never used")
