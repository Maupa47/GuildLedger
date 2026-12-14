# Groups

The Groups tab: groups being formed (a leader lists the activity and the open spots), who is looking for a group, and
the pug check ("do I know this player?").

**Files, in load order**: the original hub's `LFGBoard.lua`, `Groups.lua`, `PugInspector.lua`, `UI/PugInspector.lua`,
`GroupsPanel.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): `lfgBoard`, `lfgGroups`, `lfgPrefs`.

**Messages**: comm type `LFG`.

**Rules in force** (decision 7 of 2026-11-24; moved from `docs/dev/archive/HUB_AUDIT.md` in cleanup C5): only with the
developer addon (`AmazingHubDevFeatures`): posting a group into guild chat and the automatic invite (`LFGBoard.lua`,
`Groups.lua`; `GroupsPanel.lua` hides both options).

**Checks**: `SMOKE_TEST.md` step 6. No test of ours yet; the original hub's `groups*.lua` checks run with the developer
addon (`DEV_ONLY`).

`Data/GroupActivities.lua` loads just before `Groups.lua`. The pug check's panel shares its module's name, so it sits
in `UI/`.
