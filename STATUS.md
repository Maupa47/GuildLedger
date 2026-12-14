# Status

Last updated: 2026-12-14. Keep this file current and short (at most about 60 lines). Overview: [README.md](README.md).
Everything not tested, not measured or not built: [docs/dev/OPEN.md](docs/dev/OPEN.md). Finished work:
[docs/dev/archive/DONE-2026.md](docs/dev/archive/DONE-2026.md).

## What runs right now

| | Where | State |
|---|---|---|
| **Part 1: addon pack** | | |
| Players | CurseForge "Amazing Forever Guild Pack" | 0.9.6 |
| Code | `main` on GitHub `Maupa47/GuildLedger` (public); CI runs every test on push | 0.9.6; tag `pre-cleanup` marks it |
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

1. **Cleanup** ([docs/dev/archive/cleanup-instructions.md](docs/dev/archive/cleanup-instructions.md)): C0 to C4
   merged (PR #1 to #19; what each phase did: [docs/dev/archive/DONE-2026.md](docs/dev/archive/DONE-2026.md)). C5
   (the docs) pull request #20 open. C6 (keep it clean: luacheck in CI with a baseline of today's warnings, tests for
   the hub's layout and file sizes, the rule for new work in `CLAUDE.md`, four skills in `.claude/skills/`, the plan
   moved to the archive; Graphify skipped) on `cleanup/c6-keep-clean`: no in-game checks (no file the game runs
   changes); its pull request after #20 is merged. Then the cleanup is done. Questions A to C ran on their defaults:
   the hidden loot models stay, GLMeterProbe went in C3 step 4, the large hub files stay whole (question C may be
   asked again with a concrete seam per file).
2. **Release 0.10.0**, the first with C2 to C6 (its own step after C6 is merged; skill `release-pack`): Claude
   prepares the version number, changelog and package; the admin runs the two-client test (OPEN.md section 4) first,
   then deploys the bot (`.\tools\deploy.ps1`), pushes the tag `v0.10.0` (never before the bot is deployed) and
   uploads the pack to CurseForge.
3. **Officers:** `/collector invite` for the two officers (bot needs *Manage Webhooks* in `#gl-ingest`).
4. **In-game checks still open** for 0.9.2 to 0.9.6, raids, loot, guests and the item database:
   [docs/dev/OPEN.md](docs/dev/OPEN.md) sections 1, 8, 9 and 10.
5. **Discord checks** after the deploy: OPEN.md section 3. Monitoring webhook for `#gl-ops`.
6. Raid bugs come first: fixed on `main`, released from there, then merged into the open cleanup branch.

## Known limits

The collection system's limits (chat text only when someone saw the line live, history about 27 h, roster
changes from the comparison have a time window): [docs/dev/SPEC_GUILDLEDGER.md](docs/dev/SPEC_GUILDLEDGER.md)
section 11.
