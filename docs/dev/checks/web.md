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

## Round W2: the changes after the first test (2026-12-25) — run after `git pull` and `.\tools\deploy-web.ps1`

Needs: the pull request merged; a member's help or a second Discord account for W25; an Android phone for W27; the
game open beside the browser for W31. Press Ctrl+F5 once on the first page, so the browser takes the new styles.

| # | Do | Expect |
|---|---|---|
| W20 | PowerShell in the repository: `git pull`, then `.\tools\deploy-web.ps1` (no `-FirstTime`) | green lines, "the website answers"; the site opens and you are still signed in |
| W21 | **Crafts** | no error page; one card per profession with its name (Alchemy, Tailoring, …), below it characters with their skill; "?" where the game told only that the character has the profession |
| W22 | **Roster**: look at the table | the Professions column shows the professions' names with the skill ("Alchemy 300"); no round badges with letters; the class is a word ("Hunter"); no word is cut in the middle, only a name of two parts may stand on two lines |
| W23 | Roster: click the title **Level**, click it again, then **Last seen** | the table sorts by that column; the second click turns the order; a small arrow marks the column |
| W24 | Roster > **Columns**: untick Raids, tick Joined, move Rank to the top with its arrow, **Save**; then open Roster on your phone | the table has exactly those columns in that order, on the phone too (the first two columns there); Columns > **Back to the usual ones** brings the old table back |
| W25 | **Chat** in the side menu, as you; then a member without officer rank opens Chat | you: the guild chat, no "g" behind names, a line written from an alt shows the main in brackets behind the name, a channel picker with "Officer". The member: the guild chat, no channel picker, no officer line, also not through the search |
| W26 | press Ctrl+K, type the first letters of a member's name, do not move the mouse | the name stands in its class colour at once |
| W27 | Android phone, Brave: Calendar > **Add to my phone's calendar** > **Add to Google Calendar (Android)**; if nothing opens: **Download as a file** | Google Calendar asks whether to add the calendar "Amazing"; or the downloaded file opens in the phone's calendar with your raids |
| W28 | Home > **Arrange**: untick Points, tick Guild chat, move it to the top, set it to Full, **Save my Home** | Home shows the guild chat on top over the full width and no Points; other members' Home is unchanged; Arrange > **Back to the usual arrangement** undoes it |
| W29 | PC, browser window maximised on the wide screen | the whole site is one block in the middle; the crest and "Amazing" start at the block's left edge, search, bell and your picture end at its right edge; the side menu sits directly left of the page |
| W30 | drag the window slowly narrower, down to phone width | first the side menu shrinks to icons; then, before the page gets squeezed, the menu becomes the bar at the bottom in the middle; never a sideways scroll bar on the page |
| W31 | Classic look, with the guild window open in game beside it: Home, Roster, Raids, Loot, a character | parchment page, leather title bars, corners cut like the addon's boxes, yellow text on buttons, a red main button, black input fields; **one font** everywhere, numbers included. Tell Claude what still looks unlike the game |
| W32 | Look and settings > **Modern**, Save; open Home and Roster; switch back if you like | Modern looks as before the change (flat, your colours), in the new centred layout |
| W33 | on the phone: Home, Roster, Chat, Calendar, in Classic | readable without sideways scrolling; the bottom bar changes pages; "More" opens the whole menu with Chat in it |

Result: the admin answered W20 to W33 on 2026-12-25 02:21 ("ill answered 20-33 and added 2 things in the end"), but the
answers did not reach Claude (not in the chat, not in the repository): to be pasted. Named in the chat and changed in
round W3: the emblem ("not really good", white around it), the profile picture off-centre in its button, the
character's picture "really small", and boxes of two kinds (square and angled).

## Round W3: emblem, pictures, one shape (2026-12-25) — run after `git pull` and `.\tools\deploy-web.ps1`

Needs: the pull request merged; Ctrl+F5 once on the first page.

| # | Do | Expect |
|---|---|---|
| W34 | PowerShell in the repository: `git pull`, then `.\tools\deploy-web.ps1` | green lines; the site opens, you are still signed in |
| W35 | look at the emblem top left, on the public page (private window) and on the browser's tab | the flag alone: black cloth with two tails, gold border, white tree. No circle, no white around it |
| W36 | look at your picture top right | it sits in the middle of its box, the box has angled corners, nothing is cut off at one side |
| W37 | Roster > your character | your character stands large between the two gear columns, about as tall as the columns; head and feet are not cut off. If it is cut or still small: say which, and roughly by how much |
| W38 | Classic: Home, Raids, Roster, Loot, Bank, Calendar, a character, Look and settings; open the menu under your picture, the search (Ctrl+K) and Roster > Columns | every button, tag, field, countdown box, item, seat, menu and pop-up has angled corners; no round and no plain square box is left. Name any you still find |
| W39 | Look and settings > Modern, Save; Home and Roster | Modern is as before, with rounded boxes. Say so if Modern should get angled corners too |
| W40 | on the phone, Classic: Home, a character, Raids | the same shapes; the character's picture stands above the gear, not cut off |

Result: (pending)
