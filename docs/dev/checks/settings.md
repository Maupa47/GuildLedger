# In-game checks: Settings

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md).

## Settings OP: the page for officers (2027-01-01)

`.\tools\install.ps1 -Copy`, restart the game, `/console scriptErrors 1`. Your numbers are the guild's: note the old
value before you change one, and set it back at the end.

| # | Do | Expect |
|---|---|---|
| OP-1 | On an officer: `/amazing`, **Settings** | Between "Guild rules" and "Data and support" stands **Officers** |
| OP-2 | Click **Officers** | A list of lines with a "+", all closed: Loot, Raids, Who is an officer, Calendar events and so on down to "More officer pages" |
| OP-3 | Open **Loot: points** | The same numbers as in Loot > Points > Account settings |
| OP-4 | Change **Points per boss** by one, press **Save**. Open Loot > Points > Account settings | The new number stands there too. Set it back |
| OP-5 | Open **Loot: bidding, reserves and rolls**, then **Loot: disenchanters and bank characters** | The same switches and names as at the bottom of Loot > Rules |
| OP-6 | Open **Raids: weights of the draft**. Change "Sat out last week" by one | "Changed, not saved yet." appears under the buttons |
| OP-7 | Press **Save**, then open Raids > Planning and scroll to Settings | "Saved and sent to the guild."; Planning shows the same number. Set it back |
| OP-8 | Type 999 into a weight, press **Save**, then **Undo changes** | A sentence names the setting and nothing is saved; then the old number is back |
| OP-9 | Open **Warnings**, set "Warning 4 and every later one" to "Suggest a ban for 14 days", `/reload`, look again | It still says 14 days. Set it back to 7 |
| OP-10 | Open **More officer pages**, press **Draft** | Raids > Draft opens |
| OP-11 | Type "sat out" into the search at the top, click the result | Settings > Officers opens at the weights |
| OP-12 | On a character that is no officer: Settings | No tab "Officers"; "Guild rules" can only be read, as before. BugSack: no new Lua error in the whole round |

Result: (pending)
