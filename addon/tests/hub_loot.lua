-- One loot system (docs/dev/loot-instructions.md L1): addon/hub-extra/LootPack.lua against the real Core,
-- CoreManager, Points, LootRule and LootMaster of the hub (the harness of upstream's tools/loot-points.lua).
-- Synthetic names only. Run by addon/tests/test_hub.py with ADDON = the AmazingHub folder.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

DEFAULT_CHAT_FRAME = { AddMessage = function() end }
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function CreateFrame() return setmetatable({}, { __index = function() return function() end end }) end
function hooksecurefunc() end
function GetBuildInfo() return "1.60.1", "70205", "", 16001 end
WOW_PROJECT_BURNING_CRUSADE_CLASSIC, WOW_PROJECT_ID = 5, 99
function UnitFullName() return "Lead", "Er" end
C_PlayerInfo = { ShouldDisplaySurname = function() return true end }
function GetInstanceInfo() return "Onyxia's Lair", "raid", 9, "", 40, 0, false, 249 end
function GetRealmName() return "Realm" end
function GetServerTime() return 1796900000 end
function GetTime() return 1 end
time = os.time
function IsInGuild() return true end
function GetGuildInfo() return "Guild", "Officer", 1 end
function GetNumGuildMembers() return 0 end
function IsInRaid() return true end
function SendChatMessage() end
function GetLootMethod() return "master", 0 end
function GetNumGroupMembers() return 0 end
function UnitClass() return "Mage", "MAGE" end
function UnitName() return "Lead" end
C_Timer = { After = function() end, NewTicker = function() return { Cancel = function() end } end,
  NewTimer = function() return { Cancel = function() end } end }
Enum = { SendAddonMessageResult = {} }
StaticPopupDialogs = {}
local registry = {}
LibStub = setmetatable({ NewLibrary = function(_, n) registry[n] = registry[n] or {}; return registry[n] end,
  GetLibrary = function(_, n) return registry[n] end },
  { __call = function(_, n) registry[n] = registry[n] or {}; return registry[n] end })
AmazingHub = { L = setmetatable({}, { __index = function(_, k) return k end }), VERSION = "test" }
dofile(ADDON .. "/Core/Core.lua")
dofile(ADDON .. "/Core/Compat.lua")
dofile(ADDON .. "/Core/Utils.lua")
dofile(ADDON .. "/Modules/CoreManager.lua")
dofile(ADDON .. "/Modules/Points.lua")
dofile(ADDON .. "/Modules/LootRule.lua")
dofile(ADDON .. "/Modules/LootMaster.lua")
AmazingHub.db = { settings = { lootSystem = "rolls", modules = { lootMaster = false } }, members = {}, altLinks = {},
  cores = {}, lootHistory = {}, lootMaster = { awardHistory = {} }, points = {},
  raidTracker = { sessions = {}, attendance = {}, deletedSessions = {}, currentGroupTag = "" } }
local LM, LR, P, CM = AmazingHub.LootMaster, AmazingHub.LootRule, AmazingHub.Points, AmazingHub.CoreManager
local officer = true
AmazingHub.IsOfficer = function() return officer end
AmazingHub.IsOfficerByName = function() return officer end
local sent = {}
AmazingHub.SyncService = { NextRevision = function() return 1 end, On = function() end, ShouldApply = function() return true end, SetRevision = function() end,
  Publish = function(_, dom, act, data) sent[#sent + 1] = { dom = dom, act = act, data = data } end }

-- spies, wrapped by LootPack like the real ones
local opened, bagRolls = 0, 0
LM.OnLootOpened = function() opened = opened + 1 end
LM.RollFromBagClick = function() bagRolls = bagRolls + 1 end
local initCalls = 0
local cmInit = CM.Initialize
CM.Initialize = function(self, ...) initCalls = initCalls + 1; return cmInit and cmInit(self, ...) end

-- the modules L2 empties (not loaded by this harness)
AmazingHub.Wishlist = { GetItemInterest = function() return {} end, ListFor = function() end }
AmazingHub.SoftRes = { GetReserves = function() return {} end, GetInRaidReserves = function() return {} end }
AmazingHub.ShowWishlistFrame = function() end
LM.InterestFor = LM.InterestFor or function() return {} end
local LP = dofile(ADDON .. "/UI/LootPack.lua")
check(LP and AmazingHub.LootPack == LP, "LootPack loaded")
for name, ok in pairs(LP.wrapped) do check(ok, "wrapped: " .. name) end

-- 1. Once per account: Loot Master on, the pack's numbers where the hub's own defaults are.
pcall(CM.Initialize, CM)
check(initCalls == 1, "CoreManager started")
local db = AmazingHub.db
check(db.settings.modules.lootMaster == true and db.settings.packLoot == 1, "Loot Master switched on once")
P:Initialize()
local cfg = db.points.config
check(cfg.itemCost == 30 and cfg.cap == 90 and cfg.autoAward == true and cfg.bossAward == 10 and cfg.raidAward == 20
  and cfg.startingPoints == 30 and cfg.entryCost == 0 and cfg.gpRefIlvl == 0, "the pack's numbers")
check(cfg.reasons[1].key == "standby" and cfg.reasons[1].value == 10, "the ready-made reason Standby")
cfg.itemCost = 25                      -- an officer changed the price
db.settings.modules.lootMaster = false -- a player switched Loot Master off
check(LP.ApplyDefaults(db) == false and cfg.itemCost == 25 and db.settings.modules.lootMaster == false,
  "not again: the officer's number and the player's switch stay")
cfg.itemCost = 30
-- an install where an officer set numbers before the pack: they stay
local other = { settings = {}, points = { config = { itemCost = 40, cap = 120, autoAward = false } } }
LP.ApplyDefaults(other)
check(other.points.config.itemCost == 40 and other.points.config.cap == 120, "numbers set before are kept")

-- 2. Every client answers dkp, whatever is saved.
for _, saved in ipairs({ "rolls", "epgp", "dkpbid", "external" }) do
  db.settings.lootSystem = saved
  check(AmazingHub:GetLootSystem() == "dkp", "saved " .. saved .. ": dkp in force")
end
db.cores.Team = { lootSystem = "epgp", members = {} }
check(AmazingHub:GetLootSystem("Team") == "dkp", "a raid team's own system: dkp in force")
db.settings.lootRule = LR:FromLegacy("rolls", {})
db.lootNight = { rule = LR:FromLegacy("rolls", {}) }
local rule = LR:Active()
check(rule.pack and rule.model == "dkp", "a saved custom rule and the night's rule change nothing")
check(LR:For("Team").pack, "a raid team's rule is the pack's too")

-- 3. The rule: answer, then points, then roll; prices on the labels; off spec 67 % of 30 = 20, 50 % = 15.
check(rule.order[1].k == "response" and rule.order[2].k == "points" and rule.order[3].k == "roll", "order")
check(rule.responses[1].label == "MS \194\183 30" and rule.responses[2].label == "OS \194\183 20", "labels with prices: " .. rule.responses[2].label)
check(LR:PriceFor({ rollType = "MS" }, {}, P:PriceOf("|Hitem:1|h[x]|h"), rule, 50) == 30, "main spec pays 30")
check(LR:PriceFor({ rollType = "OS" }, {}, P:PriceOf("|Hitem:1|h[x]|h"), rule, 50) == 20, "off spec pays 20")
cfg.packOsPct = 50
check(LR:PriceFor({ rollType = "OS" }, {}, 30, LR:Active(), 50) == 15, "at 50 % off spec pays 15")
cfg.packOsPct = nil
cfg.gpRefIlvl, cfg.itemPrices = 400, { [1] = 99 }
check(P:PriceOf("|Hitem:1|h[x]|h", "dkp") == 30, "no price by slot or by item: the fixed price")
check(#P:ChargeEntry({ "A" }, "A", "x", 10, 0) == 0, "no cost to enter a roll")
check(rule.exceptions[1].on.cat == "recipe" and rule.exceptions[1].to == "bank", "recipes to the bank")
check(LR:ExceptionFor(rule, { id = 5, quality = 3 }, true) == nil, "nobody asked: no automatic destination")

-- 4. The floor: at -30 or below no more items, one point above may ask; outsiders at 0.
check(LR:AnswerFor({ dkp = -30 }, "MS", rule) == nil, "at the floor: out")
check(LR:AnswerFor({ dkp = -29 }, "MS", rule) == "MS", "one point above: in")
check(LR:AnswerFor({ dkp = -40 }, "PASS", rule) == "PASS", "a pass is never refused")
AmazingHub.Org = { Roster = function() return { ["Member One-Realm"] = { name = "Member One" } } end }
check(LR:AnswerFor({ dkp = 0, name = "Stranger" }, "MS", rule) == nil, "an outsider at 0: out")
check(LR:AnswerFor({ dkp = 1, name = "Stranger" }, "MS", rule) == "MS", "an outsider above 0: in")
check(LR:AnswerFor({ dkp = -10, name = "Member One" }, "MS", rule) == "MS", "a member at -10: in")
cfg.packFloor = -50
check(LR:AnswerFor({ dkp = -40 }, "MS", LR:Active()) == "MS", "the shared floor in force")
cfg.packFloor = nil

-- 5. Officers change the numbers; they travel with the snapshot. Members cannot.
sent = {}
check(LP.Set("osPercent", 50) and LP.Set("floor", -20), "an officer sets off spec and the floor")
local snap = sent[#sent]
check(snap and snap.dom == "points" and snap.act == "snapshot" and snap.data.config.packOsPct == 50
  and snap.data.config.packFloor == -20, "the snapshot carries both pack keys")
check(LP.Set("floor", 5) == nil and LP.Set("osPercent", 1.5) == nil, "out of range refused")
officer = false
check(LP.Set("osPercent", 80) == nil and cfg.packOsPct == 50, "a member cannot set packOsPct")
-- received from another officer: the whole config, pack keys included
P:OnSync({ act = "snapshot", rev = 99, data = { core = "", mode = "dkp", config = { itemCost = 30, packOsPct = 67, packFloor = -30 },
  standings = {} } }, "Other-Realm")
check(LP.Get("osPercent") == 67 and LP.Get("floor") == -30, "received pack keys are in force")

-- 6. One pool: the guild's, even with a raid team active.
CM.GetActiveName = function() return "Team" end
check(P:ActiveCore() == "" and P:PoolOf("Team") == "" and LM:ActiveCore() == "" and LM:LootPool() == "", "the guild's pool")
check(P:GetDB() == CM:GetPointsDB(""), "the guild's accounts")
check(LM:GetCfg().wishlistOnlyMode == false, "no wishlist-only mode")
check(LM:ResolvePrioList(1) == nil and LM:ResolveWishlistCouncil(1) == nil and LM:PrioListFor(1) == nil, "no list shortcuts")

-- 7. The loot table opens by itself, and Alt + click rolls, only for an officer.
officer = false
LM:OnLootOpened(); LM:RollFromBagClick(0, 1)
check(opened == 0 and bagRolls == 0, "a member: nothing opens")
officer = true
LM:OnLootOpened(); LM:RollFromBagClick(0, 1)
check(opened == 1 and bagRolls == 1, "an officer: as before")

print("ok")
