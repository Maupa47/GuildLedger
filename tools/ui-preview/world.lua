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
-- The player's PC and the server are both at UTC+1, wherever the preview runs.
local ZONE, os = 3600, os
function date(fmt, t)
  fmt = fmt or "%c"
  if fmt:sub(1, 1) == "!" then return os.date(fmt, t) end
  return os.date("!" .. fmt, (t or os.time()) + ZONE)
end
function time(t)
  if not t then return os.time() end
  local at = os.time(t)                                  -- read in this PC's zone ...
  local utc = os.date("!*t", at); utc.isdst = nil
  return at + os.difftime(at, os.time(utc)) - ZONE       -- ... and moved to the preview's
end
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
function UIFrameFadeIn(f) f:SetAlpha(1) end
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
  return m.name, RANKS[m.rankIndex + 1], m.rankIndex, m.level, LOCALIZED_CLASS_NAMES_MALE[m.class], m.zone, m.note, m.officernote, m.online, 0, m.class,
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
function GetGuildBankItemInfo() return nil end     -- the three calls that say the client has a guild bank
function QueryGuildBankTab() end
-- A tabard, so the Classic window has its medallion: three colours, a style, and the six files it is made of
function GetGuildLogoInfo() return 40, 40, 40, 120, 80, 40, 200, 205, 200, 0, 1 end
function GetGuildTabardFiles() return 1, 2, 3, 4, 5, 6 end
function SetLargeGuildTabardTextures(_, emblem, background, border)
  if emblem then emblem:SetAtlas("preview:emblem") end
  if background then background:SetAtlas("preview:none") end
  if border then border:SetAtlas("preview:none") end
end

function GetLocale() return "enUS" end
function GetBuildInfo() return "1.60.1", "71309", "Nov 1 2026", 16001 end
function GetServerTime() return 1797361200 end           -- 2026-12-15 20:00, server time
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
-- The game's art by name: width x height, and whether it tiles across (h) or down (v), as /amazing style probe
-- measured it on build 1.60.1.71346. The art itself is not in the repository: page.py draws a stand-in.
local ATLAS = {
  ["!UI-Frame-InnerLeftTile"] = "3x256 v", ["!UI-Frame-InnerRightTile"] = "3x256 v",
  ["!UI-Frame-Metal-EdgeLeft"] = "95x128 v", ["!UI-Frame-Metal-EdgeRight"] = "95x128 v",
  ["!minimal-scrollbar-track-middle"] = "8x1 v", ["128-RedButton-Exit"] = "128x128",
  ["128-RedButton-Minus"] = "128x128", ["Options_CategoryHeader_1"] = "199x144",
  ["Options_CategoryHeader_2"] = "199x144", ["Options_CategoryHeader_3"] = "199x144",
  ["Options_HorizontalDivider"] = "630x1", ["Options_ListExpand_Left"] = "12x26",
  ["Options_ListExpand_Right"] = "28x26", ["Options_ListExpand_Right_Expanded"] = "28x26",
  ["Options_List_Active"] = "187x21", ["Options_List_Hover"] = "187x21", ["Options_Tab_Active_Left"] = "7x26",
  ["Options_Tab_Active_Middle"] = "1x26", ["Options_Tab_Active_Right"] = "7x26", ["Options_Tab_Left"] = "7x23",
  ["Options_Tab_Middle"] = "1x23", ["Options_Tab_Right"] = "7x23", ["Profession-overview-Card"] = "664x142",
  ["Professions-Slot-Frame"] = "40x40", ["QuestBG-Parchment"] = "299x407", ["QuestLog-frame-devider"] = "93x15",
  ["QuestLog-main-background"] = "307x510", ["RedButton-Exit"] = "32x32",
  ["UI-Character-Info-Line-Bounce"] = "213x18", ["UI-Character-Info-Line-Bounce2"] = "213x23",
  ["UI-Character-Info-OutfitCard"] = "162x49", ["UI-Character-Info-OutfitCard-Hover"] = "162x49",
  ["UI-Character-Info-OutfitCard-Selected"] = "162x49", ["UI-Character-Info-ScrollLine"] = "210x7",
  ["UI-Character-Info-ScrollLine-Long"] = "384x8", ["UI-Character-Info-Stat-BG"] = "233x383",
  ["UI-Character-Info-Stat-StoneBG3"] = "233x60", ["UI-Character-Info-StatTab"] = "42x42",
  ["UI-Character-Info-StatTab-Selected"] = "42x42", ["UI-Character-Info-Title"] = "201x32",
  ["UI-Frame-InnerBotLeftCorner"] = "6x6", ["UI-Frame-InnerBotRight"] = "6x6", ["UI-Frame-InnerTopLeft"] = "6x6",
  ["UI-Frame-InnerTopRight"] = "6x6", ["UI-Frame-Metal-CornerBottomLeft"] = "95x100",
  ["UI-Frame-Metal-CornerBottomRight"] = "95x100", ["UI-Frame-Metal-CornerTopLeft"] = "95x95",
  ["UI-Frame-Metal-CornerTopRight"] = "95x95", ["UI-Frame-PortraitMetal-CornerTopLeft"] = "95x95",
  ["_Options_ListExpand_Middle"] = "1x26 h", ["_UI-Frame-InnerBotTile"] = "256x3 h",
  ["_UI-Frame-InnerTopTile"] = "256x3 h", ["_UI-Frame-Metal-EdgeBottom"] = "128x100 h",
  ["_UI-Frame-Metal-EdgeTop"] = "128x95 h", ["_uiframe-activetab-center"] = "1x42 h",
  ["_uiframe-tab-center"] = "1x36 h", ["bank-divider"] = "864x32", ["bank-frame-item-slotframe"] = "64x64",
  ["checkbox-minimal"] = "30x29", ["checkmark-minimal"] = "30x29", ["checkmark-minimal-disabled"] = "30x29",
  ["common-button-list-collapseExpand"] = "64x28", ["common-button-list-large"] = "169x69",
  ["common-button-list-large-hover"] = "169x69", ["common-button-list-large-selected"] = "169x69",
  ["common-button-list-mid2"] = "169x49", ["common-button-list-mid2-hover"] = "169x49",
  ["common-button-list-mid2-selected"] = "169x49", ["common-button-list-minus"] = "13x4",
  ["common-button-list-plus"] = "13x13", ["common-button-square-gray-down"] = "42x42",
  ["common-button-square-gray-up"] = "42x42", ["common-button-tertiary-disabled"] = "46x34",
  ["common-button-tertiary-hover"] = "46x34", ["common-button-tertiary-normal"] = "46x34",
  ["common-button-tertiary-pressed"] = "46x34", ["common-button-tertiary-square-normal"] = "34x34",
  ["common-button-tertiary-square-pressed"] = "34x34", ["common-dropdown-a-button"] = "27x27",
  ["common-dropdown-a-button-pressed"] = "27x27", ["common-framedivider"] = "11x50",
  ["common-insideframe"] = "107x107", ["common-search-border-left"] = "16x40",
  ["common-search-border-middle"] = "224x40", ["common-search-border-right"] = "16x40",
  ["common-search-clearbutton"] = "20x20", ["common-search-magnifyingglass"] = "24x24",
  ["common-sidetab"] = "55x60", ["common-sidetab-hover"] = "55x60", ["common-sidetab-selected"] = "55x60",
  ["common-stat-bar-BG"] = "67x29", ["common-stat-bar-blue"] = "240x15", ["common-stat-bar-green"] = "240x15",
  ["common-stat-bar-red"] = "240x15", ["common-stat-bar-white"] = "240x15", ["groupfinder-ScrollLine"] = "426x7",
  ["groupfinder-Stat-StoneBG"] = "449x56", ["groupfinder-background"] = "449x448",
  ["groupfinder-background-classic"] = "324x282", ["groupfinder-button-cover"] = "418x67",
  ["groupfinder-button-cover-down"] = "418x67", ["groupfinder-button-cover-hover"] = "418x67",
  ["groupfinder-highlightbar-yellow"] = "422x42", ["minimal-scrollbar-arrow-bottom"] = "17x11",
  ["minimal-scrollbar-arrow-top"] = "17x11", ["minimal-scrollbar-thumb-middle"] = "8x515",
  ["spellbook-Page-Left-C60"] = "810x682", ["spellbook-Page-Right-C60"] = "810x682",
  ["uiframe-activetab-left"] = "35x42", ["uiframe-activetab-right"] = "37x42", ["uiframe-tab-left"] = "35x36",
  ["uiframe-tab-right"] = "37x36",
}
-- The trial looks' art (UI/Style/Looks.lua): named in the client's own atlas tables (1.60.1.71619), not yet seen in game.
ATLAS["Legacy-Rewards-Tracker-Cards"], ATLAS["Legacy-Challenge-BG"] = "216x241", "813x510"
ATLAS["bank-frame-background"], ATLAS["ui-stables-footer-bg"] = "256x256", "428x151"
ATLAS["common-button-tertiary-selected"] = "46x34"
for _, n in ipairs({ "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid" }) do
  ATLAS["groupfinder-icon-class-" .. n] = "22x22"
end
for _, n in ipairs({ "tank", "heal", "dps" }) do ATLAS["groupfinder-icon-role-large-" .. n] = "27x27" end
-- Art the Classic look asks for by name and the probe did not measure: there in game, its size a guess.
for _, n in ipairs({ "common-internaltab", "OptionsFrame-NineSlice-CornerTopLeft", "Talents-Checkmark-c60" }) do
  ATLAS[n] = "30x30"
end
for _, piece in ipairs({ "CornerTopLeft", "CornerTopRight", "CornerBottomLeft", "CornerBottomRight" }) do
  ATLAS["Tooltip-NineSlice-" .. piece] = "16x16"
end
for _, piece in ipairs({ "_Tooltip-NineSlice-EdgeTop", "_Tooltip-NineSlice-EdgeBottom", "!Tooltip-NineSlice-EdgeLeft",
                         "!Tooltip-NineSlice-EdgeRight" }) do ATLAS[piece] = "16x16" end
for _, state in ipairs({ "", "-Pressed", "-Disabled" }) do
  ATLAS["128-RedButton-Left" .. state] = "114x128"
  ATLAS["_128-RedButton-Center" .. state] = "64x128 h"
  ATLAS["128-RedButton-Right" .. state] = "292x128"
  ATLAS["128-RedButton-Exit" .. state], ATLAS["128-RedButton-Minus" .. state] = "128x128", "128x128"
end
C_Texture = { GetAtlasInfo = function(name)
  local w, h, tiles = (ATLAS[name] or ""):match("^(%d+)x(%d+)(.*)$")
  if not w then return nil end
  return { width = tonumber(w), height = tonumber(h), tilesHorizontally = tiles:find("h") ~= nil,
           tilesVertically = tiles:find("v") ~= nil, file = "atlas:" .. name,   -- page.py draws such a "file" as the atlas
           leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 }
end }
C_Map = { GetBestMapForUnit = function() return nil end, GetMapInfo = function() return nil end,
          GetPlayerMapPosition = function() return nil end }
C_DateAndTime = { GetServerTimeLocal = function() return GetServerTime() + ZONE end, GetCurrentCalendarTime = function() return { year = 2026, month = 12, monthDay = 15, weekday = 3, hour = 20, minute = 0 } end }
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
Enum.UITextureSliceMode = { Stretched = 0, Tiled = 1 }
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
