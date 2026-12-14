std = "lua51"
max_line_length = 120

-- What is checked. luacheck applies exclude_files before include_files, also to a single file named on the command
-- line (the edit hook, .claude/hooks/lint_lua.py). Upstream's hub code (GuildOS 1.40.0, checked by its own tests)
-- is not: only our own hub files, listed one by one below, because they share Features/ and UI/ with upstream's
-- files. HUB_OURS is the TOC's "our own files" part in load order (paths under addon/AmazingHub, without .lua);
-- addon/tests/test_hub.py checks that they agree.
local HUB_OURS = {
    "Features/Pack/PackMigrate", "Features/Pack/PackTweaks", "Features/Pack/TableSort", "Features/Roster/ChatTag",
    "Features/Loot/WishImport", "Features/Ledger/LedgerPanel", "Features/Pack/SettingsPlus", "Features/Pack/Windows",
    "Features/Pack/Links", "Features/Search/ClearBox", "Features/Crafts/Materials", "Features/Roster/Joined",
    "Features/Search/SearchBox", "Features/Crafts/OrderWhisper", "Features/Pack/WhisperBox", "Features/Now/NowWidgets",
    "UI/Style/StyleProbe", "UI/Style/StyleForever", "UI/Style/StyleKit", "UI/Style/StyleWire",
    "Features/Compat/CompatGuard", "Features/Compat/CompatLadder", "Features/Compat/CompatLauncher",
    "Features/Now/ServerClock", "Features/Raids/OrgSolver", "Features/Raids/Org", "Features/Raids/OrgPool",
    "Features/Raids/OrgPlan", "Features/Raids/OrgPlanning", "Features/Raids/OrgDraft", "Features/Raids/OrgWeek",
    "Features/Raids/OrgNight", "Features/Raids/OrgPanel", "Features/Loot/LootPack", "Features/Loot/LootScreens",
    "Features/Loot/LootAlts", "Features/Tour/Tour", "Features/Roster/Guest", "Features/Crafts/ItemCatalog",
    "Features/Crafts/RecipeSkill", "Features/Crafts/TrainerSeen", "Features/Crafts/DropSeen", "Features/Crafts/ItemDB",
    "Features/Crafts/ItemCard", "Features/Crafts/DropShare", "Features/Raids/RaidFixes", "Features/Roster/Names",
    "Features/Raids/RaidNews",
}
-- Lua files only: a folder pattern alone ("companion/**") would make luacheck read every file in it.
local include = { "addon/GuildLedger/**/*.lua", "addon/AmazingHubDev/**/*.lua",
                  "addon/tests/**/*.lua", "companion/**/*.lua" }
for _, name in ipairs(HUB_OURS) do
    include[#include + 1] = "addon/AmazingHub/" .. name .. ".lua"
end
include_files = include
exclude_files = { "vendor-ref/**", "addon/AmazingHub/Libs/**", "addon/AmazingHub/Locales/**",
                  "addon/AmazingHub/Core/**", "addon/AmazingHub/Data/**",
                  "addon/AmazingHub/Inbox.lua", "addon/tests/hub-checks/**" }  -- GuildOS's checks: upstream code

-- Globals the addons may write.
globals = { "GuildLedgerDB", "GuildLedgerAPI", "SlashCmdList", "SLASH_GUILDLEDGER1", "SLASH_GUILDLEDGER2" }

-- Client globals that are read. Every one must be documented for 1.60.1 (CLAUDE.md hard rule 1).
read_globals = {
    "C_Club", "C_ChatInfo", "C_GuildInfo", "C_Timer", "Enum",
    "CreateFrame", "DEFAULT_CHAT_FRAME", "GetServerTime", "GetTime",
    "GetNumGuildMembers", "GetGuildRosterInfo", "QueryGuildEventLog", "GetNumGuildEvents", "GetGuildEventInfo",
    "issecretvalue", "ReloadUI", "debugprofilestop", "date", "time", "UnitName",
    "C_Map", "IsInInstance", "UnitInParty", "UnitInRaid", "RAID_CLASS_COLORS", "WorldMapFrame", "GameTooltip", "GameFontHighlightSmall",
    "ERR_GUILD_JOIN_S", "ERR_GUILD_LEAVE_S", "ERR_GUILD_REMOVE_SS", "ERR_GUILD_PROMOTE_SSS", "ERR_GUILD_DEMOTE_SSS",
}

-- Our own hub files (cleanup C2, 2026-12-12). The names below are what they read today, each already used in this
-- repository; a new one shows up as "accessing undefined variable": check it against CLAUDE.md hard rule 1 first.
-- Long lines are the hub's style (upstream's too), so there is no line limit here.
local HUB_FILES = {
    max_line_length = false,
    globals = { "AmazingHub", "AmazingHubDB", "SlashCmdList", "AmazingHub_OnAddonCompartmentClick",
                "AmazingHubItemCatalog", "AmazingHubItemSources", "AmazingHubRecipeLearn" },
    read_globals = {
        "AmazingHubDevFeatures", "AmazingHubDevKit", "C_AddOns", "C_ChatInfo", "C_DateAndTime", "C_Texture", "C_Timer",
        "C_TooltipInfo", "ChatEdit_InsertLink", "ColorPickerFrame", "CreateColor", "CreateFrame", "DEFAULT_CHAT_FRAME",
        "EllesmereUI", "Enum", "GameFontNormal", "GameTooltip", "GetBuildInfo", "GetGameTime", "GetGuildInfo",
        "GetGuildRosterInfo", "GetInstanceInfo", "GetLocale", "GetLootSlotInfo", "GetLootSlotLink", "GetLootSourceInfo",
        "GetNumGroupMembers", "GetNumGuildMembers", "GetNumLootItems", "GetNumTrainerServices", "GetRealmName",
        "GetServerTime", "GetTime", "GetTrainerServiceInfo", "GetTrainerServiceItemLink", "GetTrainerServiceSkillReq",
        "GuildLedgerAPI", "HandleModifiedItemClick", "InCombatLockdown", "InputUtil", "IsInGroup", "IsInGuild",
        "IsInRaid", "IsShiftKeyDown", "IsTradeskillTrainer", "ItemRefTooltip", "LOCALIZED_CLASS_NAMES_MALE", "LibStub",
        "Minimap", "NineSliceUtil", "OKAY", "RAID_CLASS_COLORS", "ReloadUI", "SetLargeGuildTabardTextures", "UIParent",
        "UISpecialFrames", "UnitClass", "UnitGUID", "UnitIsGroupLeader", "UnitIsPlayer", "UnitLevel", "date",
        "debugprofilestop", "debugstack", "hooksecurefunc", "issecretvalue", "strtrim", "time",
    },
}
files["addon/AmazingHub/Features"] = HUB_FILES
files["addon/AmazingHub/UI"] = HUB_FILES
