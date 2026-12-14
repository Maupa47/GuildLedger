-- Every /amazing command has a way in from the interface (issue #142): reads the verbs the router in
-- Core/Commands.lua matches and fails when one is neither found in the interface code below nor
-- named, with a reason, as chat-only. A new command has to say where its button is.
--
--   luajit -e 'ADDON="."' ../tests/hub-checks/commands-in-ui.lua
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

local function read(rel)
  local fh = assert(io.open(ADDON .. "/" .. rel, "rb"), rel)
  local s = fh:read("*a")
  fh:close()
  return s
end

-- Where each command is in the interface: { file, the code that is that way in (a call, a button's
-- label, a builder) }, every pair required; never a word a comment could hold. Aliases are listed
-- with their verb. A subcommand (`mentions add`) is reached from its verb's place.
local IN_UI = {
  open        = { { "UI/Window.lua", "SetActiveTab" } },
  scan        = { { "UI/SettingsPanel.lua", "AmazingHub:CollectMyDataNow()" } },
  selftest    = { { "UI/SettingsPanel.lua", "AmazingHub.SelfTest:Run()" } },
  myalts      = { { "Features/Roster/MemberDetail.lua", "AmazingHub.AltAutoDetect:PromptNow()" } },
  sync        = { { "UI/Window.lua", "AmazingHub.CommSystem:FullSync()" } },
  -- The points and the equity are the Loot window's Accounts and History (issue #346).
  points      = { { "UI/Features.lua", 'id = "dkp"' }, { "Features/Loot/PointsPanel.lua", "function AmazingHub:BuildLootAccounts" } },
  equity      = { { "Features/Loot/LootWindow.lua", 'show("equity")' } },
  -- The record is a section of the member's sheet, with its term (issue #402).
  record      = { { "Features/Roster/MemberDetail.lua", "D:Record(playerKey)" }, { "Features/Roster/MemberDetail.lua", "D:SetTerm(" } },
  warn        = { { "Features/Roster/MemberDetail.lua", "AmazingHub:ShowWarnDialog(playerKey, who)" } },
  digest      = { { "UI/SettingsPanel.lua", "AmazingHub.Digest:Show()" } },
  backup      = { { "UI/SettingsPanel.lua", "AmazingHub.Backup:ShowExport()" } },
  restore     = { { "UI/SettingsPanel.lua", "AmazingHub.Backup:ShowRestore()" } },
  bulletin    = { { "Features/Guild/CommunityPanel.lua", "BuildBulletinSub" } },
  -- The guild's rules are the Guild hub's Rules sub-tab, for every member (issue #407).
  rules       = { { "Features/Guild/CommunityPanel.lua", "BuildGuildRulesSub" } },
  polls       = { { "Features/Guild/CommunityPanel.lua", "BuildPollsSub" } },
  calendar    = { { "Features/Guild/CommunityPanel.lua", "CreateCalendarSub" } },
  cta         = { { "Features/Guild/CommunityPanel.lua", "BuildCallToArmsSub" } },
  analytics   = { { "Features/Roster/RosterFrame.lua", "AmazingHub.GuildAnalytics:Show()" } },
  find        = { { "UI/Window.lua", "AmazingHub.Search:Show()" } },
  order       = { { "Features/Crafts/CraftOrdersPanel.lua", "function AmazingHub:CreateCraftsTab" },
                  { "Features/Crafts/CraftFinder.lua", "AmazingHub:ShowCraftOrderDialog(" } },
  craft       = { { "Features/Crafts/RecipesPanel.lua", "AmazingHub:ShowCraftFinder()" },
                  { "Features/Crafts/ProfessionsPanel.lua", "AmazingHub:ShowCraftFinder()" } },
  map         = { { "UI/Minimap.lua", "AmazingHub:ToggleGuildMap()" } },
  pug         = { { "UI/Minimap.lua", "AmazingHub:TogglePugInspector()" } },
  minimap     = { { "UI/SettingsPanel.lua", 'L["Show minimap button"]' } },
  guildbutton = { { "UI/SettingsPanel.lua", "hijackGuildButton" } },
  debug       = { { "UI/SettingsPanel.lua", "AmazingHub.Logger.debug = checked" } },
  errors      = { { "UI/SettingsPanel.lua", "AmazingHub:ShowErrors()" } },
  style       = { { "UI/Style/StylePreview.lua", "self:Apply(id)" }, { "UI/SettingsPanel.lua", "AmazingHub.Style:ShowPreview()" } },
  probe       = { { "UI/SettingsPanel.lua", "AmazingHub.Probe:Run()" } },
  ["probe chat"] = { { "UI/SettingsPanel.lua", "AmazingHub.Probe:RunChat()" } },
  perf        = { { "Features/Raids/AuditPanel.lua", "AmazingHub.Perf:Print()" } },
  ["perf reset"] = { { "Features/Raids/AuditPanel.lua", "AmazingHub.Perf:Reset()" } },
  reset       = { { "UI/SettingsPanel.lua", "AmazingHub:EraseGuildData()" } },
  -- The Raid HUD is TBC's; on retail the readiness tab is the way in (issue #187).
  cons        = { { "Features/Raids/RaidHUD.lua", "AmazingHub.ConsumableChecker:CheckRaid()" },
                  { "Features/Raids/AuditPanel.lua", "AmazingHub:ShowConsumablePopup()" } },
  consreport  = { { "Features/Raids/RaidHUD.lua", 'AmazingHub.ConsumableChecker:ReportToChat("RAID")' } },
  trial       = { { "Features/Roster/RosterFrame.lua", "AmazingHub.TrialTracker:AddTrial(key)" } },
  note        = { { "Features/Roster/RosterFrame.lua", "AmazingHub.OfficerNotes:AddNote(" } },
  lm          = { { "Features/Loot/LootWindow.lua", "AmazingHub:LootMasterStatus()" } },
  -- The Master Loot window's own button (issue #294).
  ["lm undo"] = { { "Features/Loot/LootMaster.lua", "LootMaster:UndoLastAward()" } },
  -- Retail's loot council (issue #185): an Offer button by each tradeable item and on my own loot
  -- history rows, and the council's own button in the Loot window (#367). The council's window went in
  -- cleanup C3 (other game versions); the Loot window's guarded buttons are left.
  offer       = { { "Features/Loot/LootWindow.lua", "AmazingHub.TradeCouncil:Offer(link)" },
                  { "Features/Loot/LootWindow.lua", "AmazingHub:ShowTradeCouncil()" } },
  web         = { { "Features/Web/WebPanel.lua", "AmazingHub:ShowWebString()" }, { "Features/Web/WebPanel.lua", "co:SetEnabled(" } },
  roster      = { { "Features/Web/WebPanel.lua", 'L["Bring roster"]' } },
  -- The Iniciar raide button, on the Web tab, the Now tab and the owner's prompt (issue #400).
  ["raid start"] = { { "Features/Web/WebPanel.lua", "AmazingHub.RaidStart:Click(" }, { "Features/Now/Agora.lua", "UI:CreateRaidStepper(" } },
  exportatt   = { { "UI/SettingsPanel.lua", 'L["Test Attendance Export"]' } },
  export      = { { "UI/SettingsPanel.lua", 'L["Export Data"]' } },
  wish        = { { "Features/Roster/RosterFrame.lua", 'L["My Wishlist"]' } },
  mergeraids  = { { "Features/Raids/AuditPanel.lua", "AmazingHub:MergeRaidSessions()" } },
  specs       = { { "Features/Raids/AuditPanel.lua", "AmazingHub.SpecChecker:ScanGroup()" } },
  attune      = { { "Features/Raids/AuditPanel.lua", "BuildAttuneSub" } },
  signup      = { { "Features/Roster/RosterFrame.lua", "AmazingHub:ShowCoreSignupFrame()" } },   -- the Raids screen's button (#377)
  ban         = { { "Features/Leadership/ManagementPanel.lua", "AmazingHub.BanList:Add(" } },
  -- Leadership > Bulk actions (issue #420): its Next, Skip and Stop are the panel's buttons.
  bulk        = { { "Features/Leadership/ManagementPanel.lua", "AmazingHub:BuildBulkSub(p)" }, { "Features/Leadership/BulkPanel.lua", "BA:Skip()" },
                  { "Features/Leadership/BulkPanel.lua", "BA:Stop()" }, { "Features/Leadership/BulkPanel.lua", "AmazingHub.BulkActions:Arm(down)" } },
  -- A member's alts to the main's rank (issue #424): the buttons on the member's sheet.
  altgroup    = { { "Features/Roster/MemberDetail.lua", "AmazingHub.BulkActions:StartGroupAndSay(playerKey" } },
  -- My birthday (issue #428): Settings > Profile's Birthday, its box and its "Show my birthday".
  birthday    = { { "UI/SettingsPanel.lua", "AmazingHub.Birthdays:SetMineText(" }, { "UI/SettingsPanel.lua", "AmazingHub.Birthdays:ClearMine()" } },
  -- Leadership > Notes and marks (issue #429): its buttons call what the commands call.
  joindate    = { { "Features/Leadership/ManagementPanel.lua", "AmazingHub:BuildMarksSub(p)" }, { "Features/Leadership/MarksPanel.lua", "ND:WriteOne(" },
                  { "Features/Leadership/MarksPanel.lua", "ND:ImportPlan()" }, { "Features/Leadership/MarksPanel.lua", "ND:Plan()" } },
  safe        = { { "Features/Leadership/MarksPanel.lua", "MM:CommandSafe(" } },
  nick        = { { "Features/Leadership/MarksPanel.lua", "MM:CommandNick(" } },
  mentions    = { { "UI/SettingsPanel.lua", "AmazingHub.Mentions:PrintLog()" },
                  { "UI/SettingsPanel.lua", 'AmazingHub.Mentions:HandleCommand({ "clearwords" })' } },
  notecmd     = { { "UI/SettingsPanel.lua", "AmazingHub.db.noteCommand.enabled = checked" } },
  avail       = { { "Features/Guild/CommunityPanel.lua", "AmazingHub.LFGBoard:Show()" } },
  -- The Bank tab (issue #380); its sort and stop are the bar under the game's bank.
  bank        = { { "UI/Features.lua", 'id = "bank"' }, { "Features/Bank/GuildBankPanel.lua", "B:StartSort(B:OrganizableTabs())" } },
  compat      = { { "Features/Pack/SettingsPlus.lua", "AmazingHub.CompatGuard.Show()" } },
}
local ALIAS = {
  points = { "dkp" }, equity = { "lootequity" }, bulletin = { "board" }, polls = { "poll" },
  calendar = { "cal", "events" }, analytics = { "stats" }, find = { "search" },
  map = { "guildmap" },
  cons = { "consumables" }, lm = { "lootmaster" }, web = { "companion" }, exportatt = { "exportattendance" },
  attune = { "attunements" }, signup = { "unsignup" }, ban = { "tempban", "unban", "banlist" },
  birthday = { "aniversario" },
}
-- Chat-only, and why.
local CHAT_ONLY = {
  help = "prints the list of commands", commands = "help's alias",
  lfg = "says 'Not in a guild' to a player with no guild; does nothing in one (C3 step 3d)", recruiting = "lfg's alias",
  resscan = "debug: the resistance scan, printed",
  altlimit = "an audit printed in chat, as GRM's /grm altlimit (issue #424)",
  lab = "developer addon only: the compatibility lab (AmazingHubDev/Lab.lua)",
  ["attune debug"] = "debug", ["attunements debug"] = "debug", ["attune dumpquests"] = "debug: a quest-id dump",
  -- The alliance went in cleanup C3 step 3c (admin's choice, 2026-12-13): the router's guarded line stays and does
  -- nothing, as offer and attune since 3a; its window and help lines are gone.
  ally = "does nothing since the alliance was removed (C3 step 3c)", alliance = "ally's alias",
  -- The recruiting network went in cleanup C3 step 3d (admin's go, 2026-12-13): the same, for its commands.
  recruit = "does nothing since the recruiting network was removed (C3 step 3d)",
  autoinvite = "the same (C3 step 3d)", ai = "autoinvite's alias",
  scout = "the same (C3 step 3d)", recruitscan = "scout's alias",
  beacon = "the same (C3 step 3d)", recruitbeacon = "beacon's alias",
}

-- The verbs the router matches: `msg == "x"` and `msg:match("^x")`. Any other way of telling one
-- command from another would hide it from this list, so there is none.
local src = read("Core/Commands.lua")
check(not src:find("msg:find(", 1, true) and not src:find("msg:sub(", 1, true) and not src:find("string.find(msg", 1, true)
  and not src:find('msg:match("^(', 1, true), "the router tells commands apart only by msg == and msg:match")
local verbs = {}
for v in src:gmatch('msg == "([%a ]+)"') do verbs[v] = true end
for v in src:gmatch('msg:match%("%^(%a+)') do verbs[v] = true end
check(next(verbs) ~= nil and verbs.analytics and verbs["probe chat"], "the router's verbs are read")

local known = {}
for verb, ways in pairs(IN_UI) do
  known[verb] = true
  for _, a in ipairs(ALIAS[verb] or {}) do known[a] = true end
  for _, w in ipairs(ways) do
    local file, needle = w[1], w[2]
    check(read(file):find(needle, 1, true) ~= nil, "/amazing " .. verb .. ": " .. file .. " has " .. needle)
  end
end
for verb in pairs(CHAT_ONLY) do known[verb] = true end

for verb in pairs(verbs) do
  check(known[verb], "/amazing " .. verb .. " has a way in from the interface, or is named chat-only with a reason")
end
-- And nothing listed here that the router no longer has: a stale line would hide a removed command.
for verb in pairs(known) do
  check(verbs[verb], "/amazing " .. verb .. " is still a command")
end

print(("commands-in-ui: %d checks passed"):format(checks))
