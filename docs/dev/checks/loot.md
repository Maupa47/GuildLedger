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

## Loot L7: rolls in the loot history, disenchanter and bank lists for the guild (2026-12-15)

An officer (master looter) and at least one raider, both with the new pack:
`powershell -ExecutionPolicy Bypass -File .\tools\install.ps1 -Copy`, restart the game, `/console scriptErrors 1` or
BugSack. A raid group with master loot.

| # | Do | Expect |
|---|---|---|
| L7-1 | officer: Loot > Rules, SETTINGS FOR OFFICERS | "The next two are saved on this PC only" (proves the new build); no "Disenchanter:" or "Bank character:" field any more; two new parts DISENCHANTERS and BANK CHARACTERS, each with a name box and **Add**; "List items from:" is still there |
| L7-2 | officer: type a guild member's name under DISENCHANTERS (pick it from the list), **Add**; add a second one; add a bank character | the names are listed with **Remove** |
| L7-3 | another officer: Loot > Rules | the same names, without doing anything (they travel with the points) |
| L7-4 | master looter: an item nobody answers for → **Disenchant** | the item goes to the first disenchanter **who is in the raid**; with the first one not in the group, the second one gets it |
| L7-4b | master looter: remove from the raid (or take off the list) every disenchanter, then an item nobody answers for → **Disenchant** | nothing is given; chat says "Nobody on the guild's disenchanter list is in the raid: nothing was given." |
| L7-5 | master looter: an item nobody answers → **To the guild bank** | goes to the bank character on the list who is in the raid, else to the first (queued for trade) |
| L7-6 | announce an item; two or three raiders answer main or off spec; award it | as before: the winner gets it, points as before |
| L7-7 | a raider (not the master looter): Loot > History, click that item | a small window: the item, "N answered. Given to <winner>.", a line "The winner: main spec first, then the most points, then the roll.", then "<name>, main spec, 87 (won)", "…, off spec, …" (main spec answers first); a player who answered and then passed is not listed |
| L7-8 | the master looter: the same click | the same list, in the order the winner was picked |
| L7-9 | **Item card** in that window; and click an older item (from before this pack) | the item card opens as before |
| L7-10 | the same as before: a raider on pack 0.10.0 | can answer and gets the item as before |
| L7-11 | BugSack during all of the above | no new Lua error |

Result: (pending)
