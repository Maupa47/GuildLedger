# Raid organisation — build instructions for Claude Code

Revision 1, 2026-12-01. Checked against this repository at commit `535a4f9` (pack, companion and bot 0.8.0; hub
pinned to GuildOS 1.40.0). Extends `CLAUDE.md`; the rules of `docs/dev/archive/PLAN_COMMUNITY.md` section 5 stay
(no invented API, never edit `addon/AmazingHub` by hand, nothing on the player's behalf by default, a budget row
before every new message kind, tests with synthetic data, stop after each phase). Save this file as
`docs/dev/organisation-instructions.md`.

A second file, `docs/dev/loot-instructions.md`, is built alongside. Both change `tools/rebrand-hub.py` and
`addon/hub-extra/PackTweaks.lua`: one phase of one file per session, never two sessions at once.

A working prototype of the solver comes with this file: `tools/roster-sim/solver.py` and
`tools/roster-sim/sim.py` (Python, standard library only). The admin puts both into the repository before the
first session. If they are missing, ask; do not write the solver from this text alone.

---

## 1. Why

The guild has 50 to 60 raiders at the start and expects more. Three raids open on Wednesday 2026-12-09: one for
10, one for 20 and one for 40 players, each once a week per character. Finding nights that suit enough people,
with two tanks and two healers per ten and a raid lead per group, is the hard part, and it changes weekly while
the roster forms and over the holidays.

Wanted: every raider says once who they are and when they can; an officer lets the addon propose the week's
raids, adjusts and publishes; raiders confirm or cancel; the raid lead invites with a click. The hub already has
pieces of this (a calendar with answers, raid teams, a raiders list, a roster import with invites) but they do
not connect. One new sub-tab, **Raids > Organisation**, becomes the front for all of it.

## 2. Decisions (admin, 2026-12-01) — write them into `docs/dev/DECISIONS.md`

| # | Decision |
|---|---|
| 1 | Sign-up happens in the addon. Discord comes later. |
| 2 | A raider names one to three roles in order of preference. Whoever names tank or healer must name a second role. |
| 3 | "I can lead a raid" is a tick; an officer approves it. Every raid needs one approved lead. |
| 4 | A raider picks which raids they want (10, 20, 40) and how many nights a week at most. |
| 5 | Availability: per weekday one of four states, **want**, **can**, **backup only**, **no**. A single date can override the weekday, in either direction (blocked, or free although the weekday says no). |
| 6 | Raids run 20:00 to 22:00 server time. A group that wants to start earlier or go on longer agrees on that itself. |
| 7 | The raid week runs from the weekly reset (Wednesday) to Tuesday. An officer publishes the next week, normally on Friday evening. The first week is published later (Monday 2026-12-07). |
| 8 | Seats: 10 = 2 tanks, 2 healers; 20 = 3 to 4 tanks, 4 healers; 40 = 4 to 6 tanks, 8 healers; the rest damage. Officers can change the numbers. |
| 9 | The 40 is planned first, then the 20s, then the 10s. |
| 10 | A raid is published only with a minimum of its seats filled from the guild: 40: 60 %, 20: 90 %, 10: 90 %. Settings. |
| 11 | Seats the guild cannot fill stay open; the raid lead fills them with outside players. |
| 12 | A 10 should have at least six different classes. |
| 13 | Two ways to solve a week: **fresh** (everything anew; for the start, holidays, big changes) and **keep groups** (last week's groups and nights stay, only holes are filled). |
| 14 | Groups are balanced by gear for now. A stacked first group comes later, when the officers can judge skill. Not in this plan. |
| 15 | Whoever sat out last week is placed first. |
| 16 | A seated raider can say "can't make it"; the raid lead then sees the backups for that night and role. A sign-up that arrives after the week was published is a backup for that week. |
| 17 | Everyone who asked for a raid and got none sees a reason in plain words. |
| 18 | A raider may name one person they would like to raid with. |
| 19 | Confirmations, cancellations and no-shows are counted from the first week. |
| 20 | A second night for a raid that was not finished is a switch per raid size, off for now. |
| 21 | Everyone sees the Raids tab. Signing up needs a character of level 58 or higher. |
| 22 | The weights of section 7 are settings the officers can change. |

Defaults chosen by the author of this file (tell the admin; change if they say so):

- One sign-up per player, for one character. Alts come later.
- A raider is seated only at the level a raid asks for (the hub's level cap, 60). Signing up at 58 or 59 is for
  planning; the reason shown is "not level 60 yet".
- A sign-up counts while it was confirmed in the last 21 days and the character was seen online in the last 14.
- The class rule applies to 10s only.

## 3. Words

**Sign-up** = what a raider tells the guild (roles, raids, nights). **Pool** = everyone with a valid sign-up.
**Plan** = one raid week's raids with their seats. **Draft** = a plan only the proposing officer sees.
**Seat** = one place in a raid: a player and a role, or open. **Backup** = someone free that night who holds no
seat in that raid. **Raid lead** = the approved lead seated in a raid; has an officer rank (admin, 2026-12-01).

## 4. What the analysis found (build on these, do not rediscover them)

1. **The Raids tab** is the feature `raids` (`UI/Features.lua`) with the sub-tabs `sessions`, `raiders`, `cores`,
   `audit`, `raidtools`, built by `AmazingHub:CreateRaidHubPanel` (`UI/RosterFrame.lua`) from a local `SUBTABS`
   table. A new sub-tab therefore needs a patch: one more panel, one more row, and the feature's `subs`. The tab
   is off by default in the pack: `AmazingHub.OFF_BY_DEFAULT = { raids = true, … }` in `hub-extra/PackTweaks.lua`,
   applied while a player never touched the switch.
2. **Pieces that exist:**
   - `Modules/Calendar.lua`: officers create events and series, members answer yes, tentative or no with a role
     (`Calendar:Create(title, when, size, note, kind, shareAlliance)`, `Calendar:Update(id, …)`,
     `Calendar:Cancel(id)`, `Calendar:Rsvp(id, status, role)`, `Calendar:GetComposition(e)`); sync domain `event`
     with the member action `rsvp`. Shown under Guild > Calendar and in the Now page's "Next raid" widget.
   - `Modules/CoreManager.lua`, `UI/CorePanel.lua`: raid teams ("cores") with roster, bench, requests, an own
     loot rule and points pool; core sign-up.
   - `Modules/RaiderRoster.lua`, `UI/RaiderPanel.lua`: an officers' list of raiders with roles. A member's own
     roles are `AmazingHub.db.profile.prefRoles`, sent in their member data.
   - `Modules/Readiness.lua`: `Readiness.FOREVER_RAIDS` = Barrow Deeps (10), Hyjal Summit (20), Onyxia's Lair
     (40), opening 2026-12-09 00:00 UTC; the door to a raid is the level cap; Onyxia's Lair also asks for the
     Drakefire Amulet, which the addon cannot read.
   - `Modules/RaidTracker.lua`: raid nights and attendance; the lockout week from the region's reset
     (`RaidTracker:GetWeekNum(timestamp)`, `WeekStart(weekNum)`, `ResetOrigin()`).
   - `Modules/CompanionImport.lua`: takes a roster made on upstream's website and invites, converts to a raid
     and arranges the groups from one click. Hidden in our pack with the Web tab; the helpers
     `Compat.InviteUnit`, `Compat.ConvertToRaid`, `Compat.SetRaidSubgroup` are in `Core/Compat.lua`.
   - `hub-extra/NowWidgets.lua` (the Now page's widgets) and `hub-extra/ServerClock.lua` (the server's wall
     clock from `C_DateAndTime.GetServerTimeLocal`, with a fallback).
3. **A member's own data** is broadcast only by that member's client (`CommSystem:BroadcastMyData`, the payload
   from `DataCollector:GetBroadcastData()`), every few minutes and when asked. Receivers keep every key of it
   under the envelope's sender (`DataCollector:StoreReceivedData`, into `db.members[key]`), so nobody can write
   somebody else's record. Nobody passes another member's record on.
4. **A request for all data** is answered at most every 120 seconds (`CommSystem.ANSWER_GAP`); officers add their
   backfills in `CommSystem:_Answer`.
5. **`Modules/SyncService.lua`:** `Publish(domain, action, data, opts)`, `On(domain, fn)`, revisions
   (`NextRevision`, `ShouldApply`, `SetRevision`), and the tables `OFFICER_DOMAINS`, `GUILD_ONLY_DOMAINS`,
   `MEMBER_ACTIONS`, `RANKED_ACTIONS` as fields of the module: an own file can add a domain without a patch.
   Officer = guild rank index up to `settings.officerMaxRank`.
6. **Gear:** a member's data carries their gear with item levels; `DataCollector:CalculateAvgIlvl` exists.
7. **Chat:** on Forever a chat line needs the player's click, and the pack is quiet by default. Nothing in this
   plan writes to chat.

## 5. What the simulation found

`tools/roster-sim/sim.py` makes up guilds (each raider free on about 3.3 nights a week, about 8 of 60 can tank,
17 can heal, 7 leads) and solves them. Averages over 150 to 300 guilds of 60, with section 2's numbers:

| Measure | Result |
|---|---|
| The 40 | forms in 95 % of weeks with about 28 seats from the guild |
| 20s | 1.5 groups, 30 seats |
| 10s | 2.9 groups, 28 seats, 2.0 of them full |
| Seats on a "want" night | 62 % |
| Raiders in their first role | 89 % |
| Classes in a 10 | 6.8; under six in about one group in twenty |
| Raiders with no raid | 9 to 10 |
| Time for one solve / the best of 31 | 4 ms / 0.12 s in Python (60 raiders); 21 ms / 0.75 s (150) |

Lessons that shaped the design, each measured:

- With the 10s planned first the 40 forms in 10 % of weeks. The order 40, 20, 10 is right.
- Tanks limit the 10s; a 40 fills from the guild alone only from about 90 raiders. Show the bottleneck.
- A bonus for staying with last week's group keeps 5 of 10 together; rebuilding from last week's groups keeps 7
  of 10 at the same number of seats. Hence the two modes of decision 13, and no "stay" weight.
- Solving 30 more times with a little chance in each choice and keeping the best week adds about 4 seats.
- Swapping same-role players between groups narrows the gear gap between 10s from 2.7 to 1.9 item levels, free.
- Lowering the weights does not fill more seats; who is free on a night does.

## 6. Rules (additions to `CLAUDE.md` 10 and the community plan's section 5)

1. **Own files in `addon/hub-extra/`** (add them to `EXTRAS`): `Org.lua` (data and sync), `OrgSolver.lua` (the
   solver), `OrgPanel.lua` (the screens), `OrgNight.lua` (invites and the night's counts). Patches only for the
   sub-tab of section 4 item 1 and where O0 finds no hook; each applies exactly once.
2. **`OrgSolver.lua` is pure:** plain tables in, plain tables out; no game call, no frame, no saved data, no
   global. It runs under lupa in the tests exactly as in the game.
3. **The solver proposes, an officer decides.** Nothing is published without an officer's click, and every seat
   of a draft can be changed by hand.
4. **A member writes only their own sign-up and their own answers.** Everything else in this feature is written
   by officers and refused from anyone else.
5. **Budgets first:** every message kind of section 8 gets its row in `shared/schema.md` section 5 before code
   (who sends, how often, bytes, the worst case per minute for 1000 members).
6. **Names are opaque.** A player is a key as the hub makes it; never split a name.
7. **Server time everywhere** a raider reads a time or a date, said so beside it.
8. **Mixed versions:** a member on pack 0.8.0 must see no error, and must still see a published raid (section 9,
   the calendar note).
9. After each phase: tests green, the checks a person must run added to `docs/dev/INGAME_TESTS.md`, `STATUS.md`
   updated, a summary, then **stop and wait**.

## 7. The solver (`OrgSolver.lua`, from `tools/roster-sim/solver.py`)

Port the prototype function by function; keep its names. Where this text and the prototype differ, the prototype
is right and this text is corrected. Two things are not ported: the weight `stay` and the `old_gids` argument
(kept at zero in the prototype; keep groups replaced them). Three are new here and marked: the level reason,
pinning a raider, and running the tries across frames.

**In:** the pool (per raider: key, class, roles in order, lead approved, raids wanted, nights at most, seven
states for the week's nights after the date overrides were applied, gear level, sat out last week, the person
they would like to raid with), the settings (templates, minimums, weights, tries), the mode, last week's plan
(for keep groups and for "sat out"), pins, a seed.

**Out:** the raids, each with its night, its seats (key and role), its open seats by role and whether it is
full; per raider and raid size a reason when they got none; the backups per night; the week's value.

**Hard rules, never broken:** a raider is seated only on a night marked want or can; at most once a night; at
most their nights a week; once per raid size a week; only in a role they named; tanks at most the template's
maximum, healers at most its number; a raid has an approved lead, at least one tank, one healer and its minimum
of guild seats, else it is not formed.

**Weights (defaults; settings):**

| What | Points |
|---|---|
| Seated on a "want" night | 10 |
| Seated on a "can" night | 3 |
| First, second, third choice of role | 4, 2, 0 |
| Sat out last week | 8 |
| The person they asked for is in the raid | 5 |
| A new class in a 10 with fewer than six | 20 |
| A new class in a 10 with six or more | 3 |
| Someone who could tank or heal is used as damage while those are short (10s and 20s) | -6 |
| An empty tank or healer seat | -15 |

**Building one raid** for a size and a night (`build_roster`): the candidates are everyone the hard rules allow.
Seat the lead first, in the role they like best; then tanks up to the minimum; then healers; then everyone
else as damage, or as one more tank up to the maximum for those whose first role is tank. Each seat goes to the
candidate with the most points for it. Tank and healer seats nobody can fill stay open and are not given away.

**Building a size** (`solve_size`): build a raid for every night, take the best one that meets the minimum, seat
its people, repeat until no night yields a raid.

**A week** (`solve`): sizes in the order 40, 20, 10; after each size the balance step (`balance`): swap two
raiders of the same role between two raids of that size when it brings the raids' gear levels closer and costs
nothing (both free on the other night in the same state or a better one, no lead, no wished-for pair, no 10
falling under six classes).

**The best of several** (`solve_best_of`): the plain solve, then `tries` more (default 30) with a random 0 to 4
points added to every seat's score; keep the week worth most (`plan_value`). One seeded generator written in
Lua, so a seed gives the same week on every client.

**Keep groups** (`solve_repair`): for each of last week's raids, in the same order of sizes: same night, same
group number; everyone who can still come keeps seat and role; then fill as above. Raids that no longer meet
the minimum are dropped; new raids are formed from whoever is left.

**Pins:** a raid's night can be pinned (only that night is tried; the prototype's `pinned`). New here: a raider
can be pinned to a raid and role (seated first, like a kept member) or kept out of a raid.

**Reasons** (`why_not`; the first is not in the prototype): "not level 60 yet", "maximum nights reached", "no
free night left", "no raid on your nights", "no seat in your roles", in that order of checking.

**In the game** the tries run one per frame, with a progress line; the window stays usable.

Tests (`addon/tests/hub_org_solver.lua`, driven from `test_hub.py`):

- hand-made cases with the expected plan spelled out: one 10 that fills exactly; a second tank missing (seat
  stays open); a healer whose first role is taken plays their second; the minimum not met (no raid, reasons);
  a pinned night; a pinned raider; keep groups with one member gone;
- `tools/roster-sim/sim.py` gains a command that writes 30 made-up guilds as JSON fixtures: on each the Lua
  solver's plan obeys every hard rule, and its value is within 5 % of the prototype's plain solve or above;
- the same seed gives the same plan twice; 150 raiders solve in under 50 ms per try under lupa.

## 8. Data and how it travels (`Org.lua`)

**A. The sign-up** is the member's own and rides in their member data as one field `org` (wrap
`DataCollector:GetBroadcastData`; receivers store it by themselves, section 4 item 3). No new message kind.
Keep it small:

```lua
org = {
  v = 1,
  at = 1796500000,      -- server time of the last change
  ok = 1796500000,      -- server time of the last "still right" (stale after 21 days)
  r = "TD",             -- roles in order: T, H, D
  l = true,             -- offers to lead (nil when not)
  s = 7,                -- raids wanted: 1 = the 10, 2 = the 20, 4 = the 40, added up
  n = 3,                -- nights a week at most
  w = "WCNNWCB",        -- the week from the reset day: W want, C can, B backup only, N no
  d = { ["20261224"] = "N", ["20261229"] = "W" },   -- single dates, server calendar; past ones dropped; 20 at most
  b = "Name Surname",   -- would like to raid with (nil when nobody)
  off = true,           -- withdrawn (nil when signed up)
}
```

Where it is saved on the member's own PC, and how "one sign-up per player" is held when a second character of
the same account opens the screen, is decided in O0 from the hub's saved-data layout.

A receiver ignores an `org` field whose sender is below the minimum level in the guild roster (setting
`minLevel`, default 58), who named tank or healer without a second role, or whose fields are out of range.

**B. Officers pass sign-ups on.** A member and an officer are not always online together, so an officer's
client relays what it holds: domain `org`, action `relay`, to whoever asks (below). A relayed sign-up never
replaces a newer one that came from the member themself.

**C. Receipt.** When an officer's client stores a sign-up that is new to it, it notes key and `at` and
publishes the notes as one `seen` message, at most once a minute. A member's client that finds its own key with
its current `at` shows "Received by <officer>".

**D. What officers write** (domain `org`, added to `SyncService.OFFICER_DOMAINS`), each with a revision:
`cfg` (the settings), `leads` (approved leads), `plan` (one raid week, whole, a new revision on every change),
`stats` (section 9).

**E. What members write** (`SyncService.MEMBER_ACTIONS.org = { answer = true, want = true }`):
`answer` = { week, raid, "yes" or "no", time }, accepted only from the holder of a seat in that raid;
`want` = "send me what I lack", see F.

**F. Catching up without flooding.** In `CommSystem:_Answer` (wrap it) an officer adds one small `digest`:
the revisions of `cfg`, `leads`, `stats` and of this and next week's plans, and a count and checksum of the
sign-ups held. A client that lacks something sends `want` naming it; one officer answers after a random 1 to 5
seconds unless it heard another officer answer the same. Nobody sends a plan that was not asked for, except on
publishing it.

**G. Settings** (`cfg`): `minLevel` 58, `seatLevel` (the level cap), the slot ("20:00", 2 hours), templates,
minimums, weights, tries 30, mode, stale days 21 and 14, second night per size (all off), which old sub-tabs
show (O0 item 6).

**H. A plan:** week (the lockout week's number and its first day), revision, who published and when, the mode;
raids (id, size, group number, night, the raid's name from `Readiness.FOREVER_RAIDS` by size, the lead, seats
with key, role and answer, open seats by role, pinned or not, the calendar event's id); backups per night;
reasons per raider and size. A draft is the same table kept only on the officer's PC.

## 9. Screens and flow (`OrgPanel.lua`, `OrgNight.lua`)

**Raids > Organisation** is the first sub-tab, for everyone, with three views.

**My sign-up.** Below level 58: one line, "Sign-up opens at level 58. You are level N.", and the published week
to read. From 58:

- roles: three slots filled in order by clicking tank, healer, damage; "I can lead a raid";
- raids: three ticks; under the 40 the hint about the Drakefire Amulet;
- nights a week at most: 1 to 7;
- the week as seven buttons from the reset day, each click stepping want → can → backup only → no, with a legend;
- single dates: the next six weeks as a small calendar; a click steps a date through "as the weekday", want,
  can, backup only, no; overridden dates are marked;
- with fewer than three nights on want or can in a week: "With three or more nights we can place you much more
  easily.";
- "I would like to raid with" (a guild member's name, picked from the roster);
- **Save**; a status line ("Saved. Received by Kiwi, 21:04 server time." or "Not received by an officer yet.");
  after 14 days a **Still right** button; **Withdraw**.

**This week** (and next, once published). My raids as cards: the raid, the night and date, 20:00 to 22:00
server time, group, lead, my role, and **I'll be there** / **Can't make it**. Where I am a backup. The reason
for each raid I asked for and did not get. Under it the whole plan to read: every raid with its seats and open
seats.

**Planning** (officers only):

- the week to plan (default: the next raid week);
- the pool in numbers: signed up, per first role, who can tank and heal, approved leads, stale sign-ups; one
  line naming the bottleneck ("8 can tank: enough for four 10s");
- nights against roles: per night how many are on want, can and backup, in all and per role;
- the list of sign-ups with a filter; approve or remove a lead; a raider's counts (section below);
- settings (section 8 G);
- **Propose** (mode: fresh or keep groups) makes a draft: the raids as cards side by side, each seat a row.
  A click on a seat: move to another raid, swap, take out, pin. **Add** lists who is free that night, best fit
  first. A raid's night can be changed and pinned. What breaks a rule is marked and named. The list of raiders
  without a raid shows each reason. **Propose again** keeps the pins.
- **Publish** after one confirmation.

**Publishing** writes the plan (section 8 D) and, per raid, one calendar event: title "<raid> · group N", the
night at 20:00 server time, the size, and a note that lists the seats by role and the open seats. A member on
an older pack sees the raid there. A changed plan updates its events; a dropped raid cancels its event.

**Answers.** A seated member's answer goes out as `answer` and, from the member's own client, also as the
calendar's own answer for that event. "Can't make it" opens the seat. The raid lead and the officers see open
seats on the Now page and in Planning, each with the backups for that night and role, best fit first, and **Put
in**, which republishes the plan. The new holder of a seat sees it on the Now page at their next login.

**The Now page** gets a widget "My raids": the next seated raid, and for a raid lead the open seats.

**The raid night** (`OrgNight.lua`): on the lead's card **Invite** invites every seated member who is online and
not in the group, and converts to a raid when needed (one click, out of combat, only for the group's leader or
an assistant). The card lists who is missing. With the second night switched on for that size, **Add a second
night** ranks the week's remaining nights by how many of the raid are free and publishes a second event with
the same seats.

**Counts** (`stats`, officers write): per raider how often they were seated, said yes, said no in time, said no
less than 12 hours before, did not come without a word, came. "Came" is read from the raid tracker's night
where it recorded one, else from who was in the lead's group at **Close the night** (a button on the card).

**The other sub-tabs.** Cores and Raiders overlap with this feature. O0 item 6 proposes which to hide in the
pack; the default is to hide both and keep Sessions, Audit and Raid Tools. Data stays.

## 10. Phases

Order of work: **O0, O2, O1, O3, O4, O5, O6.** The sign-up (O2) is built and released before the solver (O1), so
raiders can sign up while the rest is built (section 11).

### O0 — Read and report (docs only)

Write `docs/addon/ORG_AUDIT.md`:

1. The patch for the new sub-tab (section 4 item 1), and how `/amazing open raids organisation` reaches it.
2. Member data: the exact wrap for `GetBroadcastData`; what a 0.8.0 client does with an unknown field; where
   the sign-up is saved on the member's PC; one sign-up per player across an account's characters.
3. The guild roster as the hub holds it: level, class and last seen by key; the gear level per member.
4. `CommSystem:_Answer`: the wrap for the digest; the size of a plan for 7 raids and 110 seats after the hub's
   serialising and compression; the budget rows for `seen`, `digest`, `want`, `relay`, `plan`, `cfg`, `leads`,
   `stats`, `answer`.
5. Calendar: what `Create` and `Update` need, how long a note may be, whether a member's `Rsvp` on an event of
   ours works unchanged, how the "Next raid" widget picks its event.
6. Cores, Raiders, core sign-up: what breaks or is left dangling when they are hidden; the proposal.
7. The invite path: which of `CompanionImport`'s steps can be called with a roster of our own, and which
   `Compat` calls it rests on; what needs a click on Forever.
8. The raid week: `RaidTracker:GetWeekNum` and `WeekStart` against the server's wall clock; which weekday the
   EU reset is on this client; how a date string is made from a night.
9. The raid tracker on Forever's three raids: is a night recorded, and who was there?

Ask the admin to confirm the author's defaults of section 2 and the proposal of item 6. **Stop.**

### O1 — The solver

`OrgSolver.lua` and its tests (section 7); the fixtures command in `tools/roster-sim/sim.py`; a developer
command (`AmazingHubDev` only) that solves a made-up pool of 60 in the game and prints the time per try.

Acceptance: every test of section 7; the developer command shows no frame longer than 50 ms.

### O2 — Sign-up (released by itself, as the next pack version)

`Org.lua` sections 8 A to C and G's `minLevel`; `OrgPanel.lua`'s **My sign-up**; the sub-tab patch; `raids`
taken out of `OFF_BY_DEFAULT` (decision 21); the reading view below level 58.

Tests: a sign-up's fields in and out of range; tank without a second role refused; below level 58 refused on
both ends; a date override beats the weekday; past dates dropped; the newest sign-up wins; a relayed one never
replaces a newer own one; the receipt appears; stale after 21 days; a 0.8.0-shaped member record without `org`
changes nothing.

Acceptance in game (two accounts): A signs up, B (officer) sees it within five minutes; A's status says
received; a level-57 character sees the line and no form.

### O3 — Planning, first half

**Planning**'s numbers, nights against roles, the list, approving leads, settings; sections 8 D to G for `cfg`
and `leads`, the digest and `want`.

Tests: the pool from sign-ups, roster and settings (level, stale, withdrawn, approved lead); the numbers and
the bottleneck line for three pools; a member cannot write `cfg` or `leads`; digest and `want`: one answer for
two askers, none when nothing is lacking.

### O4 — Propose, publish, answer (must be in the officers' hands by Monday 2026-12-07)

**Propose**, the draft editor, pins, **Publish**; `plan` and `answer`; **This week**; the calendar events; open
seats, backups, **Put in**; the Now widget; "sat out last week" from the plan before.

Tests: a draft edit that breaks each hard rule is marked; publish makes the events and a second publish updates
them; an answer from someone without a seat is refused; "can't make it" opens the seat and lists the right
backups; a late sign-up is a backup; keep groups after a published week; a 0.8.0 client's view (the note's text).

Acceptance in game (three accounts): sign-ups, propose, move one seat, publish; the member sees the raid in
This week and in the calendar; says can't; the lead puts a backup in; the backup sees the raid after a reload.

### O5 — The raid night

`OrgNight.lua`: **Invite**, the missing list, **Close the night**, `stats`, **Add a second night** behind its
switch.

Tests: who gets invited (online, seated, not grouped); the counts for each kind of raider; the second night's
ranking; nothing happens for someone who is neither leader nor assistant.

### O6 — Guides, the round, the release

`docs/addon/README.md` (for raiders: sign up, read the week, answer; for raid leads: open seats, invite; for
officers: plan and publish), `docs/addon/CURSEFORGE.md`, a round "Organisation round" in
`docs/dev/INGAME_TESTS.md`, `STATUS.md`, `DECISIONS.md`.

## 11. Dates

| When | What must be there |
|---|---|
| as early as possible, at the latest Friday 2026-12-04 | O2 released, so raiders can sign up over the weekend |
| Monday 2026-12-07 | O4 on the officers' PCs; the first week is published |
| Wednesday 2026-12-09 | the raids open; O5 may follow during the week (invites by hand until then) |

If O4 is not ready on Monday, the officers plan the first week by hand from Planning's numbers and lists (O3)
and create the calendar events themselves. Say so early; do not ship a half-tested publish.

## 12. Known limits (tell the admin, do not hide them)

- A sign-up reaches the officers only once the raider and one officer were online together after saving. The
  status line says which. There is no way around this inside the game.
- Publishing, putting a backup in and the counts need an officer or raid lead online. Nothing happens by itself
  on Friday evening.
- There are no reminders outside the game until the Discord part is built.
- With 60 raiders the 40 will have open seats most weeks, and tanks will limit the 10s (section 5). The tool
  shows it; it cannot fix it.
- The made-up availability of the simulation is a guess. The first real week will show where the weights need
  turning.
- A member on an older pack sees a published raid only as a calendar event with its note.
- The addon cannot tell whether a raider may enter Onyxia's Lair.

## 13. Later (not in this plan)

Sign-up, reminders and answers in Discord; a stacked first group from the officers' judgement of each raider;
alts and alt runs; an own template per raid instead of per size; listing open seats in the hub's group finder;
planning a second night ahead; checking a raider's loot answer against the role they are seated in.
