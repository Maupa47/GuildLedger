-- UI preview: a made-up player and guild, and the game functions the hub asks while it starts and draws its
-- window (tools/ui-preview/README.md). Synthetic names only (CLAUDE.md hard rule 8). A test fake: nothing here
-- documents the game's API (hard rule 1). Loaded after client.lua; --before code can change PREVIEW_WORLD.

-- WoW's names for parts of the Lua library
format, gsub, strfind, strmatch, strsub, strlen = string.format, string.gsub, string.find, string.match, string.sub, string.len
strlower, strupper, strbyte, strchar, strrep = string.lower, string.upper, string.byte, string.char, string.rep
function strtrim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
function strsplit(sep, s, limit)
  local out, start = {}, 1
  while true do
    if limit and #out == limit - 1 then out[#out + 1] = s:sub(start); break end
    local i, j = s:find(sep, start, true)
    if not i then out[#out + 1] = s:sub(start); break end
    out[#out + 1] = s:sub(start, i - 1)
    start = j + 1
  end
  return unpack(out)
end
function strjoin(sep, ...) return table.concat({ ... }, sep) end
function strconcat(...) return table.concat({ ... }) end
tinsert, tremove, sort = table.insert, table.remove, table.sort
function tContains(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
floor, ceil, abs, min, max, mod, random, sqrt = math.floor, math.ceil, math.abs, math.min, math.max, math.fmod, math.random, math.sqrt
fastrandom = math.random
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function CopyTable(t)
  local r = {}
  for k, v in pairs(t) do r[k] = type(v) == "table" and CopyTable(v) or v end
  return r
end
date, time = os.date, os.time
local function bitop(a, b, keep)
  local r, m = 0, 1
  a, b = math.floor(a) % 4294967296, math.floor(b) % 4294967296
  while a > 0 or b > 0 do
    if keep(a % 2, b % 2) then r = r + m end
    a, b, m = math.floor(a / 2), math.floor(b / 2), m * 2
  end
  return r
end
bit = {
  band = function(a, b) return bitop(a, b, function(x, y) return x == 1 and y == 1 end) end,
  bor = function(a, b) return bitop(a, b, function(x, y) return x == 1 or y == 1 end) end,
  bxor = function(a, b) return bitop(a, b, function(x, y) return x ~= y end) end,
  lshift = function(a, n) return (a * 2 ^ n) % 4294967296 end,
  rshift = function(a, n) return math.floor(a / 2 ^ n) end,
}


local function noop() end

-- The player: an officer (ranks 0 to 3 are officers, decided 2026-12-10). preview.py --member makes it rank 5.
PREVIEW_WORLD = { name = "Testa", realm = "Forever", guild = "Amazing", rankIndex = 1 }
local RANKS = { "Guild Master", "Officer", "Class Lead", "Raid Lead", "Raider", "Member" }   -- index 0 to 5
local CLASSES = { "WARRIOR", "MAGE", "PRIEST", "ROGUE", "HUNTER", "DRUID", "WARLOCK", "PALADIN", "SHAMAN" }
local ZONES = { "Orgrimmar", "Molten Core", "Stranglethorn Vale", "Blackrock Mountain" }
local MEMBERS = {}
for i = 1, 40 do
  local rank = i == 1 and 1 or (i < 4 and 1 or (i < 15 and 4 or 5))
  MEMBERS[i] = { name = string.format("Member%02d-Forever", i), rankIndex = rank,
                 level = i % 7 == 0 and 42 or 60, class = CLASSES[(i % #CLASSES) + 1], zone = ZONES[(i % #ZONES) + 1],
                 online = i % 3 ~= 1, note = i % 5 == 0 and "alt of Member02" or "", officernote = "" }
end
PREVIEW_WORLD.members = MEMBERS
local function me()
  local m = MEMBERS[1]
  m.name = PREVIEW_WORLD.name .. "-" .. PREVIEW_WORLD.realm
  m.rankIndex = PREVIEW_WORLD.rankIndex
  m.online = true
  return m
end
local function officer() return PREVIEW_WORLD.rankIndex <= 3 end

function UnitName(u) if u == "player" then return PREVIEW_WORLD.name, nil end end
function UnitFullName(u) if u == "player" then return PREVIEW_WORLD.name, PREVIEW_WORLD.realm end end
function UnitGUID(u) if u == "player" then return "Player-1111-0000AAAA" end end
function UnitClass() return "Mage", "MAGE", 8 end
function UnitLevel() return 60 end
function UnitRace() return "Undead", "Scourge", 5 end
function UnitFactionGroup() return "Horde", "Horde" end
function UnitSex() return 2 end
function UnitIsGroupLeader() return false end
function UnitIsGroupAssistant() return false end
function UnitInRaid() return nil end
function UnitInParty() return false end
function UnitExists(u) return u == "player" end
function UnitIsConnected() return true end
function UnitAffectingCombat() return false end
function InCombatLockdown() return false end
function GetRealmName() return PREVIEW_WORLD.realm end
function GetNormalizedRealmName() return PREVIEW_WORLD.realm end
function IsInGuild() return true end
function IsInGroup() return false end
function IsInRaid() return false end
function GetNumGroupMembers() return 0 end
function GetGuildInfo(u) if u == "player" then return PREVIEW_WORLD.guild, RANKS[PREVIEW_WORLD.rankIndex + 1], PREVIEW_WORLD.rankIndex, PREVIEW_WORLD.realm end end
function GetNumGuildMembers() me(); local on = 0; for _, m in ipairs(MEMBERS) do if m.online then on = on + 1 end end; return #MEMBERS, on, on end
function GetGuildRosterInfo(i)
  local m = MEMBERS[i]; if not m then return end
  return m.name, RANKS[m.rankIndex + 1], m.rankIndex, m.level, m.class, m.zone, m.note, m.officernote, m.online, 0, m.class,
         0, 0, false, false, 5, "Player-1111-" .. string.format("%08X", i)
end
function GetGuildRosterLastOnline() return 0, 0, 1, 0 end
function GuildRoster() end
C_GuildInfo = { GuildRoster = noop, CanEditOfficerNote = officer, CanViewOfficerNote = officer,
                GetGuildRankOrder = function() return PREVIEW_WORLD.rankIndex + 1 end, IsGuildOfficer = officer,
                MemberExistsByName = function() return true end }
CanEditOfficerNote, CanViewOfficerNote, CanGuildInvite, CanGuildRemove, CanGuildPromote, CanGuildDemote =
  officer, officer, officer, officer, officer, officer
function IsGuildLeader() return PREVIEW_WORLD.rankIndex == 0 end
IsGuildOfficer = officer
function GuildControlGetNumRanks() return #RANKS end
function GuildControlGetRankName(i) return RANKS[i] end
function GetGuildRosterMOTD() return "Molten Core Friday 20:00" end
function GetGuildInfoText() return "" end
function GetNumGuildBankTabs() return 0 end

function GetLocale() return "enUS" end
function GetBuildInfo() return "1.60.1", "71309", "Nov 1 2026", 16001 end
function GetServerTime() return 1794420000 end
function GetCVar() return nil end
function GetCVarBool() return false end
function SetCVar() end
function GetScreenWidth() return 1600 end
function GetScreenHeight() return 900 end
function GetPhysicalScreenSize() return 1600, 900 end
function GetCursorPosition() return 0, 0 end
function IsShiftKeyDown() return false end
function IsControlKeyDown() return false end
function IsAltKeyDown() return false end
function IsModifiedClick() return false end
function PlaySound() end
function PlaySoundFile() end
function GetAddOnMetadata(a, k)
  if k == "Version" then return "0.11.0" end
  if k == "Title" then return a end
end
C_AddOns = { GetAddOnMetadata = GetAddOnMetadata, IsAddOnLoaded = function(a) return a == "AmazingHub" or a == "GuildLedger" end,
             GetNumAddOns = function() return 2 end, GetAddOnInfo = function(i) return ({ "GuildLedger", "AmazingHub" })[i] end,
             LoadAddOn = function() return false end, EnableAddOn = noop, DisableAddOn = noop,
             GetAddOnEnableState = function() return 2 end, DoesAddOnExist = function() return true end }
function IsAddOnLoaded(a) return C_AddOns.IsAddOnLoaded(a) end
function GetNumAddOns() return 2 end
function GetAddOnInfo(i) return C_AddOns.GetAddOnInfo(i) end
C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end, SendAddonMessage = function() return 0 end,
               IsAddonMessagePrefixRegistered = function() return true end, GetRegisteredAddonMessagePrefixes = function() return {} end,
               InChatMessagingLockdown = function() return false end }
function SendAddonMessage() end
function SendChatMessage() end
C_Club = nil
C_Texture = { GetAtlasInfo = function() return nil end }
C_Map = { GetBestMapForUnit = function() return nil end, GetMapInfo = function() return nil end,
          GetPlayerMapPosition = function() return nil end }
C_DateAndTime = { GetCurrentCalendarTime = function() return { year = 2026, month = 12, monthDay = 15, weekday = 3, hour = 20, minute = 0 } end }
C_Calendar = nil
C_FriendList = { GetNumFriends = function() return 0 end, GetNumWhoResults = function() return 0, 0 end }
C_Item = { GetItemInfo = function() return nil end, GetItemInfoInstant = function() return nil end, GetItemIconByID = function() return 134400 end }
function GetItemInfo() return nil end
function GetItemInfoInstant() return nil end
function GetItemIcon() return 134400 end
function GetSpellInfo() return nil end
function GetNumSkillLines() return 0 end
function GetProfessions() return nil end
function GetNumTradeSkills() return 0 end
function GetMoney() return 1234567 end
function GetCoinTextureString(c) return tostring(c) end
function GetClassColor() return 1, 1, 1, "ffffffff" end
RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { r = 0.8, g = 0.8, b = 0.8, colorStr = "ffcccccc" } end })
CLASS_ICON_TCOORDS = setmetatable({}, { __index = function() return { 0, 0.25, 0, 0.25 } end })
LOCALIZED_CLASS_NAMES_MALE = setmetatable({}, { __index = function(_, k) return k:sub(1, 1) .. k:sub(2):lower() end })
LOCALIZED_CLASS_NAMES_FEMALE = LOCALIZED_CLASS_NAMES_MALE
function GetNumClasses() return 9 end
function GetClassInfo(i) local c = CLASSES[i]; if c then return c:sub(1, 1) .. c:sub(2):lower(), c, i end end
function issecretvalue() return false end
function securecall(fn, ...) return fn(...) end
function hooksecurefunc(a, b, c)
  if type(a) == "table" then
    local orig = a[b]; if type(orig) ~= "function" then return end
    a[b] = function(...) local r = { orig(...) }; c(...); return unpack(r) end
  else
    local orig = _G[a]; if type(orig) ~= "function" then return end
    _G[a] = function(...) local r = { orig(...) }; b(...); return unpack(r) end
  end
end
function Mixin(o, ...) for _, m in ipairs({ ... }) do for k, v in pairs(m) do o[k] = v end end return o end
function CreateFromMixins(...) return Mixin({}, ...) end
function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a, GetRGB = function(s) return s.r, s.g, s.b end,
  GetRGBA = function(s) return s.r, s.g, s.b, s.a end, WrapTextInColorCode = function(s, t) return t end } end
BackdropTemplateMixin = {}
SlashCmdList, UISpecialFrames, StaticPopupDialogs = {}, {}, {}
function StaticPopup_Show() end
function StaticPopup_Hide() end
function ToggleDropDownMenu() end
function UIDropDownMenu_Initialize() end
function UIDropDownMenu_SetWidth(f, w) f:SetWidth(w + 40) end
function UIDropDownMenu_SetText(f, t) if f.Text then f.Text:SetText(t) end end
function UIDropDownMenu_SetSelectedValue() end
function UIDropDownMenu_CreateInfo() return {} end
function UIDropDownMenu_AddButton() end
function UIDropDownMenu_JustifyText() end
function CloseDropDownMenus() end
function FauxScrollFrame_Update(f, num, shown, h) f.__vs = f.__vs or 0; return num > shown end
function FauxScrollFrame_GetOffset(f) return math.floor((f.__vs or 0) / 16) end
function FauxScrollFrame_OnVerticalScroll() end
function ScrollFrame_OnVerticalScroll() end
function ChatFrame_AddMessageEventFilter() end
function ChatFrame_RemoveMessageEventFilter() end
function ChatFrame_OpenChat() end
function GetChannelList() return end
function GetChatWindowInfo() return end
function GetNumDisplayChannels() return 0 end
function RegisterAddonMessagePrefix() return true end
function GetFramerate() return 60 end
function debugprofilestop() return 0 end
function GetCurrentRegion() return 3 end
function GetCurrentRegionName() return "EU" end
function GetInstanceInfo() return "Kalimdor", "none", 0, "", 40, 0, false, 1 end
function IsInInstance() return false, "none" end
function GetZoneText() return "Orgrimmar" end
function GetRealZoneText() return "Orgrimmar" end
function GetSubZoneText() return "" end
function GetMinimapZoneText() return "Orgrimmar" end
function GetNumSavedInstances() return 0 end
function RequestRaidInfo() end
function GetLootMethod() return "group" end
function GetRaidRosterInfo() return nil end
function IsSpellKnown() return false end
function GetSpecialization() return nil end
function GetAverageItemLevel() return 60, 60 end
function GetInventoryItemLink() return nil end
function GetInventoryItemID() return nil end
function GetContainerNumSlots() return 0 end
C_Container = { GetContainerNumSlots = function() return 0 end, GetContainerItemInfo = function() return nil end }
function BNGetInfo() return nil end
function BNFeaturesEnabled() return false end
function GetDefaultLanguage() return "Orcish" end
function Ambiguate(n) return (n or ""):gsub("%-.*", "") end
function GetPlayerInfoByGUID() return "Mage", "MAGE", "Undead", "Scourge", 2, "Testa", "Forever" end
function GetAutoCompleteRealms() return {} end
function IsTrialAccount() return false end
function IsVeteranTrialAccount() return false end
function GetAccountExpansionLevel() return 0 end
function GetExpansionLevel() return 0 end
function GetMaxPlayerLevel() return 60 end
function GetClientDisplayExpansionLevel() return 0 end
WOW_PROJECT_ID, WOW_PROJECT_MAINLINE, WOW_PROJECT_CLASSIC = 2, 1, 2
LE_EXPANSION_LEVEL_CURRENT = 0
MAX_PLAYER_LEVEL = 60
Enum = setmetatable({}, { __index = function(t, k) local v = setmetatable({}, { __index = function() return 0 end }); rawset(t, k, v); return v end })
function tostringall(...) local r = {} for i = 1, select("#", ...) do r[i] = tostring((select(i, ...))) end return unpack(r) end
function GetMouseFocus() return nil end
function GetMouseFoci() return {} end
function SetPortraitTexture() end
function SetPortraitToTexture() end
function ShowUIPanel(f) if f then f:Show() end end
function HideUIPanel(f) if f then f:Hide() end end
function CloseAllWindows() end
function ReloadUI() end
function SecondsToTime(s) return tostring(s) .. " sec" end
function GetGameTime() return 20, 0 end
function GetWeek() return 1 end
function nop() end
function UnitHealthMax() return 4000 end
function UnitHealth() return 4000 end
function UnitPowerMax() return 6000 end
function UnitPower() return 6000 end
function UnitPowerType() return 0, "MANA" end
function UnitStat() return 100, 100, 0, 0 end
function UnitArmor() return 2000, 2000 end
function UnitAttackPower() return 100, 0, 0 end
function UnitResistance() return 0, 0 end
function GetCritChance() return 5 end
function GetSpellCritChance() return 5 end
function GetSpellBonusDamage() return 500 end
function GetCombatRatingBonus() return 0 end
function GetHitModifier() return 0 end
function GetSpellHitModifier() return 0 end
function GetDodgeChance() return 0 end
function GetParryChance() return 0 end
function GetBlockChance() return 0 end
