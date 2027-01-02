# In-game checks: Hub, the three looks on trial (Settings > Interface > Interface style)

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. The list of all check files is [README.md](README.md).

## Looks LK1: Bronze, War table, Open book (2027-01-02)

Before: `.\tools\install.ps1 -Copy`, then **close the game and start it again** (new pictures are only found at a start),
`/console scriptErrors 1` or BugSack. The looks use the game's own art by name; the names are from the client's files and
were not seen in game before. A name that does not work shows our own plain picture in its place, never an empty spot.

| # | Do | Expect |
|---|---|---|
| NL-1 | `/amazing` > **Settings** > **Interface** > Interface style | Five choices: Classic, Modern, and on trial Bronze, War table, Open book |
| NL-2 | Pick **Bronze**, reload when asked | Dark stone page, tabs in a darker strip, the open tab bronze with a bright line |
| NL-3 | Pick **War table**, reload | A menu down the left side with a picture per page, in groups Raiding, Guild, Officers. Now has the next raid's picture on top, with Going, Tentative, Absent and a countdown (only when a raid is in the calendar) |
| NL-4 | Pick **Open book**, reload | A light parchment page with dark ink; buttons stay dark with gold words |
| NL-5 | In each look click through every tab and sub-tab | All words readable, nothing empty, green or on top of something else. Send a picture of whatever is not |
| NL-6 | In each look: point at an item and at a player in the Roster | The tooltip has its usual light words on dark |
| NL-7 | In each look: click a player in the Roster, open a wishlist, a loot roll (`/amazing practice`) and the raid lead window | Readable, as NL-5 |
| NL-8 | War table: drag the window narrow, then wide again | Below a certain width the tabs stand on top again, then the side menu comes back |
| NL-9 | In each look, fold the window to its bar and open it again | As in Classic |
| NL-10 | `/amazing style classic`, reload | The page looks as it did before this version |
| NL-11 | BugSack | No new Lua error |

Result: (pending)

## Raid night RN: names by role (2027-01-02, every look)

Needs a published raid this week or next, as an officer.

| # | Do | Expect |
|---|---|---|
| RN-1 | **Raids > Raid night** | Tonight's (or the next) raid is open: Tanks, Healers and Damage side by side, every name once in its class colour with its class picture; green light = online, faint = offline |
| RN-2 | Look at a later raid, click **Show names**, then **Hide names** | Later raids show only their head; the click opens and folds them |
| RN-3 | Look at the grey text under the **Invite** button with many people offline | It does not run into the names |
| RN-4 | Click **Invite** with a seated player online (one alt is enough) | As before; once they are in your group, a green tick stands by their name |
| RN-5 | Drag the window narrower | The names take fewer columns, the buttons move below the head |
| RN-6 | BugSack | No new Lua error |

Result: (pending)
