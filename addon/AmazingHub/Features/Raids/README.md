# Raids

The Raids tab. Members sign up for the week's raids (My sign-up); officers plan the week (pool, draft,
the solver that fills the groups), publish it, run the raid night and close it. Also the hub's calendar and events,
cores, raiders, attendance and readiness, and a card on the screen when something about the raids needs you
(RaidNews).

**Files, in load order**: the original hub's `CoreManager.lua`, `RaidTracker.lua`, `RaiderRoster.lua`, `GearAudit.lua`,
`Readiness.lua`, `Resistances.lua`, `RaidPlan.lua`, `Calendar.lua`, `GameCalendar.lua`,
`ConsumableChecker.lua`, `SpecChecker.lua`, `RaidPlanPanel.lua`, `RaiderPanel.lua`, `CalendarPanel.lua`,
`CorePanel.lua`, `RaidHUD.lua`; ours `OrgSolver.lua`, `OrgSeats.lua` (its last steps: who signed up first, second seats), `Org.lua`, `OrgAlts.lua` (one sign-up for all characters of a player), `OrgFix.lua`, `OrgPool.lua`,
`OrgPlan.lua`, `OrgRecord.lua`, `OrgOld.lua`, `OrgStrikes.lua`, `OrgEdit.lua`, `OrgSecond.lua`, `OrgPlanning.lua`, `OrgDraft.lua`, `OrgInbox.lua`, `OrgWeek.lua`, `NightLoot.lua`, `NightCard.lua` (draws one raid of Raid night by role), `OrgNight.lua`, `OrgForm.lua`,
`OrgSteps.lua`, `OrgPanel.lua`, `RaidFixes.lua`, `RaidNews.lua`, `OrgRemind.lua`; after the loot files `OrgReport.lua`.

**Joined to the rest** (cleanup C4b, wraps nothing): `DataCollector:GetBroadcastData` ends with `Org.Broadcasting`,
`StoreReceivedData` hands over to `Org.Storing`, `CommSystem:_Answer` ends with `Org.Answered`, `CommSystem:FullSync` (the Sync
button) calls `Org.SyncNow`, `Calendar:GetUpcoming`
with `OrgPlan.Upcoming`; `CompanionImport:CanInvite` asks `OrgNight.CanInvite` first. `RaidFixes`: `Core/Compat.lua`'s
tooltip reads call `Readable`, `TradePartner` `WholeName`; `LootMaster`'s trade events hand over to `TradeShow` and
`TradeAccepted`. Tests: `hub_raids_hooks.lua` (on the whole hub).

**Tabs** (admin, 2026-12-26): My sign-up, This week, Planning, Draft and Raid night are the Raids tab's own sub-tabs, made in
`Features/Roster/RosterFrame.lua` (`CreateRaidHubPanel`) from `OrgPanelFrame.viewList`; the old key `organisation` still
opens the screen that showed last. The calendar is a tab of the window (`CreateCalendarPanel`). Audit and Raid Tools are
gone; the readiness, enchant and spec modules stay, other screens read them. Tests: `test_hub_tabs.py`.

**Saved data** (in `AmazingHubDB`, per guild unless said): `cores`, `raidTracker`, `raiders`, `calendar`,
`attendancePenalties`, `raidLeaderRanks`, `consumableChecks`, and `org` (inside it: `signups`, `mine`, `receipts`,
`plans`, `news` (with `weekly`, the raid week of the last Thursday question to who is not signed up), `hours3` (the guild master's client
set raids to 3 hours once) and the `cfgDoc`, `leadsDoc`, `guestsDoc`, `statsDoc` revisions); account-wide
`AmazingHubDB.orgMine`. A draft's raid may carry `lock` (kept whole) and `fix` (its time stays), never sent; a sign-up `h` (raid hours), a
published raid `st` and `xt` (its own start hour, how much longer it could run); a sign-up `m` (competitive or relaxed) and `x`
(the officer who changed it), a raid `hand` (added by hand): `shared/schema.md` 8.
Settings: `raidHUDDismissed`, `readyMinIlvlAt`.

**Messages**: hub sync domains `org` (sign-ups, plan, answers, stats: `shared/schema.md` 5b), `event` (calendar),
`guildcfg`; comm types `RAID_DATA`, `RAID_DELETE`, `RR`.

**Rules in force** (moved from `docs/dev/archive/ORG_AUDIT.md` in cleanup C5):

- Every raid night is recorded without a click (`OrgRecord.lua`; admin, 2026-12-26): seats, answers and who was in the group, on
  officers' clients only; facts are stored, `Record.Result` says what they mean. `OrgPlan.lua` tells it of plans and answers,
  `RaidTracker.lua` of who is there (`Seen`) and of a raid's end (`Ended`). Close the night stays as it was.
  Who was paid for a boss was there too (`Record.FromPoints`).
- A raid without an officer (`OrgReport.lua`; admin, 2027-01-02): the hub of a Veteran or the raid's lead sends who was there and when, the
  bosses, the drops and the answers no officer heard, and keeps them until an officer's hub says it has them. Which rank may pass on what:
  `Rep.Limit`, Settings > Officers. Reports only add (`Record.Reported`, `RaidDrops.Merge`); never open the old `RAID_DATA` to
  members, it takes over whole attendance tables. Raid night shows for `Rep.SeesNight`. Tests: `hub_raid_report.lua`.
- What declines and no-shows cost (`OrgStrikes.lua`; admin, 2026-12-26: "Both ends"): worked out when read, stored nowhere, shown
  in Leadership > Data. In the roster (`w_reliable`, 0 to 50, 8 by default, 0 = off): ten strikes take the whole weight off a seat's
  worth, and on the finished week strikes come before the sign-up's time (`before` in `OrgSolver.lua`): sat out and none, then
  the fewer, then sat out, then the earlier. A seat is never left empty for it. Only the officer's draft names the reason. The website does the same in `web/amazing_web/reliability.py`: change both,
  and `addon/tests/strikes_cases.json`.
- Unusual sign-ups (`OrgUnusual.lua`; admin, 2026-12-28): three "no" to set raids in 4 weeks; three raids in 8 weeks and not signed up
  now; a seat without an answer a day before; "no" on every day of the next open week. The player's own hub works it out and adds a
  friendly line to the raid news card (each raid or week once, the others every 14 days at most); nothing is sent. Officers: Leadership > Data > Unusual.
- A member's sign-up travels with their member data and is stored under the sender's key (`Org.Storing`; the key is
  built from the sender's name), so nothing in it can name another character. Officers pass copies among themselves
  (`relay`, sent only by officers); a copy replaces a held sign-up only when it is newer (`Org.Store`, `Org.Newer`).
- Officers correct a member's sign-up or take it off (`OrgFix.lua`; admin, 2026-12-16): a newer record with the officer's
  name in `x`, sent as a `relay` of one. The member's hub takes it only from an officer (`Fix.Take`) and says who did it; the
  member's next Save is newer and drops `x`. Guests are never changed here.
- From the website (`OrgInbox.lua`; admin, 2026-12-25; `shared/schema.md` 10): sign-ups (marked `web`), published weeks and
  answers from `Inbox.lua` go through the same merges as another officer's message (`Org.Store`, `Plan.FromWebsite`), 45 to 90 s
  after login; an officer's hub passes on what was new, a member's hub takes only its own sign-ups. Never a chat line.
- Competitive or relaxed (`m`; admin, 2026-12-16) is a wish: `w_style` per raid counts in the solver at most once, below
  an open seat and who signed up first. Both or neither = no preference (`Org.StyleOf`).
- The draft by hand (`OrgEdit.lua`; admin, 2026-12-16): `Plan.Choices` offers every role a player named; a raid with `hand` or
  `second` may hold players with a seat in that size already, but never two raids on one night; such raids are kept whole on
  Propose again, a second night's first one too.
- The number shown (`Plan.Numbers`, `Plan.Label`, `Plan.Title`; admin, 2026-12-28): one count a week by start; never stored, and
  never `gid` + 1. The same rule: `numbers` in the bot's `raidpost.py` and the website's `raidweek.py`, `builder.js`.
- After 12 weeks a night's record becomes two lists, who came and who did not (`OrgOld.lua`; admin, 2026-12-28), for good.
- "Extend" (`OrgSecond.lua`; admin, 2026-12-28): the same group on another day, best day first, on every raid of the draft and of
  the published plan; a raid that is not published yet may move to a better pair of days.
- A raid's time by hand (admin, 2027-01-01): "at ..." beside **Add a raid** and the time on each card of the draft, whole hours
  (`Plan.SetStart`, `Plan.StartOptions`). `raid.fix` is the draft's own mark, never sent: "hand" = an officer's, "pub" = it was
  published with this time. `Plan.SetWindows` leaves a fixed time alone; without it a raid starts when most of its members can.
- "All on one page" (`Steps.OnePage`, saved as `org.onePage` on this PC; admin, 2027-01-01): the same pages under each other, without
  the overview; the dates need no answer there. "Step by step" goes back; what is filled in stays.
- My sign-up (`OrgSteps.lua`; admin, 2026-12-26): one question a page, `OrgForm.Missing` says what a page still needs, and nothing
  is filled in for a first sign-up. Signed up: the overview; its calendar's changes wait for Save, or for
  the page or the window to close: `leave` saves them then, also at `/reload` and logout (admin, 2026-12-28). An unfinished first
  sign-up is kept as a draft on this PC (`org.news[key].draft`, `OrgForm.KeepDraft`, never sent); one left on the last page with
  everything answered is saved. Next/Save stand under the last answer, on the left (`placeFoot`).
- An answer in the calendar is the seat's answer in This week and the other way round (`Calendar:Rsvp`, `Plan.FromCalendar`,
  `Plan.Answer`; admin, 2026-12-28); "Tentative" leaves the seat's answer alone.
- The officers' Edit is
  `OrgPanel.lua`'s one-page form. `news[key].steps`: this character went through the steps once.
- The reminder (`OrgRemind.lua`; same day; since 2027-01-01 with a line about the own wishlist and a button to it, `Remind.WishText`): `remindDays` after `ok`, shown by RaidNews's timer when its card is not up; it shows the
  next week that is not published. `news[key].later` = "Later" was pressed; `news[key].noraid` = "I don't raid" on the weekly card.
- Withdrawing is a record of its own, `{ v, at, off = true }` (`Org.Withdraw`): a field left out never clears a
  receiver's copy.
- Officers' documents (`cfg`, `leads`, `guests`, `stats`, `su` and the published plans; `Org.DocNewer`): the higher
  revision wins, then the later time, then the name, so two officers who changed the same thing while apart still end
  with one answer on every client.
- Calendar events made from the plan: note at most 500 characters, title at most 60 (`Plan.NOTE_MAX`, `Plan.TITLE_MAX`:
  the hub's event editor cuts longer ones). The calendar has no catch-up of its own, so officers re-send the plan's
  events at most every 10 minutes (`Plan.RESEND_EVERY`).
- Invites only from a click, by the group's leader or an assistant, for a roster marked `amzOrg` (`OrgNight.CanInvite`):
  on WoW: Forever an invite started from an event printed but invited nobody (`Compat.NeedsClick`).
- Saving a sign-up writes its roles into the hub's own "my roles" (`AmazingHub:SetMyRoles`: the roster's Roles column,
  the group finder).
- Raid days, weeks and times are on the server's clock: `GetServerTime()` plus the realm offset (`Org.Today`,
  `Org.DateKey`, `Org.ServerClock`) or `Compat.EpochOfRealm`; never `date()` in local time.

- Raid hours (admin, 2026-12-15) never decide who is seated: the solver knows nothing of time; `Plan.SetWindows` sets
  each raid's window after seating, and again on every look at the draft as seats change by hand.
- A raid's day runs from 10:00 to 09:59 (`Org.DAY_START`, `Org.DayHours`, `Plan.When`; admin, 2026-12-15): an earlier start hour is
  the night after. The bot's raid posts work dates out the same way (`bot/guildledger_bot/community/raidpost.py`, one test for both).
- "I would like to raid with" holds up to three members (`b`, `b2`, `b3`); together they weigh what one name
  alone does, shared equally (`OrgSolver.lua`, `S.friends`). An older officer's pack reads only `b`.
- Raid night has two pages, Raid and Loot (`NightLoot.lua`, which only shows and opens what Loot owns); the Raid page asks
  `PlayerSetup.Without` who runs no raid addon.
- A raid kept whole (`lock`) never reaches the solver: `Plan.ApplyLocks` marks its members busy that night and size
  beforehand, `Plan.Renumber` keeps its group number free, Propose puts it back as it was.

**Checks**: Open: `docs/dev/checks/discord.md` (Sign-up round 2, DR). Passed (2026-12-24): `docs/dev/archive/checks-done-2026.md`
(raid organisation O1 to O5, the raid evening O6, OF, ND). `SMOKE_TEST.md` steps 10 to 12. Website rounds: `docs/dev/checks/web.md`.
Tests: `addon/tests/test_hub_raids.py`, `test_hub_org_fix.py`, `test_hub_inbox.py`.
The raid night's Invite button still uses the website link's stepper (`Features/Web/`, `docs/dev/OPEN.md`).
