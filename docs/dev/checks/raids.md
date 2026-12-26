# In-game checks: Hub, raid organisation (Raids)

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

## Round DN: a seat given back is not "sat out" (2026-12-26)

Needs a published raid week in which somebody said "Can't make it" and an officer used **Put in ...**.

| # | Do | Expected |
|---|---|---|
| DN-1 | The week after, as officer: Raids > Organisation > Draft, that next week, **Propose** | whoever gave the seat back is not placed ahead of earlier sign-ups; whoever asked for a raid and got none still is |

Result:

## Round NR: the record of a raid night (2026-12-26)

Needs the next pack version on the officers' PCs. Nothing new is visible yet: the record is read by Claude from the saved file or the
archive. No click is needed during the raid.

| # | Do | Expected |
|---|---|---|
| NR-1 | Publish a raid week; one raider presses "Can't make it", an officer uses **Put in ...**; raid as usual, at least one officer in the group with the pack | no Lua error, no new chat line |
| NR-2 | After the raid leave the instance, wait 25 minutes or log out, then `/reload` with the companion running | the companion's log names "raid nights" with a number above 0 |
| NR-3 | Tell Claude who declined, who came late, who was missing | the record says the same |

Result:

Earlier rounds: all passed 2026-12-24, in the archive.
