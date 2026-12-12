std = "lua51"
max_line_length = 120

-- What is checked. luacheck applies exclude_files before include_files, also to a single file named on the command
-- line (the edit hook, .claude/hooks/lint_lua.py). Upstream's hub code (GuildOS 1.40.0, checked by its own tests)
-- is not: only our own hub files, listed one by one below, because they share UI/ with upstream's panels.
-- HUB_OURS is the TOC's "our own files" part in load order; addon/tests/test_hub.py checks that they agree.
local HUB_OURS = {
    "PackMigrate", "PackTweaks", "TableSort", "ChatTag", "WishImport", "LedgerPanel", "SettingsPlus", "Windows",
    "Links", "ClearBox", "Materials", "Joined", "SearchBox", "OrderWhisper", "WhisperBox", "NowWidgets", "StyleProbe",
    "StyleForever", "StyleKit", "StyleWire", "CompatGuard", "CompatLadder", "CompatLauncher", "ServerClock",
    "OrgSolver", "Org", "OrgPool", "OrgPlan", "OrgPlanning", "OrgDraft", "OrgWeek", "OrgNight", "OrgPanel", "LootPack",
    "LootScreens", "LootAlts", "Tour", "Guest", "ItemCatalog", "RecipeSkill", "TrainerSeen", "DropSeen", "ItemDB",
    "ItemCard", "DropShare", "RaidFixes", "Names", "RaidNews",
}
-- Lua files only: a folder pattern alone ("companion/**") would make luacheck read every file in it.
local include = { "addon/GuildLedger/**/*.lua", "addon/AmazingHubDev/**/*.lua", "addon/GLMeterProbe/**/*.lua",
                  "addon/tests/**/*.lua", "companion/**/*.lua" }
for _, name in ipairs(HUB_OURS) do
    include[#include + 1] = "addon/AmazingHub/UI/" .. name .. ".lua"
end
include_files = include
exclude_files = { "vendor-ref/**", "addon/AmazingHub/Libs/**", "addon/AmazingHub/Locales/**",
                  "addon/AmazingHub/Core/**", "addon/AmazingHub/Modules/**", "addon/AmazingHub/Data/**",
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
files["addon/AmazingHub/UI"] = {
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
