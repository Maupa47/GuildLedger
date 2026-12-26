-- The item database (addon/AmazingHub/UI: RecipeSkill, TrainerSeen, DropSeen, ItemDB, ItemCard's text). Synthetic data.
ADDON = ADDON or "."
local function check(cond, what) if not cond then error("FAIL: " .. tostring(what), 0) end end
local function eq(a, b, what) check(a == b, what .. ": " .. tostring(a) .. " instead of " .. tostring(b)) end

local SECRET = {}
local clock, timers, handlers = 1000000, {}, {}
function GetServerTime() return clock end
function CreateFrame()
  return { SetScript = function(self, _, fn) self.fn = fn end, RegisterEvent = function(self, e) handlers[e] = self end }
end
local function fire(event, ...) if handlers[event] then handlers[event].fn(handlers[event], event, ...) end end

local known = { [501] = { "Ann-Forever", "Bob-Forever" } }
local F = { line = 1, yellow = 2, grey = 3, out = 4, reqSkill = 7, src = 10, recipeItem = 11 }
local names = { [501] = "Robe", [502] = "Twin", [503] = "Twin", [504] = "Hat", [505] = "Boots" }
AmazingHub = {
  Client = { game = "FOREVER" }, db = {}, UI = {}, Colors = { textSoft = { r = 1, g = 1, b = 1 }, gold = {}, text = {} },
  QualityColors = {},
  Compat = {
    IsSecret = function(...) for i = 1, select("#", ...) do if select(i, ...) == SECRET then return true end end return false end,
    RegisterEvent = function(f, e) f:RegisterEvent(e) end, After = function(_, fn) timers[#timers + 1] = fn end,
    GetSpellInfo = function(id) return names[id] end, GetItemInfo = function() end,
  },
  ProfCatalog = { F = F, recipes = {
    [501] = { 197, 0, 0, 901, 1, 0, 0, 0, 0, 2, 951 }, [502] = { 197, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0 },
    [503] = { 197, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0 }, [504] = { 197, 0, 0, 904, 1, 0, 0, 0, 0, 1, 0 },
    [505] = { 197, 0, 0, 0, 1, 0, 0, 0, 0, 2, 955 } } },
  ProfDirectory = { Shown = function() return true end,
    ItemRecipes = function(i) return i == 901 and { 501 } or i == 904 and { 504 } or {} end },
  Professions = { CraftersOf = function(_, id) return known[id] or {} end, OwnLine = function(_, l) return l == 197 and { rank = 200 } or nil end },
  Wishlist = { catalog = {
    [1] = { name = "Sword of Dawn", quality = 4, slot = "one-hand", kind = "sword", ilvl = 66, bind = 1 },
    [2] = { name = "Hidden Helm", quality = 4, slot = "head", kind = "plate", ilvl = 66, bind = 1 },
    [3] = { name = "Market Boots", quality = 3, slot = "feet", kind = "cloth", ilvl = 50, bind = 2 },
    [901] = { name = "Robe", quality = 4, slot = "chest", kind = "cloth", ilvl = 60, bind = 1 } } },
  GuildBank = { CountOf = function(_, id) return id == 3 and 2 or 0 end },
  DateText = function(_, t) return "day" .. t end,
  GetSetting = function() end,
  SafeCall = function(_, fn, ...) return fn(...) end,
}

------------------------------------------------------------------ the skill of a recipe
AmazingHubRecipeLearn = { cap = 300, learn = { [12] = 175, [13] = 320 } }
local R = dofile(ADDON .. "/Features/Crafts/RecipeSkill.lua")
check(AmazingHubRecipeLearn == nil, "the global is dropped")
local e = { id = 11, line = 197, yellow = 180, grey = 210, reqSkill = 170, src = 2 }
eq(R.Learn(e), 170, "the hub's number"); eq(R.Learn({ id = 12 }), 175, "ours"); eq(R.Learn({ id = 13 }), nil, "never above the cap")
eq(R.Learn({ id = 14, reqSkill = 315 }), nil, "nor the hub's")
eq(R.Colour(e, 179), "orange", "below yellow"); eq(R.Colour(e, 180), "yellow", "yellow"); eq(R.Colour(e, 195), "green", "green")
eq(R.Colour(e, 210), "grey", "above grey"); eq(R.Colour({ yellow = 315, grey = 330 }, 300), "orange", "yellow above the cap")
eq(R.Colour({ yellow = 0, grey = 0 }, 1), nil, "no skill at all")
eq(R.Steps(e), "orange to 180, yellow to 195, green to 210", "steps")
eq(R.Steps({ yellow = 285, grey = 315 }), "orange to 285, then yellow", "clipped at green")
eq(R.Steps({ yellow = 280, grey = 310 }), "orange to 280, yellow to 295, then green", "clipped at grey")
eq(R.Steps({ yellow = 315, grey = 330 }), "always orange", "clipped whole"); eq(R.Steps({ yellow = 0, grey = 0 }), "", "none")
eq(R.Cell(e), "|cff40bf40170|r", "in the colour of my own skill")
eq(R.Cell({ id = 9, line = 1, yellow = 5, grey = 9, src = 1 }), "Trainer", "not mine: plain")
eq(R.Cell({ id = 9, line = 1, yellow = 5, grey = 9, src = 2 }), "Recipe", "taught by an item")

------------------------------------------------------------------ the trainer
local window = {
  { "Robe", 250, tip = 501 }, { "Twin", 100 }, { "Hat", 120, item = 904 }, { "Boots", 130 }, { "Nothing", 10 },
  { SECRET, 5 }, { "Robe", 0 },
}
function GetNumTrainerServices() return #window end
function GetTrainerServiceInfo(i) return window[i][1], "available" end
function GetTrainerServiceSkillReq(i) return "Tailoring", window[i][2], true end
function GetTrainerServiceItemLink(i) return window[i].item and "|Hitem:" .. window[i].item .. "::|h[x]|h" or nil end
C_TooltipInfo = { GetTrainerService = function(i) return { id = window[i].tip or 99999 } end }
local trades = false
function IsTradeskillTrainer() return trades end
local T = dofile(ADDON .. "/Features/Crafts/TrainerSeen.lua")
fire("TRAINER_SHOW"); timers[1]()
check(AmazingHub.db.packSeen == nil, "a class trainer is not read")
trades = true
fire("TRAINER_SHOW"); fire("TRAINER_UPDATE"); eq(#timers, 2, "one read for several events"); timers[2]()
local tr = AmazingHub.db.packSeen.trainer
eq(tr[501], 250, "by the tooltip's spell"); eq(tr[504], 120, "by the item"); eq(tr[505], 130, "by the name")
check(not tr[502] and not tr[503], "two recipes of one name: neither"); eq(AmazingHub.db.packSeen.trainerAt, clock, "when")
eq(R.Learn({ id = 504, reqSkill = 0 }), 120, "the list knows it at once")

------------------------------------------------------------------ drops
local where = { "Cave", "raid", 1, "", 20, 0, false, 900 }
function GetInstanceInfo() return unpack(where) end
local corpse = {}
function GetNumLootItems() return #corpse end
function GetLootSlotLink(i) return corpse[i].id and "|Hitem:" .. corpse[i].id .. "::|h[x]|h" or nil end
function GetLootSlotInfo(i) return 1, corpse[i].name or "Thing", 1, nil, corpse[i].q or 4 end
function GetLootSourceInfo(i) return corpse[i].guid, 1 end
local D = dofile(ADDON .. "/Features/Crafts/DropSeen.lua")
local drops = function() return AmazingHub.db.packSeen.drops or {} end
local function creature(npc, n) return "Creature-0-1-900-7-" .. npc .. "-00000" .. n end
fire("ENCOUNTER_END", 3, "Third", 1, 20, 0, { { creatureID = 77 } })
fire("ENCOUNTER_END", 3, "Third", 1, 20, 1, { { creatureID = 77 } })
corpse = { { id = 1, guid = creature(77, 1), name = "Sword of Dawn" }, { id = 8, guid = creature(77, 1), q = 1 }, { guid = creature(77, 1) } }
fire("LOOT_READY"); fire("LOOT_OPENED")
eq(#drops(), 1, "one corpse counts once")
local d = drops()[1]
check(d.i == 900 and d.n == "Cave" and d.k == "raid" and d.e == 3 and d.b == "Third" and d.c == 77 and d.x == 1, "the boss, exact")
check(#d.items == 1 and d.items[1][1] == 1 and d.items[1][3] == "Sword of Dawn", "uncommon or better only")
corpse = { { id = 5, guid = creature(80, 2) } }
fire("LOOT_OPENED"); d = drops()[2]
check(d.e == 0 and d.c == 80 and d.x == 1, "trash right after the boss is not the boss's")
corpse = { { id = 6, guid = "GameObject-0-1-900-7-123-00001" } }
fire("LOOT_OPENED"); d = drops()[3]
check(d.e == 3 and d.c == 0 and d.x == 0, "a chest: the last boss, estimated")
corpse = { { id = 7, guid = SECRET } }
fire("LOOT_OPENED"); fire("LOOT_OPENED")
check(#drops() == 4 and drops()[4].e == 3 and drops()[4].x == 0, "a secret corpse: the last boss, once")
clock = clock + 700
corpse = { { id = 7, guid = SECRET } }
fire("LOOT_OPENED")
check(drops()[5].e == 0 and drops()[5].x == 0, "long after: no boss")
corpse = { { id = 9, guid = creature(77, 9) } }
fire("LOOT_OPENED"); eq(drops()[6].e, 3, "the boss's own corpse counts however late")
where[2] = "none"; corpse = { { id = 9, guid = creature(81, 3) } }
fire("LOOT_OPENED"); eq(#drops(), 6, "nothing outside an instance")
where[2], where[8] = "raid", SECRET
fire("LOOT_OPENED"); eq(#drops(), 6, "nothing in a place the game hides")
where[2], where[8] = "party", 33
fire("LOOT_OPENED"); eq(drops()[7].k, "dungeon", "a dungeon")
for i = 1, 310 do corpse = { { id = 9, guid = creature(90, "x" .. i) } }; fire("LOOT_OPENED") end
eq(#drops(), 300, "a ring")

------------------------------------------------------------------ the database
AmazingHub.db.packSeen.drops = nil
AmazingHubItemSources = {
  instances = { [900] = { "Cave", "raid" }, [33] = { "Keep", "dungeon" } },
  bosses = { [1] = { "First", 900, 1 }, [3] = { "Third", 900, 2 } },
  items = { [1] = { { 900, 3, 3, 500, 1 }, { 900, 1, 1, 900, 0 } }, [951] = { { 33, 0, 1, 5, 1 } }, [960] = { { 900, 1, 0, 0, 0 } } },
  names = { [960] = "Listed Token" },
}
local I = dofile(ADDON .. "/Features/Crafts/ItemDB.lua")
check(AmazingHubItemSources == nil, "the global is dropped")
AmazingHub.db.lootHistory = {}
for i = 1, 7 do AmazingHub.db.lootHistory[i] = { itemLink = "|Hitem:1::|h[x]|h", player = "P" .. i, timestamp = i } end
local K = dofile(ADDON .. "/Features/Crafts/ItemCard.lua")
local function card(id) return (K.Text(id):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
eq(card(1), "WHERE IT DROPS\nCave · Third: seen 3 times, last day500\nCave · First: seen once, last day900 (estimated)\n \nWON BY\n"
  .. "P7, day7\nP6, day6\nP5, day5\nP4, day4\nP3, day3", "two sources and the last five winners")
eq(card(901), "CRAFTED\n2 members can make it.", "a crafted item")
eq(card(2), "WHERE IT DROPS\nNobody in the guild has seen it drop yet.", "an unknown item")
eq(I.Facts(960).name, "Listed Token", "a name the client does not know yet")
eq(card(960), "WHERE IT DROPS\nCave · First: listed, not seen by us yet", "only a public list names it")
AmazingHub.db.packSeen.drops = { { t = 700, i = 900, n = "Cave", k = "raid", e = 1, b = "First", x = 1, items = { { 960, 4, "Listed" } } } }
eq(card(960), "WHERE IT DROPS\nCave · First: seen once, last day700", "seen: the list gives way")
AmazingHub.db.packSeen.drops = nil
check(card(3):find("GUILD BANK\nHolds 2.", 1, true), "the bank")
check(card(951):find("Keep: seen once", 1, true) and card(951):find("Known by 2 members.", 1, true), "a recipe somebody knows")
check(card(955):find("Nobody in the guild knows this.", 1, true), "a recipe nobody knows")
for _, id in ipairs({ 1, 2, 3, 901, 951 }) do
  check(not card(id):lower():find("wish") and not card(id):lower():find("reserve") and not card(id):lower():find("price"), "nothing of the hidden loot features")
end
eq(I.What(I.Facts(1)), "sword, one-hand, item level 66, binds on pickup", "what it is")
local parts = {}
R.Meta({ id = 501, recipeItem = 951, reqSkill = 250, yellow = 270, grey = 290 }, parts)
eq(table.concat(parts, "; "), "Learn 250; orange to 270, yellow to 280, green to 290; recipe drops: Keep", "the opened recipe")

local function shape(rows)
  local out = {}
  for _, r in ipairs(rows) do out[#out + 1] = r.head and (("#"):rep(r.level) .. r.head) or tostring(r.item) end
  return table.concat(out, " ")
end
eq(shape(I.Rows()), "#Cave ##First 960 1 ##Third 1 #Keep ##Other drops 951 #Source not seen yet (1) 2", "the tree")
eq(shape(I.Rows("hidden helm")), "#Source not seen yet (1) 2", "the text filter")
eq(shape(I.Rows("", "one-hand")), "#Cave ##First 1 ##Third 1", "the slot filter")
eq(shape(I.Rows("nothing like it")), "", "nothing")
-- what this client saw itself is there at once, beside what came with the pack
AmazingHub.db.packSeen.drops = { { t = 950, i = 900, n = "Cave", k = "raid", e = 3, b = "Third", c = 77, x = 1, items = { { 1, 4, "Sword of Dawn" }, { 999, 4, "New Blade" } } } }
check(shape(I.Rows("new blade")) == "#Cave ##Third 999" and I.Sources(1)[1].count == 3, "own drops: new ones added, known ones not counted twice")

------------------------------------------------------------------ what members tell each other
AmazingHub.db.packSeen = nil
clock = 1796900000
timers = {}
local out, lock, isGuest, onDrop = {}, false, false, nil
AmazingHub.Guest = { Is = function() return isGuest end }
AmazingHub.Compat.InChatLockdown = function() return lock end
AmazingHub.Compat.NewTicker = function() end
AmazingHub.SyncService = { GUILD_ONLY_DOMAINS = {}, On = function(_, dom) onDrop = dom end,
  Publish = function(_, dom, act, data) out[#out + 1] = { act = act, data = data }; return "id" end }
local S = dofile(ADDON .. "/Features/Crafts/DropShare.lua")
check(onDrop == "drop" and AmazingHub.SyncService.GUILD_ONLY_DOMAINS.drop, "from the guild only")
where[1], where[2], where[8] = "Cave", "raid", 900
fire("ENCOUNTER_END", 3, "Third", 1, 20, 1, { { creatureID = 77 } })
corpse = { { id = 1, guid = creature(77, "s1") }, { id = 70, guid = creature(77, "s1") } }
lock = true
fire("LOOT_OPENED"); eq(#timers, 1, "told later"); timers[1]()
eq(#out, 0, "never in a lockdown"); eq(#timers, 2, "tried again"); lock = false; timers[2]()
check(#out == 1 and out[1].act == "seen" and #out[1].data.d[1].it == 1 and out[1].data.d[1].it[1] == 70, "only what the pack does not know")
local msg = out[1]
corpse = { { id = 70, guid = creature(77, "s2") } }
fire("LOOT_OPENED"); timers[3](); eq(#out, 1, "told once")
corpse = { { id = 71, guid = creature(80, "s3") } }
fire("LOOT_OPENED"); eq(#timers, 3, "no boss: not told")
-- another client
local mineDrops = AmazingHub.db.packSeen
AmazingHub.db.packSeen = nil; S.version = S.version + 1
eq(shape(I.Rows("item 70")), "", "not known here")
S.OnSync({ act = "seen", data = msg.data }, "Ann")
eq(shape(I.Rows("item 70")), "#Cave ##Third 70", "now it is"); check(AmazingHub.db.packSeen.drops == nil, "apart from what this client saw")
corpse = { { id = 70, guid = creature(77, "s4") } }
fire("LOOT_OPENED"); timers[4](); eq(#out, 1, "somebody told it first: nothing sent")
local function bad(t, what)
  local g = { i = 900, n = "Cave", k = "raid", e = 3, b = "Third", x = 1, t = clock, it = { 72 } }
  for k, v in pairs(t) do g[k] = v end
  S.OnSync({ act = "seen", data = { d = { g } } }, "Bob")
  check(not S.Heard()["900:3:72"], what)
end
bad({ i = "900" }, "an instance that is no number"); bad({ e = 0 }, "no boss"); bad({ k = "city" }, "no raid")
bad({ t = clock + 9999 }, "from the future"); bad({ b = {} }, "no name"); bad({ it = { 1.5, -1, "x" } }, "no items")
bad({ n = ("x"):rep(200) }, "a long name"); S.OnSync({ act = "seen", data = { d = "x" } }, "Bob"); S.OnSync({ act = "seen" }, "Bob")
S.OnSync({ act = "seen", data = { d = { { i = 901, n = "|cffCave", k = "raid", e = 4, b = "F|n", t = clock, it = { 72 } } } } }, "Bob")
eq(S.Heard()["901:4:72"].n, "cffCave", "no codes in a name")
local before = 0; for _ in pairs(S.Heard()) do before = before + 1 end
for n = 1, 10 do
  local it = {}; for k = 1, 40 do it[k] = 1000 + n * 40 + k end
  S.OnSync({ act = "seen", data = { d = { { i = 902, n = "Big", k = "raid", e = 5, b = "F", t = clock, it = it } } } }, "Eve")
end
local after = 0; for _ in pairs(S.Heard()) do after = after + 1 end
eq(after - before, 200, "at most 200 from one sender in an hour")
-- the hourly list
S.Tick(); local due = S.due; check(due >= clock + 900, "not at once")
clock = due; S.Tick()
check(#out == 2 and out[2].act == "list", "a list")
local n = 0; for _, g in ipairs(out[2].data.d) do n = n + #g.it end
eq(n, 40, "of 40 items"); check(S.due >= clock + 3600, "then an hour")
S.due = clock; S.OnSync({ act = "list", data = { d = {} } }, "Ann"); check(S.due > clock, "somebody else's list will do")
isGuest = true
S.due = clock; S.Tick(); eq(#out, 2, "a guest sends nothing")
isGuest = false
os.exit(0)
