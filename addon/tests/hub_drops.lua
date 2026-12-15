-- Everything that drops in a raid (addon/AmazingHub/Features/Loot/RaidDrops.lua, with the real DropSeen.lua) and the raid
-- night's Loot page's lines (Features/Raids/NightLoot.lua). Synthetic names and items. Run by test_hub_loot.py.
local function check(cond, what) if not cond then error("FAIL: " .. tostring(what), 0) end end
local function eq(a, b, what) check(a == b, what .. ": " .. tostring(a) .. " instead of " .. tostring(b)) end

local SECRET, clock, handlers = {}, 1000000, {}
function GetServerTime() return clock end
function CreateFrame()
  return { SetScript = function(self, _, fn) self.fn = fn end, RegisterEvent = function(self, e)
    handlers[e] = handlers[e] or {}; table.insert(handlers[e], self) end }
end
local function fire(event, ...) for _, f in ipairs(handlers[event] or {}) do f.fn(f, event, ...) end end
local quality = { [10] = 1, [11] = 2, [12] = 3, [13] = 4 }   -- 14: not known to the client yet
local on = true
local group = {}
AmazingHub = { Client = { game = "FOREVER", has = { surnames = true } }, db = { members = {} }, UI = {}, Colors = {},
  QualityColors = { [2] = { r = 0, g = 1, b = 0 } }, ClassColors = {},
  IsFeatureEnabled = function(_, id) check(id == "lootTracker", "the loot history's switch"); return on end,
  SafeCall = function(_, fn, ...) return fn(...) end,
  Compat = {
    IsSecret = function(...) for i = 1, select("#", ...) do if select(i, ...) == SECRET then return true end end return false end,
    RegisterEvent = function(f, e) f:RegisterEvent(e) end, PlayerName = function() return "Me Myself" end,
    GroupRoster = function() return group end,
    GetItemInfo = function(l) local id = tonumber(tostring(l):match("item:(%d+)")); return quality[id] and "Item " .. id, nil, quality[id] end,
    RealmClock = function(t) local d = math.floor(t / 86400); return { year = 2026, month = 12, day = d } end,
  } }
local where = { "Cave", "raid", nil, nil, nil, nil, nil, 900 }
function GetInstanceInfo() return unpack(where, 1, 8) end
local corpse = {}
function GetNumLootItems() return #corpse end
function GetLootSlotLink(i) return "|Hitem:" .. corpse[i].id .. "::|h[x]|h" end
function GetLootSlotInfo(i) return 1, "Item " .. corpse[i].id, 1, nil, quality[corpse[i].id] end
function GetLootSourceInfo(i) return corpse[i].guid, 1 end
LOOT_ITEM = "%s receives loot: %s."
LOOT_ITEM_MULTIPLE = "%s receives loot: %sx%d."
LOOT_ITEM_SELF = "You receive loot: %s."
LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."

dofile(ADDON .. "/Features/Crafts/DropSeen.lua")
local R = dofile(ADDON .. "/Features/Loot/RaidDrops.lua")
local function link(id) return "|cff00ff00|Hitem:" .. id .. "::::|h[Item " .. id .. "]|h|r" end
local rows = function() return AmazingHub.db.raidDrops or {} end
local function corpseOf(npc, n, ...)
  corpse = {}
  for _, id in ipairs({ ... }) do corpse[#corpse + 1] = { id = id, guid = "Creature-0-1-900-7-" .. npc .. "-0000" .. n } end
end

-- 1. A boss this player looted: one row an item, the owner filled in by the loot line.
fire("ENCOUNTER_END", 3, "Third", 1, 20, 1, { { creatureID = 77 } })
corpseOf(77, 1, 13, 11, 10)
fire("LOOT_READY"); fire("LOOT_OPENED")
eq(#rows(), 2, "green and better of the corpse, once")
check(rows()[1].it == 13 and rows()[1].b == "Third" and rows()[1].w == nil, "dropped, nobody has it yet")
clock = clock + 300
fire("CHAT_MSG_LOOT", "Ann-Brook receives loot: " .. link(13) .. ".", "Ann")
eq(#rows(), 2, "the same item, not a second one")
eq(rows()[1].w, "Ann Brook", "who got it, with the surname")

-- 2. A corpse somebody else looted: from the line alone, boss estimated; own lines; amounts; a first name alone.
fire("CHAT_MSG_LOOT", "You receive loot: " .. link(12) .. ".")
check(rows()[3].w == "Me Myself" and rows()[3].b == "Third" and rows()[3].l == "Item 12", "my own")
group = { ["Cid Dale-Realm"] = true, ["~Cid"] = true }
fire("CHAT_MSG_LOOT", "Cid receives loot: " .. link(12) .. "x3.")
check(rows()[4].w == "Cid Dale" and rows()[4].c == 3, "three of them, the name from the group")
fire("CHAT_MSG_LOOT", "Cid receives loot: " .. link(10) .. ".")
eq(#rows(), 4, "white items are not kept")

-- 3. What is no loot, and what the game hides.
fire("CHAT_MSG_LOOT", "Cid has selected Need for: " .. link(13))
fire("CHAT_MSG_LOOT", "You create: " .. link(13) .. ".")
fire("CHAT_MSG_LOOT", SECRET)
eq(#rows(), 4, "rolls, crafts and secret lines")
where[2] = "party"; fire("CHAT_MSG_LOOT", "You receive loot: " .. link(13) .. ".")
corpseOf(88, 1, 13); fire("LOOT_READY")
where[2], where[8] = "raid", SECRET; fire("CHAT_MSG_LOOT", "You receive loot: " .. link(13) .. ".")
where[8] = 900
eq(#rows(), 4, "raids only, and not where the game hides the place")
on = false; fire("CHAT_MSG_LOOT", "You receive loot: " .. link(13) .. "."); eq(#rows(), 4, "switched off"); on = true

-- 4. The corpse again after a /reload: not a second time. Two equal items are two.
corpseOf(77, 2, 11, 11); fire("LOOT_READY")
eq(#rows(), 5, "one is the green still without an owner, one is new")
R.FromWindow({ t = clock, i = 900, n = "Cave", k = "raid", e = 3, b = "Third", items = { { 11, 2, "Item 11" }, { 11, 2, "Item 11" } } })
eq(#rows(), 5, "the same corpse opened again")

-- 5. An item the client does not know yet stays, and goes once it turns out to be white.
fire("CHAT_MSG_LOOT", "You receive loot: " .. link(14) .. ".")
check(#rows() == 6 and rows()[6].q == nil, "kept while unknown")
quality[14] = 1
eq(#R.List(), 5, "white after all")

-- 6. Other languages put the words in another order.
LOOT_ITEM = "Item %2$s goes to %1$s (loot)."
fire("CHAT_MSG_LOOT", "Item " .. link(13) .. " goes to Ann-Brook (loot).")
check(rows()[6].w == "Ann Brook" and rows()[6].it == 13, "the other order")

-- 7. Nights: 10:00 to 09:59 is one; newest first; the ring.
local day = 86400
AmazingHub.db.raidDrops = { { t = 20 * day + 21 * 3600, it = 13, q = 4, n = "Cave" }, { t = 21 * day + 3600, it = 13, q = 4, n = "Cave" },
  { t = 21 * day + 11 * 3600, it = 13, q = 4, n = "Keep" } }
local n = R.Nights()
check(#n == 2 and n[1].key == "20261221" and n[1].raid == "Keep" and n[2].n == 2, "past midnight is the same night")
eq(#R.List("20261220"), 2, "one night's items")
R.MAX = 3
fire("CHAT_MSG_LOOT", "You receive loot: " .. link(13) .. ".")
eq(#rows(), 3, "a ring")

-- 8. The raid night's Loot page.
AmazingHub.Org = { MyKey = function() return "Me Myself-Realm" end }
AmazingHub.db.points = {}
local pts = { ["Me Myself-Realm"] = 30, ["Cid Dale-Realm"] = 60 }
AmazingHub.Points = { Get = function(_, key) return pts[key] end }
local N = dofile(ADDON .. "/Features/Raids/NightLoot.lua")
local p = N.Points()
check(#p == 2 and p[1].name == "Cid Dale" and p[1].points == 60 and p[2].name == "Me Myself", "the group's points, most first")
eq(N.DropLine({ it = 11, q = 2, w = "Ann Brook", b = "Third" }), "|cff00ff00Item 11|r  Ann Brook  |cff999999Third|r", "a drop's line")
check(N.DropLine({ it = 99, l = "Seen Name" }):find("^Seen Name  .*nobody yet"), "unknown item, no owner")
return "ok"
