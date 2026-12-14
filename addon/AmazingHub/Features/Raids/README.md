# Raids

The Raids tab. Members sign up for the week's raids (Organisation > My sign-up); officers plan the week (pool, draft,
the solver that fills the groups), publish it, run the raid night and close it. Also the hub's calendar and events,
cores, raiders, attendance, readiness and raid tools, and a card on the screen when something about the raids needs you
(RaidNews).

**Files, in load order**: the original hub's `CoreManager.lua`, `RaidTracker.lua`, `RaiderRoster.lua`, `GearAudit.lua`,
`Readiness.lua`, `Resistances.lua`, `RaidPlan.lua`, `Calendar.lua`, `GameCalendar.lua`, `RaidTools.lua`,
`ConsumableChecker.lua`, `SpecChecker.lua`, `RaidPlanPanel.lua`, `RaiderPanel.lua`, `CalendarPanel.lua`,
`CorePanel.lua`, `AuditPanel.lua`, `RaidToolsPanel.lua`, `RaidHUD.lua`; ours `OrgSolver.lua`, `Org.lua`, `OrgPool.lua`,
`OrgPlan.lua`, `OrgPlanning.lua`, `OrgDraft.lua`, `OrgWeek.lua`, `OrgNight.lua`, `OrgPanel.lua`, `RaidFixes.lua`,
`RaidNews.lua`.

**Joined to the rest** (cleanup C4b, wraps nothing): `DataCollector:GetBroadcastData` ends with `Org.Broadcasting`,
`StoreReceivedData` hands over to `Org.Storing`, `CommSystem:_Answer` ends with `Org.Answered`, `Calendar:GetUpcoming`
with `OrgPlan.Upcoming`; `CompanionImport:CanInvite` asks `OrgNight.CanInvite` first. `RaidFixes`: `Core/Compat.lua`'s
tooltip reads call `Readable`, `TradePartner` `WholeName`; `LootMaster`'s trade events hand over to `TradeShow` and
`TradeAccepted`. Tests: `hub_raids_hooks.lua` (on the whole hub).

**Saved data** (in `AmazingHubDB`, per guild unless said): `cores`, `raidTracker`, `raiders`, `calendar`,
`attendancePenalties`, `raidLeaderRanks`, `consumableChecks`, and `org` (inside it: `signups`, `mine`, `receipts`,
`plans`, `news` and the `cfgDoc`, `leadsDoc`, `guestsDoc`, `statsDoc` revisions); account-wide `AmazingHubDB.orgMine`.
Settings: `raidHUDDismissed`, `readyMinIlvlAt`.

**Messages**: hub sync domains `org` (sign-ups, plan, answers, stats: `shared/schema.md` 5b), `event` (calendar),
`guildcfg`; comm types `RAID_DATA`, `RAID_DELETE`, `RR`.

**Checks**: Open: `docs/dev/checks/raids.md` (raid organisation O1 to O5, the raid evening O6),
`docs/dev/checks/discord.md` (Sign-up round 2). `SMOKE_TEST.md` steps 10 to 12. Tests: `addon/tests/test_hub_raids.py`.
The raid night's Invite button still uses the website link's stepper (`Features/Web/`, `docs/dev/OPEN.md`).
