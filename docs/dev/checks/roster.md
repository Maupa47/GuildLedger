# In-game checks: Hub, roster and guest mode (Roster)

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

## 0.9.3: guests (2026-12-08)

Alone, on a character that is not in the guild (P11-4 on one that is):

| # | Do | Expect |
|---|---|---|
| P11-1 | Log in without a guild, press **J** | the game's own window; no hub, wizard, tour or Lua error |
| P11-2 | `/amazing` | opens on Raids > Organisation; only the tabs Raids and Loot; no search field |
| P11-3 | Below level 58: My sign-up, Save. At 58 or higher: fill in, Save | below: "Sign-up opens at level 58". Above: "Saved. It reaches the guild while you are in a group with a member ..." |
| P11-4 | Log in on your guild character | hub, J, tabs, search and your sign-up exactly as before |

With a guest (level 58+, outside the guild, pack 0.9.3) and an officer (0.9.3):

| # | Do | Expect |
|---|---|---|
| P11-5 | Guest saves a sign-up, then joins the officer's party; wait a minute | guest's My sign-up: "Received by <officer>. Waiting ..." and the points |
| P11-6 | Officer: Raids > Organisation > Planning | the guest first in the list, "guest, waiting", button Accept guest |
| P11-7 | Officer presses Accept guest | officer: "guest"; guest within a minute: "Accepted: ..." |
| P11-8 | Guest leaves the party, changes the sign-up, Save; wait two minutes | officer's list shows the change (hidden whisper); no line in either chat |
| P11-9 | Officer: Draft, Propose, in a week with open seats | the guest sits in an open seat, marked [guest] |
| P11-10 | Officer publishes; guest opens This week | only the guest's own raid, no "The whole plan"; I'll be there reaches the officer |
| P11-11 | Same as P11-5 with a plain member (not an officer) in the party, an officer online elsewhere | received as well |
| P11-12 | Raid night with the guest: invite stepper, then a loot roll | the guest is invited; can roll, points count |
