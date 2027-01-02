# In-game checks: Hub, loot (Loot)

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

Earlier rounds all passed on 2026-12-24; they are in the archive.

## Loot RO: the rolls reach everybody (2026-12-28)

Before: `.\tools\install.ps1 -Copy` on both PCs, restart the game, `/console scriptErrors 1` or BugSack. Two people in a raid group, master
loot on: A is the master looter, B the raider. A first sets **Loot > Rules > An item goes to** to **The highest roll**, and back to **The highest bid** after
the round. A third person without the addon (C) is good for RO-1 but not needed.

| # | Do | Expect |
|---|---|---|
| RO-1 | A: Alt + click an item in the bags and start the roll. B: click **Main spec** | At once everybody's chat shows the game's own line "B rolls 57 (1-100)", also for C; B's window stays open with the same number in the list |
| RO-2 | A: wait until the time has run out, then click **Award** | Raid chat says who gets the item |
| RO-3 | A: the next roll. B: click **Main spec**. A: click **End now** | "B rolls ..." at B's click, the winner at **End now**. No "[Rolls]" line: it only comes for raiders on an older pack |
| RO-4 | A: the next roll. B: click **Pass** | B's window closes at once and stays closed |
| RO-5 | A: the next roll. A answers too, then B clicks **Pass** | B's window closes although there is a roll in the list |
| RO-6 | A: the next roll. A types `/roll` in chat | A's roll appears in B's window |
| RO-7 | A: the next roll. B: click **Off spec**. A: click **Cancel** | B's window closes |
| RO-8 | B: after an award open **Loot > History** and click the item | Everybody's rolls, also for an item B passed on |
| RO-9 | BugSack on both | No new Lua error |

Result: (pending)

## Loot BI: bidding, 60 and 40 (2026-12-28)

Bids start by themselves on Wednesday 6 January 2027, 00:00 (admin, 2026-12-29). BI-1 to BI-3 are for the days before. To try the rest before
that day: A needs the developer addon and types `/run AmazingHub.LootPack.TEST = true` (off again with `/reload`; never in a real raid). A is the
master looter, B and C raiders (C can be left out). BI-12 needs a player of another guild.

| # | Do | Expect |
|---|---|---|
| BI-1 | A, before 6 January: **Loot > Rules** | "Main spec: 30 points. Off spec: 20 points", "From 6 January bids decide: main spec from 60 points, off spec from 40 ..."; for officers a choice **Bidding: On from 6 January / Off** |
| BI-2 | A, before 6 January: **Loot > Points**, the settings | "Cost per item" is 30 (also on a PC that ran the test version), "Lowest main spec bid" 60 |
| BI-3 | A, before 6 January: Alt + click an item in the bags, start it | Buttons **Main spec · 30**, **Off spec · 20**; rolls, no box for a bid; the winner pays 30 or 20 |
| BI-4 | A: `/run AmazingHub.LootPack.TEST = true`, then **Loot > Rules** (another tab and back) | "Lowest bid for main spec: 60 points, for off spec: 40", "Members start with 30 points, guests with 60" |
| BI-5 | A: Alt + click an item in the bags, start it. B looks at the window | Buttons **Main spec · 60**, **Off spec · 40**, **Pass**, a box **Your bid** |
| BI-6 | B: click **Main spec** without a number | Raid chat, from B: "[Bid] 60, main spec: [item]"; the window lists "1. B, main spec, bid 60" |
| BI-7 | C: type 50, click **Main spec** | "At least 61 for main spec now." Nothing in raid chat |
| BI-8 | C: empty the box, click **Main spec** in the last 5 seconds | C bids 61; the clock jumps back to 10 seconds for everybody |
| BI-9 | B: type a number above your points plus 30, click **Main spec** | "You can bid at most ..." in B's window; the list does not change; nothing in raid chat |
| BI-10 | A: let the time run out, click **Award** | The highest main spec bid gets it and pays exactly that bid (Loot > Points) |
| BI-11 | A: next item, a bid in the box right of **Answer for someone**, then without a number | Both go into raid chat as "[Loot] name: main spec, bid ..." |
| BI-12 | A guest who never raided with us: look at the points in the window, bid 60 | 60 points, the bid counts; 61 does not |
| BI-13 | **Now > Start here > Practise a loot roll** | Two bids are there; one click on **Main spec** wins |
| BI-14 | BugSack on all | No new Lua error |
| BI-15 | B and C bid the same number for main spec (type it), nobody goes higher; A lets the time run out | Both windows say "Highest: 60 (B and 1 more ...)"; at the end both get a roll, the higher one stands first |
| BI-16 | A: **Award** | The winner pays the bid, not the roll; raid chat shows "[Rolls] ..." with both numbers |

Result: (pending)

## Loot VL: Veterans and the raid's lead as loot master (2026-12-31)

Before: `.\tools\install.ps1 -Copy` on two PCs, restart the game, BugSack on. You (officer) and a Veteran, both with the new version. Nobody is
named under **Raid night**.

| # | Do | Expect |
|---|---|---|
| VL-1 | The Veteran: **Raids > This week** | "With your guild rank you can hand out the loot of our raids ..." on top |
| VL-2 | The Veteran leads a group with master loot, set to themselves, and opens a corpse with an item (or Alt + click on an item in the bags) | The loot table opens |
| VL-3 | They roll an item out and **Award** it | The points are charged; your **Loot > Accounts** shows the same within a few seconds |
| VL-4 | You are not in that group: wait 2 minutes, then **Loot > History** | The item is there, with who got it, once |
| VL-5 | The Veteran takes the award back; wait 2 minutes | The points are back, and the item is gone from your history |
| VL-6 | Log out. The Veteran gives another item. Log in again, wait 3 minutes | Charge and item are there, once |
| VL-7 | A member who is no Veteran leads a published raid: they open **Raids > This week** less than 2 hours before the start | "You can hand out the loot of the raid you lead until ..." |
| VL-8 | That lead is master looter and opens a corpse | The loot table opens |
| VL-9 | A boss dies in a raid led by a Veteran without the addon, with a second Veteran who has it | Everybody gets the boss points once, up to a minute later |
| VL-10 | **Raids > Raid night** | The text says that the lead and the Veterans need no naming; the lists leave them out |
| VL-11 | BugSack on both | No new Lua error |

Result: (pending)

## Loot LL: a raid loot leader (2026-12-28)

Before: `.\tools\install.ps1 -Copy` on two PCs, restart the game, BugSack on. You (officer) and a member with the new version, both online.

| # | Do | Expect |
|---|---|---|
| LL-1 | You: **Raids > Raid night**, "Until tomorrow, somebody online ...", pick the member | "... is raid loot leader until ..." with **Take back** beside it |
| LL-2 | The member: **Raids > This week** | "You are raid loot leader until ..." on top |
| LL-3 | The member leads a group with master loot and opens a corpse with an item (or Alt + click on an item in the bags) | The loot table opens, as for an officer |
| LL-4 | They roll an item out and **Award** it | The points are charged; your **Loot > Accounts** shows the same within a few seconds |
| LL-5 | Log out. The member gives another item. Log in again, wait 3 minutes | Your points show that charge too, once |
| LL-6 | A boss dies in a raid led by the member | Everybody gets the boss points once |
| LL-7 | The member looks for **Raid night**, **Draft** and the loot settings | They are not there |
| LL-8 | You: **Take back**. The member opens a corpse | After about 5 minutes at most the loot table stays closed |
| LL-9 | BugSack on both | No new Lua error |

Result: (pending)

## Loot GS: guests' reserves from softres.it, hand over, tooltip (2026-12-31)

A is the master looter (officer), B a member, G a player of another guild (GS-6 to GS-9 need G). Before 6 January A needs the developer addon
and `/run AmazingHub.LootPack.TEST = true` for GS-7 to GS-9 (off again with `/reload`; never in a real raid).

| # | Do | Expect |
|---|---|---|
| GS-1 | A, on softres.it: **WoW Forever**, a raid, 2 soft-reserves, Create. Reserve an item as G's character, one as B's, one with a misspelled name (the site wants first and last name; **User Protection** off = nobody has to log in there) | Three players on the sheet |
| GS-2 | A, on the sheet: copy the export for **Gargul**. In the game **Raids > Raid night > Loot > Hand over > Import**, paste, **Import** | The three names with their items. If it says it cannot read the text: send Claude the text |
| GS-3 | A: the same with a few letters as text | The window stays open and says why, in red |
| GS-4 | Look at B's line | "in the guild: the wishlist counts instead" |
| GS-5 | A: `/reload`, open it again | Everything is still there |
| GS-6 | G joins A's raid; at the misspelled name pick G under **This is ...** | "in your raid as ..." |
| GS-7 | A: start the item G reserved (Alt + click it in the bags, **Open Roll**) | Raid chat, from A: "[Reserved] G: you reserved this on softres.it, type /roll to go for it." |
| GS-8 | B bids, then G types `/roll` | The time starts again; only G counts; B's window says G reserved it |
| GS-9 | A: end it, **Award** to G | G pays the off-spec price; "(won)" behind the item in the window |
| GS-10 | A: award an item from the bags to B; look at the loot table's **Hand over (1)** and click it | The item, B's name and the time left ("1 h 50 min left"). If it says "given ... ago": tell Claude, the game does not show the time |
| GS-11 | A: `/reload`, open it again. Stand beside B, press **Trade** | Still there; the trade opens and the item lies in it. After the trade it is off the list |
| GS-12 | Point at an item somebody reserved or wished for, in the bags, a chat link and the wishlist | "Reserved by: ..." and "Wished for by: ..." with the names |
| GS-13 | BugSack on all | No new Lua error |

Result: (pending)
