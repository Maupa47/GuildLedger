# In-game checks: Hub, professions and the item database (Crafts)

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

No open round (all passed 2026-12-24; they are in the archive).

## Crafts DB: raid items and where they drop (2026-12-26)

Before: `.\tools\install.ps1 -Copy`, then restart the game.

| # | Do | Expect |
|---|---|---|
| DB-1 | `/amazing` > **Loot** > **Wishlists** (the page **Items** until 0.16.1), All raids | Hyjal Summit, The Barrow Deeps and Onyxia's Lair are listed with their bosses, in raid order, trash as "Trash and other drops" |
| DB-2 | type "Dreamcaller" in the search there | Dreamcaller's Visage under Hyjal Summit, Bandalar |
| DB-3 | click it | the card says "Hyjal Summit · Bandalar, Summit Guardian: listed, not seen by us yet", or "seen …" if it dropped for us |
| DB-4 | in a raid: open a boss's loot, then look up one of its items there | "seen once" (or more) instead of "listed" |
| DB-5 | website, after its deploy: **Items** > the chip "Hyjal Summit" | the bosses with their items, each "listed" or "seen N×" |
| DB-6 | play on for the evening | BugSack: no new Lua error |

Result: (pending)

## Crafts SK: sort the recipes by skill (2027-01-02)

Before: `.\tools\install.ps1 -Copy`, then restart the game.

| # | Do | Expect |
|---|---|---|
| SK-1 | `/amazing` > **Crafts** > **Recipes**, pick a profession | the column is called SKILL (was LEARN) with a small arrow; the lowest skill stands first (if you sorted this table before, your last choice stands) |
| SK-2 | move the mouse over SKILL | the word turns white |
| SK-3 | scroll down a bit, then click SKILL | the highest skill stands first, the arrow turns, the list is back at its top |
| SK-4 | click SKILL again | the lowest stands first; recipes without a number (Trainer, Recipe, Auto) are at the end both ways |
| SK-5 | `/reload`, open Crafts again | sorted as you left it |
| SK-6 | **Loot** > the points table: click a heading | sorts as before, the heading turns white under the mouse |
| SK-7 | play on | BugSack: no new Lua error |

Result: (pending)
