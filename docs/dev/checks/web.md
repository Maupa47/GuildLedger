# Checks: the guild website

Run these and paste the results back to Claude Code (what you see in the right column when it differs). When every
check of a round has passed, the round moves to [archive/checks-done-2026.md](../archive/checks-done-2026.md); the
list of all check files is [README.md](README.md). Check ids are not unique across files: name the round with the id.

No game client is needed for round W1. Everything in it was tried by Claude on a made-up guild (72 automatic tests,
every page looked at on a phone and a PC in both looks); what only the real server, Discord and Blizzard can show is
here.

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

Result: (pending)
