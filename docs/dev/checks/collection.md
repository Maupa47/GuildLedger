# In-game checks: Collection: the companion and the bot's uploads, archive and log posts

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

## CF: the companion as one file (2026-12-29) — on your PC, after `git pull` and the bot deploy

Set-up: close the companion's window first. Then `git pull` on `main` and `.\tools\deploy.ps1`. This was tried with
made-up data on Linux, not on Windows.

| # | Do | Expect |
|---|---|---|
| CF-1 | Open the folder `companion` in the Explorer | `README.md`, `companion.py`, `start-companion.cmd`, your `config.toml` (and `tests`, which officers do not get). An old `guildledger` folder with only `__pycache__` in it, `spool.db` and `logs` may still lie there |
| CF-2 | Double-click `start-companion.cmd` | "your settings were moved to the new config.toml", then the list "What this program sends to our guild's Discord", then `reading …\GuildLedger.lua` |
| CF-3 | Wait a few seconds | "your upload link works" may show or not, then "sent to our Discord: … chat, …" once: everything in the game's files goes out one more time. In the Discord log channels **nothing appears twice** |
| CF-4 | Open `config.toml` with Notepad | your name, the link and the website key are filled in, every line is explained. Do not post a picture of it |
| CF-5 | Write a line in guild chat, `/reload` | within a few seconds "sent to our Discord: 1 chat …"; the line is in the chat log channel after about a minute, once |
| CF-6 | Wait up to five minutes | "website: connected, nothing new" or how many sign-ups are in the game after the next `/reload` |
| CF-7 | Close the window, start it again | the same start; nothing is sent again when nothing changed |
| CF-8 | Start it a second time while it runs | the second window says "the companion is already running in another window" |
| CF-9 | Restart the PC (only if you had it start with Windows) | the window opens by itself, minimised |
| CF-10 | After the release: an officer starts their companion | it updates itself, "your settings were moved to the new config.toml"; their folder then holds the four files, `data`, and what the old version had collected (`spool.db`, `logs`) |
| CF-11 | Discord, companion-setup: **Get my companion** | the zip holds four files: `README.md`, `companion.py`, `config.toml`, `start-companion.cmd` |

Result: (pending)

## Loot outside the game (bot + companion, 2026-11-18) — run when ready

Needs: the bot updated (`.\tools\deploy.ps1`, a normal update), `[loot] webhook` set for `#guild-loot`
(docs/collection/ADMIN.md section 2, "Loot channel"), a collector with the new companion, and an officer who uses
Amazing Hub's loot tools (the Loot tab).

| # | What | Expected |
|---|---|---|
| D1 | officer, in game: Loot > Points → give a player +5 (any reason), `/reload` | companion window: `sent to our Discord: 1 points, 1 standing …` |
| D2 | Discord: `/dkp` | the standings, as in game; `/dkp character:<that player>` shows their points |
| D3 | `#guild-loot` after ~10 minutes | one line `💰 +5 <reason> by <officer>: <player>` |
| D4 | a raid with master loot: award one item, finish the raid (leave the instance), `/reload` | `#guild-loot`: `🎁 <player> got [<item>] (<raid>)`, and ~10 min after the raid ended one embed "Raid: <name>" with bosses, attendance, loot, standings |
| D5 | two officers with companions both `/reload` after the same raid | every line and the raid summary appear **once** |
| D0 | after the deploy: type `/wish` in Discord; then `/dkp` | no `/wish` or `/wishlist` (restart Discord with Ctrl+R if they are still listed); `/dkp` is offered |

Only with `[loot] wishlists = true` (off since L4, 2026-12-08):

| # | What | Expected |
|---|---|---|
| D6 | a member adds items to their wishlist in game; a collector `/reload`s; Discord `/wishlist character:<member>` | the same items in the same order |
| D7 | Discord: `/wish add item:<item ID or Wowhead link>`, then `/wish export` | "Added …"; a line `GLW1:<your character>:<id>,…` to copy (the hub's wishlist window imports it since 0.5.4; hidden since 0.9.0) |
| D8 | `/wish add` for someone else's character (not an officer) | refused: "not one of your linked characters" |

Result: (pending)

## Easy collector setup (0.6.0, 2026-11-19) — run when ready

Needs: the bot updated (`.\tools\deploy.ps1`), the bot's permission **Manage Webhooks** in `#gl-ingest`, the
release published (`git tag v0.6.0`, `git push origin v0.6.0`; docs/collection/ADMIN.md section 4) and a second
person (or a second Windows user/PC) to play the officer. None of this could be tried from the build machine:
Discord and Windows are only covered by tests with stand-ins.

| # | What | Expected |
|---|---|---|
| E1 | Discord, officer channel: `/collector invite user:@officer` | a message that mentions the officer, with a green button; `/collector list` shows them under "Invited, package not fetched yet" |
| E2 | somebody else presses the button | "This button is for the invited officer only." |
| E3 | the officer presses the button | a private message with three steps and `GuildLedger-collector-<name>.zip`; a new webhook "GL <name>" in `#gl-ingest` → Integrations |
| E4 | officer PC (ideally one **without Python**): unzip, double-click `start-companion.cmd` | Python installs by itself (winget), the autostart question appears once, then `reading …\GuildLedger.lua` for every WoW account, `your upload link works`; in Discord the invitation channel gets "… is connected" |
| E5 | officer, in game: `/amazing` → Settings → Collector (officers) → tick → *Reload now* | `/gl status` starts with `Role: Collector`; after the next `/reload` the companion shows `sent to our Discord: …` and `#gl-ingest` shows the upload with ✅ |
| E6 | the officer logs in on an **alt** (same WoW account), writes in guild chat, `/reload` | uploaded as before; the archive names the same collector. If they have a second WoW account: tick the box there too, the companion window shows a second `reading …` line within a minute |
| E7 | publish a higher version (tag), restart the officer's companion | `updated to version …, starting it`, then it runs as before; `config.toml` unchanged |
| E8 | `/collector remove user:@officer`, officer `/reload`s in game | the webhook is gone from `#gl-ingest`; the companion window shows an upload error (link no longer valid); nothing new in the archive |

Result: (pending)

## One button for all officers (2026-12-25) — after deploying the bot and the website

| # | Do | Expect |
|---|---|---|
| CP-1 | `/collector panel channel:#companion-setup` | "Posted in …"; the channel shows a text and a green button **Get my companion** |
| CP-2 | `/collector panel` in a channel everybody can see | "Everybody can see that channel …"; nothing is posted there |
| CP-3 | an officer presses the button | only they see a zip and the steps; `/collector list` shows them |
| CP-4 | they unzip it and start `start-companion.cmd` | "… is connected" in the channel; the companion's window says "connected to the website" |

Result 2026-12-25: CP-1 passed; CP-3 passed with the admin's account (the package was taken back with `/collector remove`,
because a new package replaces the website key the person had). Open: CP-2, CP-4.

## The members' companion (2026-12-31)

Needs: bot and website deployed. **M** = a member with a linked character and without officer rights, on their own PC, with the addon pack.
Nothing of this was tried on Windows, in the game or on Discord.

| # | Do | Expect |
|---|---|---|
| CM-1 | admin: `/collector panel channel:#companion-setup`, delete the old message | the text has a part for members and one for officers |
| CM-2 | M presses the button while the switch is off (let only M see the channel for the test) | "not switched on yet" |
| CM-3 | website > Admin > **Companion for members** on; M presses again | a zip and two steps, only visible to M |
| CM-4 | M unzips it, starts `start-companion.cmd` | the window lists what a member's sends; "website: connected" or what waits |
| CM-5 | M signs up for raids on the website, waits 5 minutes, `/reload`, waits 90 seconds | the hub's "My sign-up" says "Changed on the website", with no officer needed |
| CM-6 | M changes the sign-up in the game, `/reload`, waits 2 minutes | the website shows the change |
| CM-7 | M writes in guild chat while no collector is online, `/reload`, waits 2 minutes | website > Guild chat: the line with the mark "unconfirmed"; not in Discord |
| CM-8 | an officer with a companion logs in, waits 3 minutes, `/reload`, waits 3 minutes | the mark is gone; the line is in the Discord log once |
| CM-9 | admin: `/collector remove` for M | M's window says within 5 minutes that the key is not valid any more |

Result: (pending)
