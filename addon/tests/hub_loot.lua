-- One loot system (docs/dev/archive/loot-instructions.md L1): addon/AmazingHub/Features/Loot/LootPack.lua against the real Core,
-- CoreManager, Points, LootRule and LootMaster of the hub (the harness of upstream's hub-checks/loot-points.lua).
-- Synthetic names only. Run by addon/tests/test_hub_loot.py with ADDON = the AmazingHub folder.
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
dofile(ADDON .. "/Features/Raids/CoreManager.lua")
dofile(ADDON .. "/Features/Loot/Points.lua")
dofile(ADDON .. "/Features/Loot/LootRule.lua")
dofile(ADDON .. "/Features/Loot/LootMaster.lua")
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

-- spies: CoreManager:Initialize asks LootPack first (cleanup C4b, Loot; LootPack wrapped it before)
local initCalls = 0
local cmInit = CM.Initialize
CM.Initialize = function(self, ...) initCalls = initCalls + 1; return cmInit and cmInit(self, ...) end

-- the modules L2 empties (not loaded by this harness)
AmazingHub.Wishlist = { GetItemInterest = function() return {} end, ListFor = function() end }
AmazingHub.SoftRes = { GetReserves = function() return {} end, GetInRaidReserves = function() return {} end }
AmazingHub.ShowWishlistFrame = function() end
LM.InterestFor = LM.InterestFor or function() return {} end
local LP = dofile(ADDON .. "/Features/Loot/LootPack.lua")
check(LP and AmazingHub.LootPack == LP, "LootPack loaded")

-- 1. Once per account: Loot Master on, the pack's numbers where the hub's own defaults are.
pcall(CM.Initialize, CM)
check(initCalls == 1, "CoreManager started")
local db = AmazingHub.db
check(db.settings.modules.lootMaster == true and db.settings.packLoot == 1, "Loot Master switched on once")
P:Initialize()
local cfg = db.points.config
check(cfg.itemCost == 60 and cfg.packV == 2 and cfg.cap == 90 and cfg.autoAward == true and cfg.bossAward == 10 and cfg.raidAward == 20
  and cfg.startingPoints == 30 and cfg.entryCost == 0 and cfg.gpRefIlvl == 0, "the pack's numbers")
check(cfg.reasons[1].key == "standby" and cfg.reasons[1].value == 10, "the ready-made reason Standby")
check(LP.Rule().bid and LP.Price() == 60 and LP.OsPrice() == 40, "bids from 60 and 40 (hub_loot_bids.lua)")
cfg.packBids = 0                       -- the rest of this file: the highest roll wins, at the prices from before 2026-12-28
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

-- 3. The rule: answer, then the roll, points only on the same roll (admin, 2026-12-20); prices on the labels; off
-- spec 67 % of 30 = 20, 50 % = 15.
check(rule.order[1].k == "response" and rule.order[2].k == "roll" and rule.order[3].k == "points" and #rule.order == 3, "order")
do
  local rich, lucky = { name = "Rich", rollType = "MS", dkp = 90, roll = 40 }, { name = "Lucky", rollType = "MS", dkp = 0, roll = 95 }
  local offspec = { name = "Off", rollType = "OS", dkp = 90, roll = 100 }
  local tie = { name = "Zed", rollType = "MS", dkp = 10, roll = 95 }   -- by name Lucky would go first
  local list = { rich, offspec, tie, lucky }
  LR:Sort(list, rule)
  check(list[1] == tie and list[2] == lucky and list[3] == rich and list[4] == offspec,
    "the higher roll wins, main spec first, more points on the same roll: " .. list[1].name .. list[2].name .. list[3].name)
end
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

-- 4. The floor is a hard limit: nobody asks for what would take them below -30; outsiders below 0.
check(LR:AnswerFor({ dkp = 0 }, "MS", rule) == "MS" and LR:AnswerFor({ dkp = -1 }, "MS", rule) == nil, "main spec from 0")
check(LR:AnswerFor({ dkp = -10 }, "OS", rule) == "OS" and LR:AnswerFor({ dkp = -11 }, "OS", rule) == nil, "off spec from -10")
check(select(2, LR:AnswerFor({ dkp = -1 }, "MS", rule)).min == 0, "and says what is needed")
check(LR:AnswerFor({ dkp = -40 }, "PASS", rule) == "PASS", "a pass is never refused")
AmazingHub.Org = { Roster = function() return { ["Member One-Realm"] = { name = "Member One" } } end }
check(LR:AnswerFor({ dkp = 29, name = "Stranger" }, "MS", rule) == nil and LR:AnswerFor({ dkp = 19, name = "Stranger" }, "OS", rule) == nil, "an outsider without the price: out")
check(LR:AnswerFor({ dkp = 30, name = "Stranger" }, "MS", rule) == "MS", "an outsider with it: in")
check(LR:AnswerFor({ dkp = 0, name = "Member One" }, "MS", rule) == "MS", "a member at 0: in")
-- a member read without the surname, or with it while the roster lacks it, is still a member (admin, 2026-12-20)
check(LR:AnswerFor({ dkp = 20, name = "Member" }, "MS", rule) == "MS", "a member at 20 read without the surname: in")
check(LR:AnswerFor({ dkp = 20, name = "member one" }, "MS", rule) == "MS", "any case: in")
check(LR:AnswerFor({ dkp = 20, name = "Member Two" }, "MS", rule) == nil, "another surname: an outsider")
AmazingHub.Org = { Roster = function() return { ["Solo-Realm"] = { name = "Solo" } } end }
check(LR:AnswerFor({ dkp = 20, name = "Solo Person" }, "MS", rule) == "MS", "a roster name without a surname: in")
AmazingHub.Org = { Roster = function() return { ["Member One-Realm"] = { name = "Member One" } } end }
cfg.packFloor = -50
check(LR:AnswerFor({ dkp = -20 }, "MS", LR:Active()) == "MS", "the shared floor in force")
cfg.packFloor = -1000
check(LR:AnswerFor({ dkp = -5000 }, "MS", LR:Active()) == "MS", "no limit")
cfg.packFloor = nil
-- at the award: the points may have changed since the answer
do
  local get, balance, gave = P.Get, 0, 0
  P.Get = function() return balance end
  LM.activeLoot = { link = "x", rule = LP.Rule() }
  local now, mlNow = LM.AwardLootNow, LM.IsMasterLooter
  LM.AwardLootNow = function() gave = gave + 1 end
  LM.IsMasterLooter = function() return true end
  LM.rolls = { [AmazingHub:GetPlayerKey("Member One")] = { name = "Member One", rollType = "MS" } }
  LM:AwardLoot("Member One"); check(gave == 1, "0 points: awarded")
  balance = -1
  LM:AwardLoot("Member One"); check(gave == 1 and LM.packRefused:find("needs 0", 1, true), "-1: refused")
  LM.rolls[AmazingHub:GetPlayerKey("Member One")].rollType = "OS"
  LM:AwardLoot("Member One"); check(gave == 2, "off spec at -1: awarded")
  balance = -30
  LM:AwardLoot("Member One", true, true); check(gave == 3, "the bank and the disenchanter pay nothing")
  officer = false
  LM:AwardLoot("Member One"); check(gave == 4, "no officer: nothing is charged, nothing refused")
  officer = true
  P.Get, LM.AwardLootNow, LM.IsMasterLooter, LM.activeLoot, LM.rolls, LM.packRefused = get, now, mlNow, nil, {}, nil
end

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
--    The officer's check is the first step of the real functions; the spies are their next steps.
local opened, bagRolls = 0, 0
local inGroup, enabled = IsInGroup, LM.IsModuleEnabled
IsInGroup = function() opened = opened + 1; return false end
LM.IsModuleEnabled = function() bagRolls = bagRolls + 1; return false end
officer = false
LM:OnLootOpened(); LM:RollFromBagClick(0, 1)
check(opened == 0 and bagRolls == 0, "a member: nothing opens")
officer = true
LM:OnLootOpened(); LM:RollFromBagClick(0, 1)
check(opened == 1 and bagRolls == 1, "an officer: as before")
IsInGroup, LM.IsModuleEnabled = inGroup, enabled

-- 8. Points per player (L5, Features/Loot/LootAlts.lua)
do
  local LA = dofile(ADDON .. "/Features/Loot/LootAlts.lua")
  local function K(n) return AmazingHub:GetPlayerKey(n) end
  local main, alt, third, solo = K("Anna Main"), K("Anna Alt"), K("Anna Third"), K("Solo Man")
  local pool = AmazingHub.db.points
  AmazingHub.Org = { Roster = function() return {} end }   -- no roster: everybody counts as a member
  local function reset(links)
    pool.config = { startingPoints = 30, cap = 90, itemCost = 30, packBids = 0, packV = 2, bossAward = 10, raidAward = 20, raidEndAwards = true }
    pool.standings, pool.log, pool.appliedOps, pool.appliedCount, pool.weekly = {}, {}, {}, 0, nil
    AmazingHub.db.altLinks = links or {}
    AmazingHub.db.members = { [main] = { class = "MAGE" }, [alt] = { class = "ROGUE" } }
    sent = {}
  end
  local function rec(n, earned, spent)
    return { current = n, earned = earned or 0, spent = spent or 0, name = "x", class = "" }
  end

  -- a link alone shares nothing: a member could claim anybody's character
  reset({ [alt] = main, [third] = main })
  pool.standings[main], pool.standings[alt] = rec(60, 30, 0), rec(40, 30, 20)
  check(LP.Owner(alt) == alt and P:Get(alt) == 40, "a link is not enough")
  local pending = LA.Pending()
  check(#pending == 2 and pending[1].alt == alt and pending[1].points == 40, "offered to an officer, those with points first")
  officer = false
  check(LA.Share(pending) == 0 and LP.Owner(alt) == alt and not LA.Separate(alt), "a member cannot confirm")
  officer = true
  check(LA.Text(pending[1]):find("40 and 60 become 70", 1, true), "says what will happen: " .. LA.Text(pending[1]))
  check(LA.Share(pending) == 2, "an officer confirms")
  check(P:Get(main) == 70 and P:Get(alt) == 70 and P:Get(third) == 70, "one balance; the starting points count once")
  check(pool.standings[alt] == nil and pool.standings[main].earned == 60 and pool.standings[main].spent == 20, "one row")
  check(#LA.Pending() == 0 and P:Get(solo) == 30, "nothing left; nobody else touched")
  check(#sent == 1 and sent[1].act == "snapshot" and sent[1].data.config.packAlts["Anna Alt"] == "Anna Main", "one snapshot")
  check(LA.Share(pending) == 0 and P:Get(main) == 70, "confirmed twice: nothing more")

  -- another client, with no alt links and another realm in its keys, ends the same
  check(sent[1].data.standings == nil, "a changed setting sends nobody's points (2026-12-16)")
  sent = {}
  P:BroadcastSnapshot("", true)   -- the Points page's Sync button
  local snap, there = sent[1].data, AmazingHub.db.points
  local copy = { config = snap.config, standings = {} }
  for k, v in pairs(snap.standings) do copy.standings[(k:gsub("%-.*$", "-Elsewhere"))] = v end
  AmazingHub.db.altLinks, pool.standings, pool.config = {}, {}, {}
  P:OnSync({ act = "snapshot", rev = 100, data = { core = "", mode = "dkp", config = copy.config, standings = copy.standings } })
  check(P:Get(alt) == 70 and P:Get(main) == 70, "the other client: the same balance without any link")

  -- earning, paying and undoing on the alt move the owner's balance, on the wire too
  sent = {}
  P:Award(alt, 10, "Boss")
  check(P:Get(main) == 80 and sent[1].data.entries[1].key == main, "earned on the alt")
  check(pool.log[1].reason == "Boss (Anna Alt)", "the history names the character: " .. tostring(pool.log[1].reason))
  check(pool.standings[main].class == "MAGE", "the row keeps the owner's class")
  P:Charge(alt, 30, "Sword")
  check(P:Get(main) == 50 and P:Get(alt) == 50, "paid on the alt")
  P:Refund(alt, 30, "Undo")
  check(P:Get(main) == 80, "given back")
  P:Award(third, 30, "Much")
  check(P:Get(main) == 90 and P:Get(alt) == 90, "one cap for the player")
  -- an older client's entry that names the alt
  P:OnSync({ act = "delta", data = { entries = { { op = "old-1", core = "", key = alt, name = "Anna Alt", delta = -20, reason = "x", kind = "spend", ts = 1 } } } })
  check(P:Get(main) == 70 and pool.standings[alt] == nil, "an older client's entry lands on the owner")

  -- an officer's older client sends a snapshot with the alt's row again
  P:OnSync({ act = "snapshot", rev = 101, data = { core = "", mode = "dkp", config = pool.config,
    standings = { [main] = rec(70), [alt] = rec(40) } } })
  check(P:Get(main) == 70 and pool.standings[alt] == nil, "it has heard less: nothing changes")
  P:OnSync({ act = "snapshot", rev = 102, data = { core = "", mode = "dkp", config = pool.config,
    standings = { [main] = rec(70, 400), [alt] = rec(40, 10) } } })
  check(P:Get(main) == 80 and pool.standings[alt] == nil, "folded into the owner's row")

  local rows = P:GetStandings()
  check(#rows == 1 and rows[1].key == main and #rows[1].packAlts == 2, "one row per player")

  -- two characters of one player in the raid: one award
  reset()
  pool.config.packAlts = { ["Anna Alt"] = "Anna Main" }
  local names = { "Anna Main", "Anna Alt", "Solo Man" }
  GetNumGroupMembers = function() return #names end
  UnitExists = function() return true end
  local identity = AmazingHub.Compat.UnitIdentity
  AmazingHub.Compat.UnitIdentity = function(u) return names[tonumber(u:match("%d+"))], nil, "WARRIOR" end
  P:AwardRaidGroup(10, "Boss")
  check(P:Get(main) == 40 and P:Get(solo) == 40, "a boss pays a player once: " .. P:Get(main))
  P:AwardRaidGroup(10, "Boss 2")
  check(P:Get(main) == 50, "and the next boss again")
  AmazingHub.Compat.UnitIdentity = identity

  -- the raid night: first on the main, later that night on the alt
  reset()
  pool.config.packAlts = { ["Anna Alt"] = "Anna Main" }
  local lead = AmazingHub:GetPlayerKey(AmazingHub.Compat.PlayerName())
  local function night(...)
    local members = {}
    for _, k in ipairs({ ... }) do members[k] = true end
    return { startTime = 1796900000, endTime = 1796907200, instanceID = 249, leader = lead, snapshots = { { members = members } } }
  end
  P:OnRaidEnd(night(lead, main))
  check(P:Get(main) == 50, "20 for the night: " .. P:Get(main))
  P:OnRaidEnd(night(lead, alt))
  check(P:Get(main) == 50, "not again on the alt")
  P:OnRaidEnd(night(lead, alt, main))
  check(P:Get(main) == 50 and P:Get(lead) == 50, "nor when the raid ends once more")

  -- sums above the cap stop there; somebody below zero carries it over
  check(LA.Sum(rec(80), rec(80), 30, 90) == 90 and LA.Sum(rec(80), rec(100), 30, 90) == 100, "the cap")
  check(LA.Sum(rec(-20), rec(60), 30, 90) == 10, "a debt moves too")

  -- an alt without points, a main without a row; separating gives no new starting points
  reset({ [alt] = main })
  check(LA.Share(LA.Pending()) == 1 and P:Get(alt) == 30 and pool.standings[main].current == 30, "nobody had points yet")
  P:Award(alt, 10, "x")
  check(LA.Separate(alt) and P:Get(alt) == 0 and P:Get(main) == 40, "separated: the alt starts at 0")

  -- a whole group follows; a change of main in the hub moves nothing
  reset()
  LA.Share({ { alt = third, main = alt } })
  LA.Share({ { alt = alt, main = main } })
  check(LP.Owner(third) == main and LP.Owner(alt) == main, "whoever shared with the alt follows")
  AmazingHub.db.altLinks = { [main] = alt, [third] = alt }
  check(#LA.Pending() == 0, "another main: still one player")

  -- junk from the network
  pool.config.packAlts = { ["Anna Alt"] = 5, ["Anna Third"] = "Anna Third", [7] = "x", ["Solo Man"] = "Anna Main", ["Anna Main"] = "Solo Man" }
  check(LP.Owner(alt) == alt and LP.Owner(third) == third and LP.Owner(solo) == solo and LP.Owner(main) == main, "junk and loops count for nothing")
  check(#LA.Shared() == 0, "and are not listed")

  -- what a player reads
  reset({ [alt] = main, [third] = main })
  LA.Share({ { alt = alt, main = main } })
  check(LA.MineText(alt) == "Shared with Anna Main. An officer still has to confirm: Anna Third.", LA.MineText(alt))
  check(LA.MineText(solo) == "", "nothing for a player with one character")
end

print("ok")
