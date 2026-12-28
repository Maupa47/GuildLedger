# Leadership

The Leadership tab, for officers only: ranks and the inactivity report, bulk actions, the moderation alerts and
anti-flood, warnings and the disciplinary record, the ban list, the newcomer's quarantine, the guild's rules, notes and
marks (join dates in the guild notes, the safe list, nicknames), who plays without the hub, and the trial tracker (no
tab of its own: it opens nowhere since C3).

**Files, in load order**: the original hub's `MemberMarks.lua`, `NoteDates.lua`, `BanList.lua`, `Discipline.lua`,
`ModAlerts.lua`, `ModFlood.lua`, `Newcomer.lua`, `GuildRules.lua`, `TrialTracker.lua`, `GuildManager.lua`,
`ModPresets.lua`, `BulkActions.lua`, `AddonReminder.lua`, `WarnDialog.lua`, `UI/ModAlerts.lua`, `BulkPanel.lua`,
`RemindPanel.lua`, `MarksPanel.lua`, `ManagementPanel.lua`, `SyncPanel.lua` (who has the addon and which version; until
2026-12-26 Raids > Audit > Sync); ours `PlayerSetup.lua`,
`DataPanel.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): `banList`, `discipline`, `managementLog`, `modAlerts`,
`modPresets`, `reminders`, `trials`.

**Messages**: hub sync domains `ban`, `discipline`, `modalert`, `reminder`, `guildcfg`; comm type `TR`.

**Rules in force** (decision 7 of 2026-11-24; moved from `docs/dev/archive/HUB_AUDIT.md` in cleanup C5): only with the
developer addon (`AmazingHubDevFeatures`): the bulk actions, reminders and chat alerts sub-tabs (`ManagementPanel.lua`;
also `/amazing`'s bulk commands and the member card's bulk button), the chat alert modules (`ModAlerts`, `ModFlood`,
`Newcomer`: their login catch-up would read the guild chat history next to GuildLedger), reminder whispers
(`AddonReminder.lua`) and whispered warnings (`Discipline.lua`, `WarnDialog.lua`: without the developer addon a warning
is only recorded).

**Addons and look** (`PlayerSetup.lua`, admin, 2026-12-15): each client says in its member data (field `setup`, `shared/schema.md` 5b)
whether DBM or BigWigs runs and which look it wears; no other addon is named. Officers see it here and on Raid night.

**Data** (`DataPanel.lua`, admin, 2026-12-26): what the hub records and showed nowhere, as five tables with a copyable export:
raiders (declines, no-shows, strikes), raid nights, loot and points, sign-ups, and unusual sign-ups (2026-12-28; rules in `Features/Raids/OrgUnusual.lua`). It reads only; "Excuse", "Was there" and "Undo"
write an officer's word into the raid's record (`Features/Raids/OrgRecord.lua`, `Record.Say`), which the other officers get.

**Checks**: round DT in `docs/dev/checks/raids.md`. Passed (2026-12-24): `docs/dev/archive/checks-done-2026.md` (Hub round U3, the Leadership tab; ND-14, ND-15). `SMOKE_TEST.md` step 6. the original
hub's own checks for these modules run in `test_hub.py` (several only with the developer addon, `DEV_ONLY`). Tests:
`addon/tests/test_hub_leadership.py`.
