# Leadership

The Leadership tab, for officers only: ranks and the inactivity report, bulk actions, the moderation alerts and
anti-flood, warnings and the disciplinary record, the ban list, the newcomer's quarantine, the guild's rules, notes and
marks (join dates in the guild notes, the safe list, nicknames), who plays without the hub, and the trial tracker (no
tab of its own: it opens nowhere since C3).

**Files, in load order**: the original hub's `MemberMarks.lua`, `NoteDates.lua`, `BanList.lua`, `Discipline.lua`,
`ModAlerts.lua`, `ModFlood.lua`, `Newcomer.lua`, `GuildRules.lua`, `TrialTracker.lua`, `GuildManager.lua`,
`ModPresets.lua`, `BulkActions.lua`, `AddonReminder.lua`, `WarnDialog.lua`, `UI/ModAlerts.lua`, `BulkPanel.lua`,
`RemindPanel.lua`, `MarksPanel.lua`, `ManagementPanel.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): `banList`, `discipline`, `managementLog`, `modAlerts`,
`modPresets`, `reminders`, `trials`.

**Messages**: hub sync domains `ban`, `discipline`, `modalert`, `reminder`, `guildcfg`; comm type `TR`.

**Checks**: Open: `docs/dev/checks/hub.md` (Hub round U3, the Leadership tab). `SMOKE_TEST.md` step 6. the original
hub's own checks for these modules run in `test_hub.py` (several only with the developer addon, `DEV_ONLY`). Tests:
`addon/tests/test_hub_leadership.py`.
