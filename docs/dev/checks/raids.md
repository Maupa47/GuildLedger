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

## Round NR: the record of a raid night (2026-12-26)

Needs the next pack version on the officers' PCs. Nothing new is visible yet: the record is read by Claude from the saved file or the
archive. No click is needed during the raid.

| # | Do | Expected |
|---|---|---|
| NR-1 | Publish a raid week; one raider presses "Can't make it", an officer uses **Put in ...**; raid as usual, at least one officer in the group with the pack | no Lua error, no new chat line |
| NR-2 | After the raid leave the instance, wait 25 minutes or log out, then `/reload` with the companion running | the companion's log names "raid nights" with a number above 0 |
| NR-3 | Tell Claude who declined, who came late, who was missing | the record says the same |

Result: (pending)

## Round DT: Leadership > Data (2026-12-26)

Needs the next pack version. DT-2 to DT-7 need at least one published raid that is over.

| # | Do | Expected |
|---|---|---|
| DT-1 | As officer: Leadership > **Data** | four buttons: Raiders, Raid nights, Loot and points, Sign-ups; Export on the right |
| DT-2 | **Raid nights** | your last raids with their date, who came, declined, did not show up, bosses down and length. A raid no officer's addon saw says "not recorded" |
| DT-3 | Compare one raid you remember; click it | each raider with the result, who was missing on top. It is what happened |
| DT-4 | **Raiders**, click somebody with a decline or a no-show | their raids, newest first, with what each added or took away |
| DT-5 | There: **Excuse** on one line, then **Undo** | "Excused by you" and fewer strikes in the line on top; Undo brings the old result back |
| DT-6 | A second officer opens the same raider after your Excuse | sees "Excused by ..." |
| DT-7 | **Export**, copy the text into an empty spreadsheet | one line per raider, columns split |
| DT-8 | In a published raid you have a seat in: Raids > This week > **Can't make it**, then one of the three reasons, then **I'll be there** | the reasons appear only after "Can't make it"; the chosen one is marked; the last click takes you back in |
| DT-9 | A member who is no officer; BugSack | no Leadership tab; no new Lua error |

Result: (pending)
