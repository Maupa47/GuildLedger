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

## Round W4: phone roster, newest first, search previews (2026-12-25) — run after `git pull` and `.\tools\deploy-web.ps1`

Needs: the pull request merged; Ctrl+F5 once on the first page; a phone; for W48 a member without officer rank (or a
second Discord account).

| # | Do | Expect |
|---|---|---|
| W41 | PowerShell in the repository: `git pull`, then `.\tools\deploy-web.ps1` | green lines; the site opens, you are still signed in |
| W42 | PC: Roster > **Columns**, tick five or more, **Save**; then open Roster on the phone and swipe the table to the left | every chosen column is there; the table moves sideways under the finger, the character's name stays in place at the left; the page itself does not move sideways |
| W43 | **Chat** | the newest line is the first one, today's day on top, older days below; **Older** is at the bottom and continues with older lines |
| W44 | Home with the Guild chat widget (Home > **Arrange** to add it) | the widget starts with the newest line too |
| W45 | **Crafts**: click the search field, type `po` (do not press Enter) | a list opens under the field: recipes with their profession and "N crafters", what somebody in the guild can make first; a click opens that recipe with its crafters; typing a profession's name ("alch") offers the profession |
| W46 | **Bank**: type the first letters of something that is in the bank | the items in the bank that match, with how many; a click shows where it lies |
| W47 | Loot > **Items**: type `sw` | items with slot and item level in their quality colour; a click opens the item |
| W48 | **Chat**: type a word, as you; then a member without officer rank types a word from officer chat | the latest lines with that word, who wrote them and when; a click opens the chat at that line. The member gets no line from officer chat |
| W49 | in one of these lists: arrow down, arrow down, Enter; then type again and press Esc; then type and press Enter without choosing | the arrows mark a row and Enter opens it; Esc closes the list; Enter alone searches as before |
| W50 | **Crafts**, the profession cards | in every card the member with the most recipes (the number in the box at the right) stands first, then downwards |
| W51 | **Roster**, column Professions; then open a character who cooks or fishes | the column shows main professions only (no Cooking, First Aid, Fishing); the character's own page still lists all of them |
| W52 | Ctrl+K search and the roster's "Filter by name" | the same as before |
| W53 | Look and settings > Modern: Crafts search, Roster on the phone | the same behaviour in Modern, with rounded boxes |

Result: (pending)

Round W5 (from the website into the game) passed on 2026-12-25: [archive/checks-done-2026.md](../archive/checks-done-2026.md)
"Website W5".

## Round W6: from the game onto the website (2026-12-25) — with the game and the hub as an officer

The order in W69 matters: the bot must know the new rows before the companion sends them. An old bot throws them away, and the
companion sends a row again only after it changed in the game.

| # | Do | Expect |
|---|---|---|
| W69 | close the companion's window. PowerShell in the repository: `git pull`, then `.\tools\deploy.ps1` (the bot), then `.\tools\deploy-web.ps1` (the website), then start the companion again (`companion\start-companion.cmd`) | green lines from both; the companion's window starts without an error |
| W70 | in the game, `/amazing`: make a calendar event (Guild > Calendar) and answer it, place a craft order (Crafts > Orders), ask the bank for an item (Bank > Requests), set a need (Bank > Needs), make a poll and vote (Guild > Polls), post a notice (Guild > Bulletin). Then `/reload` and wait 5 minutes | the companion's window shows a line "hub: … guild lists 6" or a higher number |
| W71 | website > **Calendar**: click the event | it stands on its day at the right time; its box says "in the game" and shows your name in green |
| W72 | website > Calendar, a week with published raids | each raid once, not a second time as an event |
| W73 | website > **Crafts** > orders | below the website's own orders: "Asked in the game" with your order, who can craft it, no buttons |
| W74 | website > **Bank** | "Requests from the game" with your request, "What the bank needs" with "… of …"; the first number is what the bank holds |
| W75 | website > **Polls** | "Asked in the game": the question with counts; your answer is marked; no names |
| W76 | website > **Home** | the notice under "From the officers", marked "from the game's bulletin" |
| W77 | in the game: delete the event, cancel the order, close the poll, remove the notice; `/reload`, wait 5 minutes, look at the website again | event, order and notice are gone, the poll says "Closed" |
| W78 | in the game: place an order for **one** crafter; `/reload`, 5 minutes; a third member opens the website's orders | the third member does not see it; you and that crafter do |
| W79 | Admin > See the site as… > guest: Calendar and Home | the event and the notice from the game are not there |

Result: (pending)
