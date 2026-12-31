# Collection system: admin guide

For the GuildLedger admin. Covers the part outside the game: Discord, the bot on the server, the officers'
collectors, monitoring and backups. (Players only need the addon pack: [../addon/README.md](../addon/README.md).)

```
Officer PCs (collectors)                                Server (bot, always on)
 WoW + addon --SavedVariables file--> companion  --upload-->  #gl-ingest  -->  guildledger-bot
                                                                               merges into the archive (SQLite)
                                                                               posts to the chat and roster log channels
```

Run every PowerShell command below in the repository folder. If PowerShell refuses scripts, prefix them with
`powershell -ExecutionPolicy Bypass -File`, or allow local scripts once with
`Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.

## 1. Where every setting lives

| File | On which machine | Contains | How it gets there |
|---|---|---|---|
| `bot\config.toml` | your PC (master copy, git-ignored) | bot token, channel and server IDs, webhooks, collector list | copy of `bot\config.example.toml`, filled in by you |
| `/etc/guildledger/config.toml` | server | the same | `.\tools\deploy.ps1 -UpdateConfig` |
| `companion\config.toml` | each collector PC (git-ignored) | name, personal upload link, personal website key, what to send (the game folder is found automatically) | inside the zip the bot gives the officer (section 3); a new website key alone: the file `website.toml` from the website (`docs/web/ADMIN.md` section 4) |

Every value has a comment in the example file saying where to find it. Secrets (token, webhook URLs) never go
into git, chat or screenshots.

## 2. Discord setup (once)

The bot application, its permissions, the server's channels and roles, the sign-up, role menus and the
character forum are in **[../discord/SERVER.md](../discord/SERVER.md)** (moved there 2026-11-24). For the
collection system you need in addition:

1. **Channels** (all private: you, officers, the bot):
   - `#gl-ingest`: collectors upload here (bot: View Channel, Read Message History, Send Messages, Add Reactions,
     Manage Webhooks for `/collector invite`)
   - `#guild-chat-log` and `#guild-roster-log`: the bot posts here through a webhook each
   - optional `#gl-ops` (monitoring, section 5) and `#gl-backup` (section 6)
2. Fill in `bot\config.toml` (`[discord]`, `[post]`, `[collectors]`), then `.\tools\deploy.ps1 -UpdateConfig`.

Slash commands: `/link`, `/unlink`, `/main`, `/chars`, `/whois`, `/seen`, `/joined`, `/activity`, `/dkp`, `/loot`,
`/item`, `/craft`, `/bank`, right-click → Apps → Characters; officers (Manage Roles): `/linkstatus`, `/linkapprove`,
`/inactive`, `/roles`, `/catalog status|export`; admins (Manage Server): `/setup …`, `/collector panel|invite|remove|list`.

### Loot: `/dkp`, `/loot` and the loot channel (optional)

The collectors' companions also send Amazing Hub's loot data (from `AmazingHub.lua`, unless they set
`send_hub_data = false`). Without a loot channel it is only archived and the commands above work. To get posts:
1. Create a channel `#guild-loot` (officers, or the whole guild if you want the standings public), then
   *Edit Channel → Integrations → Webhooks → New Webhook → Copy Webhook URL*.
2. In `bot\config.toml` under `[loot]`: `webhook = "<that URL>"`. Then `.\tools\deploy.ps1 -UpdateConfig`.
3. The bot then posts there: each item handed out (`🎁 Name got [Item] (Raid)`), each points change (one line per
   award, e.g. `+10 Boss kill: Ragnaros by <officer>: <names>`), and after every raid night one summary (bosses
   killed, attendance, loot, top 10 standings). Rows wait `hold_seconds` (10 minutes) so every collector's copy is
   merged first. Rows from before the bot's first start are archived, not posted.

The data exists only if officers give out points and items through Amazing Hub in game, and reaches Discord after a
collector's `/reload` or logout. Wishlists are not part of the guild's loot rules, so `/wish` and `/wishlist` are
switched off (`[loot] wishlists = true` brings them back; nothing stored is deleted).

## 3. Adding an officer as a collector, and companions for members

Once: give the bot the **Manage Webhooks** permission in `#gl-ingest` (channel → Edit Channel → Permissions).

**One button for all officers (2026-12-25):** `/collector panel channel:#companion-setup` posts a permanent button **Get my
companion**. Every officer (Discord right *Manage Roles*) who sees that channel gets their own package from it, without an invitation; the
bot refuses a channel @everyone can see. Taking someone's officer role away does not switch their collector off:
`/collector remove` does. Steps 2 and 3 are the same for both ways.

**Members (2026-12-31):** whoever presses the same button without officer rights gets a member's companion. Needs:

1. Bot and website deployed (both, in any order; nothing happens before step 2).
2. Website > **Admin** > switch **Companion for members** on. Off again = all of them stop at once.
3. `/collector panel channel:#companion-setup` once more (the text changed), delete the old message, then let the role
   Linked Member see the channel.

A member's companion has no upload link, only a website key, so Discord's limit on webhooks does not count. The key works while the member is
on our Discord and has a linked character in the guild. The bot believes it only about the member's own characters: raid
sign-up, wishlist, professions. Guild chat, bank and boss drops wait as "unconfirmed" on the website until an officer's upload shows
the same, 30 days at most. Everything else in the file is thrown away. To stop one member: `/collector remove`, or website > Officers >
Companion > All keys. `/collector invite` always gives the full companion: only for people you trust like an officer.

The package's `config.toml` also holds the officer's key for the website (sign-ups and raid weeks into the game). It is new
with every package, and the one before stops working. The address comes from `[website] url` in `bot\config.toml` (default:
our site; empty: no key).

For one person, by name:

1. In an officer channel: **`/collector invite user:@officer`** (optional `name:` = how the archive calls
   them; default: their linked main character, else their Discord name). Needs *Manage Server*.
2. The officer presses **Get my collector package** under the bot's message. The bot creates their personal
   webhook in `#gl-ingest`, registers it (no config change, no restart) and shows them, privately, a zip with
   the companion and a finished `config.toml`. They follow the three steps in the message
   ([README.md](../../companion/README.md) is in the zip).
3. When their companion starts for the first time, the bot writes "… is connected" into the channel of the
   invitation.

`/collector list` shows everyone set up, their last upload and open invitations.
**Revoking:** `/collector remove user:@officer` deletes their webhook (effective at once). Their earlier rows
stay in the archive. An officer who lost the zip presses the button again (same link); to give someone a
**new** link, remove and invite them again.

The package is built on the server from the deployed code, so officers get the version the bot runs. Their
companions then **update themselves** from the GitHub release (section 4, "Releases").

By hand, without the commands (still works): create a webhook in `#gl-ingest`, add `<webhook ID> = "<name>"`
under `[collectors]` in `bot\config.toml`, `.\tools\deploy.ps1 -UpdateConfig`, send the officer
`dist\GuildLedger-collector-<version>.zip` and, privately, the webhook URL.

**Your own PC as a collector:** `.\tools\install.ps1` links `addon\GuildLedger` and `addon\AmazingHub` into
the game's AddOns folder (changes apply on `/reload`). The companion: `companion\config.toml`, started with
`companion\start-companion.cmd`.

**What stays on an officer's PC:** no chat. The companion remembers what it has sent as fingerprints (`data\memory.json`);
the collected chat is only in the bot's archive. Versions up to 0.15 kept a copy in `spool.db` and `logs\`: the companion
leaves it alone, everybody can delete their own.

## 4. Server operations

Server: a small VPS, key login only. Below, **`<server>`** stands for its SSH login (`user@address`), which is
kept in your git-ignored `bot\config.toml` under `[deploy] ssh` (`deploy.ps1` reads it from there). The bot
opens no port; the firewall allows only SSH.

| Task | Command (PowerShell on your PC) |
|---|---|
| Update the bot's code | `.\tools\deploy.ps1` (config and archive stay) |
| Send changed settings | edit `bot\config.toml`, then `.\tools\deploy.ps1 -UpdateConfig` |
| See what would be sent | `.\tools\deploy.ps1 -DryRun` |
| Status | `ssh <server> "systemctl status guildledger-bot --no-pager"` |
| Logs | `ssh <server> "journalctl -u guildledger-bot -n 100 --no-pager"` |
| Archive stats | `ssh <server> "sudo -u guildledger /opt/guildledger/venv/bin/python -m guildledger_bot --config /etc/guildledger/config.toml check"` |
| Report for a day | same as above with `report` (add `--day YYYY-MM-DD` for another day) |
| Backup now + restore check | `ssh <server> "sudo systemctl start guildledger-backup && sudo -u guildledger /opt/guildledger/venv/bin/python -m guildledger_bot --config /etc/guildledger/config.toml verify-backup"` |

`deploy.ps1 -FirstTime` was used once to set up the server (it also sends the archive). Never run it again:
the server refuses to replace an existing archive.

On the server: code `/opt/guildledger/src`, venv `/opt/guildledger/venv`, settings
`/etc/guildledger/config.toml` (mode 600), archive `/var/lib/guildledger/guildledger.db`, backups
`/var/lib/guildledger/backups/`.

### Releases: updating every officer's companion

Officers' companions check the project's newest GitHub release when they start and install it themselves
(code only; `config.toml`, the upload link and their data are never in the package and never touched).
To publish a version:

1. Set the version in `companion\companion.py` (`__version__`) (and the TOC / `pyproject.toml` files), commit, push.
2. `.\tools\deploy.ps1` first, so the bot understands whatever the new companion sends.
3. `git tag v0.6.0` and `git push origin v0.6.0` (the tag must match the version). GitHub then runs the tests,
   builds the update package (`tools/build-companion-release.py`) and publishes the release (`.github/workflows/release.yml`).

An officer can switch this off with `update_automatically = false` in their `config.toml`. Your own PC runs the companion from the repository and updates
with `git pull`.

## 5. Monitoring (`#gl-ops`)

Optional. Every morning (06:00) the bot posts a report for the previous day: chat lines, share with text,
lines filled by members, longest stretches without text, uploads per collector, roster changes. It also warns
when no upload arrived for 6 hours and notes every rejected upload.

1. Create a private channel `#gl-ops` (only you and officers).
2. `#gl-ops` → *Edit Channel → Integrations → Webhooks → New Webhook* → *Copy Webhook URL*.
3. `bot\config.toml`, section `[ops]`: `webhook = "<paste the URL>"`. Optionally change `report_hour`
   and `alert_after_hours`.
4. `.\tools\deploy.ps1 -UpdateConfig`
5. Check: the "Report for a day" command in section 4 posts a report to `#gl-ops` right away.

Also: GitHub Actions runs all tests on every push (repository → *Actions*); in game `/gl status` shows the
relay state and which addon versions others run.

## 6. Backups

Daily at 04:30 on the server, kept 14 days. Optional off-server copy: create a private `#gl-backup` channel,
a webhook in it, put its URL in `[backup] webhook`, `-UpdateConfig`.

**Restore** (e.g. on a new server):
```
ssh <server>
sudo systemctl stop guildledger-bot
sudo -u guildledger sh -c 'gunzip -c /var/lib/guildledger/backups/guildledger-YYYYMMDD-HHMMSS.db.gz > /var/lib/guildledger/guildledger.db'
sudo rm -f /var/lib/guildledger/guildledger.db-wal /var/lib/guildledger/guildledger.db-shm
sudo systemctl start guildledger-bot
```
The bot then catches up on every upload in `#gl-ingest` newer than the backup, without duplicates.

## 7. Privacy

The system stores and republishes members' guild chat. Announce it in the guild info, keep the log channels
officer-only, and decide how long to keep the archive.
