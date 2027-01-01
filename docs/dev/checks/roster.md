# In-game checks: Hub, roster and guest mode (Roster)

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

## Roster RM: no rank changes in the member menu (2027-01-01)

Before: `.\tools\install.ps1 -Copy`, restart the game, `/console scriptErrors 1` or BugSack.

| # | Do | Expect |
|---|---|---|
| RM-1 | `/amazing`, **Roster**, right-click a member of a lower rank who is online | The menu has no Promote, no Demote and no Set Rank. Whisper, Invite, Inspect, Remove from guild, Who and the rest are there |
| RM-2 | In the same menu click **Amazing Hub Detail** | The member's card opens, no error |

Result:
