# Status

Last updated: 2026-12-15. Keep this file current and short (at most about 60 lines). Overview: [README.md](README.md).
Everything not tested, not measured or not built: [docs/dev/OPEN.md](docs/dev/OPEN.md). Finished work:
[docs/dev/archive/DONE-2026.md](docs/dev/archive/DONE-2026.md).

## What runs right now

| | Where | State |
|---|---|---|
| **Part 1: addon pack** | | |
| Players | CurseForge "Amazing Forever Guild Pack" | 0.10.0 (uploaded by the admin, 2026-12-15) |
| Code | `main` on GitHub `Maupa47/GuildLedger` (public); CI runs every test on push | 0.10.0 once the release pull request is merged (the cleanup C0 to C6 included); tag `pre-cleanup` marks 0.9.6 |
| **Part 2: collection system** | | |
| Bot | the VPS (`<server>` = `[deploy] ssh` in `bot\config.toml`), systemd `guildledger-bot` | 0.9.0 |
| Companion release | GitHub release (officers' companions update from it) | `v0.9.0` |
| Collectors | the admin; two officers to invite | officers: `/collector invite` not done yet |
| Backups | VPS, daily 04:30, 14 days | restore check passed 2026-11-12 |
| Monitoring | `#gl-ops` | **off**: `[ops] webhook` empty (docs/collection/ADMIN.md section 5) |
| **Part 3: Discord community** | | |
| Link, roles, sign-up, role menus, forums, loot commands | the same bot | as deployed with 0.9.0; Sign-up 2 built, off until `/setup signup state:on` |

Discord is only as current as the last `/reload` or logout of any collector (WoW writes addon data only then); the
bot then holds chat 60 s before posting.

## Next steps (in order)

1. **Release 0.10.0** is on CurseForge (2026-12-15); its pull request #22 (`release/0.10.0`) still waits for the
   admin's merge, then the bot deploy (`.\tools\deploy.ps1`) and the tag `v0.10.0` if not done yet.
2. **Raid and loot wishes** (decision 2026-12-15, branch `feature/raid-loot-wishes`, built on `release/0.10.0`): keep a
   raid whole, who a change moves, raid hours (3 hours, a window per raid), the Thursday sign-up question, rolls in
   the loot history, disenchanter and bank lists. In-game rounds RW (`docs/dev/checks/raids.md`) and L7
   (`docs/dev/checks/loot.md`) open. Test build 0.11.0 (version set, changelog in `docs/addon/CURSEFORGE.md`)
   installed on the admin's PC with `install.ps1 -Copy` (2026-12-15); after the rounds, release 0.11.0.
3. **Officers:** `/collector invite` for the two officers (bot needs *Manage Webhooks* in `#gl-ingest`).
4. **In-game checks still open** for 0.9.2 to 0.9.6, raids, loot, guests and the item database:
   [docs/dev/OPEN.md](docs/dev/OPEN.md) sections 1, 8, 9 and 10.
5. **Discord checks** after the deploy: OPEN.md section 3. Monitoring webhook for `#gl-ops`.
6. Raid bugs come first: fixed on `main`, released from there.

## Known limits

The collection system's limits (chat text only when someone saw the line live, history about 27 h, roster
changes from the comparison have a time window): [docs/dev/SPEC_GUILDLEDGER.md](docs/dev/SPEC_GUILDLEDGER.md)
section 11.
