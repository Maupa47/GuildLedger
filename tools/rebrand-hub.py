"""Build addon/AmazingHub from a GuildOS checkout (docs/addon/HUB_AUDIT.md section 7, docs/dev/archive/PACK_PLAN.md Phase 9).

    python tools/rebrand-hub.py [--src vendor-ref/GuildOS] [--out addon/AmazingHub] [--any-commit]

Never edit addon/AmazingHub by hand: change a rule here and run it again. That keeps pulling a newer GuildOS to
"update vendor-ref/GuildOS, run this script, run the tests". Every patch must apply exactly once; if GuildOS
changed the code a patch expects, the script stops and names the patch, so nothing is silently skipped.

GuildOS is MIT (c) 2026 danielcosta42; its LICENSE is kept in the output and credited in THIRD_PARTY.md.
"""

from __future__ import annotations

import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PINNED = "1f9fa9d"  # GuildOS 1.40.0, audited in docs/addon/HUB_AUDIT.md section 10
PINNED_VERSION = "1.40.0"
HUB_VERSION = "0.9.6"

# What is not copied (not part of the addon, or replaced by our own files).
SKIP_DIRS = {".git", ".github", "docs", "specs", "__pycache__"}  # specs: upstream's design notes (1.40)
SKIP_FILES = {"README.md", "CHANGELOG.md", "CURSEFORGE.md", "RELEASE_NOTES.md", "chehulnet.lock", "GuildOSM.png"}
TEXT_SUFFIXES = {".lua", ".toc", ".xml", ".json"}  # json: upstream test data (1.40)

# Strings that keep their original spelling. (The original author's credit stays where the MIT licence needs it:
# LICENSE, THIRD_PARTY.md, and the TOC's X-Upstream line, none of which a player sees in game.)
PROTECT: list[str] = []

# Renames, applied in order to file contents and to file paths. In game nothing says GuildOS or Chehul (admin's
# decision 2026-11-14): the hub is "Amazing Hub", its maker "Maupa".
RENAMES = [
    (re.compile(r"(?:https?://)?guildos\.me(?:/[\w./#?=&-]*)?"), "the guild website"),  # GuildOS's web companion
    (re.compile(r"Chehul \(danielcosta42\)"), "Maupa"),
    (re.compile(r"GuildOS"), "AmazingHub"),          # global table, GuildOSDB, GuildOSInbox, media paths
    (re.compile(r"GUILDOS"), "AMAZINGHUB"),          # comms prefix, SlashCmdList key, bindings
    (re.compile(r"\|cffFFD700Guild\|r \|cffD4AC0DOS\|r"), "|cffFFD700Amazing|r |cffD4AC0DHub|r"),  # two-colour logo
    (re.compile(r"Guild OS"), "Amazing Hub"),        # what players read
    (re.compile(r"GUILD OS"), "AMAZING HUB"),
    (re.compile(r"Guild-OS"), "Amazing Hub"),
    (re.compile(r"Chehul(?=[A-Z])"), "AmzHub"),      # ChehulNet, ChehulMesh, ChehulPing…: never shared with GuildOS
    (re.compile(r"(?<![\w/])/guildos\b"), "/amazing"),  # slash command only (not inside URLs)
    (re.compile(r"(?<![\w/])/gos\b"), "/amazing"),
    (re.compile(r"guildos", re.I), "amazinghub"),    # remaining ids: style "guildos", calendar mark "guildos:"
    (re.compile(r"CHEHUL"), "MAUPA"),                # the maker's name, in texts, comments and test characters
    (re.compile(r"Chehul"), "Maupa"),
    (re.compile(r"chehul"), "maupa"),
]
OLD_NAMES = re.compile(r"guild[ -]?os|guild\|r \|c[0-9a-f]{8}os\|r|chehul|danielcosta", re.I)  # must not survive outside the credit spots

# Patches on the renamed text: (file, old, new, why). Each old string must occur exactly once.
PATCHES: list[tuple[str, str, str, str]] = [
    # --- 1. Nothing leaves our guild: one guard at every outbound choke point -----------------------------------
    ("Core/Compat.lua",
     "-- Send an addon message through ChatThrottleLib; prio is its \"BULK\" (default), \"NORMAL\" or \"ALERT\".\n"
     "function Compat.SendAddonMessage(prefix, text, channel, target, prio, queueName)\n",
     "-- Amazing Hub: addon messages and chat lines only to our own guild, officers, party and raid, or a whisper to a\n"
     "-- guild member. Public channels, SAY, YELL and whispers to strangers are dropped here, at the choke point.\n"
     "local GUILD_ONLY = { GUILD = true, OFFICER = true, PARTY = true, RAID = true, RAID_WARNING = true,\n"
     "    INSTANCE_CHAT = true }\n"
     "-- A whisper names a member as /w takes it: on Forever \"First-Surname\" for \"First Surname\" (WhisperTarget),\n"
     "-- elsewhere \"Name\" or \"Name-Realm\". So names are compared without case, spaces and hyphens, against the\n"
     "-- roster's names, their member keys and \"name-realm\" (U3, 2026-11-24: every whisper was dropped before).\n"
     "local function squash(s) return (s:lower():gsub(\"[%s%-]\", \"\")) end\n"
     "local members, membersAt = {}, nil\n"
     "local function memberSet(force)\n"
     "    local t = (GetTime and GetTime()) or 0\n"
     "    if membersAt and t - membersAt < (force and 5 or 30) then return members end\n"
     "    if not (GetNumGuildMembers and GetGuildRosterInfo) then return members end\n"
     "    local n = GetNumGuildMembers() or 0\n"
     "    if Compat.IsSecret(n) or n == 0 then return members end\n"
     "    local set, realm = {}, GetRealmName and GetRealmName() or nil\n"
     "    if Compat.IsSecret(realm) or type(realm) ~= \"string\" then realm = nil end\n"
     "    for i = 1, n do\n"
     "        local rn = GetGuildRosterInfo(i)\n"
     "        if type(rn) == \"string\" and rn ~= \"\" and not Compat.IsSecret(rn) then\n"
     "            set[squash(rn)] = true\n"
     "            if realm and not rn:find(\"-\", 1, true) then set[squash(rn .. realm)] = true end\n"
     "            local ok, key = pcall(AmazingHub.GetPlayerKey, AmazingHub, rn)\n"
     "            if ok and type(key) == \"string\" then set[squash(key)] = true end\n"
     "        end\n"
     "    end\n"
     "    members, membersAt = set, t\n"
     "    return members\n"
     "end\n"
     "function Compat.InOurGuild(name)\n"
     "    if type(name) ~= \"string\" or name == \"\" or Compat.IsSecret(name) then return false end\n"
     "    if C_GuildInfo and C_GuildInfo.MemberExistsByName then\n"
     "        local ok, yes = pcall(C_GuildInfo.MemberExistsByName, name)\n"
     "        if ok and not Compat.IsSecret(yes) and yes then return true end\n"
     "    end\n"
     "    local ok, yes = pcall(AmazingHub.IsGuildmate, AmazingHub, name)\n"
     "    if ok and yes == true then return true end\n"
     "    local key = squash(name)\n"
     "    return memberSet()[key] == true or memberSet(true)[key] == true\n"
     "end\n"
     "function Compat.AllowedOutbound(channel, target)\n"
     "    if GUILD_ONLY[channel] then return true end\n"
     "    return channel == \"WHISPER\" and Compat.InOurGuild(target)\n"
     "end\n"
     "-- Stands in for the global SendChatMessage in every file that called it directly (rebrand-hub.py SHADOW).\n"
     "function Compat.GuardedChat(text, chatType, language, target)\n"
     "    if not Compat.AllowedOutbound(chatType, target) then return end\n"
     "    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage\n"
     "    if send then return send(text, chatType, language, target) end\n"
     "end\n\n"
     "-- Send an addon message through ChatThrottleLib; prio is its \"BULK\" (default), \"NORMAL\" or \"ALERT\".\n"
     "function Compat.SendAddonMessage(prefix, text, channel, target, prio, queueName)\n"
     "    if not Compat.AllowedOutbound(channel, target) then return end\n",
     "outbound guard for queued addon messages"),
    ("Core/Compat.lua",
     "function Compat.SendAddonMessageNow(prefix, text, channel, target, onSent)\n",
     "function Compat.SendAddonMessageNow(prefix, text, channel, target, onSent)\n"
     "    if not Compat.AllowedOutbound(channel, target) then return end\n",
     "outbound guard for immediate addon messages"),
    ("Core/Compat.lua",
     "function Compat.SendChatMessage(text, chatType)\n",
     "function Compat.SendChatMessage(text, chatType)\n"
     "    if not Compat.AllowedOutbound(chatType) then return false end -- Amazing Hub: no SAY, YELL, channels\n",
     "outbound guard for chat lines"),
    ("Core/Compat.lua",
     "function Compat.JoinChannel(name)\n    if not JoinChannelByName then return false end\n",
     "function Compat.JoinChannel(name)\n    do return false end -- Amazing Hub: never joins a public channel\n"
     "    if not JoinChannelByName then return false end\n",
     "never join channels"),
    ("Libs/LibAmzHubMesh.lua",
     "local function Send(prefix, payload, dist, target)\n",
     "local function Send(prefix, payload, dist, target)\n"
     "    -- Amazing Hub: the mesh may only reach our guild, our group or a guild member.\n"
     "    local guildOnly = dist == \"GUILD\" or dist == \"PARTY\" or dist == \"RAID\" or dist == \"INSTANCE_CHAT\"\n"
     "    if not guildOnly and not (dist == \"WHISPER\" and AmazingHub and AmazingHub.Compat\n"
     "        and AmazingHub.Compat.InOurGuild(target)) then\n"
     "        M.stats.refused = (M.stats.refused or 0) + 1\n"
     "        return false\n"
     "    end\n",
     "mesh guard: guild, group or guild member only"),
    ("Libs/LibAmzHubMesh.lua",
     "M.PREFIX_ROOT = \"Maupa\"",
     "M.PREFIX_ROOT = \"AmzHub\" -- Amazing Hub: never on the original addon's prefixes",
     "mesh prefix root renamed"),
    ("Modules/AmzHubNet.lua",
     "for _, name in ipairs({ \"maupa\", \"maupa costa\", \"maupa druida\", \"maupa shammy\", \"maupa lightdrizzle\" }) do",
     "for _, name in ipairs({}) do -- Amazing Hub: nobody may push alert popups (the upstream list named its author)",
     "no alert senders"),
    # --- 2. Off until an officer turns it on (decision 7) and features that leave the guild ----------------------
    ("Core/Core.lua",
     "local OFF_UNTIL_TESTED = {}\n",
     "-- Amazing Hub: off until an officer switches them on (docs/addon/HUB_AUDIT.md sections 2-3).\n"
     "local OFF_UNTIL_TESTED = { alliance = true, recruitment = true, web = true, founding = true }\n",
     "network and chat-posting features start off"),
    ("Core/Core.lua",
     "            lootMaster = true,\n            consumableChecker = true,\n            recruitment = true,\n",
     "            lootMaster = true,         -- Amazing Hub: on since 0.9.0, the guild's loot system (hub-extra/LootPack.lua)\n"
     "            consumableChecker = false, -- Amazing Hub: posts results in chat; officers switch it on\n"
     "            recruitment = false,       -- Amazing Hub: welcome lines / auto-invite; officers switch it on\n",
     "chat-posting modules start off"),
    ("Core/Core.lua",
     "    if OFF_UNTIL_TESTED[id] and (not mods or mods[id] == nil) then return false end\n",
     "    if OFF_UNTIL_TESTED[id] and (not mods or mods[id] == nil) then return false end\n"
     "    -- Amazing Hub: tabs hidden until a player ticks them in Settings (also on installs that predate this)\n"
     "    if AmazingHub.OFF_BY_DEFAULT and AmazingHub.OFF_BY_DEFAULT[id] and (not mods or mods[id] == nil) then\n"
     "        return false\n"
     "    end\n",
     "Raids, Loot, Trials tabs off until switched on"),
    ("Modules/NoteCommand.lua",
     "    if AmazingHub.db.noteCommand.enabled == nil then AmazingHub.db.noteCommand.enabled = true end\n",
     "    if AmazingHub.db.noteCommand.enabled == nil then AmazingHub.db.noteCommand.enabled = false end -- Amazing Hub\n",
     "!note replies start off"),
    # 2026-12-09 (admin): an officer may cancel anyone's open craft order (the admin's own data editor,
    # addon/AmazingHubDev/Fix.lua, clears stale orders for everyone). Same message as the author's cancel.
    ("Modules/CraftOrders.lua",
     "        if by ~= o.who or not ACTIVE[st] then return nil end\n",
     "        if (by ~= o.who and not AmazingHub:IsOfficerByName(by)) or not ACTIVE[st] then return nil end -- Amazing Hub\n",
     "officers may cancel any craft order"),
    # 2026-12-09 (admin): a planned raid's event only for those seated in it (hub-extra/OrgPlan.lua Plan.HideEvent).
    ("UI/CalendarPanel.lua",
     "        for _, e in pairs(CAL():GetEvents()) do\n"
     "            if not e.canceled then\n",
     "        for _, e in pairs(CAL():GetEvents()) do\n"
     "            if not e.canceled and not (AmazingHub.OrgHideEvent and AmazingHub.OrgHideEvent(e)) then -- Amazing Hub\n",
     "a planned raid's event only for its seats"),
    # 2026-12-10 (admin): the guild's officers are ranks 0 to 3 (hub-extra/PackTweaks.lua moves saved data once).
    ("Core/Core.lua",
     "        officerMaxRank = 1,  -- rank indexes 0..officerMaxRank are officers (GM + rank 1 by default)\n",
     "        officerMaxRank = 3,  -- rank indexes 0..officerMaxRank are officers (Amazing Hub: ranks 0 to 3)\n",
     "officers are ranks 0 to 3"),
    # --- 3. GuildLedger does these (docs/addon/HUB_AUDIT.md section 4) --------------------------------------------------
    ("Modules/GuildChat.lua",
     "function GuildChat:Initialize()\n",
     "function GuildChat:Initialize()\n"
     "    do return end -- Amazing Hub: GuildLedger keeps the guild chat (no second reader of the club history)\n",
     "guild chat capture off"),
    # RosterLog stays on: it only reads the join/leave line, shares within the guild, and TrialTracker needs it.
    ("Modules/GuildMap.lua",
     "    local f = CreateFrame(\"Frame\")\n    AmazingHub.Compat.RegisterEvent(f, \"ZONE_CHANGED_NEW_AREA\")\n",
     "    do return end -- Amazing Hub: GuildLedger's map shares positions (decision 6)\n"
     "    local f = CreateFrame(\"Frame\")\n    AmazingHub.Compat.RegisterEvent(f, \"ZONE_CHANGED_NEW_AREA\")\n",
     "guild map off"),
    ("Modules/GuildMap.lua",
     "function GuildMap:Broadcast(force)\n",
     "function GuildMap:Broadcast(force)\n    do return false end -- Amazing Hub: GuildLedger's map shares positions\n",
     "guild map never sends"),
    ("Modules/GuildMap.lua",
     "function GuildMap:HandlePosition(sender, data, channel)\n",
     "function GuildMap:HandlePosition(sender, data, channel)\n    do return end -- Amazing Hub: see Broadcast\n",
     "guild map ignores positions"),
    ("UI/SettingsPanel.lua",
     "            \"App:  the guild website\\n\"\n"
     "            .. \"GitHub:  https://github.com/danielcosta42/AmazingHub\\n\"\n"
     "            .. \"CurseForge:  https://www.curseforge.com/projects/1549177\\n\"\n"
     "            .. \"Wago:  https://addons.wago.io/addons/rNkyABKa\")",
     "            \"Amazing Forever Guild Pack, made by Maupa for the Amazing guild.\\n\"\n"
     "            .. \"Updates: search \\\"Amazing Forever Guild Pack\\\" on CurseForge or in your addon manager.\\n\"\n"
     "            .. \"Questions and bugs: ask in the guild Discord.\")",
     "About links: ours, not the upstream project's"),
    ("tools/site-loot.lua",
     "function UnitClass() return \"Chaupa\", \"WARRIOR\" end\n",
     "function UnitClass() return \"Chaupa\", \"WARRIOR\" end\n"
     "local OWN = string.char(67, 104, 101, 104, 117, 108) .. \" Costa\" -- Amazing Hub: as in the compressed fixture\n",
     "test fixture (compressed, cannot be renamed) still holds the original test character"),
    ("tools/style.lua",
     "popups[#popups].text:find(\"WoW: Forever\", 1, true),\n  \"when combat ends",
     "popups[#popups].text:find(\"Classic\", 1, true),\n  \"when combat ends",
     "style test: the reload names the style Classic"),
    ("tools/style.lua",
     "  S = load(opts); S:Resolve()\n  function InCombatLockdown()",
     "  S = load(opts)\n"
     "  -- Amazing Hub: upstream's wizard check, with upstream's order and default (ours: Classic first and default)\n"
     "  S.ORDER = { \"amazinghub\", \"forever\" }\n"
     "  S.DEFAULT = \"amazinghub\"\n"
     "  S:Resolve()\n  function InCombatLockdown()",
     "style test: the wizard check with upstream's order"),
    ("tools/guild-block.lua",
     "table.concat(own.ct, \"+\") == \"Chaupa Costa+Mira Thornwood\"",
     "table.concat(own.ct, \"+\") == string.char(67, 104, 101, 104, 117, 108) .. \" Costa+Mira Thornwood\"",
     "test fixture (compressed, cannot be renamed) still holds the original test character"),
    # --- Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font;
    #     "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern.
    ("Core/Style.lua",
     "Style.DEFAULT = \"amazinghub\"\nStyle.ORDER = { \"amazinghub\", \"forever\" }\n",
     "Style.DEFAULT = \"forever\" -- Amazing Hub: the classic look unless the player picks Modern\n"
     "Style.ORDER = { \"forever\", \"amazinghub\" }\n"
     "Style.ALIASES = { classic = \"forever\", modern = \"amazinghub\" }\n",
     "classic style by default"),
    ("Core/Style.lua",
     "Style.current = Style.DEFAULT\n",
     "Style.current = \"amazinghub\" -- until Resolve at load picks the account's style (Classic by default)\n",
     "flat until resolved"),
    # upstream's style check, told about Classic/Modern (so all its other checks keep running)
    ("tools/style.lua",
     "S:Available()[2] == \"forever\", \"the Forever client offers both\")",
     "S:Available()[1] == \"forever\", \"the Forever client offers both, Classic first\")",
     "style test: order"),
    ("tools/style.lua",
     "S:Name(\"amazinghub\") == \"AmazingHub\" and S:Name(\"forever\") == \"WoW: Forever\"",
     "S:Name(\"amazinghub\") == \"Modern\" and S:Name(\"forever\") == \"Classic\"",
     "style test: names"),
    ("tools/style.lua",
     "check(ok and AmazingHubDB.style == \"forever\", \"a style the client draws is saved for the account\")\n",
     "check(ok and AmazingHubDB.style == \"forever\", \"a style the client draws is saved for the account\")\n"
     "check(S:Choose(\"modern\") and AmazingHubDB.style == \"amazinghub\" and S:Choose(\"classic\")\n"
     "  and AmazingHubDB.style == \"forever\", \"classic and modern are names for the two styles\")\n",
     "style test: aliases"),
    ("tools/style.lua",
     "check(said(\"WoW: Forever\") and said(\"AmazingHub\"), ",
     "check(said(\"Classic\") and said(\"Modern\"), ",
     "style test: fallback message"),
    ("tools/style.lua",
     "check(S:Resolve() == \"amazinghub\" and #printed == 0, \"nothing saved: amazinghub, silently\")\n",
     "check(S:Resolve() == \"forever\" and #printed == 0, \"nothing saved: Classic, silently\")\n"
     "S = load({ db = {}, noArt = true })\n"
     "check(S:Resolve() == \"amazinghub\" and #printed == 0, \"nothing saved and no art: Modern, silently\")\n",
     "style test: classic default"),
    ("tools/style.lua",
     "S = load({ db = {} })\nlocal C = AmazingHub.Colors\n",
     "S = load({ db = { style = \"amazinghub\" } })\nlocal C = AmazingHub.Colors\n",
     "style test: modern palette check picks modern"),
    ("tools/style.lua",
     "check(applies[1].label.text == \"Apply\" and applies[2].label.text == \"In use\" and applies[2].enabled == false,",
     "check(applies[2].label.text == \"Apply\" and applies[1].label.text == \"In use\" and applies[1].enabled == false,",
     "style test: Classic (in use) is listed first"),
    ("tools/style.lua",
     "applies[1].scripts.OnClick(applies[1])\n",
     "applies[2].scripts.OnClick(applies[2])\n",
     "style test: press Modern's Apply (the second button)"),
    ("Core/Style.lua",
     "        AmazingHub:Print(\"  \" .. id .. \" - \" .. self:Name(id)",
     "        AmazingHub:Print(\"  \" .. self:Name(id):lower() .. \" - \" .. self:Name(id)",
     "/amazing style lists classic and modern"),
    ("Core/Style.lua",
     "tostring(id), table.concat(self.ORDER, \", \")))",
     "tostring(id), \"classic, modern\"))",
     "unknown style names classic and modern"),
    ("tools/style.lua",
     "check(said(\"amazinghub - AmazingHub (in use)\") and said(\"forever - WoW: Forever\"), ",
     "check(said(\"modern - Modern (in use)\") and said(\"classic - Classic\"), ",
     "style test: list wording"),
    ("Core/Style.lua",
     "    amazinghub = { name = \"AmazingHub\", desc = L[\"Flat and dark: the look Amazing Hub was made with.\"] },\n"
     "    forever = { name = \"WoW: Forever\",\n"
     "                desc = L[\"The game's own bronze frames, tabs and buttons. A beta: tell us what looks off.\"] },\n",
     "    amazinghub = { name = \"Modern\", desc = \"Flat and dark, with its own clean fonts.\" },\n"
     "    forever = { name = \"Classic\",\n"
     "                desc = \"Like the game's own windows: bronze frames, tabs and buttons, and the game's font.\" },\n",
     "style names Classic and Modern"),
    ("Core/Style.lua",
     "    local id = (want and self:Has(want)) and want or self.DEFAULT\n",
     "    -- Amazing Hub: the default is Classic, which needs the client's art; without it, Modern.\n"
     "    local fallback = self:Has(self.DEFAULT) and self.DEFAULT or \"amazinghub\"\n"
     "    local id = (want and self:Has(want)) and want or fallback\n",
     "classic default falls back to modern"),
    ("Core/Style.lua",
     "function Style:Choose(id)\n",
     "function Style:Choose(id)\n    id = self.ALIASES[id] or id -- /amazing style classic | modern\n",
     "style aliases"),
    ("Core/Style.lua",
     "function Style:Apply(id)\n",
     "function Style:Apply(id)\n    id = self.ALIASES[id] or id\n",
     "style aliases in apply"),
    # --- 4. Version shown and synced --------------------------------------------------------------------------------
    # --- 5. Slash command: /amazing and /amazinghub ----------------------------------------------------------------
    ("Core/Commands.lua", "SLASH_AMAZINGHUB2 = \"/amazing\"", "SLASH_AMAZINGHUB2 = \"/amazinghub\"",
     "second slash alias"),
    # --- 6. Small wishes (0.5.4) -------------------------------------------------------------------------------------
    # Wishlist import from Discord (0.5.4, addon/hub-extra/WishImport.lua): a button in the title bar.
    # Sortable columns (0.5.4, addon/hub-extra/TableSort.lua): DKP standings and the two Professions tables.
    ("UI/ProfessionsPanel.lua",
     "                fs:SetText(HEADERS[state.mode][col.key])\n",
     "                fs:SetText(HEADERS[state.mode][col.key])\n"
     "                if AmazingHub.TableSort then -- Amazing Hub: heading = sort button with an arrow\n"
     "                    AmazingHub.TableSort.Header(fs, \"prof-\" .. state.mode, col.key, HEADERS[state.mode][col.key],\n"
     "                        function() panel:Refresh() end, AmazingHub.TableSort.PROFESSIONS_NUMERIC[col.key])\n"
     "                end\n",
     "Professions headings are sort buttons"),
    # Own chat tag (0.5.4, addon/hub-extra/ChatTag.lua): the player picks what others see in the brackets.
    ("Modules/DataCollector.lua",
     "        addonVersion = AmazingHub.VERSION,\n",
     "        addonVersion = AmazingHub.VERSION,\n"
     "        -- Amazing Hub: the tag others show in front of my guild lines (UI/ChatTag.lua); always sent, so\n"
     "        -- clearing it reaches the receivers' key-by-key merge too\n"
     "        chatTag = AmazingHub.ChatTag and (AmazingHub.ChatTag.Mine()) or nil,\n"
     "        chatTagOff = AmazingHub.ChatTag and AmazingHub.ChatTag.Off(),\n",
     "own chat tag travels with the player's data"),
    ("Modules/ChatTweaks.lua",
     "            shortTag  = (cfg.altShort",
     "            own       = AmazingHub.ChatTag and cached.fullKey and AmazingHub.ChatTag.For(cached.fullKey), -- Amazing Hub\n"
     "            shortTag  = (cfg.altShort",
     "chat lines: the author's own tag"),
    ("Modules/ChatTweaks.lua",
     "    if cfg.altTag and cfg.altShort then\n",
     "    if cfg.altTag and info.own ~= nil then -- Amazing Hub: the author's own tag (text) or none (false)\n"
     "        if info.own then\n"
     "            parts[#parts + 1] = \"|cff888888\" .. (cfg.altShort and \"[\" .. info.own .. \"]\" or \"(\" .. info.own .. \")\") .. \"|r\"\n"
     "        end\n"
     "    elseif cfg.altTag and cfg.altShort then\n",
     "chat prefix: the author's own tag replaces the alt tag"),
    # --- 7. Officer and window fixes (0.6.1) -------------------------------------------------------------------------
    # Rank arrows only where the game would allow the change: below your own rank (rank changes themselves are
    # Blizzard-protected; the hub hands them to the game's guild window).
    ("Modules/GuildManager.lua",
     "function GuildManager:CanKick()\n",
     "-- Amazing Hub: the game lets you move only members below your own rank, and never past it\n"
     "local function myRank()\n"
     "    local _, _, r = GetGuildInfo(\"player\")\n"
     "    return type(r) == \"number\" and r or nil\n"
     "end\n"
     "function GuildManager:MayPromote(rankIndex)\n"
     "    local me = myRank()\n"
     "    return me ~= nil and type(rankIndex) == \"number\" and rankIndex > me + 1\n"
     "end\n"
     "function GuildManager:MayDemote(rankIndex)\n"
     "    local me = myRank()\n"
     "    local n = (GuildControlGetNumRanks and GuildControlGetNumRanks()) or 0\n"
     "    return me ~= nil and type(rankIndex) == \"number\" and rankIndex > me and (n == 0 or rankIndex < n - 1)\n"
     "end\n"
     "-- Amazing Hub: the game's last login of an offline member as a time (nil when online or unknown)\n"
     "function GuildManager:LastOnlineTime(rosterIndex)\n"
     "    local d = self:GetDaysOffline(rosterIndex)\n"
     "    if type(d) ~= \"number\" or d ~= d then return nil end\n"
     "    return time() - math.floor(d * 86400)\n"
     "end\n"
     "\n"
     "function GuildManager:CanKick()\n",
     "rank changes allowed only below your own rank; last login as a time"),
    ("UI/ManagementPanel.lua",
     "                if canPromote then\n",
     "                if canPromote and AmazingHub.GuildManager:MayPromote(m.rankIndex) then -- Amazing Hub\n",
     "Suggestions: Promote only where allowed"),
    # Engagement counts recruiting posts and the player's own invites: both impossible in this pack on Forever.
    ("UI/ManagementPanel.lua",
     "    { key = \"engage\",   label = L[\"Engagement\"] },\n",
     "    -- Amazing Hub: no Engagement (recruiting posts and addon invites are blocked on WoW: Forever)\n",
     "Leadership: Engagement sub-tab removed"),
    # Last seen: the game's last login too, so members without the addon show a time.
    ("UI/RosterFrame.lua",
     "lastSync = addonData.lastSync or 0,\n",
     "lastSync = addonData.lastSync or 0,\n"
     "                        lastOnline = (not isOnline and AmazingHub.GuildManager and AmazingHub.GuildManager.LastOnlineTime\n"
     "                            and AmazingHub.GuildManager:LastOnlineTime(i)) or 0, -- Amazing Hub\n",
     "roster rows: the game's last login"),
    ("UI/RosterFrame.lua",
     "value = function(d) return d.lastUpdate > 0 and d.lastUpdate or nil end },\n",
     "value = function(d) -- Amazing Hub: the later of the addon's data and the game's last login\n"
     "          local t = math.max(d.lastUpdate, d.lastOnline or 0)\n"
     "          return t > 0 and t or nil\n"
     "      end },\n",
     "Last seen sorts by the game's last login too"),
    ("UI/RosterFrame.lua",
     "    elseif data.lastUpdate > 0 then\n        row.lastSeenText:SetText(AmazingHub:TimeAgo(data.lastUpdate))\n",
     "    elseif math.max(data.lastUpdate, data.lastOnline or 0) > 0 then -- Amazing Hub: or the game's last login\n"
     "        row.lastSeenText:SetText(AmazingHub:TimeAgo(math.max(data.lastUpdate, data.lastOnline or 0)))\n",
     "Last seen shows the game's last login too"),
    # The way back to the game's own guild window: always in the bottom bar, with a clear name.
    ("UI/Window.lua",
     "    { key = \"blizzard\", label = L[\"Blizzard\"], priority = 50,\n",
     "    { key = \"discord\", label = \"Discord\", priority = 97, -- Amazing Hub: the invitation (UI/RaidNews.lua)\n"
     "      run = function() if AmazingHub.ShowDiscordInvite then AmazingHub:ShowDiscordInvite() end end },\n"
     "    { key = \"blizzard\", label = \"Classic Guild UI\", priority = 95, -- Amazing Hub: always shown\n",
     "bottom bar: Classic Guild UI button stays"),
    # No link to a guild website: this pack has none (admin, 2026-11-26).
    ("UI/Window.lua",
     "    { key = \"site\",     label = \"the guild website\", priority = 100 },   -- its click is the copy box, below\n",
     "",
     "bottom bar: no guild website link"),
    ("UI/RosterFrame.lua",
     "placeholder = L[\"Search / 60-70 / >=60\"] })",
     "placeholder = \"Search members\" })",
     "member list: the search field says what it searches"),
    # The Forever look (hub-extra/StyleForever.lua): the stock frame in stock proportion needs other insets than
    # upstream's quarter-size frame, and the title moves into the frame's band.
    ("UI/Window.lua",
     "    local nine = f.__nine\n"
     "    local sideL = nine and math.floor((nine.LeftEdge:GetWidth() or 0) + 0.5) or 0\n"
     "    local sideR = nine and math.floor((nine.RightEdge:GetWidth() or 0) + 0.5) or 0\n"
     "    local footLift = nine and METAL_EDGE or 0\n"
     "    local topInset = nine and METAL_EDGE or 0\n",
     "    local nine = f.__nine\n"
     "    local SF = AmazingHub.StyleForever -- Amazing Hub: the stock frame's insets\n"
     "    local chrome = SF and SF.Chrome and SF.Chrome(f) or nil\n"
     "    local sideL = chrome and chrome.side or (nine and math.floor((nine.LeftEdge:GetWidth() or 0) + 0.5) or 0)\n"
     "    local sideR = chrome and chrome.side or (nine and math.floor((nine.RightEdge:GetWidth() or 0) + 0.5) or 0)\n"
     "    local footLift = chrome and chrome.foot or (nine and METAL_EDGE or 0)\n"
     "    local topInset = chrome and chrome.top or (nine and METAL_EDGE or 0)\n",
     "window: the stock frame's insets"),
    # Member list (guide, section 10, idea 2): the six number tiles as one thin strip in the Classic look, the
    # number and its caption side by side. The module-level height stays for the Modern style.
    ("UI/RosterFrame.lua",
     "    rosterInstances = rosterInstances + 1\n",
     "    rosterInstances = rosterInstances + 1\n"
     "    local SFW = AmazingHub.StyleForever and AmazingHub.StyleForever.Wire -- Amazing Hub: a thin strip of tiles\n"
     "    local thin = SFW ~= nil and SFW.On() == true\n"
     "    local KPI_BAND_HEIGHT = thin and 52 or KPI_BAND_HEIGHT\n",
     "member list: a thin strip of tiles in the Classic look"),
    ("UI/RosterFrame.lua",
     "        value:SetPoint(\"TOPLEFT\", 12, AmazingHub.Style.current == \"forever\" and -10 or -7)\n",
     "        if thin then -- Amazing Hub: the number at the left, its caption beside it\n"
     "            AmazingHub:ApplyFont(value, 16)\n"
     "            value:SetPoint(\"LEFT\", 10, 0)\n"
     "        else\n"
     "            value:SetPoint(\"TOPLEFT\", 12, AmazingHub.Style.current == \"forever\" and -10 or -7)\n"
     "        end\n",
     "member list tiles: the number"),
    ("UI/RosterFrame.lua",
     "            lbl:SetPoint(\"BOTTOMLEFT\", 12, 22)\n",
     "            if thin then lbl:SetPoint(\"LEFT\", value, \"RIGHT\", 8, 6) else lbl:SetPoint(\"BOTTOMLEFT\", 12, 22) end\n",
     "member list tiles: caption over a second line"),
    ("UI/RosterFrame.lua",
     "            sub:SetPoint(\"BOTTOMLEFT\", 12, 8)\n",
     "            if thin then sub:SetPoint(\"LEFT\", value, \"RIGHT\", 8, -6) else sub:SetPoint(\"BOTTOMLEFT\", 12, 8) end\n",
     "member list tiles: the second line"),
    ("UI/RosterFrame.lua",
     "            lbl:SetPoint(\"BOTTOMLEFT\", 12, 8)\n",
     "            if thin then lbl:SetPoint(\"LEFT\", value, \"RIGHT\", 8, 0) else lbl:SetPoint(\"BOTTOMLEFT\", 12, 8) end\n",
     "member list tiles: the caption"),
    ("UI/GuildBankPanel.lua",
     "linkToChat(self.slot.id, self.slot.l) end end)\n        cells[i] = cell\n",
     "linkToChat(self.slot.id, self.slot.l) end end)\n        cells[i] = cell\n"
     "        local W = AmazingHub.StyleForever and AmazingHub.StyleForever.Wire -- Amazing Hub: the game's slot frame\n"
     "        if W and W.Slot then W.Slot(cell) end\n",
     "guild bank grid: slot frames in the Classic look"),
    ("UI/Window.lua",
     "        local widths, active = {}, nil\n        for i, tab in ipairs(shown) do\n",
     "        local officerFrom -- Amazing Hub: the officers' tabs at the right end, after a gap (Classic look)\n"
     "        local W = AmazingHub.StyleForever and AmazingHub.StyleForever.Wire\n"
     "        if W and W.TabOrder then shown, officerFrom = W.TabOrder(shown) end\n"
     "        local officerGap = officerFrom and W.OFFICER_GAP or 0\n"
     "        local widths, active = {}, nil\n        for i, tab in ipairs(shown) do\n",
     "window tabs: officers' tabs last"),
    ("UI/Window.lua",
     "UI:FitTabs(widths, w - 2 * RULE_PAD, TAB_GAP, MORE_W, active)",
     "UI:FitTabs(widths, w - 2 * RULE_PAD - officerGap, TAB_GAP, MORE_W, active)",
     "window tabs: room for the gap"),
    ("UI/Window.lua",
     "            local tab = shown[i]\n            tab:ClearAllPoints()\n            tab:SetPoint(\"LEFT\", rule, \"LEFT\", x, 0)\n",
     "            local tab = shown[i]\n"
     "            if officerFrom and i >= officerFrom and officerGap > 0 then x, officerGap = x + officerGap, 0 end -- Amazing Hub\n"
     "            tab:ClearAllPoints()\n            tab:SetPoint(\"LEFT\", rule, \"LEFT\", x, 0)\n",
     "window tabs: the gap before the officers' tabs"),
    ("UI/CraftOrdersPanel.lua",
     "            local ink = (s == at and C.gold) or (s < at and C.textSoft) or C.labelDim\n",
     "            local ink = (s == at and C.gold) or (s < at and C.textSoft) or C.labelDim\n"
     "            local W = AmazingHub.StyleForever and AmazingHub.StyleForever.Wire -- Amazing Hub: one status word, the\n"
     "            if W and W.On() then x.label:SetShown(s == at or at == 0) end       -- current step's (Classic look)\n",
     "craft orders: one status word under the step bar"),
    ("UI/RosterFrame.lua",
     "    row.selMark:SetShown(row.selected == true)\nend\n",
     "    row.selMark:SetShown(row.selected == true)\n"
     "    local W = AmazingHub.StyleForever and AmazingHub.StyleForever.Wire -- Amazing Hub: the Classic look's rows\n"
     "    if W and W.Row then W.Row(row) end\nend\n",
     "member list: rows in the Classic look"),
    ("UI/RosterFrame.lua",
     "    row:RegisterForClicks(\"LeftButtonUp\", \"RightButtonUp\")\n    row:SetHeight(ROW_HEIGHT)\n",
     "    row:RegisterForClicks(\"LeftButtonUp\", \"RightButtonUp\")\n    row.rowIndex = rowIndex -- Amazing Hub\n"
     "    row:SetHeight(ROW_HEIGHT)\n",
     "member list: a row knows its place"),
    ("UI/Window.lua",
     "    wordmark:SetText(\"AmazingHub\")\n",
     "    wordmark:SetText(\"AmazingHub\")\n    f.wordmark = wordmark -- Amazing Hub: StyleForever.lua empties it\n",
     "window: the wordmark is reachable"),
    ("UI/Window.lua",
     "        local left = 10 + math.ceil(wordmark:GetStringWidth()) + 10\n",
     "        local left = self.titleLeft or (10 + math.ceil(wordmark:GetStringWidth()) + 10) -- Amazing Hub\n",
     "window: the toolbar row starts where StyleForever.lua says"),
    # Other addons (2026-11-30): upstream defines these helpers as globals with generic names; another addon with
    # the same name would replace them. Declared local at the top of their file, the later `function X(` fills the
    # local. Each is used only in its own file.
    ("UI/MemberDetail.lua",
     "-- Shows full gear inspection, professions, and attunement details\n"
     "----------------------------------------------------------------------\n"
     "local UI = AmazingHub.UI\n",
     "-- Shows full gear inspection, professions, and attunement details\n"
     "----------------------------------------------------------------------\n"
     "local UI = AmazingHub.UI\n"
     "-- Amazing Hub: file-local, so no other addon's globals of the same names clash with them\n"
     "local CreateDetailFrame, PopulateDetail, CreateSectionHeader, CreateGearRow, CreateProfessionRow, CreateAttunementRow\n",
     "member detail: helpers are not globals"),
    ("UI/RosterFrame.lua",
     "-- Premium guild roster UI with modern visual design\n"
     "----------------------------------------------------------------------\n"
     "local UI = AmazingHub.UI\n",
     "-- Premium guild roster UI with modern visual design\n"
     "----------------------------------------------------------------------\n"
     "local UI = AmazingHub.UI\n"
     "-- Amazing Hub: file-local, so no other addon's globals of the same names clash with them\n"
     "local CreateRosterRow, UpdateRosterRow, ShowRowTooltip\n",
     "roster: helpers are not globals"),
    # Other addons (2026-11-30, COMPAT_REPORT part 3): Baganator, ArkInventory and Bagnon replace the guild bank by
    # moving Blizzard's frame into a hidden parent. IsShown() stays true then; IsVisible() says whether it is seen, so
    # our bars no longer anchor to an invisible window.
    ("UI/GuildBankPanel.lua", "        if not (host and host:IsShown()) then\n",
     "        if not (host and host:IsVisible()) then -- Amazing Hub: a bag addon may hide it through its parent\n",
     "guild bank drawer: dock only to a visible bank"),
    ("UI/GuildBankPanel.lua", "        elseif host and host:IsShown() then\n",
     "        elseif host and host:IsVisible() then -- Amazing Hub: a bag addon may hide it through its parent\n",
     "guild bank bar: anchor only to a visible bank"),
    ("UI/GuildBankPanel.lua", "        if host and host:IsShown() then b:SetPoint(\"BOTTOMLEFT\", host, \"TOPLEFT\", 0, 4)",
     "        if host and host:IsVisible() then b:SetPoint(\"BOTTOMLEFT\", host, \"TOPLEFT\", 0, 4)",
     "guild bank sell bar: anchor only to a visible bank"),
    # Other addons, K3/K4 (docs/dev/compat-instructions.md 9): guards with stacks, one shift-click hook, guarded chat
    # filters, the guild key's self-repair, /amazing compat (hub-extra/CompatGuard.lua, CompatLadder.lua).
    ('Core/Core.lua',
     'function AmazingHub:RecordError(msg)\n    local ring = AmazingHub.State.errors\n',
     'function AmazingHub:RecordError(msg, stack, feature)\n    local Compat = AmazingHub.Compat -- Amazing Hub: never a secret value; the saved black box (CompatGuard.lua)\n    if Compat and Compat.IsSecret and Compat.IsSecret(msg) then msg = "an error with a secret value" end\n    local G = AmazingHub.CompatGuard\n    if G and G.Note then pcall(G.Note, msg, stack, feature) end\n    local ring = AmazingHub.State.errors\n',
     'errors: the saved black box'),
    ('Core/Core.lua',
     '-- pcall a function, capturing any error into AmazingHub.State.errors.\n-- Returns (ok, errOrResult). Use for event handlers and panel refreshes.\nfunction AmazingHub:SafeCall(fn, ...)\n    if type(fn) ~= "function" then return false end\n    local ok, err = pcall(fn, ...)\n    if not ok then AmazingHub:RecordError(err) end\n    return ok, err\nend',
     '-- pcall a function, capturing any error into AmazingHub.State.errors.\n-- Returns (ok, errOrResult). Use for event handlers and panel refreshes.\nfunction AmazingHub:SafeCall(fn, ...)\n    if type(fn) ~= "function" then return false end\n    local ok, err, stack -- Amazing Hub: with the stack of what failed (hub-extra/CompatGuard.lua)\n    if select("#", ...) == 0 then\n        ok, err = xpcall(fn, AmazingHub.WithStack)\n    else\n        local args, n = { ... }, select("#", ...)\n        ok, err = xpcall(function() return fn(unpack(args, 1, n)) end, AmazingHub.WithStack)\n    end\n    if not ok then\n        if type(err) == "table" and err.__amzErr then err, stack = err.msg, err.stack end\n        AmazingHub:RecordError(err, stack)\n        AmazingHub.ReRaise(err, stack)\n    end\n    return ok, err\nend\n\n-- Amazing Hub (other addons, docs/dev/compat-instructions.md 9.2): the error handler that keeps the stack, a guard\n-- that names its feature (and asks the self-repair ladder, hub-extra/CompatLadder.lua, whether the feature runs), a\n-- guard for chat filters (they must return their values), and one hook on HandleModifiedItemClick for every feature.\nfunction AmazingHub.WithStack(e)\n    local Compat = AmazingHub.Compat\n    if Compat and Compat.IsSecret and Compat.IsSecret(e) then e = "an error with a secret value" end\n    local okS, text = pcall(tostring, e)\n    return { __amzErr = true, msg = okS and text or "error", stack = debugstack and debugstack(2, 12, 0) or nil }\nend\n\n-- In debug mode a caught error still reaches the client\'s handler (BugSack): a guard never hides it from a developer.\nfunction AmazingHub.ReRaise(msg, stack)\n    if AmazingHub.Logger and AmazingHub.Logger.debug and geterrorhandler then\n        local okS, text = pcall(tostring, msg)\n        pcall(geterrorhandler(), (okS and text or "error") .. (stack and ("\\n" .. stack) or ""))\n    end\nend\n\nfunction AmazingHub.GuardFeature(feature, fn)\n    return function(...)\n        local Ladder = AmazingHub.Ladder\n        if feature and Ladder and Ladder.On and not Ladder:On(feature) then return end\n        local args, n = { ... }, select("#", ...)\n        local ok, err = xpcall(function() return fn(unpack(args, 1, n)) end, AmazingHub.WithStack)\n        if not ok then\n            local msg, stack = err, nil\n            if type(err) == "table" and err.__amzErr then msg, stack = err.msg, err.stack end\n            AmazingHub:RecordError(msg, stack, feature)\n            AmazingHub.ReRaise(msg, stack)\n        end\n    end\nend\n\nfunction AmazingHub.Guarded(fn)\n    if type(fn) ~= "function" then return fn end\n    return AmazingHub.GuardFeature(nil, fn)\nend\n\nfunction AmazingHub.GuardFilter(filter)\n    local function pass(ok, ...)\n        if ok then return ... end\n        AmazingHub:RecordError((...), nil, "chattag")\n        return false\n    end\n    return function(...)\n        local Ladder = AmazingHub.Ladder\n        if Ladder and Ladder.On and not Ladder:On("chattag") then return false end\n        return pass(pcall(filter, ...))\n    end\nend\n\nlocal shiftListeners\nfunction AmazingHub:OnShiftClick(fn)\n    if not shiftListeners then\n        shiftListeners = {}\n        if hooksecurefunc and HandleModifiedItemClick then\n            hooksecurefunc("HandleModifiedItemClick", function(...)\n                local Compat = AmazingHub.Compat\n                if Compat and Compat.IsSecret and Compat.IsSecret(...) then return end\n                for i = 1, #shiftListeners do shiftListeners[i](...) end\n            end)\n        end\n    end\n    shiftListeners[#shiftListeners + 1] = AmazingHub.GuardFeature("shiftclick", fn)\nend',
     'errors: SafeCall keeps the stack; guards; one shift-click hook'),
    ('Core/Core.lua',
     '        self:RecordError(name .. ": " .. res.msg)\n',
     '        self:RecordError(name .. ": " .. res.msg, res.stack) -- Amazing Hub: with its stack\n',
     'errors: start-up failures keep their stack'),
    ('Core/Core.lua',
     '    end\nend)\n\n----------------------------------------------------------------------\n-- Initialization\n',
     '    end\nend)\ndo -- Amazing Hub: the core events run guarded (other addons, hub-extra/CompatGuard.lua)\n    local raw = eventFrame.GetScript and eventFrame:GetScript("OnEvent")\n    if raw then eventFrame:SetScript("OnEvent", function(...) AmazingHub:SafeCall(raw, ...) end) end\nend\n\n----------------------------------------------------------------------\n-- Initialization\n',
     'errors: the core event frame is guarded'),
    ('Core/Core.lua',
     '        hooksecurefunc("ToggleGuildFrame", function()\n',
     '        hooksecurefunc("ToggleGuildFrame", AmazingHub.GuardFeature("guildkey", function() -- Amazing Hub: guarded, self-repair\n',
     'guild key: the hook is guarded and can step back'),
    ('Core/Core.lua',
     '            end\n        end)\n    end\n\n    -- Add a "Amazing Hub" button to Blizzard\'s own guild frames',
     '            end\n        end))\n    end\n\n    -- Add a "Amazing Hub" button to Blizzard\'s own guild frames',
     "guild key: the guard's closing bracket"),
    ('Core/Compat.lua',
     '        C_Timer.After(delay, fn)\n',
     '        C_Timer.After(delay, AmazingHub.Guarded and AmazingHub.Guarded(fn) or fn) -- Amazing Hub: guarded\n',
     'timers: Compat.After callbacks are guarded'),
    ('Core/Compat.lua',
     '        return C_Timer.NewTicker(interval, fn, iterations)\n',
     '        return C_Timer.NewTicker(interval, AmazingHub.Guarded and AmazingHub.Guarded(fn) or fn, iterations) -- Amazing Hub\n',
     'timers: Compat.NewTicker callbacks are guarded'),
    ('Modules/LootMaster.lua',
     '        hooksecurefunc("HandleModifiedItemClick", function(_, itemLocation)\n',
     '        (AmazingHub.OnShiftClick or function(_, f) hooksecurefunc("HandleModifiedItemClick", f) end)(AmazingHub, function(_, itemLocation) -- Amazing Hub: one shift-click hook\n',
     'shift-click: loot master'),
    ('UI/CraftFinder.lua',
     '        hooksecurefunc("HandleModifiedItemClick", function(link)\n            if not f:IsShown() or not IsShiftKeyDown() or not link then return end\n',
     '        (AmazingHub.OnShiftClick or function(_, f) hooksecurefunc("HandleModifiedItemClick", f) end)(AmazingHub, function(link) -- Amazing Hub: one shift-click hook\n            if not f:IsShown() or not IsShiftKeyDown() or type(link) ~= "string" then return end\n',
     'shift-click: craft finder, and only a link that is text'),
    ('UI/GuildBankPanel.lua',
     '        hooksecurefunc("HandleModifiedItemClick", function(link) if IsShiftKeyDown() then insert(link) end end)\n',
     '        (AmazingHub.OnShiftClick or function(_, f) hooksecurefunc("HandleModifiedItemClick", f) end)(AmazingHub, function(link) if IsShiftKeyDown() then insert(link) end end) -- Amazing Hub\n',
     'shift-click: guild bank'),
    ('Core/Commands.lua',
     '    elseif msg == "errors" then\n',
     '    elseif msg == "compat" or msg:match("^compat%s") then -- Amazing Hub: other addons (hub-extra/CompatGuard.lua)\n        if AmazingHub.CompatGuard then AmazingHub.CompatGuard.Command((msg:gsub("^compat%s*", ""))) end\n    elseif msg == "lab" or msg:match("^lab%s") then -- Amazing Hub: the compatibility lab, developer addon only (AmazingHubDev/Lab.lua)\n        if type(AmazingHubDevLab) == "table" then AmazingHubDevLab.Command((msg:gsub("^lab%s*", ""))) else AmazingHub:Print("The lab is part of the developer addon, which is not installed.") end\n    elseif msg == "errors" then\n',
     '/amazing compat and /amazing lab'),
    ('Core/Commands.lua',
     '"|cffFFD700/gos help|r"',
     '"|cffFFD700/amazing help|r"',
     'an unknown command points to /amazing help, not upstream /gos'),
    # /amazing compat has its way in from the interface: Settings > Data > Other addons (hub-extra/SettingsPlus.lua).
    ("tools/commands-in-ui.lua",
     "  ally        = { { \"UI/AlliancePanel.lua\", \"ALLY():Create(\" }, { \"UI/AlliancePanel.lua\", \"ALLY():RequestJoin(\" } },\n}\n",
     "  ally        = { { \"UI/AlliancePanel.lua\", \"ALLY():Create(\" }, { \"UI/AlliancePanel.lua\", \"ALLY():RequestJoin(\" } },\n"
     "  compat      = { { \"UI/SettingsPlus.lua\", \"AmazingHub.CompatGuard.Show()\" } },\n}\n",
     "test: /amazing compat is in Settings"),
    ("tools/commands-in-ui.lua",
     "  altlimit = \"an audit printed in chat, as GRM's /grm altlimit (issue #424)\",\n",
     "  altlimit = \"an audit printed in chat, as GRM's /grm altlimit (issue #424)\",\n"
     "  lab = \"developer addon only: the compatibility lab (AmazingHubDev/Lab.lua)\",\n",
     "test: /amazing lab is chat-only"),
    # Loot equity: plain words.
    ("UI/LootWindow.lua",
     "countText:SetText(string.format(L[\"%d members with loot/raid history\"], #rows))",
     "countText:SetText(string.format(\"%d members: items received compared with raid attendance\", #rows))",
     "Loot equity: what the table compares"),
    ("UI/LootWindow.lua", "L[\"dry\"]", "\"due loot\"", "Loot equity: 'dry' in plain words"),
    ("UI/LootWindow.lua", "L[\"well-fed\"]", "\"lots of loot\"", "Loot equity: 'well-fed' in plain words"),
    # UI scale: five buttons. The slider sat inside the window it scaled, so every step moved it under the mouse.
    # --- 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) ------------------------
    # Developer features: what acts for the player is hidden unless the AmazingHubDev addon is installed (the
    # admin's own install; tools/install.ps1 links addon/AmazingHubDev, the CurseForge pack never has it). It sets
    # the global AmazingHubDevFeatures = true before the hub loads (OptionalDeps); the patches read that global, so
    # upstream's own checks can switch it on too.
    ("Core/Config.lua",
     "AmazingHub.VERSION           = \"1.40.0\"",
     "-- Amazing Hub: true only with the AmazingHubDev addon (never in the CurseForge pack): group posts and\n"
     "-- auto-invite, reminder whispers, bulk rank changes, bank cleanup, warning whispers and chat alerts.\n"
     "AmazingHub.DEV = AmazingHubDevFeatures == true\n"
     f"AmazingHub.VERSION           = \"{HUB_VERSION}\"",
     "hub version; developer features flag"),
    ("Modules/AllianceLink.lua",
     "function Link:Initialize()\n",
     "function Link:Initialize()\n"
     "    do return end -- Amazing Hub: no alliance: never joins its channel, never copies guild chat (HUB_AUDIT 10.2 A1)\n",
     "alliance link never starts"),
    ("Core/Compat.lua",
     "function Compat.SendWhisper(text, target)\n",
     "function Compat.SendWhisper(text, target)\n"
     "    if not Compat.AllowedOutbound(\"WHISPER\", target) then return false end -- Amazing Hub: guild members only\n",
     "whispers only to guild members"),
    ("Core/Compat.lua",
     "function Compat.SendChannelMessage(text, index)\n",
     "function Compat.SendChannelMessage(text, index)\n"
     "    do return false end -- Amazing Hub: never into a channel\n",
     "never a line into a channel"),
    ("Core/Compat.lua",
     "function Compat.JoinPrivateChannel(name, password)\n",
     "function Compat.JoinPrivateChannel(name, password)\n"
     "    do return false end -- Amazing Hub: never joins a channel\n",
     "never join a private channel"),
    ("Modules/CommSystem.lua",
     "CommSystem.LEGACY_ALT_MAX = \"1.38.0\"",
     "CommSystem.LEGACY_ALT_MAX = \"0.6.99\" -- Amazing Hub: our last version before AltSync (pack 0.7.0 has it)",
     "alt links: our own versions decide who is legacy"),
    ("tools/whisper-not-found.lua",
     "shipped verbatim from danielcosta42/maupanet",
     "shipped verbatim from the upstream project",
     "test comment without the upstream author's name"),
    ("UI/SettingsPanel.lua",
     "    if AmazingHub.GuildMap then\n"
     "        F:Check(L[\"Show guildmates in your zone on the minimap\"]",
     "    if false and AmazingHub.GuildMap then -- Amazing Hub: the hub's map is off, so are its minimap dots\n"
     "        F:Check(L[\"Show guildmates in your zone on the minimap\"]",
     "no minimap-dots switch for the switched-off hub map"),
    ("UI/SettingsPanel.lua",
     "setCt(\"altShort\"),\n"
     "        { indent = 2 * SUB_INDENT, enabled = function() return annotating() and ct().altTag ~= false end })\n",
     "setCt(\"altShort\"),\n"
     "        { indent = 2 * SUB_INDENT, enabled = function() return annotating() and ct().altTag ~= false end })\n"
     "    if AmazingHub.ChatTag then AmazingHub.ChatTag.BuildForm(F, SUB_INDENT, annotating) end -- Amazing Hub: own tag\n",
     "Settings: what others see in the brackets"),
    ("UI/SettingsPanel.lua",
     "    local scale = CreateFrame(\"Slider\", \"AmazingHubScaleSlider\", scaleRow, \"OptionsSliderTemplate\")\n"
     "    scale:SetMinMaxValues(0.8, 1.2)\n"
     "    scale:SetValueStep(0.05)\n"
     "    scale:SetObeyStepOnDrag(true)\n"
     "    -- The template's three texts, by the names it gives them.\n"
     "    local function say(suffix, text)\n"
     "        local fs = _G[(scale:GetName() or \"\") .. suffix]\n"
     "        if fs then fs:SetText(text) end\n"
     "    end\n"
     "    say(\"Low\", \"80%\")\n"
     "    say(\"High\", \"120%\")\n"
     "    scale:SetScript(\"OnValueChanged\", function(_, value)\n"
     "        value = math.floor(value * 20 + 0.5) / 20   -- snap to the 0.05 step\n"
     "        AmazingHub:SetSetting(\"uiScale\", value)\n"
     "        say(\"Text\", string.format(\"%d%%\", value * 100))\n"
     "        UI:ApplyScale()\n"
     "    end)\n"
     "    F:Sync(function()\n"
     "        local v = AmazingHub:GetSetting(\"uiScale\") or 1\n"
     "        scale:SetValue(v)\n"
     "        say(\"Text\", string.format(\"%d%%\", v * 100))\n"
     "    end)\n"
     "    F:Row(scaleRow, { wide = true, place = function(_, w)\n"
     "        local lw = labelColumn(w)\n"
     "        scale:ClearAllPoints()\n"
     "        scale:SetPoint(\"LEFT\", scaleRow, \"LEFT\", lw + 8, 2)\n"
     "        scale:SetWidth(math.max(100, math.min(200, w - lw - 8 - 40)))\n"
     "        return 34\n"
     "    end })\n",
     "    -- Amazing Hub: buttons 60%-140% instead of the slider (the slider moved with the window it scaled)\n"
     "    local scaleBtns = {}\n"
     "    for i, v in ipairs({ 0.6, 0.7, 0.8, 0.9, 1.0, 1.1, 1.2, 1.3, 1.4 }) do\n"
     "        local b = UI:CreateButton(scaleRow, \"\", 44, 20)\n"
     "        b:SetScript(\"OnClick\", function()\n"
     "            AmazingHub:SetSetting(\"uiScale\", v)\n"
     "            UI:ApplyScale()\n"
     "            F:Refresh()\n"
     "        end)\n"
     "        scaleBtns[i] = { b = b, v = v }\n"
     "    end\n"
     "    F:Sync(function()\n"
     "        local cur = AmazingHub:GetSetting(\"uiScale\") or 1\n"
     "        for _, e in ipairs(scaleBtns) do\n"
     "            local pct = string.format(\"%d%%\", e.v * 100 + 0.5)\n"
     "            e.b.label:SetText(math.abs(cur - e.v) < 0.01 and (\"|cffFFD700\" .. pct .. \"|r\") or pct)\n"
     "        end\n"
     "    end)\n"
     "    F:Row(scaleRow, { wide = true, place = function(_, w)\n"
     "        local lw = labelColumn(w)\n"
     "        local per = math.max(1, math.floor((w - lw - 8) / 48))   -- a narrow page wraps to a second line\n"
     "        for i, e in ipairs(scaleBtns) do\n"
     "            local col, line = (i - 1) % per, math.floor((i - 1) / per)\n"
     "            e.b:ClearAllPoints()\n"
     "            e.b:SetPoint(\"TOPLEFT\", scaleRow, \"TOPLEFT\", lw + 8 + col * 48, -7 - line * 24)\n"
     "        end\n"
     "        return 34 + math.floor((#scaleBtns - 1) / per) * 24\n"
     "    end })\n",
     "UI scale: buttons 60%-140% instead of the slider"),
    ("UI/FeaturePanels.lua",
     "    f.syncBtn = syncBtn\n",
     "    f.syncBtn = syncBtn\n"
     "    if AmazingHub.WishImport then -- Amazing Hub: paste the line from the bot's /wish export\n"
     "        local importBtn = UI:CreateButton(f, \"Import from Discord\", 130, 22)\n"
     "        importBtn:SetPoint(\"TOPRIGHT\", f, \"TOPRIGHT\", -130, -9) -- title bar, left of the item counter\n"
     "        importBtn:SetScript(\"OnClick\", function() AmazingHub.WishImport.ShowPopup() end)\n"
     "    end\n",
     "wishlist window: Import from Discord"),
    ("UI/PointsPanel.lua",
     "            fs:SetShown(at.shown)\n"
     "        end\n"
     "\n"
     "        local list\n"
     "        if account then\n",
     "            fs:SetShown(at.shown)\n"
     "        end\n"
     "        if AmazingHub.TableSort and not account then -- Amazing Hub: click a heading to sort (UI/TableSort.lua)\n"
     "            AmazingHub.TableSort.Headers(\"dkp\", { { heads.name, \"name\", TITLES.name },\n"
     "                { heads.cur, \"current\", TITLES.cur, true }, { heads.earned, \"earned\", TITLES.earned, true },\n"
     "                { heads.spent, \"spent\", TITLES.spent, true } }, refresh)\n"
     "        end\n"
     "\n"
     "        local list\n"
     "        if account then\n",
     "DKP standings headings are sort buttons"),
    ("UI/PointsPanel.lua",
     "            list = inScope(P.GetStandings, P)\n",
     "            list = inScope(P.GetStandings, P)\n"
     "            if AmazingHub.TableSort then -- Amazing Hub: the chosen column and direction\n"
     "                AmazingHub.TableSort.Apply(\"dkp\", list, AmazingHub.TableSort.POINTS)\n"
     "            end\n",
     "DKP standings sorted by the chosen column"),
    ("UI/ProfessionsPanel.lua",
     "            local at, n\n"
     "            if UI.WithDetail then\n",
     "            local TS = AmazingHub.TableSort -- Amazing Hub: the chosen column, before the detail row goes in\n"
     "            if TS then TS.Apply(\"prof-recipes\", out, TS.PROFESSIONS.recipes) end\n"
     "            local at, n\n"
     "            if UI.WithDetail then\n",
     "Professions recipes sorted by the chosen column"),
    ("UI/ProfessionsPanel.lua",
     "            state.results = state.line and D.MemberRows(state.line) or {}\n"
     "            state.detailAt, state.detailRows = nil, nil\n",
     "            state.results = state.line and D.MemberRows(state.line) or {}\n"
     "            state.detailAt, state.detailRows = nil, nil\n"
     "            local TS = AmazingHub.TableSort -- Amazing Hub: the chosen column and direction\n"
     "            if TS then TS.Apply(\"prof-crafters\", state.results, TS.PROFESSIONS.crafters) end\n",
     "Professions crafters sorted by the chosen column"),
    ("UI/ManagementPanel.lua",
     "        row.downBtn:SetShown(canDemote)\n"
     "        row.upBtn:SetShown(canPromote)\n",
     "        -- Amazing Hub: only below your own rank\n"
     "        row.downBtn:SetShown(canDemote and AmazingHub.GuildManager:MayDemote(m.rankIndex))\n"
     "        row.upBtn:SetShown(canPromote and AmazingHub.GuildManager:MayPromote(m.rankIndex))\n",
     "Ranks: arrows only where allowed"),
    ("Modules/LFGBoard.lua",
     "LFGBoard.DEFAULTS = { notify = true, postToGuild = true, lastRole = \"ANY\", lastNote = \"\",\n",
     "LFGBoard.DEFAULTS = { notify = true, postToGuild = false, lastRole = \"ANY\", lastNote = \"\", -- Amazing Hub: off\n",
     "group lines in guild chat start off"),
    ("Modules/LFGBoard.lua",
     "                      autoInvite = true, toast = true, filterCat = \"all\", filterLevel = false }\n",
     "                      autoInvite = false, toast = true, filterCat = \"all\", filterLevel = false } -- Amazing Hub\n"
     "-- Amazing Hub: posting in guild chat and inviting whoever whispers only with the developer addon (decision 7)\n"
     "local DEV_PREFS = { postToGuild = true, autoInvite = true }\n",
     "auto-invite starts off; developer-only prefs"),
    ("Modules/LFGBoard.lua",
     "function LFGBoard:Pref(key)\n",
     "function LFGBoard:Pref(key)\n"
     "    if DEV_PREFS[key] and not AmazingHubDevFeatures then return false end\n",
     "group prefs: guild posts and auto-invite read off without the developer addon"),
    ("Modules/LFGBoard.lua",
     "function LFGBoard:_SayInGuild(role, note, acts, line)\n",
     "function LFGBoard:_SayInGuild(role, note, acts, line)\n"
     "    if not AmazingHubDevFeatures then return false end -- Amazing Hub: no group lines in guild chat (decision 7)\n",
     "no group lines in guild chat"),
    ("Modules/Groups.lua",
     "local function pref(key)\n",
     "local function pref(key)\n"
     "    if (key == \"autoInvite\" or key == \"postToGuild\") and not AmazingHubDevFeatures then return false end -- Amazing Hub\n",
     "groups: no auto-invite without the developer addon"),
    ("UI/GroupsPanel.lua",
     "    auto.checkbox.onChanged = function(_, checked) B:SetPref(\"autoInvite\", checked and true or false) end\n"
     "    y = y - 26\n",
     "    auto.checkbox.onChanged = function(_, checked) B:SetPref(\"autoInvite\", checked and true or false) end\n"
     "    y = y - 26\n"
     "    if not AmazingHubDevFeatures then -- Amazing Hub: neither option in the CurseForge pack (decision 7)\n"
     "        chat:Hide()\n"
     "        auto:Hide()\n"
     "        y = y + 52\n"
     "    end\n",
     "groups: guild-post and auto-invite switches hidden"),
    ("UI/ManagementPanel.lua",
     "    { key = \"alertrules\", label = L[\"Alert rules\"] },\n"
     "}\n",
     "    { key = \"alertrules\", label = L[\"Alert rules\"] },\n"
     "}\n"
     "-- Amazing Hub: officer tools that act for the player only with the developer addon (decision 7)\n"
     "if not AmazingHubDevFeatures then\n"
     "    local DEV_ONLY = { bulk = true, remind = true, alerts = true, alertrules = true }\n"
     "    for i = #SUBTABS, 1, -1 do\n"
     "        if DEV_ONLY[SUBTABS[i].key] then table.remove(SUBTABS, i) end\n"
     "    end\n"
     "end\n",
     "Leadership: bulk actions, reminders and chat alerts only for developers"),
    ("Modules/AddonReminder.lua",
     "function Reminder:Remind(key)\n",
     "function Reminder:Remind(key)\n"
     "    if not AmazingHubDevFeatures then return false, \"officer\" end -- Amazing Hub: no reminder whispers (decision 7)\n",
     "no addon reminder whispers"),
    ("Core/Commands.lua",
     "        if AmazingHub.BulkActions then\n"
     "            AmazingHub.BulkActions:Command(",
     "        if AmazingHub.BulkActions and AmazingHubDevFeatures then -- Amazing Hub: developers only\n"
     "            AmazingHub.BulkActions:Command(",
     "/amazing bulk only for developers"),
    ("Core/Commands.lua",
     "        if AmazingHub.BulkActions then\n"
     "            AmazingHub.BulkActions:CommandGroup(",
     "        if AmazingHub.BulkActions and AmazingHubDevFeatures then -- Amazing Hub: developers only\n"
     "            AmazingHub.BulkActions:CommandGroup(",
     "/amazing altgroup only for developers"),
    ("UI/MemberDetail.lua",
     "        if AmazingHub:IsOfficer() and AmazingHub.BulkActions and #linkedKeys > 1 then\n",
     "        if AmazingHub:IsOfficer() and AmazingHub.BulkActions and AmazingHubDevFeatures and #linkedKeys > 1 then -- Amazing Hub\n",
     "member window: alt group promote/demote only for developers"),
    ("Modules/GuildBankCleanup.lua",
     "AmazingHub.GuildBankCleanup = Cleanup\n",
     "if AmazingHubDevFeatures then AmazingHub.GuildBankCleanup = Cleanup end -- Amazing Hub: bank cleanup for developers only\n",
     "bank cleanup only for developers"),
    ("Modules/Discipline.lua",
     "    if opts.silent then return w, \"silent\" end\n",
     "    if opts.silent or not AmazingHubDevFeatures then return w, \"silent\" end -- Amazing Hub: recorded, never whispered\n",
     "warnings are recorded, not whispered"),
    ("UI/WarnDialog.lua",
     "    local silent = UI:CreateCheckbox(f, L[\"Only record it, without a whisper\"])\n"
     "    silent:SetPoint(\"TOPLEFT\", 14, -228)\n",
     "    local silent = UI:CreateCheckbox(f, L[\"Only record it, without a whisper\"])\n"
     "    silent:SetPoint(\"TOPLEFT\", 14, -228)\n"
     "    if not AmazingHubDevFeatures then -- Amazing Hub: a warning is recorded only (decision 7)\n"
     "        silent:Hide()\n"
     "        msgLabel:SetText(\"The text, kept with the warning (this pack never whispers it)\")\n"
     "    end\n",
     "warn window: no whisper option"),
    ("Modules/ModAlerts.lua",
     "AmazingHub.ModAlerts = ModAlerts\n",
     "if AmazingHubDevFeatures then AmazingHub.ModAlerts = ModAlerts end -- Amazing Hub: chat alerts for developers only\n",
     "ModAlerts: chat alerts only for developers"),
    ("Modules/ModFlood.lua",
     "AmazingHub.ModFlood = ModFlood\n",
     "if AmazingHubDevFeatures then AmazingHub.ModFlood = ModFlood end -- Amazing Hub: chat alerts for developers only\n",
     "ModFlood: chat alerts only for developers"),
    ("Modules/Newcomer.lua",
     "AmazingHub.Newcomer = Newcomer\n",
     "if AmazingHubDevFeatures then AmazingHub.Newcomer = Newcomer end -- Amazing Hub: chat alerts for developers only\n",
     "Newcomer: chat alerts only for developers"),
    ("Modules/RecruitmentSystem.lua",
     "    welcomeEnabled = true,\n",
     "    welcomeEnabled = false, -- Amazing Hub: no welcome lines in guild chat, even with recruitment on\n",
     "welcome lines start off"),
    ("Core/Core.lua",
     "    if not AmazingHubDB[dbKey] then\n"
     "        AmazingHubDB[dbKey] = {}\n"
     "    end\n",
     "    -- Amazing Hub: data the 0.6 hub saved under \"<guild>-\" (no realm) is copied over once (UI/PackMigrate.lua)\n"
     "    if guilded and AmazingHub.PackMigrate then\n"
     "        AmazingHub:SafeCall(AmazingHub.PackMigrate.MergeRealmless, AmazingHub.PackMigrate, dbKey, realmName)\n"
     "    end\n"
     "    if not AmazingHubDB[dbKey] then\n"
     "        AmazingHubDB[dbKey] = {}\n"
     "    end\n",
     "saved data without the realm is copied to the realm's key"),
    ("UI/RosterFrame.lua",
     "            -- Online always first\n"
     "            if a.isOnline ~= b.isOnline then\n",
     "            -- Amazing Hub: online first only by Last seen, or everywhere with the setting (H4, UI/SettingsPlus.lua)\n"
     "            if (sortBy == \"lastSeen\" or AmazingHub:GetSetting(\"rosterOnlineFirst\") == true)\n"
     "                and a.isOnline ~= b.isOnline then\n",
     "roster: a column sort mixes online and offline members"),
    ("UI/SettingsPanel.lua",
     "L[\"Short tag: [M] on a main, [Main] on an alt\"]",
     "\"Short tag: [M] on a main, the main's name on an alt\"",
     "settings: the short tag's label says what [Main] stands for (U3)"),
    # Whisper buttons open "/w <name> " in the chat box: a Forever surname needs the hyphen there, or the box
    # whispers the first name with the surname as text (U3b, 2026-11-25).
    ("Core/Utils.lua",
     "function AmazingHub:WhisperTarget(name)\n"
     "    if self.Client.has.surnames then return (name:gsub(\" \", \"-\")) end\n"
     "    return name\n"
     "end\n",
     "function AmazingHub:WhisperTarget(name)\n"
     "    if self.Client.has.surnames then return (name:gsub(\" \", \"-\")) end\n"
     "    return name\n"
     "end\n\n"
     "-- Amazing Hub: the chat box opened on a whisper to `name`, `text` typed in; the player sends it.\n"
     "function AmazingHub:OpenWhisper(name, text)\n"
     "    if type(name) ~= \"string\" or name == \"\" or not ChatFrame_OpenChat then return false end\n"
     "    -- A member key may carry a realm (\"First Surname-Realm\": craft orders, U3c). Forever names never hold a\n"
     "    -- hyphen (LocalMemberKey), and the server finds a guild member by name alone there.\n"
     "    if self.Client.has.surnames then name = name:match(\"^([^-]+)\") or name end\n"
     "    ChatFrame_OpenChat(\"/w \" .. self:WhisperTarget(name) .. \" \" .. (text or \"\"))\n"
     "    return true\n"
     "end\n",
     "OpenWhisper: the chat box on a whisper, surname-safe"),
    ("UI/CraftOrdersPanel.lua",
     "    if ChatFrame_OpenChat then ChatFrame_OpenChat(\"/w \" .. nameOf(key) .. \" \") end\n",
     "    AmazingHub:OpenWhisper(nameOf(key)) -- Amazing Hub: surname-safe\n",
     "craft orders: Whisper button with a surname"),
    ("UI/CraftFinder.lua",
     "            ChatFrame_OpenChat(\"/w \" .. name .. \" \" .. string.format(L[\"Can you craft %s?\"], subject))\n",
     "            AmazingHub:OpenWhisper(name, string.format(L[\"Can you craft %s?\"], subject)) -- Amazing Hub: surname-safe\n",
     "craft finder: whisper with a surname"),
    ("UI/RecipesPanel.lua",
     "                            ChatFrame_OpenChat(\"/w \" .. firstOnlineCrafter .. \" \" .. string.format(L[\"Can you craft %s?\"], itemLink))\n",
     "                            AmazingHub:OpenWhisper(firstOnlineCrafter, string.format(L[\"Can you craft %s?\"], itemLink))\n",
     "recipes: whisper with a surname (item link)"),
    ("UI/RecipesPanel.lua",
     "                            ChatFrame_OpenChat(\"/w \" .. firstOnlineCrafter .. \" \" .. string.format(L[\"Can you craft %s?\"], entry.name or L[\"this item\"]))\n",
     "                            AmazingHub:OpenWhisper(firstOnlineCrafter, string.format(L[\"Can you craft %s?\"], entry.name or L[\"this item\"]))\n",
     "recipes: whisper with a surname (item name)"),
    ("tools/probe.lua",
     "check(#Probe.EVENTS == 66, \"the probe checks the 66 events the addon registers\")",
     "check(#Probe.EVENTS == 71, \"the probe checks the 71 events the addon registers\")",
     "probe test: five events more (Amazing Hub)"),
    ("Core/Probe.lua",
     "    \"MERCHANT_CLOSED\", \"MERCHANT_SHOW\",   -- the guild bank cleanup sells at a vendor (#380)\n",
     "    \"MERCHANT_CLOSED\", \"MERCHANT_SHOW\",   -- the guild bank cleanup sells at a vendor (#380)\n"
     "    \"GLOBAL_MOUSE_DOWN\", \"GLOBAL_MOUSE_UP\",   -- Amazing Hub: clicks (UI/PackTweaks.lua, Windows.lua, Links.lua)\n"
     "    \"LOOT_READY\", \"TRAINER_SHOW\", \"TRAINER_UPDATE\",   -- Amazing Hub: the item database (DropSeen.lua, TrainerSeen.lua)\n",
     "probe: the events our own files register"),
    # --- 9. Round H answers (2026-11-26) ------------------------------------------------------------------------
    ("UI/RosterFrame.lua",
     "    local TOOLBAR_PAD, TOOLBAR_GAP = 12, 10\n",
     "    -- Amazing Hub: Reset, back to the whole list in its default order: no rank, no class, no search, the\n"
     "    -- default sort (H35). Always there; with nothing to reset a click changes nothing.\n"
     "    local resetBtn = UI:CreateButton(statsBar, \"Reset\", 64, 22)\n"
     "    local function filtered()\n"
     "        local s = AmazingHub.db.settings\n"
     "        return (host.segment or \"all\") ~= \"all\" or host.classFilter ~= nil or (host.searchFilter or \"\") ~= \"\"\n"
     "            or (s.sortBy ~= nil and (s.sortBy ~= \"level\" or s.sortAsc == true))\n"
     "    end\n"
     "    resetBtn:SetScript(\"OnClick\", function()\n"
     "        if not filtered() then return end\n"
     "        local s = AmazingHub.db.settings\n"
     "        s.sortBy, s.sortAsc = nil, nil\n"
     "        host.classFilter, host.segment = nil, \"all\"\n"
     "        if host.UpdateRailActive then host:UpdateRailActive() end\n"
     "        if searchBox:GetText() ~= \"\" then searchBox:SetText(\"\") end\n"
     "        searchBox:ClearFocus()\n"
     "        host:RefreshRoster()\n"
     "    end)\n"
     "    host.resetButton = resetBtn\n"
     "    local TOOLBAR_PAD, TOOLBAR_GAP = 12, 10\n",
     "roster: a Reset button for rank, class, search and sort"),
    ("UI/RosterFrame.lua",
     "        { key = \"analytics\", frame = analyticsBtn, priority = 50 },\n",
     "        { key = \"analytics\", frame = analyticsBtn, priority = 50 },\n"
     "        { key = \"reset\",     frame = resetBtn,     priority = 95 }, -- Amazing Hub\n",
     "roster: Reset between Analytics and the search box"),
    ("UI/RosterFrame.lua",
     "            if not item.invite or AmazingHub.Compat.AddonMayInvite() then\n",
     "            if (not item.invite or AmazingHub.Compat.AddonMayInvite()) and (not item.active or item.active()) then\n",
     "roster: a toolbar item may be there only while it applies (Reset)"),
    ("Core/Commands.lua",
     "    elseif msg == \"search\" or msg:match(\"^find\") then\n"
     "        if AmazingHub.Search then\n"
     "            local q = strtrim((msg:gsub(\"^find%s*\", \"\")))\n",
     "    elseif msg == \"search\" or msg:match(\"^search%s\") or msg:match(\"^find\") then -- Amazing Hub: /amazing search text\n"
     "        if AmazingHub.Search then\n"
     "            local q = strtrim((msg:gsub(\"^find%s*\", \"\"):gsub(\"^search%s+\", \"\")))\n",
     "/amazing search <text> searches (only /amazing find <text> did)"),
    ("UI/ProfessionsPanel.lua",
     "            if IsShiftKeyDown() and e.out and e.out > 0 and HandleModifiedItemClick then\n"
     "                local _, link = AmazingHub.Compat.GetItemInfo(e.out)\n"
     "                if link then HandleModifiedItemClick(link) end\n"
     "                return\n"
     "            end\n",
     "            if IsShiftKeyDown() and HandleModifiedItemClick then\n"
     "                -- Amazing Hub: the item it makes; a recipe that makes none (an enchant) links itself (H32)\n"
     "                local link = e.out and e.out > 0 and select(2, AmazingHub.Compat.GetItemInfo(e.out)) or nil\n"
     "                if not link and AmazingHub.PackLinks then link = AmazingHub.PackLinks.RecipeLink(e.id) end\n"
     "                if link then HandleModifiedItemClick(link) end\n"
     "                return\n"
     "            end\n",
     "crafts: Shift-click links the item, an enchant its recipe"),
    ("UI/ProfessionsPanel.lua",
     "        detail:SetRecipe({ id = e.id, recipeId = e.id, item = (e.out and e.out > 0) and e.out or nil, crafters = list2,\n",
     "        detail:SetRecipe({ id = e.id, recipeId = e.id, item = (e.out and e.out > 0) and e.out or nil, crafters = list2,\n"
     "                           recipeItem = (e.recipeItem and e.recipeItem > 0) and e.recipeItem or nil, -- Amazing Hub\n",
     "crafts: the opened recipe knows what teaches it (UI/Materials.lua)"),
    ("Core/Compat.lua",
     "function Compat.TooltipUnit(tooltip)\n",
     "-- Amazing Hub: a spell's chat link (a recipe is a spell), or nil. C_Spell.GetSpellLink is in Forever 1.60.1's\n"
     "-- SpellDocumentation; the global GetSpellLink is the older clients'.\n"
     "function Compat.SpellLink(spellID)\n"
     "    if type(spellID) ~= \"number\" then return nil end\n"
     "    local get = (C_Spell and C_Spell.GetSpellLink) or GetSpellLink\n"
     "    if not get then return nil end\n"
     "    local ok, link = pcall(get, spellID)\n"
     "    if ok and type(link) == \"string\" and link ~= \"\" then return link end\n"
     "    return nil\n"
     "end\n\n"
     "function Compat.TooltipUnit(tooltip)\n",
     "Compat.SpellLink: a recipe's link"),
    # --- 10. Raid organisation (docs/dev/organisation-instructions.md O2, docs/addon/ORG_AUDIT.md item 1) ---------
    ("UI/RosterFrame.lua",
     "    local SUBTABS = {\n"
     "        { key = \"sessions\",  label = L[\"Sessions\"],   panel = sessPanel,    officerOnly = false },\n",
     "    -- Amazing Hub: Raids > Organisation comes first (hub-extra/OrgPanel.lua)\n"
     "    local orgPanel = MakeSubPanel()\n"
     "    if AmazingHub.CreateOrgPanel then AmazingHub:SafeCall(AmazingHub.CreateOrgPanel, AmazingHub, orgPanel, mainFrame) end\n"
     "    local SUBTABS = {\n"
     "        { key = \"organisation\", label = \"Organisation\", panel = orgPanel, officerOnly = false },\n"
     "        { key = \"sessions\",  label = L[\"Sessions\"],   panel = sessPanel,    officerOnly = false },\n",
     "Raids: the Organisation sub-tab, first"),
    ("UI/RosterFrame.lua",
     "        { key = \"raidtools\", label = L[\"Raid Tools\"], panel = rtPanel,      officerOnly = false },\n"
     "    }\n",
     "        { key = \"raidtools\", label = L[\"Raid Tools\"], panel = rtPanel,      officerOnly = false },\n"
     "    }\n"
     "    -- Amazing Hub: sub-tabs the pack hides (hub-extra/Org.lua; their data stays)\n"
     "    local hide = (AmazingHub.RaidSubsHidden and AmazingHub.RaidSubsHidden()) or {}\n"
     "    for i = #SUBTABS, 1, -1 do\n"
     "        if hide[SUBTABS[i].key] then table.remove(SUBTABS, i) end\n"
     "    end\n",
     "Raids: hidden sub-tabs"),
    ("UI/RosterFrame.lua",
     "        activeSubTab = key\n"
     "        for _, t in ipairs(subTabBtns) do t:SetActive(t.key == key) end\n",
     "        local known = false -- Amazing Hub: an unknown or hidden key leaves the tab as it is\n"
     "        for _, st in ipairs(SUBTABS) do if st.key == key then known = true end end\n"
     "        if not known then return end\n"
     "        activeSubTab = key\n"
     "        for _, t in ipairs(subTabBtns) do t:SetActive(t.key == key) end\n",
     "Raids: an unknown sub-tab key changes nothing"),
    ("UI/RosterFrame.lua",
     "        if not activeSubTab then\n"
     "            SetSubTab(\"sessions\")\n"
     "        end\n"
     "    end)\n"
     "\n"
     "    SetSubTab(\"sessions\")\n",
     "        if not activeSubTab then\n"
     "            SetSubTab(\"organisation\") -- Amazing Hub\n"
     "        end\n"
     "    end)\n"
     "\n"
     "    SetSubTab(\"organisation\")\n",
     "Raids: Organisation is the default sub-tab"),
    ("UI/RosterFrame.lua",
     "        signup:SetShown(used + UI.GAP + signup:GetWidth() + UI.GAP <= w)\n",
     "        signup:SetShown(not hide.signup and used + UI.GAP + signup:GetWidth() + UI.GAP <= w) -- Amazing Hub\n",
     "Raids: the Core Sign-up button follows the hidden list"),
    # --- 11. One loot system (docs/dev/loot-instructions.md L1) -------------------------------------------------
    ("tools/loot-window.lua",
     "      if path ~= w[2] then\n",
     "      if path ~= w[2] and path ~= \"UI/LootPack.lua\" and path ~= \"UI/LootScreens.lua\" then   -- Amazing Hub: LootPack saves no setting; LootScreens draws the Rules tab in place of LootWindow\n",
     "loot window test: LootPack.lua reads wishlistOnlyMode as off and saves nothing"),
    # L2: what does not belong is hidden (docs/addon/LOOT_AUDIT.md section 1). Each asks AmazingHub.LootHidden
    # (hub-extra/LootPack.lua); without it the hub shows everything, as upstream.
    ("UI/LootWindow.lua",
     "        { key = \"history\",  label = L[\"History\"] },\n    }\n    local panels, tabs, built = {}, {}, {}\n",
     "        { key = \"history\",  label = L[\"History\"] },\n"
     "        { key = \"items\",    label = \"Items\", absent = not AmazingHub.BuildLootItems }, -- Amazing Hub\n    }\n"
     "    -- Amazing Hub: sub-tabs the pack hides, and its names for them (hub-extra/LootPack.lua)\n"
     "    for _, s in ipairs(SUBS) do\n"
     "        if AmazingHub.LootHidden and AmazingHub.LootHidden(\"sub:\" .. s.key) then s.absent = true end\n"
     "        local own = AmazingHub.LootSubLabel and AmazingHub.LootSubLabel(s.key)\n"
     "        if own then s.label = own end\n"
     "    end\n"
     "    local panels, tabs, built = {}, {}, {}\n",
     "Loot: hidden sub-tabs (Lists) and the pack's names"),
    # --- The item database (0.9.4, docs/dev/database-instructions.md) ------------------------------------------------
    ("UI/LootWindow.lua",
     "        history = buildHistory,\n    }\n",
     "        history = buildHistory,\n        items = function(p) AmazingHub:BuildLootItems(p) end, -- Amazing Hub (ItemCard.lua)\n    }\n",
     "Loot > Items"),
    ("UI/LootWindow.lua",
     "        -- My own personal item, still in my bags to trade: offered to the raid from here (retail, #185).\n",
     "        row:SetScript(\"OnMouseUp\", entry.itemLink and function() -- Amazing Hub: the item's card\n"
     "            local id = tonumber(entry.itemLink:match(\"item:(%d+)\"))\n"
     "            if id and AmazingHub.ItemCard then AmazingHub.ItemCard.Show(id) end\n"
     "        end or nil)\n"
     "        -- My own personal item, still in my bags to trade: offered to the raid from here (retail, #185).\n",
     "Loot > History: a click opens the item's card"),
    ("UI/GuildBankPanel.lua",
     "            elseif button == \"RightButton\" then panel.Prefill(\"requests\", it.id) end\n",
     "            elseif button == \"RightButton\" then panel.Prefill(\"requests\", it.id)\n"
     "            elseif AmazingHub.ItemCard then AmazingHub.ItemCard.Show(it.id) end -- Amazing Hub\n",
     "bank list: a click opens the item's card"),
    ("UI/ProfessionsPanel.lua",
     "                    row.t2:SetText(e.grey > 0 and string.format(",
     "                    row.t2:SetText(AmazingHub.RecipeSkill and AmazingHub.RecipeSkill.Cell(e) or e.grey > 0 and string.format( -- Amazing Hub: the skill to learn it\n                        ",
     "crafts: the skill to learn a recipe instead of yellow-grey"),
    ("UI/ProfessionsPanel.lua",
     "    recipes  = { name = L[\"RECIPE\"], skill = L[\"SKILL\"],",
     "    recipes  = { name = L[\"RECIPE\"], skill = \"LEARN\", --[[ Amazing Hub ]]",
     "crafts: the column says Learn"),
    ("UI/ProfessionsPanel.lua",
     "    if e.reqSkill and e.reqSkill > 0 then parts[#parts + 1]",
     "    if AmazingHub.RecipeSkill then AmazingHub.RecipeSkill.Meta(e, parts) -- Amazing Hub\n"
     "    elseif e.reqSkill and e.reqSkill > 0 then parts[#parts + 1]",
     "crafts: the opened recipe says Learn and the colours"),
    ("UI/LootWindow.lua",
     "    -- Whose rule: the guild's or a core's.\n",
     "    local lootHidden = AmazingHub.LootHidden or function() return false end -- Amazing Hub\n"
     "    if lootHidden(\"scope\") then scope = \"\"; content.__lootScope = \"\" end\n"
     "    if not lootHidden(\"scope\") then -- Amazing Hub: one rule, one pool\n"
     "    -- Whose rule: the guild's or a core's.\n",
     "Loot rule tab: no choice of core (start)"),
    ("UI/LootWindow.lua",
     "            y = paragraph(content, string.format(L[\"%s follow the guild.\"], table.concat(followers, \", \")), y, 0, 11, C.label)\n"
     "        end\n    end\n",
     "            y = paragraph(content, string.format(L[\"%s follow the guild.\"], table.concat(followers, \", \")), y, 0, 11, C.label)\n"
     "        end\n    end\n    end -- Amazing Hub\n",
     "Loot rule tab: no choice of core (end)"),
    ("UI/LootWindow.lua",
     "    elseif isOfficer then\n        y = drawModels(content, y, scope, redraw)\n",
     "    elseif isOfficer and not lootHidden(\"models\") then -- Amazing Hub: one model\n        y = drawModels(content, y, scope, redraw)\n",
     "Loot rule tab: no model picker"),
    ("UI/LootWindow.lua",
     "    local function check(key, text, on)\n        local cb = UI:CreateCheckbox(content, text, 14)\n",
     "    local function check(key, text, on)\n"
     "        if AmazingHub.LootHidden and AmazingHub.LootHidden(key) then return end -- Amazing Hub\n"
     "        local cb = UI:CreateCheckbox(content, text, 14)\n",
     "Loot rule tab: switches that do nothing in the guild's rule"),
    ("UI/LootWindow.lua",
     "        if LR then y = AmazingHub:BuildLootRuleEditor(content, y, scope ~= \"\" and scope or nil, redraw, col) end\n",
     "        if LR and not lootHidden(\"editor\") then y = AmazingHub:BuildLootRuleEditor(content, y, scope ~= \"\" and scope or nil, redraw, col) end -- Amazing Hub\n",
     "Loot rule tab: no rule editor"),
    ("UI/PointsPanel.lua",
     "    coreDD.isScope = true\n",
     "    coreDD.isScope = true\n"
     "    if AmazingHub.LootHidden and AmazingHub.LootHidden(\"core\") then coreLbl:Hide(); coreDD:Hide() end -- Amazing Hub: one pool\n",
     "Points: no choice of core"),
    ("UI/PointsPanel.lua",
     "        local syncBtn = UI:CreateButton(row2, L[\"Sync\"], 70, 20)\n",
     "        if AmazingHub.LootHidden and AmazingHub.LootHidden(\"decayPct\") then decayBtn:Hide(); decayBtn:SetWidth(1) end -- Amazing Hub: no decay\n"
     "        local syncBtn = UI:CreateButton(row2, L[\"Sync\"], 70, 20)\n",
     "Points: no Apply Decay"),
    ("UI/PointsPanel.lua",
     "        if AmazingHub:GetLootSystem(scope) ~= \"epgp\" then\n            lbl(L[\"Mode:\"], y)\n",
     "        if AmazingHub:GetLootSystem(scope) ~= \"epgp\" and not (AmazingHub.LootHidden and AmazingHub.LootHidden(\"mode\")) then\n            lbl(L[\"Mode:\"], y)\n",
     "Points: no mode switch"),
    ("UI/PointsPanel.lua",
     "            if not ((f.epgp and not epgp) or (f.dkp and epgp)) then\n                lbl(f.label, y)\n",
     "            if not ((f.epgp and not epgp) or (f.dkp and epgp)) and not (AmazingHub.LootHidden and AmazingHub.LootHidden(f.key)) then\n                lbl(f.label, y)\n",
     "Points: fields that do nothing in the guild's rule"),
    ("UI/PointsPanel.lua",
     "        settingsBtn:ClearAllPoints()\n",
     "        settingsBtn:ClearAllPoints()\n"
     "        local altsBtn = AmazingHub.LootAltsButton and AmazingHub.LootAltsButton(row2) -- Amazing Hub: points per player\n",
     "Points: the Alts button (hub-extra/LootAlts.lua)"),
    ("UI/PointsPanel.lua",
     "            local h2 = UI:FlowBar(row2, { raidBtn, decayBtn, syncBtn, settingsBtn }, { gap = 6, rowGap = 4, rowH = 20 })\n",
     "            if altsBtn then altsBtn.packUpdate() end -- Amazing Hub\n"
     "            local h2 = UI:FlowBar(row2, altsBtn and { raidBtn, decayBtn, syncBtn, altsBtn, settingsBtn } or { raidBtn, decayBtn, syncBtn, settingsBtn }, { gap = 6, rowGap = 4, rowH = 20 })\n",
     "Points: the Alts button in the officers' row"),
    ("UI/PointsPanel.lua",
     "            row.cells.rank:SetTextColor(C.label.r, C.label.g, C.label.b)\n",
     "            row.cells.rank:SetTextColor(C.label.r, C.label.g, C.label.b)\n"
     "            if AmazingHub.LootPointsRow then AmazingHub.LootPointsRow(row, s) end -- Amazing Hub: points per player\n",
     "Points: a player's other characters"),
    ("UI/PointsPanel.lua",
     "        -- A switch at the content's edge, its box flush with the labels above it (#371).\n        local function switch(key, text)\n",
     "        if AmazingHub.LootPackFields then y = AmazingHub.LootPackFields(content, y, x) end -- Amazing Hub\n"
     "        -- A switch at the content's edge, its box flush with the labels above it (#371).\n        local function switch(key, text)\n",
     "Points: the pack's own numbers (hub-extra/LootScreens.lua)"),
    ("UI/PointsPanel.lua",
     "        lbl(L[\"Decay rounding:\"], y)\n",
     "        if not (AmazingHub.LootHidden and AmazingHub.LootHidden(\"decayRound\")) then -- Amazing Hub\n"
     "        lbl(L[\"Decay rounding:\"], y)\n",
     "Points: no decay rounding (start)"),
    ("UI/PointsPanel.lua",
     "        roundDD.onSelect = function(_, v) P:SetConfigKey(\"decayRound\", v, scope) end\n        y = y + 30\n",
     "        roundDD.onSelect = function(_, v) P:SetConfigKey(\"decayRound\", v, scope) end\n        y = y + 30\n        end -- Amazing Hub\n",
     "Points: no decay rounding (end)"),
    ("Modules/LootMaster.lua",
     "        if not (col.key == \"plus\" and #counters == 0) then spec[#spec + 1] = col end\n",
     "        if not (col.key == \"plus\" and #counters == 0)\n"
     "            and not (col.key == \"att\" and AmazingHub.LootHidden and AmazingHub.LootHidden(\"att\")) then spec[#spec + 1] = col end -- Amazing Hub\n",
     "Loot table: attendance only while a minimum is set"),
    ("Modules/LootMaster.lua",
     "string.format(\"%s \\226\\134\\146 %s\", AmazingHub.Compat.GetItemInfo(a.link)",
     "string.format(\"%s: %s\", AmazingHub.Compat.GetItemInfo(a.link)",
     "Loot table: no arrow, the game's font has none"),
    ("tools/loot-window.lua",
     "Crown of the Abyssal Wind \\226\\134\\146 ","Crown of the Abyssal Wind: ",
     "its check of that line"),
    ("UI/LootWindow.lua",
     "    exportBtn:SetPoint(\"LEFT\", eqBtn, \"RIGHT\", 6, 0)\n",
     "    exportBtn:SetPoint(\"LEFT\", eqBtn, \"RIGHT\", 6, 0)\n"
     "    if AmazingHub.LootHidden and AmazingHub.LootHidden(\"equity\") then -- Amazing Hub: the history alone\n"
     "        histBtn:Hide()\n"
     "        eqBtn:Hide()\n"
     "        exportBtn:ClearAllPoints()\n"
     "        exportBtn:SetPoint(\"TOPLEFT\", 0, 0)\n"
     "    end\n",
     "Loot > History: no Equity page"),
    ("UI/PointsPanel.lua",
     "        nameBox:SetPoint(\"LEFT\", 0, 0)\n",
     "        nameBox:SetPoint(\"LEFT\", 0, 0)\n"
     "        if AmazingHub.PackNameBox then AmazingHub.PackNameBox(nameBox) end -- Amazing Hub: names to pick\n",
     "Points: the Who box lists names"),
    ("UI/PointsPanel.lua",
     "            elseif why == \"amount\" then\n",
     "            elseif why == \"unknown\" then -- Amazing Hub\n"
     "                status:SetText(\"|cffFF4444No such player in the raid or the guild: pick a name from the list.|r\")\n"
     "            elseif why == \"amount\" then\n",
     "Points: an unknown name is refused"),
    ("Modules/LootMaster.lua",
     "    if #chips == 0 then chips[1] = L[\"Not on your lists\"] end\n",
     "    if #chips == 0 and not (AmazingHub.LootHidden and AmazingHub.LootHidden(\"lists\")) then chips[1] = L[\"Not on your lists\"] end -- Amazing Hub\n",
     "Raider's popup: no lists chip"),
    # --- 12. Craft orders, simpler (admin, 2026-12-04): no materials-delivered step, no trade, a plain note on who
    # brings the materials; "Ask them" on a craft that makes no item (an enchant) whispers the crafter.
    ("UI/CraftOrdersPanel.lua",
     "    local t = (o.mode == \"own\" and L[\"Crafter's materials\"]) or (mine and L[\"Your materials\"]) or L[\"Their materials\"]\n",
     "    -- Amazing Hub: who brings the materials, in words\n"
     "    local t = (o.mode == \"own\" and \"Materials: the crafter's own\") or (mine and \"Materials: you bring them\")\n"
     "        or (\"Materials: \" .. nameOf(o.who) .. \" brings them\")\n",
     "craft orders: who brings the materials, in words"),
    ("UI/CraftOrdersPanel.lua",
     "        if st == \"accepted\" and o.mode == \"mats\" then\n"
     "            return { L[\"Trade\"], function() trade(o.cr) end }, { L[\"Cancel\"], act(\"cancel\") }\n"
     "        end\n",
     "",
     "craft orders: no trade step for the one who ordered"),
    ("UI/CraftOrdersPanel.lua",
     "        if o.cr == me and st == \"accepted\" and o.mode == \"mats\" then\n"
     "            return { L[\"Whisper\"], function() whisper(o.who) end }, { L[\"Give back\"], act(\"release\") }\n"
     "        end\n"
     "        if o.cr == me and (st == \"accepted\" or st == \"mats\") then\n"
     "            return { L[\"Trade\"], function() trade(o.who) end }, { L[\"Done\"], act(\"done\") }\n"
     "        end\n",
     "        if o.cr == me and (st == \"accepted\" or st == \"mats\") then -- Amazing Hub: no materials step, no trade\n"
     "            return { L[\"Done\"], act(\"done\") }, { L[\"Whisper\"], function() whisper(o.who) end }\n"
     "        end\n",
     "craft orders: the crafter marks it done, no materials step"),
    ("UI/CraftOrdersPanel.lua",
     "    local hint = UI:CreateText(q, L[\"trade and mail in one click\"], 10, C.label.r, C.label.g, C.label.b)\n",
     "    local hint = UI:CreateText(q, \"\", 10, C.label.r, C.label.g, C.label.b) -- Amazing Hub: no trade and mail bars\n",
     "craft orders: no trade and mail hint"),
    ("UI/CraftOrdersPanel.lua",
     "                slot.ask:SetScript(\"OnClick\", function() self.toKey = key; self:Paint() end)\n",
     "                slot.ask:SetScript(\"OnClick\", function()\n"
     "                    if r.item then self.toKey = key; self:Paint(); return end\n"
     "                    -- Amazing Hub: a craft that makes no item (an enchant) cannot be ordered: ask by whisper\n"
     "                    local what = (AmazingHub.Compat.SpellLink and r.recipeId and AmazingHub.Compat.SpellLink(r.recipeId))\n"
     "                        or r.name or L[\"this item\"]\n"
     "                    AmazingHub:OpenWhisper(nameOf(key), string.format(L[\"Can you craft %s?\"], what))\n"
     "                end)\n",
     "craft orders: Ask them whispers for an enchant"),
    ("UI/CraftOrdersPanel.lua",
     "function AmazingHub:RefreshCraftOrderBars()\n"
     "    AmazingHub:SafeCall(paintTradeBar)\n"
     "    AmazingHub:SafeCall(paintMailBar)\n",
     "function AmazingHub:RefreshCraftOrderBars()\n"
     "    if AmazingHub.PackNoOrderBars then return end -- Amazing Hub: no bars on the trade and mail windows\n"
     "    AmazingHub:SafeCall(paintTradeBar)\n"
     "    AmazingHub:SafeCall(paintMailBar)\n",
     "craft orders: no trade and mail bars"),
    # --- 13. Roster without the left rail; rank a default column; role icons in chat (admin, 2026-12-04) --------
    ("UI/RosterFrame.lua",
     "local RAIL_WIDTH = 156          -- left filter/segment rail (roster dashboard)\n",
     "local RAIL_WIDTH = 0            -- Amazing Hub: no left rail; rank and class are columns\n"
     "local RAIL_DRAWN = 156          -- the rail is still built, hidden, at its own width\n",
     "roster: no left rail"),
    ("UI/RosterFrame.lua",
     "    rail:SetWidth(RAIL_WIDTH)\n",
     "    rail:SetWidth(RAIL_DRAWN)\n    rail:Hide() -- Amazing Hub\n",
     "roster: the rail stays hidden"),
    ("UI/RosterFrame.lua",
     "    local RAIL_BTN_W = RAIL_WIDTH - RAIL_PAD * 2 - 2\n",
     "    local RAIL_BTN_W = RAIL_DRAWN - RAIL_PAD * 2 - 2\n",
     "roster: rail buttons keep their width"),
    ("Modules/RosterColumns.lua",
     "RosterColumns.DEFAULT = { \"level\", \"class\", \"avgIlvl\", \"race\", \"lastSeen\", \"professions\", \"zone\" }\n",
     "RosterColumns.DEFAULT = { \"level\", \"class\", \"rank\", \"avgIlvl\", \"lastSeen\", \"professions\", \"zone\", \"race\" } -- Amazing Hub: rank\n",
     "roster: rank is a default column"),
    ("Modules/ChatTweaks.lua",
     "            nick      = (cfg.nick ~= false and AmazingHub.MemberMarks and cached.fullKey) and AmazingHub.MemberMarks:Nick(cached.fullKey) or nil,\n",
     "            nick      = (cfg.nick ~= false and AmazingHub.MemberMarks and cached.fullKey) and AmazingHub.MemberMarks:Nick(cached.fullKey) or nil,\n"
     "            fullKey   = cached.fullKey, -- Amazing Hub: whose line it is (role icons, hub-extra/ChatTag.lua)\n",
     "chat: the author's key for the role icons"),
    # --- 14. The guided tour replaces the old first-run intro on the Settings button (admin, 2026-12-05)
    ("UI/SettingsPanel.lua",
     "    F:Buttons({ { L[\"Show welcome again\"], function() if AmazingHub.ShowOnboarding then AmazingHub:ShowOnboarding() end end, w = 170 } })\n"
     "    F:Note(L[\"Replay the first-run intro\"], { gap = 6 })\n",
     "    -- Amazing Hub: the guided tour (UI/Tour.lua), not the old first-run intro\n"
     "    F:Buttons({ { \"Start the guided tour\", function() if AmazingHub.PackTour then AmazingHub.PackTour.Restart() end end, w = 190 } })\n"
     "    F:Note(\"The welcome tutorial: a walk through the hub's important places (/amazing tour).\", { gap = 6 })\n",
     "settings: the button starts the guided tour"),
    # --- 15. First-run wizard: only what this guild has (2026-12-08): no wishlists, no choice of loot system
    ("UI/Onboarding.lua",
     '            or L["An all-in-one guild suite: roster, raid attendance, loot, wishlists, attunements, leadership tools and audits — all synced between guildmates who run the addon."])',
     '            or "The guild\'s window: members, raid sign-up and calendar, loot points, professions and the guild bank, shared between everybody who has the pack.")',
     'wizard: welcome'),
    ("UI/Onboarding.lua",
     '            or L["Open it anytime with /amazing, the minimap button, or a key binding. Click any guildmate to see their full character — gear, professions and attunements."],',
     '            or "Open it anytime with /amazing, the minimap button, or a key binding. Click any guildmate to see their character: gear and professions.",',
     'wizard: getting started'),
    ("UI/Onboarding.lua",
     '            or L["Amazing Hub shares your gear, professions, attunements, spec and wishlist with guildmates running the addon, so everyone sees the same roster. Officer notes and trials stay officer-only."],',
     '            or "Amazing Hub shares your gear, professions, spec and raid sign-up with guildmates who have the pack, so everyone sees the same. Officer notes stay officer-only.",',
     'wizard: privacy'),
    ("UI/Onboarding.lua",
     '            or L["As an officer you unlock leadership tools. In Settings > Guild rules, set which guild ranks count as officers. In the Loot window\'s Rule tab, choose how the guild hands out loot: /roll, TMB, Wishlist or DKP."],',
     '            or "As an officer you plan the raids in Raids > Organisation and hand out loot with points. Read Loot > Rules once: prices, points, and what happens to an item nobody wants.",',
     'wizard: officers'),
]

# Patches whose anchor occurs a known number of times: (file, old, new, why, times).
PATCHES_ALL: list[tuple[str, str, str, str, int]] = [
    ('UI/CraftOrdersPanel.lua', 'hooksecurefunc("HandleModifiedItemClick", function(link)\n',
     '(AmazingHub.OnShiftClick or function(_, f) hooksecurefunc("HandleModifiedItemClick", f) end)(AmazingHub, function(link) -- Amazing Hub: one shift-click hook\n',
     'shift-click: craft orders', 2),
    ('Modules/ChatTweaks.lua', 'self:_MakeFilter())',
     '(AmazingHub.GuardFilter or function(x) return x end)(self:_MakeFilter()))',
     'chat tag: the filters are guarded and can step back', 3),
    ("tools/site-loot.lua", "== \"Chaupa Costa\"", "== OWN",
     "test fixture: the original test character's name", 4),
    ("tools/site-loot.lua", "wl[\"chaupa costa\"]", "wl[OWN:lower()]", "test fixture: the same name as a key", 4),
    ("tools/style.lua", "S = load({ db = {} }); S:Resolve()",
     "S = load({ db = { style = \"amazinghub\" } }); S:Resolve()",
     "style test: blocks that check the flat look pick Modern (nothing saved is Classic now)", 5),
    ("tools/settings-panel.lua", "\"Short tag: [M] on a main, [Main] on an alt\"",
     "\"Short tag: [M] on a main, the main's name on an alt\"", "settings test: the short tag's new label (U3)", 2),
]

# Our own hub files: (file in addon/hub-extra, folder in the hub). Appended to the TOC in this order. The item
# catalogue's data (tools/build-catalog.py) comes before the file that hands it to the wishlist.
EXTRAS = [("PackMigrate.lua", "UI"), ("PackTweaks.lua", "UI"), ("TableSort.lua", "UI"), ("ChatTag.lua", "UI"), ("WishImport.lua", "UI"), ("LedgerPanel.lua", "UI"), ("SettingsPlus.lua", "UI"), ("Windows.lua", "UI"), ("Links.lua", "UI"), ("ClearBox.lua", "UI"), ("Materials.lua", "UI"), ("Joined.lua", "UI"), ("SearchBox.lua", "UI"), ("OrderWhisper.lua", "UI"), ("WhisperBox.lua", "UI"), ("NowWidgets.lua", "UI"), ("StyleProbe.lua", "UI"), ("StyleForever.lua", "UI"), ("StyleKit.lua", "UI"), ("StyleWire.lua", "UI"), ("CompatGuard.lua", "UI"), ("CompatLadder.lua", "UI"), ("CompatLauncher.lua", "UI"), ("ServerClock.lua", "UI"),
          ("OrgSolver.lua", "UI"), ("Org.lua", "UI"), ("OrgPool.lua", "UI"), ("OrgPlan.lua", "UI"), ("OrgPlanning.lua", "UI"),
          ("OrgDraft.lua", "UI"), ("OrgWeek.lua", "UI"), ("OrgNight.lua", "UI"), ("OrgPanel.lua", "UI"), ("LootPack.lua", "UI"), ("LootScreens.lua", "UI"), ("LootAlts.lua", "UI"), ("Tour.lua", "UI"), ("Guest.lua", "UI"),
          ("Data/ItemCatalog.lua", "Data"), ("ItemCatalog.lua", "UI"),
          ("Data/RecipeLearn.lua", "Data"), ("RecipeSkill.lua", "UI"), ("TrainerSeen.lua", "UI"), ("DropSeen.lua", "UI"),
          ("Data/ItemSources.lua", "Data"), ("ItemDB.lua", "UI"), ("ItemCard.lua", "UI"),
          ("DropShare.lua", "UI"), ("RaidFixes.lua", "UI"), ("Names.lua", "UI"), ("RaidNews.lua", "UI")]

# Files that call the chat globals directly get guarded file-locals in front, so no code path sends past the guard.
# (Replacing the globals themselves would taint Blizzard's chat frame; file-locals touch only this addon.)
SHADOW_RX = re.compile(r"(?<![.\w:])(SendChatMessage|JoinChannelByName|JoinTemporaryChannel|ChatFrame_OpenChat|ChatFrame_SendTell)(?!\w)")
# 0.9.2: text an addon writes into the game's chat box taints it until a /reload, and a /ginvite typed there afterwards
# is blocked (admin, 2026-12-05). Whispers open the hub's own box instead (addon/hub-extra/WhisperBox.lua).
SHADOW_HEAD = {
    "SendChatMessage": "local SendChatMessage = function(...) return AmazingHub.Compat.GuardedChat(...) end",
    "JoinChannelByName": "local JoinChannelByName = nil",
    "JoinTemporaryChannel": "local JoinTemporaryChannel = nil",
    "ChatFrame_OpenChat": "local ChatFrame_OpenChat = function(...) local f = AmazingHub.PackWhisperOpenChat; if f then return f(...) end end",
    "ChatFrame_SendTell": "local ChatFrame_SendTell = function(...) local f = AmazingHub.PackWhisperSendTell; if f then return f(...) end end",
}
SHADOW_SKIP = {"Core/Compat.lua"}  # Compat holds the guard itself


def shadow(rel: str, text: str) -> str:
    if rel in SHADOW_SKIP or not rel.endswith(".lua"):
        return text
    code = "\n".join(l for l in text.split("\n") if not l.lstrip().startswith("--"))
    names = sorted({m.group(1) for m in SHADOW_RX.finditer(code)
                    if not code[max(0, m.start() - 1):m.start()] == '"'})
    if not names:
        return text
    head = "-- Amazing Hub guard (tools/rebrand-hub.py): chat leaves only to the guild, group or a guild member.\n"
    return head + "\n".join(SHADOW_HEAD[n] for n in names) + "\n" + text


TOC_HEADER =f"""## Interface: 16001
## Title: |cffFFD700Amazing Hub|r |cff888888(Amazing Forever Guild Pack)|r
## Notes: Guild window for the Amazing guild: roster, professions and recipes, calendar, guild members on the map.
## Author: Maupa
## Version: {HUB_VERSION}
## SavedVariables: AmazingHubDB
## DefaultState: enabled
## IconTexture: Interface\\AddOns\\AmazingHub\\Media\\minimap-logo
## AddonCompartmentFunc: AmazingHub_OnAddonCompartmentClick
## OptionalDeps: GuildLedger, AmazingHubDev
## X-License: MIT
## X-Category: Guild
## X-Upstream: GuildOS {PINNED_VERSION} ({PINNED[:7]}) https://github.com/danielcosta42/GuildOS
"""


# In upstream's test scripts the maker's name is a test character whose length and sort position the checks rely on
# (fixed serialized bytes, sorted lists): there it becomes a same-length name with the same start.
TEST_NAMES = [(re.compile(r"CHEHUL(?![A-Z])"), "CHAUPA"), (re.compile(r"Chehul(?![A-Z])"), "Chaupa"),
              (re.compile(r"chehul(?![a-z])"), "chaupa"),
              (re.compile(r"43686568756c"), "436861757061")]  # the same name inside a hex fixture


def rename(text: str, test: bool = False) -> str:
    keep = {}
    for i, p in enumerate(PROTECT):
        token = f"\x00{i}\x00"
        keep[token] = p
        text = text.replace(p, token)
    for rx, new in (TEST_NAMES if test else []) + RENAMES:
        text = rx.sub(new, text)
    for token, p in keep.items():
        text = text.replace(token, p)
    return text


def rewrite_toc(text: str) -> str:
    body = text.split("\n\n", 1)[1] if "\n\n" in text else text  # everything after the header block
    return TOC_HEADER + "\n" + body


def build(src: Path, out: Path, any_commit: bool) -> int:
    head = subprocess.run(["git", "-C", str(src), "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
    if not head.startswith(PINNED) and not any_commit:
        sys.exit(f"{src} is at {head or '?'}, not the audited {PINNED[:7]}. Audit the difference, update PINNED,"
                 " or pass --any-commit.")
    out.mkdir(parents=True, exist_ok=True)
    for child in out.iterdir():  # empty it, but keep the folder (an editor or the game may hold it open)
        shutil.rmtree(child) if child.is_dir() else child.unlink()
    count = 0
    for path in sorted(src.rglob("*")):
        rel = path.relative_to(src)
        if (any(part in SKIP_DIRS or part.startswith(".") for part in rel.parts) or path.name in SKIP_FILES
                or path.is_dir()):  # dotfiles (.gitignore, .pkgmeta, .luacheckrc) are GuildOS's repo, not the addon
            continue
        if rel.parts[0] == "tools" and path.suffix in {".py", ".sh", ".ps1", ".yml", ".yaml", ".md", ".cmd"}:
            continue  # upstream's release/CI scripts; its Lua checks and their data stay (addon/tests/test_hub.py)
        dest = out / rename(rel.as_posix())
        dest.parent.mkdir(parents=True, exist_ok=True)
        if path.suffix.lower() in TEXT_SUFFIXES:
            text = path.read_bytes().decode("utf-8").replace("\r\n", "\n")  # git may check out CRLF
            text = rename(text, test=rel.parts[0] == "tools")
            if path.name == "GuildOS.toc":
                text = rewrite_toc(text)
            dest.write_bytes(text.encode("utf-8"))
        else:
            shutil.copy2(path, dest)
        count += 1
    for rel, old, new, why in PATCHES:
        f = out / rel
        text = f.read_bytes().decode("utf-8")
        n = text.count(old)
        if n != 1:
            sys.exit(f"patch '{why}' expected its anchor once in {rel}, found {n}: GuildOS changed; update the patch.")
        f.write_bytes(text.replace(old, new).encode("utf-8"))
    for rel, old, new, why, times in PATCHES_ALL:
        f = out / rel
        text = f.read_bytes().decode("utf-8")
        n = text.count(old)
        if n != times:
            sys.exit(f"patch '{why}' expected its anchor {times}x in {rel}, found {n}: GuildOS changed; update it.")
        f.write_bytes(text.replace(old, new).encode("utf-8"))
    # Our own files (addon/hub-extra), loaded last so they can register tabs and replace hub functions.
    toc = out / "AmazingHub.toc"
    toc_text = toc.read_bytes().decode("utf-8").rstrip("\n") + "\n\n# Amazing Forever Guild Pack (addon/hub-extra)\n"
    for name, folder in EXTRAS:
        base = Path(name).name
        shutil.copy2(ROOT / "addon" / "hub-extra" / name, out / folder / base)
        toc_text += f"{folder}\\{base}\n"
        count += 1
    toc.write_bytes(toc_text.encode("utf-8"))
    # Our own art (tools/make-hub-art.py), beside upstream's.
    for art in sorted((ROOT / "addon" / "hub-extra" / "Media").glob("*.tga")):
        shutil.copy2(art, out / "Media" / art.name)
        count += 1
    for f in sorted(out.rglob("*.lua")):
        rel = f.relative_to(out).as_posix()
        if rel.startswith("tools/"):
            continue
        text = f.read_bytes().decode("utf-8")
        guarded = shadow(rel, text)
        if guarded != text:
            f.write_bytes(guarded.encode("utf-8"))
            print(f"  guard: {rel}")
    leftovers = [f"{p.relative_to(out)}: {m.group(0)}" for p in out.rglob("*") if p.suffix in TEXT_SUFFIXES
                 for m in [OLD_NAMES.search(rename_safe(p.read_text("utf-8")))] if m]
    if leftovers:
        sys.exit(f"old names left in: {leftovers[:8]}")
    return count


def rename_safe(text: str) -> str:
    """Text to search for old names: without the protected strings and the TOC's X-Upstream credit line."""
    for p in PROTECT:
        text = text.replace(p, "")
    return "\n".join(line for line in text.split("\n") if not line.startswith("## X-Upstream:"))


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--src", default=str(ROOT / "vendor-ref" / "GuildOS"))
    ap.add_argument("--out", default=str(ROOT / "addon" / "AmazingHub"))
    ap.add_argument("--any-commit", action="store_true")
    a = ap.parse_args()
    n = build(Path(a.src), Path(a.out), a.any_commit)
    print(f"built {a.out}: {n} files, {len(PATCHES)} patches applied")


if __name__ == "__main__":
    main()
