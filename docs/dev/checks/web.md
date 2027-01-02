# Checks: the guild website

Run these and paste the results back to Claude Code (what you see in the right column when it differs). When every
check of a round has passed, the round moves to [archive/checks-done-2026.md](../archive/checks-done-2026.md); the
list of all check files is [README.md](README.md). Check ids are not unique across files: name the round with the id.

No game client is needed for these rounds. Everything in them was tried by Claude on a made-up guild (automatic
tests, every page looked at on a phone and a PC in both looks); what only the real server, Discord, Blizzard and
your own eyes can show is here.

## Round W1: first deploy (2026-12-24) — run after `.\tools\deploy-web.ps1 -FirstTime`

Needs: the pull request merged, the four values of `docs/web/ADMIN.md` section 2, a second Discord account or a
member's help for W6 and W7, a phone for W12.

| # | Do | Expect |
|---|---|---|
| W1 | PowerShell in the repository: `.\tools\deploy-web.ps1 -FirstTime`, answer the questions | green lines; "check" lists `ok` lines only (Blizzard may be a `note`); "the website answers on 127.0.0.1:8137"; "Caddy now passes amazing-forever.com on to the website"; "deployed" |
| W2 | open `https://amazing-forever.com` in a private window | the new public page: crest, "Amazing", numbers (members, level 60, raid nights, bosses), boss progress. **No character name anywhere** |
| W3 | press **Members' area**, then **Sign in with Discord**, allow | Discord asks for your name and picture only; you land on Home, greeted with your main's name; the side menu shows Officers and Admin |
| W4 | Home, Raids, Roster, Loot, Crafts, Bank, Calendar, Feed, Hall of fame: open each | real guild data, the same as in the addon; each page says how old its data is where it depends on the game; no error page |
| W5 | Roster: open your own character | level, class, rank, professions, raids, loot, points as in the addon |
| W6 | a member with a linked character signs in | lands on Home; no Officers, no Admin; Roster and the rest open |
| W7 | someone from the Discord with **no** linked character signs in | "This page needs: …" with the three steps to link; no guild data |
| W8 | Admin > Blizzard check: your character's name, **Ask Blizzard** | three boxes "Character", "Gear", "Picture" with **200**, and "Character found" with your class and level. Anything else: copy the page's text to Claude |
| W9 | only if W8 passed: Admin > Switches > **Character pictures and gear from Blizzard** on, Save; open your character | your character's picture and the gear laid out left and right, items with tooltips |
| W10 | Admin > Picture on the public page: upload a picture without names; open the public page in a private window | the picture behind the crest |
| W11 | Raids > My sign-up: change one weekday, **Save and confirm** | "Your sign-up is saved."; Home shows "Up to date"; Officers > Raid sign-ups lists you under the signed-up ones |
| W12 | on a phone: sign in, open Home, Raids, Roster, a character, Loot | everything readable without sideways scrolling; the bar at the bottom changes pages |
| W13 | Look and settings: Modern, tick Main colour and Accent, pick two colours | the page changes while you pick; after **Save my look** every page has them; the same two colours in the addon (Settings > Look) give the same window |
| W14 | Calendar > **Add to my phone's calendar** on the phone | the phone offers to subscribe; your raids of this week appear in its calendar |
| W15 | Gallery > Add pictures: one screenshot | it appears; in a private window its address answers "Sign in first" |
| W16 | Officers > Chat archive | the guild chat as in `#guild-chat-log`; a member (W6) gets "This page needs: Officer" there |
| W17 | Raids > Roster builder > next week > **Propose a week**; move one player; do **not** publish | raids filled from the sign-ups, the counts per role, the bench; the moved player stays moved after a reload (a draft). Members see nothing of it |
| W18 | on the server: `systemctl status guildledger-bot guildledger-web`, and the bot's channels in Discord | both "active (running)"; the bot posts as before |
| W19 | the next morning on the server: `ls /var/lib/guildledger/backups` | a file `web-<date>.db.gz` beside the archive's backups |

Result (admin, 2026-12-25 01:00, "all other tests passed"): passed W1 to W3, W5 to W10, W12, W13, W15, W16 and W18.
- **W4 failed:** Crafts answered "internal server error". Cause: the real archive has professions without numbers,
  the made-up guild had none. Fixed in round W2 (W21); the made-up guild now has the real shapes.
- **W14 in part:** no prompt in Brave on Android; it worked in Brave on a PC. Two more buttons in round W2 (W27).
- **Still open, "later":** W11 (sign-up), W17 (roster builder), W19 (the backup file: on the PC
  `ssh -t ubuntu@amazing-forever.com "sudo ls /var/lib/guildledger/backups"`, expect a `web-<date>.db.gz`).
- Seen on the way and changed in round W2: professions showed the character's name, a "g" stood behind every name in
  the chat, a found character got its class colour only under the mouse, words were cut in the roster ("HUNTE R").

Round W2 (W20 to W33, the changes after the first test) passed on 2026-12-25: `docs/dev/archive/checks-done-2026.md`,
"Website W2". Its two wishes (W24 the phone's columns, W25 newest line first) are round W4.

Rounds W3 (W34 to W40: emblem, pictures, one shape) and W4 (W41 to W53: phone roster, newest first, search previews)
passed on 2026-12-25: [archive/checks-done-2026.md](../archive/checks-done-2026.md) "Website W3" and "Website W4".

Round W5 (from the website into the game) passed on 2026-12-25: [archive/checks-done-2026.md](../archive/checks-done-2026.md)
"Website W5".

Round W6 (from the game onto the website) passed on 2026-12-25: the same file, "Website W6".

## Round W7: the roster builder knows hours and style (2026-12-25) — run after `git pull` and `.\tools\deploy-web.ps1`

Only the website changed: no bot, no companion, no addon. Do not publish a real week in these checks; "Discard draft" at the end.

| # | Do | Expect |
|---|---|---|
| W80 | `/amazing` > Raids > the officers' draft: Propose for next week. Then the website > **Raids** > **Roster builder**, next week: **Propose a week** | nearly the same raids, days and players. Differences have a reason: your own planner settings, pins or closed nights in the game, somebody who offered to lead and is not approved, a sign-up only one side has yet |
| W81 | look at the chips of a raid in the builder | "20:00: 8 of 10 can come" (your numbers), and how many like it competitive or relaxed when somebody said so |
| W82 | choose a bad start for a raid (15:00) | the chip turns orange, a button "Start 20:00 (… can)" appears; "To look at" names who cannot, with their hours; the button sets the better start |
| W83 | **Weights** > move "Same style" to 20, then to 0 | the week is worked out again; at 20 players of one style sit together more often |
| W84 | on the phone: tap a player in a raid, then **Take off**; tap somebody on the bench, then the raid's box for their role | the bar with the player's name appears, the seat is free, the other one is in |
| W85 | **Discard draft** | the page shows what was published before, or an empty week |

Result: (pending)

## Round W8: the website behind the Discord sign-in (2026-12-25) — run after the bot's deploy, then `git pull` and `.\tools\deploy-web.ps1`

Order matters: the bot first (it keeps the list of who is on our Discord server), about five minutes later the website.
A private window (Ctrl+Shift+N) is a browser that is not signed in. For W90 and W91 you need a second Discord account
that is not on our server; without one, skip them and say so.

| # | Do | Expect |
|---|---|---|
| W86 | private window: open `https://amazing-forever.com` | one box: the flag, "Amazing", a sentence and **Sign in with Discord**. No picture, no numbers, no Discord invite, no "Join us" |
| W87 | the same window: open `https://amazing-forever.com/roster`, then `/join`, then `/chat` | each time the sign-in box again, nothing of the guild |
| W88 | your normal browser, signed in: open the website | Home as always; roster, raids, chat open as before |
| W89 | **Admin** (side menu) > "See the site as…" > the link **open it** in its last line | the page somebody outside the server gets: picture, "Join us", "Our Discord", the counts. Only you as admin can open it this way |
| W90 | private window: sign in with the Discord account that is NOT on our server | the same page as W89 with a note "You are signed in as …"; `/roster` says "For members of our Discord" |
| W91 | there: **Join us**, fill it in, **Send**; then open **Join us** again | "Thank you"; the second time the form says an application of this account is waiting and Send is grey. In **Officers** the application shows the account |
| W92 | ask a member with the old Guild Member role and no linked character to open the website (in the linking week) | they get in and look around (banner of the linking week); before the linking week: "One step left" with the way to **verify-here** |
| W93 | your phone's calendar that follows the guild calendar (if you added it in W14 or W27): refresh it | still updates: it needs no sign-in |
| W94 | with an officer's companion running that has a website key: change your raid sign-up on the website, wait five minutes, `/reload` in game | the change is in the hub as before (round W5): the companion's key works without a sign-in |
| W95 | **Admin** > **Switches** > "Discord invite for signed-in visitors" off, then W89 again; switch it on again | the button "Our Discord" is gone, the form stays; on again it is back |

Seen at the deploy (Claude, in the admin's browser, 2026-12-25 05:50, bot and website deployed together): W86, W87 and W88 as expected (signed out: only the welcome text and the sign-in, and roster, chat and the application form lead to the sign-in; signed in as the admin: Home as before). The admin's own answer is still wanted for these three.

Result: (pending; W89 to W95 not run yet)

## Round W9: the points entries name the character (2026-12-26) — run after `git pull` and `.\tools\deploy-web.ps1`

Only the website changed. The admin's words: "your last entries" under the points tab show the boss names, not the member names.

| # | Do | Expect |
|---|---|---|
| W96 | the website > **Loot** (the Points page), right side: **Your last entries** | every line starts with your character's name in its class colour, then the boss or the item; a line with +0 is grey, not red |
| W97 | as an officer, the same page below it: **Last entries of the guild** | the last 30 entries of all members, each with the member's name; a member who is no officer does not have this box |

Result: (pending)

## Round W10: the officers' Data page (2026-12-26) — run after `git pull`, the bot deploy and `.\tools\deploy-web.ps1`

Raiders and raid nights stay empty until an officer with the next pack version was in a raid and the companion ran.

| # | Do | Expect |
|---|---|---|
| W98 | the website > **Officers** > **Data** | downloads on top; below them the raiders and raid nights, the same numbers as in game |
| W99 | press **Points** and **Raids** under "Download as a spreadsheet", open both in Excel | columns split, dates readable, names with their special letters right |

Result: (pending)

## Round W11: strikes in the roster builder (2026-12-26)

| ID | Do | Expect |
|---|---|---|
| W100 | Roster builder, open the weights | a slider "Reliable" at 8 |
| W101 | tap a raider who has strikes on Officers > Data | the bar below names them ("4 strikes") |
| W102 | **Propose**, then again with "Reliable" at 0 | with 8 raiders with strikes get the last seats, with 0 the earlier sign-up does |

Result: (pending)

## Round SW: the sign-up in steps, one for all characters (2026-12-26) — run after `git pull` and `.\tools\deploy-web.ps1`

Deploy it together with the pack that has rounds SU and AL (`raids.md`): otherwise website and game propose different weeks.

| # | Do | Expect |
|---|---|---|
| SW-1 | Raids > **My sign-up** (you are signed up) | "Your raid sign-up" in words, below it the calendar of 12 weeks with your answers in colour |
| SW-2 | Set one date to **No**, **Save and confirm** | "Not saved yet." while you change it; after saving the date is outlined |
| SW-3 | **Change** beside "Raids", pick another number of nights, **Save and confirm** | only that page opens; then the overview with the new number |
| SW-4 | **Go through all steps** | six steps on top; "Dates" wants a date or "Nothing is different"; the last page shows everything in words |
| SW-5 | With a linked second character of level 58 or more: first page | both characters, each with roles and First choice, Also good, Only if needed, Not raiding |
| SW-6 | Set it to **Also good** with a role, save; Raids > **Roster builder** | the second character is in the list with "2nd" beside the name |
| SW-7 | **Propose a week** | the two never sit on the same night |
| SW-8 | The same on a phone | nothing cut off; the buttons stay at the bottom |
| SW-9 | With "Send website sign-ups into the game" on: an officer with a companion types `/reload` twice, wait two minutes; look at **My sign-up** in the game on both characters | the same days on both, each with its own role and priority |
| SW-10 | Set more than 20 dates, some in the last weeks of the calendar, **Save and confirm**, open the page again | every date is still there |

Result: (pending)

## Round WP: the week as a picture for Discord (2026-12-28) — run after `git pull` and `.\tools\deploy-web.ps1`

| # | Do | Expect |
|---|---|---|
| WP-1 | As an officer: **Raids > Picture for Discord** | The published week as one picture: each raid with its number, day, time, lead and the names in class colours; who said no is not on it |
| WP-2 | Take the tick off one raid | It is gone from the picture at once |
| WP-3 | **Save picture**, open the file | The same picture, sharp |
| WP-4 | **Copy picture**, then Ctrl + V in a Discord channel only you see | The picture is in the message box |
| WP-5 | A week that is not published | "Nothing published", no picture |
| WP-6 | View the site as a member | No button "Picture for Discord"; `/raids/picture` says it is for officers |

Result: (pending)
