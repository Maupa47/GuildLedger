-- The raid's consumables on retail (issue #187), run against the real Core/Compat.lua,
-- Data/ConsumablesRetail.lua, Features/Raids/ConsumableChecker.lua, Features/Raids/RaidTracker.lua and
-- Features/Raids/Readiness.lua under a stubbed retail client, with a WoW: Forever one and a TBC Anniversary
-- one beside it.
--
-- Retail had no consumable check: the TBC table was all there was. It comes with Midnight's flask,
-- food and augment rune by spell id (hub-checks/consumable_catalog.py, from the client's own data) and my
-- own weapon's oil. Midnight keeps auras secret in combat and in instances, so the check reads out of
-- combat (the ready check, before the pull), and whatever it could not read is unknown, never missing:
-- no "missing" line, no penalty. A snapshot the pull takes in combat answers with the reading from the
-- ready check. This proved all of it, that the score and the site count an unknown snapshot alike,
-- that Forever still has no check, and that Anniversary's TBC verdict is the one it always was.
-- Since cleanup C3 (other game versions) removed retail's buff list, only what Compat reads, Forever's
-- missing check and Anniversary's verdict are left to prove.
--
--   luajit -e 'ADDON="."' ../tests/hub-checks/retail-consumables.lua
--
-- Exits 1 on the first failed check.
ADDON = ADDON or "."

local checks = 0
local function check(cond, what)
  checks = checks + 1
  if not cond then
    io.stderr:write("FAIL: " .. what .. "\n")
    os.exit(1)
  end
end

local SECRET = setmetatable({}, { __index = function() error("indexed a secret value") end })
local FLASK, FOOD, HEARTY, RUNE = 1235108, 1232318, 1233703, 1264426   -- Midnight's, from the catalog
local OTHER = 1126                                                     -- a raid buff (Mark of the Wild)
local TBC_FLASK, TBC_FOOD = 28521, 33254

local frames, clock, combat, aurasSecret, weapon = {}, 1000, false, false, true
local GROUP, AURAS = {}, {}

local function load(game)
  frames, clock, combat, aurasSecret, weapon = {}, 1000, false, false, true
  WOW_PROJECT_MAINLINE, WOW_PROJECT_BURNING_CRUSADE_CLASSIC = 1, 5
  if game == "retail" then
    function GetBuildInfo() return "12.1.5", "70448", "", 120105 end
    WOW_PROJECT_ID = 1
  elseif game == "forever" then
    function GetBuildInfo() return "1.60.1", "70450", "", 16001 end
    WOW_PROJECT_ID = 99
  else
    function GetBuildInfo() return "2.5.6", "70006", "", 20506 end
    WOW_PROJECT_ID = 5
  end
  DEFAULT_CHAT_FRAME = { AddMessage = function() end }
  function CreateFrame()
    local f = { events = {}, scripts = {} }
    function f:RegisterEvent(e) self.events[e] = true end
    function f:SetScript(name, fn) self.scripts[name] = fn end
    frames[#frames + 1] = f
    return f
  end
  function hooksecurefunc() end
  function debugstack() return "" end
  function GetServerTime() return 1791000000 end
  function GetTime() return clock end
  time = function() return 1791000000 end
  function GetRealmName() return "Azralon" end
  function GetNormalizedRealmName() return "Azralon" end
  function IsInGuild() return true end
  function IsInRaid() return #GROUP > 0 end
  function GetNumGroupMembers() return #GROUP end
  local function member(unit) return GROUP[tonumber(tostring(unit):match("^raid(%d+)$") or "")] end
  function UnitExists(unit) return unit == "player" or member(unit) ~= nil end
  function UnitIsConnected() return true end
  function UnitName(unit)
    if unit == "player" then return "Ana" end
    local m = member(unit)
    if m then return m[1], m[2] end
  end
  function UnitClass() return "Mage", "MAGE" end
  function UnitIsUnit(a, b) return b == "player" and (a == "player" or (member(a) and member(a)[1] == "Ana")) end
  function InCombatLockdown() return combat end
  issecretvalue = function(v) return v == SECRET end
  C_Secrets = { ShouldAurasBeSecret = function() return aurasSecret end }
  C_UnitAuras = { GetBuffDataByIndex = function(unit, i)
    local list = AURAS[unit] or (member(unit) and AURAS[member(unit)[1]])
    local a = list and list[i]
    if a == nil then return nil end
    if a == SECRET then return SECRET end
    return { name = "Buff " .. tostring(a), spellId = a }
  end }
  C_Spell = { GetSpellInfo = function(id) return { name = "Spell " .. id } end }
  function GetWeaponEnchantInfo() return weapon end
  C_Timer = { After = function() end, NewTicker = function() return { Cancel = function() end } end,
              NewTimer = function() return { Cancel = function() end } end }
  LibStub = setmetatable({ NewLibrary = function() return {} end, GetLibrary = function() return {} end },
                         { __call = function() return {} end })
  SlashCmdList = {}
  AmazingHub = { L = setmetatable({}, { __index = function(_, k) return k end }), VERSION = "test" }
  dofile(ADDON .. "/Core/Core.lua")
  dofile(ADDON .. "/Core/Compat.lua")
  dofile(ADDON .. "/Core/Utils.lua")
  function AmazingHub:Print() end
  function AmazingHub:IsOfficer() return true end
  AmazingHub.db = { settings = { modules = {} }, members = {}, consumableChecks = { lastResults = {} },
                 raidTracker = { sessions = {}, attendance = {}, deletedSessions = {}, currentGroupTag = "" } }
  dofile(ADDON .. "/Features/Raids/ConsumableChecker.lua")
  dofile(ADDON .. "/Features/Raids/RaidTracker.lua")
  dofile(ADDON .. "/Features/Raids/Readiness.lua")
  return AmazingHub.ConsumableChecker
end

local function fire(event)
  for _, f in ipairs(frames) do
    if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event) end
  end
end
local function joined(list) return table.concat(list or {}, ",") end

-- Parts 1 and 3 to 6 (Midnight's buffs, /amazing cons, the snapshot, the score, Readiness on retail) went
-- with Data/ConsumablesRetail.lua in cleanup C3 (other game versions).

-- ── 2. What Compat reads ──────────────────────────────────────────────
load("retail")
AURAS = { player = { OTHER, FLASK } }
local ids, complete = AmazingHub.Compat.UnitBuffIDs("player")
check(joined(ids) == OTHER .. "," .. FLASK and complete == true, "a unit's buff ids, all of them")
AURAS.player = { OTHER, SECRET, FLASK }
ids, complete = AmazingHub.Compat.UnitBuffIDs("player")
check(joined(ids) == OTHER .. "," .. FLASK and complete == false, "a buff the client keeps secret is passed over: the list is partial")
check(AmazingHub.Compat.UnitBuffIDs(SECRET) == nil, "a secret unit token reads nothing")
AURAS.player = {}
check(AmazingHub.Compat.UnitBuffIDs("player") == nil, "a unit showing no buff at all reads nothing: its auras did not arrive")
-- Retail has no 40-buff cap: forty read and a forty-first there is a partial list.
local many = {}
for i = 1, 40 do many[i] = OTHER end
AURAS.player = many
ids, complete = AmazingHub.Compat.UnitBuffIDs("player")
check(#ids == 40 and complete == true, "exactly forty buffs are the whole list")
many[41] = FLASK
ids, complete = AmazingHub.Compat.UnitBuffIDs("player")
check(#ids == 40 and complete == false, "a forty-first makes the list partial")
many[41] = SECRET
ids, complete = AmazingHub.Compat.UnitBuffIDs("player")
check(complete == false, "a secret forty-first too")
AURAS.player = { FLASK }
combat = true
check(AmazingHub.Compat.UnitBuffIDs("player") == nil and AmazingHub.Compat.MainHandTempEnchant() == nil,
  "in combat nothing is read")
combat, aurasSecret = false, true
check(AmazingHub.Compat.UnitBuffIDs("player") == nil, "nor while the client says auras are secret")
aurasSecret = SECRET
check(AmazingHub.Compat.UnitBuffIDs("player") == nil, "nor when even that answer is secret")
aurasSecret = false
check(AmazingHub.Compat.MainHandTempEnchant() == true, "my weapon's temporary enchant is read")
weapon = SECRET
check(AmazingHub.Compat.MainHandTempEnchant() == nil, "a secret answer about it is unknown")
weapon = nil
check(AmazingHub.Compat.MainHandTempEnchant() == false, "and none is none")
weapon = true

-- ── 7. Forever has none; Anniversary's verdict is TBC's ───────────────
local CC = load("forever")
check(not AmazingHub.Client.isRetail and not AmazingHub.Client.isAnniversary and CC == nil, "WoW: Forever has no consumable check")
check(AmazingHub.RaidTracker:CheckPlayerConsumes("player", "Ana") == true, "and its snapshots dock nobody")
CC = load("anniversary")
check(AmazingHub.Client.isAnniversary and CC ~= nil and CC.CONSUMABLES.battleElixir, "Anniversary keeps TBC's table")
C_UnitAuras.GetBuffDataByIndex = function(_, i) return ({ { name = "F", spellId = TBC_FLASK } })[i] end
check(AmazingHub.RaidTracker:CheckPlayerConsumes("player", "Ana") == false, "a TBC flask without food: false")
C_UnitAuras.GetBuffDataByIndex = function(_, i)
  return ({ { name = "F", spellId = TBC_FLASK }, { name = "W", spellId = TBC_FOOD } })[i]
end
check(AmazingHub.RaidTracker:CheckPlayerConsumes("player", "Ana") == true, "flask and food: true, as always")
combat = true
check(AmazingHub.RaidTracker:CheckPlayerConsumes("player", "Ana") == true, "and Anniversary reads in combat as it always did")
CC:Initialize()
local readyCheck = false
for _, f in ipairs(frames) do if f.events.READY_CHECK then readyCheck = true end end
check(not readyCheck, "Anniversary registers no ready check")

print(("retail-consumables: %d checks passed"):format(checks))
