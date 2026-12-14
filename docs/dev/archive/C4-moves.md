# Cleanup C4a: where each hub file moved

Cleanup C4a (docs/dev/cleanup-instructions.md section 7, "C4. Group by feature") moved the files of
`addon/AmazingHub/` into one folder per feature. Moves only: no file was renamed or changed, and the load order (the
sequence of file names in `AmazingHub.toc`) is the same as before. Use this table to translate an old path in older
documents, comments and the archive.

Written before the move (2026-12-14), shown to the admin for the go.

## What stays where it is

- `AmazingHub.toc`, `Bindings.xml`, `LICENSE`, `Inbox.lua` (the companion overwrites it at this exact place).
- `Libs/`, `Locales/`, `Media/`, `Data/` (the generated data files stay together; the TOC still loads each one just
  before the file that needs it).
- `Core/`: `Config`, `Core`, `Compat` (the chat guard), `Data`, `Style`, `Utils`, `WhisperQueue`, `Commands`, `Probe`.
- `UI/`: the window shell and what several features share: `Helpers`, `Layout`, `FeatureRegistry`, `Window`,
  `FeaturePanels` (raid, loot and trial panels together), `SettingsPanel`, `Minimap`, `Features`.

## Folders the plan did not name

The plan's list (Raids, Loot, Roster, Crafts, Bank, Search, Tour, Now, Ledger, Compat, Pack) covers our own files.
GuildOS's files also hold features outside it. Each of those gets its own folder:

| Folder | What it is |
|---|---|
| `Features/Leadership/` | the officers' tools: the Leadership tab, moderation, warnings, bans, bulk actions, trials, notes and marks |
| `Features/Guild/` | the Guild tab: chat feed, bulletin, polls, birthdays, milestones, call to arms, mentions |
| `Features/Journal/` | the Journal tab and the dungeon log |
| `Features/Groups/` | the Groups tab (groups being formed, the looking-for-group board) and the pug check |
| `Features/Web/` | the link to the guild website (companion export and import, the site's loot lists, the Web panel); cleanup C4b (Raids) decides whether it stays |

Three panels have the same name as their module. A file may not be renamed (the load order test compares names),
so the panel goes one folder down, into the feature's `UI/`: `Features/Leadership/UI/ModAlerts.lua`,
`Features/Loot/UI/LootCouncil.lua`, `Features/Groups/UI/PugInspector.lua`.

Judgement calls (by the file's header comment and who uses it): `SelfTest`, `DataCollector`, `CommSystem`,
`SyncService`, `ExportImport`, `Backup` serve every feature and go to `Core/`. `Onboarding` (the first-run welcome) goes
with the tour, `Digest` ("since your last login") with Now, `SiteLoot` with the website link although only loot files
read it. The style files go to `UI/Style/`; `Core/Style.lua` (the style engine, loaded with the core) stays in `Core/`
until C4b merges the style files. `Look.lua` (appearance read in the barber's chair) goes to Roster; nothing calls it
today (a C4b question).

## The table (159 files, in load order within each folder)

"Load no." is the file's place among the files `AmazingHub.toc` loads (1 = `Libs/LibStub.lua`).

### `Core/` (6)

| Load no. | Old path | New path |
|---:|---|---|
| 23 | `Modules/SelfTest.lua` | `Core/SelfTest.lua` |
| 24 | `Modules/DataCollector.lua` | `Core/DataCollector.lua` |
| 25 | `Modules/CommSystem.lua` | `Core/CommSystem.lua` |
| 26 | `Modules/SyncService.lua` | `Core/SyncService.lua` |
| 69 | `Modules/ExportImport.lua` | `Core/ExportImport.lua` |
| 77 | `Modules/Backup.lua` | `Core/Backup.lua` |

### `UI/Style/` (5)

| Load no. | Old path | New path |
|---:|---|---|
| 104 | `UI/StylePreview.lua` | `UI/Style/StylePreview.lua` |
| 161 | `UI/StyleProbe.lua` | `UI/Style/StyleProbe.lua` |
| 162 | `UI/StyleForever.lua` | `UI/Style/StyleForever.lua` |
| 163 | `UI/StyleKit.lua` | `UI/Style/StyleKit.lua` |
| 164 | `UI/StyleWire.lua` | `UI/Style/StyleWire.lua` |

### `Features/Bank/` (4)

| Load no. | Old path | New path |
|---:|---|---|
| 79 | `Modules/GuildBankPlan.lua` | `Features/Bank/GuildBankPlan.lua` |
| 80 | `Modules/GuildBank.lua` | `Features/Bank/GuildBank.lua` |
| 81 | `Modules/GuildBankCleanup.lua` | `Features/Bank/GuildBankCleanup.lua` |
| 121 | `UI/GuildBankPanel.lua` | `Features/Bank/GuildBankPanel.lua` |

### `Features/Compat/` (3)

| Load no. | Old path | New path |
|---:|---|---|
| 165 | `UI/CompatGuard.lua` | `Features/Compat/CompatGuard.lua` |
| 166 | `UI/CompatLadder.lua` | `Features/Compat/CompatLadder.lua` |
| 167 | `UI/CompatLauncher.lua` | `Features/Compat/CompatLauncher.lua` |

### `Features/Crafts/` (18)

| Load no. | Old path | New path |
|---:|---|---|
| 47 | `Modules/RecipeTracker.lua` | `Features/Crafts/RecipeTracker.lua` |
| 48 | `Modules/CraftOrders.lua` | `Features/Crafts/CraftOrders.lua` |
| 50 | `Modules/Professions.lua` | `Features/Crafts/Professions.lua` |
| 51 | `Modules/ProfSync.lua` | `Features/Crafts/ProfSync.lua` |
| 53 | `Modules/ProfDirectory.lua` | `Features/Crafts/ProfDirectory.lua` |
| 113 | `UI/RecipesPanel.lua` | `Features/Crafts/RecipesPanel.lua` |
| 114 | `UI/ProfessionsPanel.lua` | `Features/Crafts/ProfessionsPanel.lua` |
| 115 | `UI/CraftFinder.lua` | `Features/Crafts/CraftFinder.lua` |
| 116 | `UI/CraftOrdersPanel.lua` | `Features/Crafts/CraftOrdersPanel.lua` |
| 155 | `UI/Materials.lua` | `Features/Crafts/Materials.lua` |
| 158 | `UI/OrderWhisper.lua` | `Features/Crafts/OrderWhisper.lua` |
| 184 | `UI/ItemCatalog.lua` | `Features/Crafts/ItemCatalog.lua` |
| 186 | `UI/RecipeSkill.lua` | `Features/Crafts/RecipeSkill.lua` |
| 187 | `UI/TrainerSeen.lua` | `Features/Crafts/TrainerSeen.lua` |
| 188 | `UI/DropSeen.lua` | `Features/Crafts/DropSeen.lua` |
| 190 | `UI/ItemDB.lua` | `Features/Crafts/ItemDB.lua` |
| 191 | `UI/ItemCard.lua` | `Features/Crafts/ItemCard.lua` |
| 192 | `UI/DropShare.lua` | `Features/Crafts/DropShare.lua` |

### `Features/Groups/` (5)

| Load no. | Old path | New path |
|---:|---|---|
| 99 | `Modules/LFGBoard.lua` | `Features/Groups/LFGBoard.lua` |
| 101 | `Modules/Groups.lua` | `Features/Groups/Groups.lua` |
| 102 | `Modules/PugInspector.lua` | `Features/Groups/PugInspector.lua` |
| 139 | `UI/PugInspector.lua` | `Features/Groups/UI/PugInspector.lua` |
| 142 | `UI/GroupsPanel.lua` | `Features/Groups/GroupsPanel.lua` |

### `Features/Guild/` (8)

| Load no. | Old path | New path |
|---:|---|---|
| 27 | `Modules/GuildChat.lua` | `Features/Guild/GuildChat.lua` |
| 78 | `Modules/Bulletin.lua` | `Features/Guild/Bulletin.lua` |
| 82 | `Modules/CallToArms.lua` | `Features/Guild/CallToArms.lua` |
| 83 | `Modules/Polls.lua` | `Features/Guild/Polls.lua` |
| 86 | `Modules/Birthdays.lua` | `Features/Guild/Birthdays.lua` |
| 87 | `Modules/Milestones.lua` | `Features/Guild/Milestones.lua` |
| 96 | `Modules/Mentions.lua` | `Features/Guild/Mentions.lua` |
| 136 | `UI/CommunityPanel.lua` | `Features/Guild/CommunityPanel.lua` |

### `Features/Journal/` (3)

| Load no. | Old path | New path |
|---:|---|---|
| 88 | `Modules/Journal.lua` | `Features/Journal/Journal.lua` |
| 90 | `Modules/DungeonLog.lua` | `Features/Journal/DungeonLog.lua` |
| 141 | `UI/JournalPanel.lua` | `Features/Journal/JournalPanel.lua` |

### `Features/Leadership/` (19)

| Load no. | Old path | New path |
|---:|---|---|
| 30 | `Modules/MemberMarks.lua` | `Features/Leadership/MemberMarks.lua` |
| 31 | `Modules/NoteDates.lua` | `Features/Leadership/NoteDates.lua` |
| 32 | `Modules/BanList.lua` | `Features/Leadership/BanList.lua` |
| 34 | `Modules/Discipline.lua` | `Features/Leadership/Discipline.lua` |
| 35 | `Modules/ModAlerts.lua` | `Features/Leadership/ModAlerts.lua` |
| 36 | `Modules/ModFlood.lua` | `Features/Leadership/ModFlood.lua` |
| 37 | `Modules/Newcomer.lua` | `Features/Leadership/Newcomer.lua` |
| 38 | `Modules/GuildRules.lua` | `Features/Leadership/GuildRules.lua` |
| 59 | `Modules/TrialTracker.lua` | `Features/Leadership/TrialTracker.lua` |
| 60 | `Modules/GuildManager.lua` | `Features/Leadership/GuildManager.lua` |
| 62 | `Modules/ModPresets.lua` | `Features/Leadership/ModPresets.lua` |
| 63 | `Modules/BulkActions.lua` | `Features/Leadership/BulkActions.lua` |
| 65 | `Modules/AddonReminder.lua` | `Features/Leadership/AddonReminder.lua` |
| 125 | `UI/WarnDialog.lua` | `Features/Leadership/WarnDialog.lua` |
| 127 | `UI/ModAlerts.lua` | `Features/Leadership/UI/ModAlerts.lua` |
| 128 | `UI/BulkPanel.lua` | `Features/Leadership/BulkPanel.lua` |
| 129 | `UI/RemindPanel.lua` | `Features/Leadership/RemindPanel.lua` |
| 130 | `UI/MarksPanel.lua` | `Features/Leadership/MarksPanel.lua` |
| 132 | `UI/ManagementPanel.lua` | `Features/Leadership/ManagementPanel.lua` |

### `Features/Ledger/` (1)

| Load no. | Old path | New path |
|---:|---|---|
| 150 | `UI/LedgerPanel.lua` | `Features/Ledger/LedgerPanel.lua` |

### `Features/Loot/` (15)

| Load no. | Old path | New path |
|---:|---|---|
| 39 | `Modules/WishlistSystem.lua` | `Features/Loot/WishlistSystem.lua` |
| 40 | `Modules/SoftResSystem.lua` | `Features/Loot/SoftResSystem.lua` |
| 43 | `Modules/LootTracker.lua` | `Features/Loot/LootTracker.lua` |
| 44 | `Modules/LootRule.lua` | `Features/Loot/LootRule.lua` |
| 45 | `Modules/LootMaster.lua` | `Features/Loot/LootMaster.lua` |
| 46 | `Modules/LootCouncil.lua` | `Features/Loot/LootCouncil.lua` |
| 74 | `Modules/Points.lua` | `Features/Loot/Points.lua` |
| 75 | `Modules/LootEquity.lua` | `Features/Loot/LootEquity.lua` |
| 120 | `UI/LootWindow.lua` | `Features/Loot/LootWindow.lua` |
| 134 | `UI/PointsPanel.lua` | `Features/Loot/PointsPanel.lua` |
| 135 | `UI/LootCouncil.lua` | `Features/Loot/UI/LootCouncil.lua` |
| 149 | `UI/WishImport.lua` | `Features/Loot/WishImport.lua` |
| 178 | `UI/LootPack.lua` | `Features/Loot/LootPack.lua` |
| 179 | `UI/LootScreens.lua` | `Features/Loot/LootScreens.lua` |
| 180 | `UI/LootAlts.lua` | `Features/Loot/LootAlts.lua` |

### `Features/Now/` (5)

| Load no. | Old path | New path |
|---:|---|---|
| 76 | `Modules/Digest.lua` | `Features/Now/Digest.lua` |
| 110 | `UI/Agora.lua` | `Features/Now/Agora.lua` |
| 111 | `UI/Dashboard.lua` | `Features/Now/Dashboard.lua` |
| 160 | `UI/NowWidgets.lua` | `Features/Now/NowWidgets.lua` |
| 168 | `UI/ServerClock.lua` | `Features/Now/ServerClock.lua` |

### `Features/Pack/` (7)

| Load no. | Old path | New path |
|---:|---|---|
| 145 | `UI/PackMigrate.lua` | `Features/Pack/PackMigrate.lua` |
| 146 | `UI/PackTweaks.lua` | `Features/Pack/PackTweaks.lua` |
| 147 | `UI/TableSort.lua` | `Features/Pack/TableSort.lua` |
| 151 | `UI/SettingsPlus.lua` | `Features/Pack/SettingsPlus.lua` |
| 152 | `UI/Windows.lua` | `Features/Pack/Windows.lua` |
| 153 | `UI/Links.lua` | `Features/Pack/Links.lua` |
| 159 | `UI/WhisperBox.lua` | `Features/Pack/WhisperBox.lua` |

### `Features/Raids/` (30)

| Load no. | Old path | New path |
|---:|---|---|
| 41 | `Modules/CoreManager.lua` | `Features/Raids/CoreManager.lua` |
| 42 | `Modules/RaidTracker.lua` | `Features/Raids/RaidTracker.lua` |
| 55 | `Modules/RaiderRoster.lua` | `Features/Raids/RaiderRoster.lua` |
| 66 | `Modules/GearAudit.lua` | `Features/Raids/GearAudit.lua` |
| 67 | `Modules/Readiness.lua` | `Features/Raids/Readiness.lua` |
| 68 | `Modules/Resistances.lua` | `Features/Raids/Resistances.lua` |
| 73 | `Modules/RaidPlan.lua` | `Features/Raids/RaidPlan.lua` |
| 84 | `Modules/Calendar.lua` | `Features/Raids/Calendar.lua` |
| 85 | `Modules/GameCalendar.lua` | `Features/Raids/GameCalendar.lua` |
| 92 | `Modules/RaidTools.lua` | `Features/Raids/RaidTools.lua` |
| 93 | `Modules/ConsumableChecker.lua` | `Features/Raids/ConsumableChecker.lua` |
| 94 | `Modules/SpecChecker.lua` | `Features/Raids/SpecChecker.lua` |
| 107 | `UI/RaidPlanPanel.lua` | `Features/Raids/RaidPlanPanel.lua` |
| 112 | `UI/RaiderPanel.lua` | `Features/Raids/RaiderPanel.lua` |
| 117 | `UI/CalendarPanel.lua` | `Features/Raids/CalendarPanel.lua` |
| 131 | `UI/CorePanel.lua` | `Features/Raids/CorePanel.lua` |
| 133 | `UI/AuditPanel.lua` | `Features/Raids/AuditPanel.lua` |
| 137 | `UI/RaidToolsPanel.lua` | `Features/Raids/RaidToolsPanel.lua` |
| 143 | `UI/RaidHUD.lua` | `Features/Raids/RaidHUD.lua` |
| 169 | `UI/OrgSolver.lua` | `Features/Raids/OrgSolver.lua` |
| 170 | `UI/Org.lua` | `Features/Raids/Org.lua` |
| 171 | `UI/OrgPool.lua` | `Features/Raids/OrgPool.lua` |
| 172 | `UI/OrgPlan.lua` | `Features/Raids/OrgPlan.lua` |
| 173 | `UI/OrgPlanning.lua` | `Features/Raids/OrgPlanning.lua` |
| 174 | `UI/OrgDraft.lua` | `Features/Raids/OrgDraft.lua` |
| 175 | `UI/OrgWeek.lua` | `Features/Raids/OrgWeek.lua` |
| 176 | `UI/OrgNight.lua` | `Features/Raids/OrgNight.lua` |
| 177 | `UI/OrgPanel.lua` | `Features/Raids/OrgPanel.lua` |
| 193 | `UI/RaidFixes.lua` | `Features/Raids/RaidFixes.lua` |
| 195 | `UI/RaidNews.lua` | `Features/Raids/RaidNews.lua` |

### `Features/Roster/` (21)

| Load no. | Old path | New path |
|---:|---|---|
| 28 | `Modules/RosterLog.lua` | `Features/Roster/RosterLog.lua` |
| 29 | `Modules/MemberHistory.lua` | `Features/Roster/MemberHistory.lua` |
| 33 | `Modules/AltSync.lua` | `Features/Roster/AltSync.lua` |
| 52 | `Modules/Look.lua` | `Features/Roster/Look.lua` |
| 54 | `Modules/OfficerNotes.lua` | `Features/Roster/OfficerNotes.lua` |
| 56 | `Modules/AltRoster.lua` | `Features/Roster/AltRoster.lua` |
| 57 | `Modules/AltAutoDetect.lua` | `Features/Roster/AltAutoDetect.lua` |
| 58 | `Modules/ChatTweaks.lua` | `Features/Roster/ChatTweaks.lua` |
| 61 | `Modules/RosterColumns.lua` | `Features/Roster/RosterColumns.lua` |
| 64 | `Modules/AltDeparture.lua` | `Features/Roster/AltDeparture.lua` |
| 95 | `Modules/GuildAnalytics.lua` | `Features/Roster/GuildAnalytics.lua` |
| 97 | `Modules/NoteCommand.lua` | `Features/Roster/NoteCommand.lua` |
| 98 | `Modules/LevelQuery.lua` | `Features/Roster/LevelQuery.lua` |
| 122 | `UI/OfficerSheet.lua` | `Features/Roster/OfficerSheet.lua` |
| 123 | `UI/RosterFrame.lua` | `Features/Roster/RosterFrame.lua` |
| 124 | `UI/MemberDetail.lua` | `Features/Roster/MemberDetail.lua` |
| 126 | `UI/AltDepartureDialog.lua` | `Features/Roster/AltDepartureDialog.lua` |
| 148 | `UI/ChatTag.lua` | `Features/Roster/ChatTag.lua` |
| 156 | `UI/Joined.lua` | `Features/Roster/Joined.lua` |
| 182 | `UI/Guest.lua` | `Features/Roster/Guest.lua` |
| 194 | `UI/Names.lua` | `Features/Roster/Names.lua` |

### `Features/Search/` (3)

| Load no. | Old path | New path |
|---:|---|---|
| 91 | `Modules/Search.lua` | `Features/Search/Search.lua` |
| 154 | `UI/ClearBox.lua` | `Features/Search/ClearBox.lua` |
| 157 | `UI/SearchBox.lua` | `Features/Search/SearchBox.lua` |

### `Features/Tour/` (2)

| Load no. | Old path | New path |
|---:|---|---|
| 140 | `UI/Onboarding.lua` | `Features/Tour/Onboarding.lua` |
| 181 | `UI/Tour.lua` | `Features/Tour/Tour.lua` |

### `Features/Web/` (4)

| Load no. | Old path | New path |
|---:|---|---|
| 70 | `Modules/CompanionExport.lua` | `Features/Web/CompanionExport.lua` |
| 71 | `Modules/CompanionImport.lua` | `Features/Web/CompanionImport.lua` |
| 72 | `Modules/SiteLoot.lua` | `Features/Web/SiteLoot.lua` |
| 106 | `UI/WebPanel.lua` | `Features/Web/WebPanel.lua` |
