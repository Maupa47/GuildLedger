# In-game checks: Hub, raid organisation (Raids)

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

Earlier rounds all passed on 2026-12-24; they are in the archive.

## Raids TB: fewer tabs, "Call /roll" and Shift + click on loot (2026-12-26)

Before: `.\tools\install.ps1 -Copy`, restart the game, `/console scriptErrors 1` or BugSack. TB-6 to TB-9 need a raid
group; two people are enough (make the group a raid).

| # | Do | Expect |
|---|---|---|
| TB-1 | `/amazing`, look at the tabs | **Calendar** stands between Raids and Loot |
| TB-2 | Click **Raids** | One row of sub-tabs: My sign-up, This week, Planning, Draft, Raid night. No Organisation, Audit or Raid Tools |
| TB-3 | Click each of the five | Each opens the screen it opened before; your sign-up is unchanged |
| TB-4 | Click **Calendar**, then **Guild** | The month as before; Guild opens on Activity and has no Calendar |
| TB-5 | Click **Leadership > Sync**, then **Sync now** | The list who has the addon and which version |
| TB-6 | In a raid as leader or assistant: as master looter, Alt + click an item in your bags (the loot table opens) and press **Call /roll** | One raid warning with the item, "want it? Type /roll (main spec) or /roll 99 (off spec)" |
| TB-7 | The other player types `/roll` while the roll is open | The roll appears in the loot table as before |
| TB-8 | In the roll popup: open a chat box (Enter), then Shift + left click the item's name | The item's link is in the chat box. Pointing at the name shows its tooltip |
| TB-9 | The same on an item in the loot table's left list | The link is in the chat box; the selected item does not change |
| TB-10 | A member who is no officer opens Raids | My sign-up and This week only; no Leadership tab |
| TB-11 | BugSack | No new Lua error |

Result: (pending)

## Round DN: a seat given back is not "sat out" (2026-12-26)

Needs a published raid week in which somebody said "Can't make it" and an officer used **Put in ...**.

| # | Do | Expected |
|---|---|---|
| DN-1 | The week after, as officer: Raids > Draft, that next week, **Propose** | whoever gave the seat back is not placed ahead of earlier sign-ups; whoever asked for a raid and got none still is |

Result: (pending)
