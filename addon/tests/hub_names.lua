-- One name for one player (addon/AmazingHub/Features/Roster/Names.lua) against the hub's real Points and LootMaster; the harness of
-- hub_loot.lua. Synthetic names only. Run by addon/tests/test_hub_roster.py.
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

time = os.time
function IsInGuild() return true end
function GetGuildInfo() return "Guild", "Officer", 1 end

function IsInRaid() return true end
function SendChatMessage() end
function GetLootMethod() return "master", 0 end

function UnitClass() return "Mage", "MAGE" end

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

-- spies
local initCalls = 0
local cmInit = CM.Initialize
CM.Initialize = function(self, ...) initCalls = initCalls + 1; return cmInit and cmInit(self, ...) end

-- the modules L2 empties (not loaded by this harness)
AmazingHub.Wishlist = { GetItemInterest = function() return {} end, ListFor = function() end }
AmazingHub.SoftRes = { GetReserves = function() return {} end, GetInRaidReserves = function() return {} end }
AmazingHub.ShowWishlistFrame = function() end
LM.InterestFor = LM.InterestFor or function() return {} end

local clock = 100
function GetTime() return clock end
local guild = { { "Lead Er", "G0" }, { "Ann Brook", "G1" }, { "Cid Dale", "G2" }, { "Cid Eden", "G3" } }
function GetNumGuildMembers() return #guild end
function GetGuildRosterInfo(i)
  local g = guild[i]
  return g[1], "Member", 3, 60, nil, nil, nil, nil, true, nil, "MAGE", nil, nil, nil, nil, nil, g[2]
end
function AmazingHub:WholeRoster() return true end
-- the raid: first names, as the client gives them; the last has the surname apart
local raid = { { "Lead", "G0" }, { "Ann", "G1" }, { "Cid", "G3" }, { "Gil", "X1" }, { "Pat", "X2", "Quill" }, { "Ann", "X3" } }
function GetNumGroupMembers() return #raid end
local function unit(u) return u == "player" and raid[1] or raid[tonumber(u:match("%d+$"))] end
function UnitExists(u) return unit(u) ~= nil end
function UnitName(u) local r = unit(u) if r then return r[1], r[3] end end
function UnitGUID(u) local r = unit(u) return r and r[2] end
function UnitIsUnit(a, b) return unit(a) == unit(b) end
function UnitIsPlayer() return true end

local function K(n) return AmazingHub:GetPlayerKey(n) end
local signups = { [K("Gil Guest")] = { rec = { gc = "ROGUE" } } }
local roster = {}
for _, g in ipairs(guild) do roster[K(g[1])] = { name = g[1], class = "MAGE", level = 60, online = true } end
AmazingHub.Org = { Roster = function() return roster end, DB = function() return { signups = signups } end,
  MyKey = function() return K("Lead Er") end }
local LP = dofile(ADDON .. "/Features/Loot/LootPack.lua")
dofile(ADDON .. "/Features/Loot/LootAlts.lua")
local N = dofile(ADDON .. "/Features/Roster/Names.lua")
local C, pool = AmazingHub.Compat, AmazingHub.db.points
officer = true
pool.config = { startingPoints = 30, cap = 90, itemCost = 30, bossAward = 10 }
pool.standings, pool.log, pool.appliedOps, pool.appliedCount = {}, {}, {}, 0

-- 1. A unit's whole name.
local want = { "Lead Er", "Ann Brook", "Cid Eden", "Gil Guest", "Pat Quill", "Ann" }
for i, w in ipairs(want) do
  local name, realm = C.UnitIdentity("raid" .. i)
  check(name == w and realm == nil, "raid" .. i .. " is " .. w .. ", not " .. tostring(name))
end
check(#N.Group() == 6, "everybody once: " .. #N.Group())
check(N.InGroup("ann brook") == "Ann Brook" and N.InGroup("cid") == "Cid Eden" and N.InGroup("nobody") == nil, "in the group")

-- 2. A raid award lands on the whole name; nobody appears twice.
raid[6] = nil
P:AwardRaidGroup(10, "Boss")
check(P:Get(K("Ann Brook")) == 40 and P:Get(K("Ann")) == 40 and not pool.standings[K("Ann")], "Ann Brook earned it")
P:Charge(K("Ann Brook"), 30, "Sword")
check(P:Get(K("Ann")) == 10 and P:Get(K("Lead Er")) == 40, "and pays from the same balance")

-- 3. Rows from before are added up: 30 start, +10 and +20 on the first name, -30 on the whole name.
pool.standings = { [K("Ann")] = { current = 60, earned = 30, spent = 0, name = "Ann" },
  [K("Ann Brook")] = { current = 0, earned = 0, spent = 30, name = "Ann Brook" },
  [K("cid dale")] = { current = 40, earned = 10, spent = 0, name = "cid dale" },
  [K("Cid")] = { current = 50, earned = 20, spent = 0, name = "Cid" } }
clock = clock + 60
local rows = P:GetStandings()
check(P:Get(K("Ann Brook")) == 30 and pool.standings[K("Ann Brook")].earned == 30 and pool.standings[K("Ann Brook")].spent == 30, "one balance")
check(P:Get(K("Cid Dale")) == 40 and not pool.standings[K("cid dale")], "another spelling")
check(pool.standings[K("Cid")] and #rows == 3, "two Cids: nobody guesses")
-- the guild list not loaded: nothing moves
roster = {}; clock = clock + 60
pool.standings[K("Ann")] = { current = 40, earned = 10, spent = 0 }
P:GetStandings(); check(pool.standings[K("Ann")], "waits for the guild list")
roster = { [K("Ann Brook")] = { name = "Ann Brook", class = "MAGE" }, [K("Lead Er")] = { name = "Lead Er", class = "MAGE" } }
P:OnSync({ act = "snapshot", rev = 1000, data = { core = "", mode = "dkp", config = pool.config, standings = {
  [K("Ann")] = { current = 40, earned = 10, spent = 0 }, [K("Ann Brook")] = { current = 50, earned = 20, spent = 0 } } } })
check(P:Get(K("Ann Brook")) == 40 and not pool.standings[K("Ann")], "this client has heard more: " .. P:Get(K("Ann Brook")))
for i = 1, 2 do   -- without the player: the two rows are one player's, and the same snapshot again adds nothing
  if i == 1 then pool.standings = {} end
  P:OnSync({ act = "snapshot", rev = 1000 + i, data = { core = "", mode = "dkp", config = pool.config, standings = {
    [K("Ann")] = { current = 40, earned = 10, spent = 0 }, [K("Ann Brook")] = { current = 50, earned = 20, spent = 0 } } } })
  check(P:Get(K("Ann Brook")) == 60 and not pool.standings[K("Ann")], "a snapshot with the double entry: " .. P:Get(K("Ann Brook")))
end

-- 4. Typed names.
local e = P:AwardRow({ name = "ann", amount = 5 })
check(e and e.key == K("Ann Brook") and P:Get(K("Ann Brook")) == 65, "a first name is enough")
local no, why = P:AwardRow({ name = "Nobody Here", amount = 5 })
check(not no and why == "unknown", "an unknown name is refused")
check(N.Find("")[1].name == "Lead Er" and N.Find("bro")[1].name == "Ann Brook" and #N.Find("zzz") == 0, "the list")
check(#N.Find("a") >= 1, "one letter finds the group")
return "ok"
