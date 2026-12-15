# In-game checks: Hub, raid organisation (Raids)

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

## Raid organisation, phase O2: the raid sign-up (2026-12-01) — after installing the new pack

Two accounts: A (a member, level 58 or higher) and B (an officer). A third character below level 58 for check O2-6.
Install: `powershell -ExecutionPolicy Bypass -File .\tools\install.ps1`, then `/reload` on every account.

| # | Do | Expect |
|---|---|---|
| O2-1 | A: open the hub (`/amazing`) | the **Raids** tab is there without ticking anything; it opens on **Organisation**; the sub-tabs are Organisation, Sessions, Audit, Raid Tools; no Raiders, no Cores, no "Core Sign-up" button |yes
| O2-2 | A: Raids > Organisation | "My raid sign-up", "For <your character>. Each of your characters has its own sign-up." The week buttons start with **Wed**; the single dates show the next six weeks from this Wednesday, past days greyed |yes
| O2-3 | A: click **Tank** only, tick a raid, **Save** | "Tanks and healers name a second role too." and nothing saved |yes
| O2-4 | A: Tank, then Damage ("1 · Tank", "2 · Damage"); tick Barrow Deeps; nights 2; click Wed to Want, Sat to Can; click one date two weeks ahead (it shows "W"); type a guild member's name in "I would like to raid with" in lower case; **Save** | "Saved. Not received by an officer yet …" (or "Received by …" if B is online); the name field shows the name as the roster writes it. With fewer than three good nights the gold hint about three nights shows |yes
| O2-5 | B online (officer). Wait up to five minutes, A keeps the tab open | A's status line changes to "Saved. Received by <B's name>, HH:MM server time." |
| O2-6 | a character below 58: Raids > Organisation | only "Sign-up opens at level 58. You are level N." |
| O2-7 | A: `/reload`, open the tab again | everything as saved; the status line unchanged |
| O2-8 | A: **Withdraw** | "Withdrawn. Officers will not plan you until you save again." |
| O2-9 | A on another character of the same account | "Not signed up yet." (each character has its own) |
| O2-10 | A: Settings → Modules: untick Raids, `/reload` | the Raids tab is gone and stays gone after another `/reload` |
| O2-11 | BugSack / `/amazing debug` during all of the above | no Lua errors |
| O2-12 | an officer types `/amazing selftest` once | the line `raidtracker.weekly_reset` passes (the hub's reset day matches this client; ORG_AUDIT item 8) |

What B cannot see yet: the list of sign-ups (Planning comes in O3). Whether B received it shows on A's status line.

Result: (pending)

## Raid organisation, phase O1: the solver's speed in the game (2026-12-03) — developer addon only

The solver has no screen yet (Planning comes in O3/O4). This check needs the AmazingHubDev addon (installed by
`tools/install.ps1`, never in the CurseForge pack).

| # | Do | Expect |
|---|---|---|
| O1-1 | `/reload`, then `/amzorg` | "solving a made-up guild of 60 with 30 tries, one per frame ...", then one line: "60 raiders, 31 solves over 31 frames: N ms a solve, longest frame M ms (under 50 ms). R raids, S seats, value V." | longest fram 12.1ms
| O1-2 | `/amzorg 150` | the same for 150 raiders; the longest frame still "under 50 ms" | 112.6 but why do you think its too slow, i guess its fine no?
| O1-3 | while O1-2 runs, move the character and the camera | the game does not stutter noticeably |

Write N, M (both runs) into the result line.

Result: (pending)

## Raid organisation, phase O3: Planning, first half (2026-12-03)

Accounts: B and D are officers, A a member with a sign-up (O2). Install the pack again and `/reload` everywhere.
Also repeat O1-2 (`/amzorg 150`): the longest frame should now be well under 50 ms (a solve is split over frames).

| # | Do | Expect |
|---|---|---|
| O3-1 | A (member): Raids > Organisation | the buttons "My sign-up" only; no "Planning" |
| O3-2 | B (officer): Raids > Organisation > **Planning** | "Next week, from Wed DD.MM" selected, "This week, from …" beside it; "The pool" with five lines and one gold line naming the bottleneck (for example "1 approved lead: enough for one raid.") |
| O3-3 | B: compare "Nights against roles" with A's sign-up | A counts on their want and can nights, in each role they named; a backup-only night counts under Backup only |
| O3-4 | B: the list "Sign-ups" | A's row: name, class, roles in order, raids, nights, the week as letters (W, C, B, N), status "offers to lead" if A ticked it; the filter narrows by name |
| O3-5 | B: **Approve lead** on A's row | the button turns to "Remove lead", the pool counts one approved lead; D (other officer, online) sees the same after opening Planning |
| O3-6 | B: Settings, change "Tries per proposal" to 20, **Save settings** | "Saved and sent to the guild."; "Settings version 1, by B"; D sees 20 after reopening Planning |
| O3-7 | B: set "10: tanks at least" to 3, Save | "Not saved: check "tanks 10"." and nothing changes |
| O3-8 | D logs out, B changes a setting, D logs in and waits up to 3 minutes, opens Planning | D shows B's new value (caught up through the digest and want) |
| O3-9 | BugSack during all of the above | no Lua errors |

Result: (pending)

## Raid organisation, phase O4: Propose, Publish, answers (2026-12-03) — needed by Monday 2026-12-07

Accounts: B (officer), A and C (members with sign-ups for the 10 on the same night). For a real proposal the pool
needs an approved lead, a tank and a healer free that night (approve a lead in Planning first). Install the pack
again and `/reload` everywhere.

| # | Do | Expect |
|---|---|---|
| O4-1 | B: Raids > Organisation | four buttons: My sign-up, This week, Planning, Draft. A and C see My sign-up and This week |
| O4-2 | B: **Draft**, "Next week" selected, **Fresh**, **Propose** | "Solving … n of 31" for a moment, then "Draft (only you see it): R raids, S seats, P rule problems." and one card per raid: name and group, night menu, "pin night", Drop, lead, one line per seat ("T  Name (W)"), open seats, "Add ...", problems in red; below "Without a raid" with each reason |
| O4-3 | B: click a seat line → **Take out** | the seat is gone, the raider appears under "Without a raid: taken out by an officer"; if that breaks a rule, a red line names it |
| O4-4 | B: **Add ...** → pick someone | they are seated; then click their line → **Pin here**: "[pinned]"; **Propose again (pins kept)**: they are still there |
| O4-5 | B: change a raid's night in its menu | the night changes, "pin night" is ticked; raiders not free that night are named in red |
| O4-6 | B: **Publish** → confirm | "Published. Members see it in This week and in the calendar."; Guild > Calendar shows "<raid> · group N" at 20:00 server time with a note listing lead, tanks, healers, damage and open seats |
| O4-7 | A (seated): This week | "Next week, from Wed …", the raid card with date, "20:00 to 22:00 server time", lead, "Your role: …", buttons I'll be there / Can't make it; the whole plan below |
| O4-8 | A: **I'll be there** | the button is marked; in the calendar event A's answer is "yes" |
| O4-9 | C (if not seated): This week | "Backup for <raid> on <day>." or "No Barrow Deeps for you this week: <reason>." |
| O4-10 | A: **Can't make it** | B (officer) sees under This week "Open in <raid> on <day>: 1 …" and "A can't make it", with **Put in ...** listing free raiders of that role; pick C |
| O4-11 | C after `/reload`: This week; Now page | C holds the seat; the Now page widget "My raids" shows it with "answer?" |
| O4-12 | a member with pack 0.8.0 (if there is one) | sees the raid in Guild > Calendar with the note text; no errors |

Also: BugSack during all of the above (no Lua errors).

Result: (pending)

## Raid organisation, phase O5: the raid night (2026-12-04)

Needs a published week (O4) with you (officer) seated in a raid, and one or two seated members online.

| # | Do | Expect |
|---|---|---|
| O5-1 | Raids > Organisation > **Raid night** | each published raid of this and next week from yesterday on: name, date ("· tonight" on the day), lead, time; a button "Start raid" / "Invite (n)"; "Missing, online: …" and "Missing, offline: …"; **Close the night** |
| O5-2 | not in a group: click the button | the seated members who are online get an invite (one click per step: invite, "Convert to raid", "Invite the rest", "Arrange groups"); chat says "Invited n, already here m." |
| O5-3 | a member who is in your group but neither leader nor assistant: the same view | (only officers see the view; for an officer who is not leader or assistant) the button says "Only the group's leader or an assistant can invite." and nothing happens |
| O5-4 | after the members joined | "Everyone seated is in your group." |
| O5-5 | **Close the night** | "Closed <raid>: who was in your group counts as came."; Planning's list shows per raider "seated 1, came 1, yes …"; a second officer sees the same after reopening |
| O5-6 | Planning > Settings: tick "A second night for an unfinished 10", Save; Raid night: **Add a second night ...** | nights listed best first ("Thu: 8 of 10 free"); picking one publishes "<raid> · group 1, second night" with its own calendar event |
| O5-7 | BugSack | no Lua errors |

Result: (pending)

## Raid evening: loot round and organisation round (L6 and O6, 2026-12-08)

One list for the first raid, in the order of the evening; the steps are in docs/addon/RAID_GUIDE.md. It stands for
L1-7, L1-8, L3-6 to L3-9, L5-7, O4, O5, B0-6, B4-1, B5-6 and D1 to D5.

**Alone, before (about 10 minutes):**

| # | Do | Expect |
|---|---|---|
| RE-1 | Settings > Diagnostics > Test functions: the loot popup, the loot table, the roll window | each opens; the popup's buttons say "MS · 30" and "OS · 20"; no Lua error |
| RE-2 | Loot > Rules | your points, the rules in plain words, the shared-points line; at the bottom the officers' settings |
| RE-3 | Loot > Points > Account settings | per boss 10, per raid 20, start 30, cap 90, per item 30; both switches at the bottom ticked |
| RE-4 | Planning, the week from Wed 09.12 | the sign-ups in numbers; at least one approved lead; "Draft proposes and publishes the raids." |
| RE-5 | Draft, the same week: Propose, look, Publish | one card per raid, then "Published ..."; the raid is in Guild > Calendar on its night |

**With one other player in a party, if possible before Friday:**

| # | Do | Expect |
|---|---|---|
| RE-6 | set Master Looter in the party (you); kill something that drops an uncommon bind-on-equip item or better; or Alt + click a tradeable item in your bag | the loot table opens; Open Roll shows the other player the popup without them having set anything |
| RE-7 | the other player answers MS; End now; Award | the line above Award names the price; the points go down by 30; write down whether the item went over by itself or by trade |
| RE-8 | Undo last award | the 30 points are back; trade the item back |
| RE-8a | award another bind-on-equip item to a player with a surname, then open a trade with them | the item is in your side of the trade window by itself; both accept; "Trade complete" if hub messages are on. If it is not put in: put it in by hand, and note it |
| RE-8b | in a fight, point at your own buffs, at spells on the action bar and at the enemy | no Lua error |
| RE-8c | Loot > Points: Charge a test member until they have -1 (write down how much). Open Roll; they answer MS, then OS | MS: chat says "not in this roll (-1 points; needs 0)". OS: they are in the table. Cancel the roll and Award the points back |
| RE-8d | kill a dungeon or raid boss and loot something green or better; a second member with the new pack is online elsewhere | within about a minute the item is in that member's Loot > Items under the boss (only if nobody told it before) |
| RE-8e | Raids > Organisation > Planning: the list of sign-ups; then Propose with more sign-ups than seats | each row says "signed up dd.mm"; of those with the same role, the later sign-ups are without a seat (unless they sat out last week) |

**The raid:**

| # | When | Do | Expect |
|---|---|---|---|
| RE-9 | start | Raid night: Start raid, click by click | everybody seated is invited; the names are right, also those with a surname; write down where it stops |
| RE-10 | first boss | nothing | each raider +10 within a minute in Loot > Points; if not: Award Raid, and note it |
| RE-11 | first boss | `/amzdb` (developer addon) | the boss's name and number, and "from Creature-..." after looting |
| RE-12 | first item | Open Roll; two raiders answer MS, one OS | the MS raider with more points is on top |
| RE-13 | some item | two MS raiders with the same points | the higher roll is on top |
| RE-14 | some item | an OS winner | pays 20 |
| RE-15 | some item | nobody asks | To the guild bank, or Disenchant; nothing happens before your click |
| RE-16 | a raider at 85 or more | a boss dies | they stop at 90; the history says "cap reached" |
| RE-17 | a raider on a confirmed alt | earns and wins | the main's row moves |
| RE-18 | any | ask one plain member what they see | the popup, their points, no officer buttons |
| RE-19 | end | Close the night, then leave the instance | "counts as came"; a short while later each raider +20 "Raid attended", once |
| RE-20 | after | a collector `/reload`s; ~15 minutes later look in Discord | `/dkp` matches the game; `/loot` names the bosses; `/catalog status` shows sources; the loot channel (if set up) has each item once and one summary |

Result: (pending)

## Raids OF: correct a sign-up, competitive or relaxed, the draft by hand (2026-12-16)

Two players with the new build: **A** (a member, level 58 or higher) and **B** (an officer). On both PCs close the game,
`.\tools\install.ps1 -Copy`, start it, `/console scriptErrors 1`. B does not press Publish in this round, except in OF-13.

| # | Do | Expect |
|---|---|---|
| OF-1 | A: `/amazing`, Raids > Organisation > My sign-up. Under "How I like to raid" tick **Competitive**, press **Save** | saved; after closing and opening the hub the box is still ticked |
| OF-2 | B: Raids > Organisation > Planning, scroll to the list of sign-ups | A's status begins with "competitive"; the numbers above count A under "Like it competitive" |
| OF-3 | B: press **Edit** beside A, change one day and one role, press Save | you are back at the list; A's status ends with "changed by <B>" |
| OF-4 | A: look at My sign-up within a minute | the changed day and role are there, and "Officer <B> changed your sign-up on 16.12. ..." |
| OF-5 | B: press **Remove** beside A, confirm | A is gone from the list of valid sign-ups; if A has a seat in a published plan, the note names that raid |
| OF-6 | A: look at My sign-up, then press **Save** | first "Officer <B> removed your sign-up ..."; after Save B sees A again, without "changed by" |
| OF-7 | A logs out. B: Edit A's sign-up, Save. A logs in and waits three minutes | A's My sign-up shows B's change |
| OF-8 | B: Draft, a week without a plan, **Propose** | under each raid with such players "Like to raid: N competitive, N relaxed"; a seat reads like "T  Ana +D (W)" when the player named two roles |
| OF-9 | B: click a seat, pick a name under **Replace with:** | that player has the seat, the old one is out; nothing else moved |
| OF-10 | B: click the seat of a player with two roles, pick **Play as ...** | the player stays in the raid, in the other role |
| OF-11 | B: open **+ tank**, **+ healer**, **+ damage** under a raid with free players | a player who named two of these roles is in both lists |
| OF-12 | B: in **Add a raid ...** pick "Second night of ...", a night in the list beside it, leave "with the same players" ticked, press **Add** | a new raid on that night with the players who can come; a line says how many cannot. Add somebody with "+ damage": who sits in group 1 is marked "already in group 1" |
| OF-13 | B: Add a raid again, "Another 10 (...)", a night, Add; fill one seat; press **Propose again**. Only if the plan is real: Publish | the added raids are still there with their players |
| OF-14 | a member on 0.11.0, if there is one: B edits their sign-up | B sees the change; the member's own window still shows the old sign-up (known) and no error |
| OF-15 | same as before: A presses I'll be there in This week; B opens Raid night | both work as before |
| OF-16 | both: `/amazing errors`, BugSack | nothing new |

Result: the admin tested the build on 2026-12-16 with the short round of five checks ("okay tested and it works"): OF-1 to OF-5, OF-9 and OF-12 in short form. The other rows were not reported one by one.
