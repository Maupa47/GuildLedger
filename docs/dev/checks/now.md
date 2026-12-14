# In-game checks: Hub, Now page

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

## Now page as widgets, and three small changes (next pack, 2026-11-26) — run when ready

Install the build first: close the CurseForge app, then in PowerShell in the repo folder
`.\tools\install.ps1 -Copy` (it copies the addon folders into AddOns and replaces what is there), then `/reload`.

| # | Do | Expect |
|---|---|---|
| W1 | `/amazing`, tab Now | no column at the left any more: one grid of boxes, three in a row. By default: Next raid, Needs me, Activity, Next event, Your readiness (or the raids countdown), Guild pulse, Craft orders, Guild bank, Your loot, Guild chat | yes
| W2 | the Next raid widget | name, date and "N going", the big countdown ticking every second; the ">" in its corner opens the calendar |yes
| W3 | Needs me and Activity | the same lines as before; a click on a line opens its screen |yes
| W4 | Craft orders | "N waiting for you" (gold) or "Nothing waits for you"; under it orders for you ("from <name>") and your own ("to <name>") with their state; a click opens Crafts |yes
| W5 | Guild bank | the gold, "N of M slots used", requests waiting if any, "Read … ago by …"; never read: "Not read yet: open the guild bank in game once." |yes
| W6 | Settings → Interface → Now page | "Widgets in a row" 1 to 4, "Widget height" Small / Medium / Large, one switch per widget | set the indexes for search for the widgets, so if some searches for widgets it also leads to the settings, also make a widget that says adjust widgets on now page and if u click it takes u to the settings page, also add in the settings a feature so the order which the widgets are displayed can be change, 
| W7 | set 2 in a row, Large, switch Guild chat off; go back to Now | changed at once, no /reload; after /reload still so | works
| W8 | make the window narrow | fewer widgets in a row, never squeezed; the page scrolls | works
| W9 | an officer posts a bulletin notice | a Bulletin widget appears while the notice runs, and goes when it ends | works
| W10 | Roster: the search field | says "Search members" | works
| W11 | bottom bar of the hub | no "the guild website"; "Classic Guild UI" opens the game's guild window |works
| W12 | BugSack after all of this | no errors |

Result (2026-11-26): W1 to W11 work. Asked for at W6 and built, to check in round W-b below: the search finds
the widget settings, a widget that leads to them, and the order of the widgets can be changed. W12 not answered.

### Round W-b (`.\tools\install.ps1 -Copy`, `/reload`)

| # | Do | Expect |
|---|---|---|
| W13 | type `widget` in the title bar's search, before ever opening Settings | under SETTINGS: "Widgets on the Now page: which, order, size"; a click opens Settings → Interface with "Now page widgets" unfolded |
| W14 | Now page, last widget "ADJUST WIDGETS" | a line of text and a button "Adjust widgets"; the button and the ">" open the same settings |
| W15 | Settings → Interface → Now page widgets | a numbered list of the widgets in their order, each with a tick, "Up" and "Down"; the first has no Up, the last no Down |
| W16 | press Down on "1. Next raid", go to Now | Next raid is second; after `/reload` still |
| W17 | "Back to the usual order" | the list and the page are in the first order again |
