# Status

Last updated: 2027-01-02. Keep this file current and short (at most about 60 lines). Overview: [README.md](README.md).
Everything not tested, not measured or not built: [docs/dev/OPEN.md](docs/dev/OPEN.md). Finished work:
[docs/dev/archive/DONE-2026.md](docs/dev/archive/DONE-2026.md).

## What runs right now

| | Where | State |
|---|---|---|
| **Part 1: addon pack** | | |
| Players | CurseForge "Amazing Forever Guild Pack" | 0.16.0 (seen there 2026-12-31, uploaded 2026-12-30) |
| Code | `main` on GitHub `Maupa47/GuildLedger` (public); CI runs every test on push | 0.16.0; tag `pre-cleanup` marks 0.9.6 |
| **Part 2: collection system** | | |
| Bot | the VPS (`<server>` = `[deploy] ssh` in `bot\config.toml`), systemd `guildledger-bot` | 0.16.1 (`main` 31ff413, deployed 2027-01-02, with the website) |
| Companion release | GitHub release (officers' companions update from it) | `v0.16.1` (2027-01-01) |
| Collectors | the admin; two officers to add | officers: the button in companion-setup (`/collector panel`) |
| Backups | VPS, daily 04:30, 14 days | restore check passed 2026-11-12 |
| Monitoring | `#gl-ops` | **off**: `[ops] webhook` empty (docs/collection/ADMIN.md section 5) |
| **Part 3: Discord community** | | |
| Link, roles, sign-up, role menus, forums, loot commands | the same bot | as deployed with 0.11.0; Sign-up 2 on since 2026-12-25 (Verify gives Newcomer) |
| **Part 4: the website** | | |
| Guild website | `web/`, service `guildledger-web` on the VPS behind Caddy, `https://amazing-forever.com` | **live** since 2026-12-24 (round W1: passed except Crafts and the calendar button on Brave for Android; W11, W17, W19 open). Round 2 deployed 2026-12-25 (Crafts fixed, chat for every verified member, own roster columns and Home widgets, centred layout, Classic with the hub's art and one font; round W2 passed 2026-12-25). **Rounds 3 and 4 deployed, rounds W3 and W4 passed** (2026-12-25): round 3: the emblem is the flag alone, the profile picture is centred, a character's picture is shown large, Classic has angled corners on every box; round 4: the roster keeps every column on a phone (swipe sideways), the chat starts with the newest line, the search fields on Crafts, Bank, Items and Chat preview their results, Crafts lists the member with the most recipes first, the roster's Professions column shows main professions only. Routes into the game and Discord are switches, off until the bot and addon rounds |

Discord is only as current as the last `/reload` or logout of any collector (WoW writes addon data only then); the
bot then holds chat 60 s before posting.

## Next steps (in order)

0-. **0.17.0 is prepared, not released** (everything since 0.16.0; replaces 0.16.1, which was never uploaded; "after 0.16.1" below means 0.17.0; changelog in `docs/addon/CURSEFORGE.md`): merge only once it is on CurseForge. Bot, website and companion for it are live.

0. **0.16.0 is released** (2026-12-30: bot, website, companion, then the pack on CurseForge). The admin tested "the most important
   things"; everything "built, not released" below up to PR 72 is in it, its rounds stay open. Around 6 January: the website's loot guide.

0d. **Settings > Officers**: every officer setting on one page (admin, 2027-01-01): built, for the pack after 0.16.1 (addon only). Left:
   round OP (`docs/dev/checks/settings.md`).
0c. **Raid lead window** (admin's go 2026-12-31): built, not released (next pack after 0.16.0; addon only). Left: round RW
   (`docs/dev/checks/raidlead.md`).
0d. **Help button always red** (admin, 2027-01-01): built, after 0.16.1 (addon only). Left: ST-20 in `docs/dev/checks/tour.md`. 
0e. **Three new looks on trial** (admin, 2027-01-02): Bronze, War table, Open book, in Settings > Interface; Raid night by role in every look.
   Built, after 0.16.1 (addon only). Left: rounds LK1 and RN in `docs/dev/checks/looks.md`. All five styles stay to choose from.
0f. **Promote, Demote and Set Rank gone from the Roster's right-click menu** (admin, 2027-01-01): built, for the version after 0.16.1. Round RM
   (`docs/dev/checks/roster.md`).
0e. **Raid reports from Veterans, and who may pass on what** (admin, 2027-01-02): built, for the next test version. Round VR
   (`docs/dev/checks/raids.md`).
0a. **Instant link with a matching key** (admin's go 2026-12-29): built for 0.16.0 (addon, companion, bot, one text on the
   website). Left: the release (bot before companion), then round IK (`docs/dev/checks/discord.md`).
0a2. **Guests' reserves from softres.it, the hand-over list, the tooltip's "Reserved by"** (admin's go 2026-12-31): built, after 0.16.0. Round GS
   (`docs/dev/checks/loot.md`); a real Forever export (Gargul string and CSV, made on the site 2026-12-31 with made-up names) is read since
   the fix after 0.16.1's first zip: names with special letters, the CSV's new column names.
0b2. **The companion as one file** (admin's go 2026-12-29): merged 2026-12-30 (companion and bot 0.16.0). Left: round CF (`docs/dev/checks/collection.md`).
0b3. **A companion for verified members** (admin's choice 2026-12-31): built (bot, website, companion 0.16.1), switched off. Left: deploy bot
   and website, the switch, round CM (`docs/dev/checks/collection.md`), open companion-setup.
0b. **0.15.0: link codes without an officer online** (admin, 2026-12-25): released 2026-12-25 (bot, companion,
   CurseForge); the linking week runs since that morning. Left: round LK
   (`docs/dev/checks/discord.md`). Then **the Discord rework** (admin's go 2026-12-25): the linking week is built (`/setup week`, look-only website) and
   deployed (admin, said 2026-12-25). Round LW (`docs/dev/checks/discord.md`): LW-3 and LW-4 are open. The
   real week runs from 2026-12-25 06:29 to 2027-01-02 20:00; after that the admin decides on `/setup week end`.

   **Fixes of the admin's list** (2026-12-28, built, not released): rolls in raid chat and in every roll window, Pass and Cancel
   close it, calendar and This week together, Save under the answers and on closing. Rounds RO (`docs/dev/checks/loot.md`) and SV (`raids.md`).

   **New features of the admin's list** (2026-12-28, not released): every roll and bid in raid chat at once, bidding from 60 and 40, guests
   start with 60: from 6 January 2027 by itself, with an officers' switch; until then 30, 20 and the highest roll (round BI, `docs/dev/checks/loot.md`). The website's Points and Wishlists pages change their rules text by themselves on that day; the loot guide in its database keeps the old text: edit it once around 6 January. Raids
   numbered by date over the whole week (hub, bot, website: deploy and release together), "Extend" for a second night (round EX, `raids.md`). A raid loot leader for a
   raid without an officer (round LL, `loot.md`); since 2026-12-31 the raid's lead and the rank below the officers (Veteran) without being named (round VL); no-shows count until worked off (round NS, `raids.md`).
   Unusual sign-ups: a friendly line for the player, a list under Leadership > Data (round UN, `raids.md`). The week as a picture for Discord on the
   website (round WP, `web.md`). "Help" and "All lessons", lessons for bids and for the new officers' features (ST-20 to ST-26, `tour.md`).

   **Item database** (2026-12-26): game build 1.60.1.71619, raid items and boss drops of the open raids; goes out with the
   next pack, bot and website deploy. Our raids' own drops are in
   (export of 2026-12-26). Then round DB (`docs/dev/checks/crafts.md`).
   **Recipes sorted by skill** (admin, 2027-01-02): built, not released; round SK (same file).
   **Wishlists** (2026-12-26, built, not released): Raids > Wishlists, the website's Loot > Wishlist, and the way between them
   (new companion). Then round WL (`docs/dev/checks/wishes.md`). **Wishlist round** (2026-12-31, built, not released): regular ask for missing lists,
   60 wishes, search over all raids, filters for slot, class and "my class", who reserved an item, "On your wishlist" in the roll window (round WR). **Loot > Wishlists instead of Items, and wishlists for guests; own filters for a list; the wishlist in the two-day reminder** (2026-12-31 and 2027-01-01, for the version after 0.16.1; addon only): round WG. **Soft reserves** (2026-12-29, built, not released): two wishes a raid; the first of them who
   presses starts a roll among those who reserved the item, for the off-spec price; from 6 January 2027, with an officers' switch (round SR, `wishes.md`). A new game build is looked for daily (workflow `catalog-check`).

0c. **The new tutorial** (admin, 2026-12-26), built, not released: the Start here list, the practice roll, the "?" on
   every page instead of the tour. Left: round ST (`docs/dev/checks/tour.md`),
   three members try it before the release. Two lessons more (2027-01-01, after 0.16.1): the search and the Crafts tab (ST-26 to ST-31).

1. **Officers:** update the pack to 0.16.0 (why: OPEN.md sections 11 to 13); `/collector invite` for the two officers (bot needs *Manage Webhooks* in `#gl-ingest`).
2. **The addon's in-game checks all passed** (admin, 2026-12-24: tested over several days, everything worked); the
   rounds are in `docs/dev/archive/checks-done-2026.md`. Still to note when it happens: the measurements in
   [docs/dev/OPEN.md](docs/dev/OPEN.md) sections 2 and 12.
3. **Discord checks**, now that the bot is deployed: OPEN.md section 3 (with the few Discord rows of the addon's
   rounds). Monitoring webhook for `#gl-ops`.
4. Raid bugs come first: fixed on `main`, released from there.
   Waits for the next pack and website deploy: whoever gave a seat back no longer counts as "sat out last week"
   (round DN, `docs/dev/checks/raids.md`).
   **Declines and no-shows** (admin, 2026-12-26): step 1 built, every raid night is recorded by itself (round NR); step 2 built,
   Leadership > Data and Officers > Data on the website (rounds DT, W10); step 3 built: the weight
   in the roster, addon and website (rounds RW, W11). Deploy the bot before the pack.
5. The UI preview was compared with the game in both looks (2026-12-15). The hub display faults found on
   the way and by the admin are fixed, the sign-up's answers have colours; round V1 passed in game 2026-12-24;
   they go out with 0.13.0.

6. **0.13.0 is on CurseForge** (admin, said 2026-12-24); GitHub release `v0.13.0` published 2026-12-24 (after a fix of
   eight lint warnings, no change in behaviour). Still to do: merge pull request #27, deploy the bot. Open questions: `docs/dev/QUESTIONS.md` 17 to 24. (Package and changelog ready 2026-12-16; branch `feature/notes-december`; the December notes, admin, 2026-12-15): three names to raid with, hours
   10:00 to 09:00, raid loot page and drop list, alt tags, login window, raid addons and look for officers, Modern's
   colours, the bot's raid posts; since 2026-12-16 points that no longer overwrite each other, officers correct sign-ups, competitive or
   relaxed, the draft by hand (OPEN.md section 13); since 2026-12-20 the highest roll wins, everybody sees the rolls, the
   calendar starts on Monday (OPEN.md section 14, round LR; the package must be built again). **All officers update together.** The short round of five
   checks passed (admin, 2026-12-16); all its in-game rounds, ND, V1, OF, PS, LR and the two-version round RX, passed
   on 2026-12-24 (RX only in the admin's general answer). Left: merge, deploy
   the bot; DR (docs/dev/checks/discord.md) after the bot is deployed.

7. **The website**: the three checks left of round W1 (W11 sign-up, W17 roster builder, W19 backup file). **The door**
   (live since 2026-12-25 05:50, deployed together with the bot that writes `server_members`): nothing without the Discord
   sign-in, and only people on our Discord server get the website; left: round W8 from W89 on. Then
   the bot round (`docs/dev/WEB_ROUND_BOT.md`). **The addon round** (`docs/dev/WEB_ROUND_ADDON.md`), step 1 built 2026-12-25:
   website sign-ups, raid weeks and seat answers go into the game through an officer's companion with a key; round W5 passed.
   Step 2: calendar events, craft orders, bank requests and needs, polls and the bulletin of the game show on the website; round
   W6 passed. Step 3: the roster builder's planner knows raid hours and competitive or relaxed and proposes the game's week;
   left: `.\tools\deploy-web.ps1` and round W7 (`docs/dev/checks/web.md`). **0.14.0 is on CurseForge** (admin, said 2026-12-25);
   the GitHub release `v0.14.0` too (2026-12-25). Blizzard's answers are unmeasured until W8.

8. **Fewer tabs and two loot helpers** (admin, 2026-12-26; built, not released): the raid screens right under Raids, Calendar
   at the top, Sync under Leadership, Audit and Raid Tools gone; "Call /roll", Shift + click on loot. Left: round TB
   (`docs/dev/checks/raids.md`).
9. **The raid sign-up in steps** (admin, 2026-12-26): built, not released: six steps, overview with the calendar,
   reminder every two days (round SU); one sign-up for all characters of a player with a priority each (round AL, `docs/dev/checks/raids.md`).
   The website has the same steps and planner rules (round SW, `docs/dev/checks/web.md`). Left: release the pack and deploy the website together,
   else they propose different weeks; then the rounds.
9b. **All on one page, and a raid's own time** (admin, 2027-01-01): built, not released (addon only; after 0.16.1). Left: round OP
   (`docs/dev/checks/raids.md`).
9c. **60 single dates, 12 weeks in the calendar** (admin, 2027-01-02): built, not released. Order: bot, website, then the pack after 0.16.1. Left: round DT60
   (`raids.md`), SW-10 (`web.md`).
10. **Raid channels and raid messages** (admin, 2026-12-28; bot only): live and switched on since 2026-12-30.
   `/raidping` and the note with commands are live since 2027-01-01. Left: deploy its private messages and the fix for a "no" after a "yes" (the post kept the yes), then rounds RC-3 to RC-18 (`docs/dev/checks/discord.md`).

## Known limits

The collection system's limits (chat text only when someone saw the line live, history about 27 h, roster
changes from the comparison have a time window): [docs/dev/SPEC_GUILDLEDGER.md](docs/dev/SPEC_GUILDLEDGER.md)
section 11.
