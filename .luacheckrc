std = "lua51"
max_line_length = 120

-- What is checked: GuildLedger, the developer addon, the tests' Lua and the whole hub, upstream's files (GuildOS
-- 1.40.0) and ours alike (cleanup C6, 2026-12-14; before it only our own hub files, listed one by one). CI runs
-- tools/luacheck-baseline.py on GuildLedger, the developer addon and the hub's Core/, UI/, Features/: the warnings of
-- that day are allowed (tools/luacheck-baseline.txt), a new one fails. The tests' and companion's Lua only by hand. Lua files only: a folder pattern alone ("companion/**") would make luacheck read every file in it.
-- luacheck applies exclude_files before include_files, also to a single file named on the command line (the edit
-- hook, .claude/hooks/lint_lua.py).
include_files = { "addon/GuildLedger/**/*.lua", "addon/AmazingHubDev/**/*.lua", "addon/AmazingHub/**/*.lua",
                  "addon/tests/**/*.lua", "companion/**/*.lua" }
exclude_files = { "vendor-ref/**", "addon/AmazingHub/Libs/**", "addon/AmazingHub/Locales/**",
                  "addon/AmazingHub/Data/**",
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

-- The hub's Core/, UI/ and Features/ (cleanup C2, widened in C6). The read names below are what our own hub files
-- read, each already used in this repository; upstream's files read about 290 more, held in the baseline. A new one
-- shows up as "accessing undefined variable": check it against CLAUDE.md hard rule 1 first. The written globals are
-- the ones the hub really writes (slash commands, key binding names, the companion's inbox).
-- Long lines are the hub's style (upstream's too), so there is no line limit here.
local HUB_FILES = {
    max_line_length = false,
    globals = { "AmazingHub", "AmazingHubDB", "SlashCmdList", "AmazingHub_OnAddonCompartmentClick",
                "AmazingHubItemCatalog", "AmazingHubItemSources", "AmazingHubRecipeLearn", "AmazingHubRaidBuffs",
                "SLASH_AMAZINGHUB1", "SLASH_AMAZINGHUB2", "AmazingHubInbox",
                "BINDING_HEADER_AMAZINGHUB", "BINDING_NAME_AMAZINGHUB_TOGGLE" },
    read_globals = {
        "AmazingHubDevFeatures", "C_AddOns", "C_ChatInfo", "C_DateAndTime", "C_PartyInfo", "C_Texture", "C_Timer",
        "C_TooltipInfo", "ChatEdit_InsertLink", "ColorPickerFrame", "CreateColor", "CreateFrame", "DEFAULT_CHAT_FRAME",
        "EllesmereUI", "Enum", "GameFontNormal", "GameTooltip", "GetBuildInfo", "GetGameTime", "GetGuildInfo",
        "GetGuildRosterInfo", "GetInstanceInfo", "GetLocale", "GetLootSlotInfo", "GetLootSlotLink", "GetLootSourceInfo",
        "GetNumGroupMembers", "GetNumGuildMembers", "GetNumLootItems", "GetNumTrainerServices", "GetRaidRosterInfo", "GetRealmName",
        "GetServerTime", "GetTime", "GetTrainerServiceInfo", "GetTrainerServiceItemLink", "GetTrainerServiceSkillReq",
        "GuildLedgerAPI", "HandleModifiedItemClick", "InCombatLockdown", "InputUtil", "IsInGroup", "IsInGuild",
        "IsInRaid", "IsShiftKeyDown", "IsTradeskillTrainer", "ItemRefTooltip", "LOCALIZED_CLASS_NAMES_MALE", "LibStub",
        "Minimap", "NineSliceUtil", "OKAY", "RAID_CLASS_COLORS", "ReloadUI", "SLASH_TARGET_MARKER1", "SetLargeGuildTabardTextures", "UIParent",
        "UISpecialFrames", "UnitClass", "UnitGUID", "UnitIsConnected", "UnitIsDeadOrGhost", "UnitIsGroupLeader", "UnitIsPlayer", "UnitIsVisible", "UnitLevel", "date",
        "debugprofilestop", "debugstack", "hooksecurefunc", "issecretvalue", "strtrim", "time",
    },
}
files["addon/AmazingHub/Core"] = HUB_FILES
files["addon/AmazingHub/Features"] = HUB_FILES
files["addon/AmazingHub/UI"] = HUB_FILES
