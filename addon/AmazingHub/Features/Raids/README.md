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

**Rules in force** (moved from `docs/dev/archive/ORG_AUDIT.md` in cleanup C5):

- A member's sign-up travels with their member data and is stored under the sender's key (`Org.Storing`; the key is
  built from the sender's name), so nothing in it can name another character. Officers pass copies among themselves
  (`relay`, accepted only by officers); a copy replaces a held sign-up only when it is newer (`Org.Store`, `Org.Newer`).
- Withdrawing is a record of its own, `{ v, at, off = true }` (`Org.Withdraw`): a field left out never clears a
  receiver's copy.
- Officers' documents (`cfg`, `leads`, `guests`, `stats`): the higher revision wins, then the later time, then the name,
  so two officers who changed the same thing while apart still end with one answer on every client.
- Calendar events made from the plan: note at most 500 characters, title at most 60 (`Plan.NOTE_MAX`, `Plan.TITLE_MAX`:
  the hub's event editor cuts longer ones). The calendar has no catch-up of its own, so officers re-send the plan's
  events at most every 10 minutes (`Plan.RESEND_EVERY`).
- Invites only from a click, by the group's leader or an assistant, for a roster marked `amzOrg` (`OrgNight.CanInvite`):
  on WoW: Forever an invite started from an event printed but invited nobody (`Compat.NeedsClick`).
- Saving a sign-up writes its roles into the hub's own "my roles" (`AmazingHub:SetMyRoles`: the roster's Roles column,
  the group finder).
- Raid days, weeks and times are on the server's clock: `GetServerTime()` plus the realm offset (`Org.Today`,
  `Org.DateKey`, `Org.ServerClock`) or `Compat.EpochOfRealm`; never `date()` in local time (the rest of the hub uses
  local time only to show a date).

**Checks**: Open: `docs/dev/checks/raids.md` (raid organisation O1 to O5, the raid evening O6),
`docs/dev/checks/discord.md` (Sign-up round 2). `SMOKE_TEST.md` steps 10 to 12. Tests: `addon/tests/test_hub_raids.py`.
The raid night's Invite button still uses the website link's stepper (`Features/Web/`, `docs/dev/OPEN.md`).
