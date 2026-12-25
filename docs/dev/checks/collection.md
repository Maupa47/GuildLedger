# In-game checks: Collection: the companion and the bot's uploads, archive and log posts

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

## Loot outside the game (bot + companion, 2026-11-18) — run when ready

Needs: the bot updated (`.\tools\deploy.ps1`, a normal update), `[loot] webhook` set for `#guild-loot`
(docs/collection/ADMIN.md section 2, "Loot channel"), a collector with the new companion, and an officer who uses
Amazing Hub's loot tools (the Loot tab).

| # | What | Expected |
|---|---|---|
| D1 | officer, in game: Loot > Points → give a player +5 (any reason), `/reload` | companion window: `imported AmazingHub.lua: loot: points +1, standings …`; then `uploaded …` |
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
| E4 | officer PC (ideally one **without Python**): unzip, double-click `start-companion.cmd` | Python installs by itself (winget), the autostart question appears once, then `watching …\GuildLedger.lua` for every WoW account, `test upload OK`; in Discord the invitation channel gets "… is connected" |
| E5 | officer, in game: `/amazing` → Settings → Collector (officers) → tick → *Reload now* | `/gl status` starts with `Role: Collector`; after the next `/reload` the companion shows `uploaded N row(s)` and `#gl-ingest` shows the upload with ✅ |
| E6 | the officer logs in on an **alt** (same WoW account), writes in guild chat, `/reload` | uploaded as before; the archive names the same collector. If they have a second WoW account: tick the box there too, the companion window shows a second `watching …` line within a minute |
| E7 | publish a higher version (tag), restart the officer's companion | `updated the companion 0.6.0 -> …; restarting`, then it runs as before; `config.toml` unchanged |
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
