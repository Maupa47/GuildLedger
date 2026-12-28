# In-game checks: Hub, loot (Loot)

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

Earlier rounds all passed on 2026-12-24; they are in the archive.

## Loot RO: the rolls reach everybody (2026-12-28)

Before: `.\tools\install.ps1 -Copy` on both PCs, restart the game, `/console scriptErrors 1` or BugSack. Two people in a raid group, master
loot on: A is the master looter, B the raider. A third person without the addon in the raid is good for RO-2 but not needed.

| # | Do | Expect |
|---|---|---|
| RO-1 | A: Alt + click an item in the bags and start the roll. B: click **Main spec** | B's window stays open with B's roll in the list |
| RO-2 | A: wait until the time has run out, then click **Award** | Raid chat shows "[Rolls] B MS ..." and after it who gets the item. Before the click only A sees it: the game allows no chat without a click |
| RO-3 | A: the next roll. B: click **Main spec**. A: click **End now** | Raid chat shows "[Rolls] ..." and the winner at once; not a second time at Award |
| RO-4 | A: the next roll. B: click **Pass** | B's window closes at once and stays closed |
| RO-5 | A: the next roll. A answers too, then B clicks **Pass** | B's window closes although there is a roll in the list |
| RO-6 | A: the next roll. A types `/roll` in chat | A's roll appears in B's window |
| RO-7 | A: the next roll. B: click **Off spec**. A: click **Cancel** | B's window closes |
| RO-8 | B: after an award open **Loot > History** and click the item | Everybody's rolls, also for an item B passed on |
| RO-9 | BugSack on both | No new Lua error |

Result: (pending)
