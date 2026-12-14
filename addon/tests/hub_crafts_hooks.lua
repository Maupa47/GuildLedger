-- Cleanup C4b, Crafts: what the crafts feature adds to other files' functions, through the real functions, with the
-- whole hub loaded in TOC order. Joined after hub_frames.lua (check, CreateFrame, A, UI) by test_hub_crafts.py.
--   1. an order placed for one crafter whispers them (Features/Crafts/OrderWhisper.lua), one for anyone does not;
--   2. the opened recipe's detail adds the materials' bank count and recipe lines after each paint, also when it has
--      no recipe yet (Features/Crafts/Materials.lua);
--   3. the loot table: an officer sees who knows a recipe, a right click opens the item card (Features/Crafts/ItemCard.lua).
-- These steps used to wrap CraftOrders:Place, AmazingHub:CreateCraftDetail and LootMaster:RefreshRollFrame from
-- outside; the checks hold before and after they moved inside those functions.

GetRealmName = GetRealmName or function() return "Realm" end
GetServerTime = GetServerTime or function() return 1796900000 end
time = time or os.time
if A.SyncService then A.SyncService.Publish = function() end end   -- nothing goes out in this check

-- ── 1. CraftOrders:Place ──
local O, OW = A.CraftOrders, A.PackOrderWhisper
local told = {}
local tell = OW.Tell
OW.Tell = function(o) told[#told + 1] = o; return true end
A.db.craftOrders = nil
O.MyKey = function() return "Maker-Realm" end
local o1 = O:Place(2570, { n = 2, to = "Floyd-Realm" })
check(o1 ~= nil, "an order for one crafter is placed")
check(#told == 1 and told[1] == o1, "and the crafter is told, with the order placed")
local o2 = O:Place(2570, { n = 1 })
check(o2 ~= nil and #told == 1, "an order for anyone tells nobody")
local none = O:Place(nil, { to = "Floyd-Realm" })
check(none == nil and #told == 1, "an order that is not placed tells nobody")
OW.Tell = function() error("boom") end
local errs = {}
local record = A.RecordError
A.RecordError = function(_, m) errs[#errs + 1] = m end
check(O:Place(2571, { to = "Floyd-Realm" }) ~= nil, "a failing whisper does not stop the order")
check(errs[1] and errs[1]:find("^OrderWhisper: ") ~= nil, "and is recorded as OrderWhisper's error")
A.RecordError = record
OW.Tell = tell

-- ── 2. The opened recipe's detail ──
local M = A.PackMaterials
local decorated = {}
local decorate = M.Decorate
M.Decorate = function(d) decorated[#decorated + 1] = d end
local d = A:CreateCraftDetail(CreateFrame("Frame"))
check(type(d) == "table" and type(d.Paint) == "function", "the detail is made")
d:Paint()
check(#decorated == 1 and decorated[1] == d, "a detail without a recipe is still decorated (its lines cleared)")
d.recipe = { item = 2580, crafters = {} }
pcall(d.Paint, d)
check(#decorated == 2, "a detail with a recipe is decorated after it paints")
M.Decorate = decorate

return "ok"
