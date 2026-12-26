-- The core on retail (issue #184), run against the real Core/Compat.lua and Features/Raids/CoreManager.lua under a
-- stubbed retail client, and the same files as WoW: Forever and as TBC Anniversary.
--
-- The role a member starts in came from the class alone, while on retail the client names the role of the spec a
-- member plays. This proves that a scanned spec sets the role a member starts in, melee or ranged by the spec, and
-- that Forever and Anniversary keep their class roles and Anniversary its raid buffs.
--
--   luajit -e 'ADDON="."' ../tests/hub-checks/retail-core.lua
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

local function load(game)
  DEFAULT_CHAT_FRAME = { AddMessage = function() end }
  function CreateFrame() return setmetatable({}, { __index = function() return function() end end }) end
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
  function GetRealmName() return "Azralon" end
  function GetNormalizedRealmName() return "Azralon" end
  function GetServerTime() return 1791000000 end
  -- The client names a spell in the reader's language.
  C_Spell = { GetSpellInfo = function(id) return { name = "spell:" .. id, spellID = id } end }
  AmazingHub = { L = setmetatable({}, { __index = function(_, k) return k end }) }
  dofile(ADDON .. "/Core/Compat.lua")
  dofile(ADDON .. "/Core/Utils.lua")
  dofile(ADDON .. "/Features/Raids/CoreManager.lua")
  AmazingHub.db = { cores = {}, members = {} }
  return AmazingHub.CoreManager
end

local function withCore(CM, members)
  AmazingHub.db.cores.Main = { members = members }
  return CM:GetComposition("Main")
end

-- ── 1. Retail: the composition has no buff list ─────────────────
local CM = load("retail")
check(AmazingHub.Client.isRetail, "the stub is retail")
local comp = withCore(CM, {
  ["Ana-Azralon"] = { class = "PRIEST", role = "healer" },
  ["Bo-Gallywix"] = { class = "MAGE", role = "rdps" },
  ["Cy-Azralon"]  = { class = "EVOKER", role = "rdps" },
})
check(#comp.buffStatus == 0, "retail lists no raid buffs since Raid Tools went (2026-12-26)")

-- ── 2. Retail: a scanned spec sets the role a member starts in ─────────
local M = AmazingHub.db.members
M["Bo-Gallywix"]  = { spec = { specID = 255, tree = "Survival", role = "DAMAGER" } }
M["Cy-Azralon"]   = { spec = { specID = 253, tree = "Beast Mastery", role = "DAMAGER" } }
M["Di-Azralon"]   = { spec = { specID = 1480, tree = "Devourer", role = "DAMAGER" } }
M["Ed-Azralon"]   = { spec = { specID = 581, tree = "Vengeance", role = "TANK" } }
M["Fa-Azralon"]   = { spec = { specID = 65, tree = "Holy", role = "HEALER" } }
M["Gu-Azralon"]   = { spec = { specID = 1473, tree = "Augmentation", role = "DAMAGER" } }
M["Hu-Azralon"]   = { spec = { specID = 72, tree = "Fury", role = "DAMAGER" } }
M["Iz-Azralon"]   = { spec = { specID = 65, tree = "Holy", role = "HEALER" } }   -- a healer spec on a warrior: corrupt
check(CM:DefaultRole("HUNTER", "Bo-Gallywix") == "mdps", "Survival starts in melee")
check(CM:DefaultRole("HUNTER", "Cy-Azralon") == "rdps", "Beast Mastery starts in ranged")
check(CM:DefaultRole("DEMONHUNTER", "Di-Azralon") == "rdps", "Devourer starts in ranged")
check(CM:DefaultRole("DEMONHUNTER", "Ed-Azralon") == "tank", "Vengeance starts as a tank")
check(CM:DefaultRole("PALADIN", "Fa-Azralon") == "healer", "a Holy paladin starts as a healer")
check(CM:DefaultRole("EVOKER", "Gu-Azralon") == "rdps", "Augmentation starts in ranged")
check(CM:DefaultRole("WARRIOR", "Hu-Azralon") == "mdps", "Fury starts in melee")
check(CM:DefaultRole("WARRIOR", "Iz-Azralon") == "mdps", "a role the class cannot play falls back to the class's own")
check(CM:DefaultRole("DEMONHUNTER", "Nobody-Azralon") == "mdps" and CM:DefaultRole("DEMONHUNTER") == "mdps",
  "no scanned spec: the class's own")
check(CM:RoleFor("DEMONHUNTER", nil, "Ed-Azralon") == "tank", "a sign-up with no pick takes the spec's role")
check(CM:RoleFor("DEMONHUNTER", "mdps", "Ed-Azralon") == "mdps", "a picked role the class can play is kept")
check(CM:RoleFor("PALADIN", "rdps", "Fa-Azralon") == "healer", "a pick the class cannot play takes the spec's role")
check(CM:GetRoleForClass("HUNTER", "Bo-Gallywix") == "mdps", "the core screen's default asks the same rule")
check(CM:SpecRole({ tree = "Holy", points = { 41, 5, 15 } }) == nil, "a classic spec names no role")

-- Every caller hands the member's key over.
local function src(path)
  local f = assert(io.open(ADDON .. "/" .. path, "rb"))
  local s = f:read("*a")
  f:close()
  return s
end
check(src("UI/FeaturePanels.lua"):find("CM:RoleFor(pClass, f.pickedRole, playerKey)", 1, true),
  "the sign-up window offers the spec's role first")
local panel = src("Features/Raids/CorePanel.lua")
check(panel:find("AmazingHub.CoreManager:DefaultRole(class, key)", 1, true)
  and panel:find("InferRole(captureGM.class, addGMKey)", 1, true),
  "the core screen's member picker starts a member in their spec's role")
local cm = src("Features/Raids/CoreManager.lua")
check(cm:find("self:RoleFor(cls, role, playerKey)", 1, true) and cm:find("self:RoleFor(cls, info.role, playerKey)", 1, true),
  "my own sign-up, and the officer who stores one, ask with the member's key")

-- ── 3. Forever keeps its empty list and its class roles ────────────────
CM = load("forever")
check(not AmazingHub.Client.isRetail and not AmazingHub.Client.isAnniversary, "the stub is Forever")
comp = withCore(CM, { ["Ana"] = { class = "PRIEST" } })
check(#comp.buffStatus == 0, "Forever lists no raid buffs (issue #92)")
AmazingHub.db.members["Bo"] = { spec = { specID = 255, role = "DAMAGER" } }
check(CM:DefaultRole("HUNTER", "Bo") == "rdps" and CM:RoleFor("PRIEST", nil, "Bo") == "rdps",
  "Forever starts a member in the class's role")
-- A druid can tank on Forever too: only the retail rule would read the spec's role.
AmazingHub.db.members["Du"] = { spec = { specID = 104, tree = "Guardian", role = "TANK" } }
check(CM.CLASS_ROLES.DRUID.tank and CM:DefaultRole("DRUID", "Du") == "mdps"
  and CM:RoleFor("DRUID", nil, "Du") == "mdps", "Forever reads no spec's role, even one the class can play")

-- ── 4. Anniversary keeps TBC's list ───────────────────────────────────
CM = load("anniversary")
check(AmazingHub.Client.isAnniversary, "the stub is Anniversary")
comp = withCore(CM, { ["Ana-Azralon"] = { class = "PRIEST" } })
check(#comp.buffStatus == 11 and comp.buffStatus[5].name == "Power Word: Fortitude" and comp.buffStatus[5].covered
  and not comp.buffStatus[1].covered, "Anniversary keeps TBC's eleven buffs")
check(CM:DefaultRole("PRIEST", "Ana-Azralon") == "healer", "and its class roles")
AmazingHub.db.members["Sha-Azralon"] = { spec = { specID = 258, tree = "Shadow", role = "DAMAGER" } }
check(CM.CLASS_ROLES.PRIEST.rdps and CM:DefaultRole("PRIEST", "Sha-Azralon") == "healer",
  "even for a spec the class can play")

print(("retail-core: %d checks passed"):format(checks))
