# In-game checks: Hub, loot (Loot)

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.
The raid evening (the loot round L6, run together with the organisation round O6) is in [raids.md](raids.md).

## Loot L1: one loot system for everyone (2026-12-04)

Install the pack again and `/reload`. The Loot window still shows the hub's editors and lists; they are hidden
in L2. What counts here is what the rule *does*.

| # | Do | Expect |
|---|---|---|
| L1-1 | any account that never touched the Loot switches: open the hub | the **Loot** tab is there; Settings > Modules: Loot Master is ticked (also on an install where it was off before, once) |
| L1-2 | Loot > Rule | the model in force is points with a fixed price (DKP), whatever was chosen before |
| L1-3 | Settings > Diagnostics > Test functions: the raider's popup | the answer buttons read "MS · 30" and "OS · 20"; the popup shows "Points: N." |
| L1-4 | Loot > Accounts (officer) | cost per item 30, cap 90, points per boss 10 (automatic), per raid 20, starting points 30; a reason "Standby" worth 10 |
| L1-5 | a member (not officer) loots a corpse as master looter, or Alt + clicks an item in the bag | no loot table opens, no roll starts |
| L1-6 | an officer does the same | the loot table opens / the roll starts as before |
| L1-7 | in a raid with a second officer: roll one item, two raiders answer main spec with different points | the one with more points wins; the winner pays 30 (off spec: 20) |
| L1-8 | a raider at -30 points answers main spec | "not in this roll"; at -29 they may ask |
| L1-9 | BugSack | no Lua errors |

Result: (pending)

## Loot L2: what does not belong is hidden (2026-12-04)

| # | Do | Expect |
|---|---|---|
| L2-1 | open the Loot tab, as a member and as an officer | sub-tabs **Rules**, **Points**, **History**; no Lists |
| L2-2 | officer: Rules | no "RULE OF" selector, no model list, no answers editor; settings: roll duration, minimum attendance, loot threshold, disenchanter, bank character; no switches for auto-announce, wishlist auto-council, attendance tiebreaker, penalize received items; "How players will read it" stays |
| L2-3 | officer: Points | no CORE selector, no Apply Decay; Account settings: no Mode, weekly decay, decay rounding, cost to enter, back to whoever loses; points per boss / raid / on time / late / stayed / left early, starting points, cap, cost per item, reasons stay |
| L2-4 | type `/amazing wish`, `/amazing open wishlist` | one line: "Not part of this guild's loot rules."; nothing opens |
| L2-5 | hover an item that had wishlist entries; search an item in the hub's search box | no wishlist lines on the tooltip; the search result opens the guild bank when it holds the item, else nothing |
| L2-6 | Settings > Diagnostics > Test Loot Frame / Test Roll Popup | no ATT% column (no minimum set), no PRIO/WISH rows; the popup has no "Not on your lists" chip |

Result: (pending)

## Loot L3: the loot screens (2026-12-08)

| # | Do | Expect |
|---|---|---|
| L3-1 | any member: Loot > Rules | "You have N points", then the rules in plain words (30 / 20 points, up to 90, more than -30); no settings |
| L3-2 | officer: Loot > Rules, scroll down | SETTINGS FOR OFFICERS and SPECIAL ITEMS; texts not cut off or overlapping |
| L3-3 | click into the item field, shift-click an item in the bag, Add: bank; then Remove | the item's name is listed, then gone |
| L3-4 | officer: Loot > Points > Account settings | new: Off spec pays 67, Members below zero 30, Outsiders below zero 0; "Pay the raid-end awards" ticked |
| L3-5 | change Off spec pays to 50, save; Loot > Rules; set it back to 67 | the page reads "Off spec: 15 points", then 20 again |
| L3-6 | raid, master looter (officer): open a roll, one raider answers, End now | the line above Award: "X pays 30 points: 80 now, 50 after." Award charges exactly that |
| L3-7 | roll nobody answers, End now | "Nobody asked ..."; button To the guild bank in place of Award; nothing is sent before a click |
| L3-8 | open a roll for an item on the special list | no roll; it goes to the named character |
| L3-9 | end of a raid night led by an officer | everybody in the raid got 20 "Raid attended", once |

## Loot L5: points per player (0.9.4, 2026-12-08)

L5-1 to L5-5 alone as an officer with an alt in the guild; L5-6 to L5-8 with others.

| # | Do | Expect |
|---|---|---|
| L5-1 | log in once on the alt and once on the main with the pack; `/amazing myalts` on the main, Link | the alt is linked (nothing is offered if it is linked already) |
| L5-2 | Loot > Points | a button "Alts (N new)" |
| L5-3 | click it; Confirm beside your alt | "... uses the points of <main>"; the button's number goes down |
| L5-4 | Who: your alt, reason Other, 5 points, Award; then Charge 5 | both change the main's row; the history says "(<alt>)"; the alt has no row of its own |
| L5-5 | hover the main's row; Loot > Rules on the alt | "+1" and the alt's name; the main's points, "Shared with <main>" |
| L5-6 | another officer (0.9.4): Loot > Points | the same list and points, without doing anything |
| L5-7 | in a raid on the alt: a boss dies; win an item | the main's points +10, then minus the price; the loot table showed the main's balance |
| L5-8 | after a collector's `/reload`, bot deployed: `/dkp character:<alt>` | "<alt> shares the points of <main> ..." |

## Loot PS: points between officers (2026-12-16)

Two **officers**, A and B, both with the new build (close the game, `.\tools\install.ps1 -Copy`, start it,
`/console scriptErrors 1`), and any guild member **C** whose points you may change by 1. Write down C's points on both PCs first.

| # | Do | Expect |
|---|---|---|
| PS-1 | A and B online. A: Loot > Points, Who: C, reason Other, 1 point, **Award** | B's list shows C with +1 within a minute |
| PS-2 | B logs out. A: Award C 1 point more. B logs in, waits three minutes, opens Loot > Points | B's list shows the same points for C as A's, without anybody pressing Sync |
| PS-3 | B logs out. A: Award C 1 point. B (A still online) logs in and at once opens Account settings, changes "Off spec pays", saves; wait three minutes | A's list still has C's new points; both PCs show the same points and B's new number |
| PS-4 | B: set the number back, save | A shows the old number again; no points changed |
| PS-5 | A: press **Sync** in Loot > Points | B's list stays the same (both had everything) |
| PS-6 | A: Charge C 3 points ("test") | C is back at the number written down, on both PCs |
| PS-7 | same as before: in a raid a boss dies, led by an officer | each raider +10 once, on both officers' PCs |
| PS-8 | an officer on 0.11.0, if there is one, opens Loot > Points | no error; their list takes over new awards. Do not let them change settings or press Sync: update them first |
| PS-9 | both: `/amazing errors`, BugSack | nothing new |

Result: the admin tested the build on 2026-12-16 with the short round of five checks ("okay tested and it works"): PS-2. The other rows were not reported one by one.

## Loot LR: the highest roll wins, everybody sees the rolls, calendar from Monday (2026-12-20)

In a raid with master loot: a **loot master** (officer) and at least two raiders **R1** and **R2**, all with the new
build (close the game, `.\tools\install.ps1 -Copy`, start it, `/console scriptErrors 1`). Best with a trash item of
green or better, or any boss item. Write down R1's and R2's points (Loot > Rules, "You have ... points").

| # | Do | Expect |
|---|---|---|
| LR-1 | Loot master: open the boss's loot, start a roll on one item | R1 and R2 each get the roll window; under the buttons a heading "EVERYBODY'S ANSWERS" with "No answers yet." |
| LR-2 | R1 clicks **MS** | R1's window stays open, its three buttons turn grey; R1's line appears in green, e.g. "1. R1, main spec, 57" |
| LR-3 | R2 clicks **MS** | within a second both windows show both lines, the higher roll on top; the window grows by a line |
| LR-4 | Wait until the clock reaches 0:00 | the windows stay open with the list and the clock at 0:00 |
| LR-5 | Read the raid chat's "[WINNER]" line | the winner is the one with the higher roll, even if the other one has more points |
| LR-5b | Loot master: give the item to the winner | R1's and R2's windows close by themselves |
| LR-6 | Another item: R1 clicks **OS**, R2 **MS** | R2's line is on top (main spec first) even if R1 rolled higher; R2 wins |
| LR-7 | A third item: nobody clicks anything | the window closes by itself at the end of the time, as before |
| LR-8 | After the award, R1: `/amazing`, **Loot > Items**, find the item (search box), click it | its card shows "WON BY" with the winner and the date, "(2 answered)" |
| LR-9 | Click that line | a window lists who answered what and their rolls, the winner marked "(won)" |
| LR-10 | A guild member with 20 to 29 points asks for **MS** | they are in the roll; the raid chat does **not** say "not in this roll (… needs 30)". If it still does, copy that line here |
| LR-11 | `/amazing`, **Guild > Calendar** | the first column is **Mon**, the last **Sun**; 1 December 2026 is in the Tuesday column |
| LR-12 | everybody: `/amazing errors`, BugSack | nothing new |

Result:
