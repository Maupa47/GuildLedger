# Status

Last updated: 2026-12-13. Keep this file current and short (at most about 60 lines). Overview: [README.md](README.md).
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

1. **Cleanup** ([docs/dev/cleanup-instructions.md](docs/dev/cleanup-instructions.md)): C0, C1, C2 merged (PR #1
   to #3; the hub is our own code). C3 (remove dead weight, one pull request per step, each from `main`): step 1
   (Korean and Chinese translations removed; those clients read English) merged (PR #4). Step 2 (GuildOS's check
   scripts moved to `addon/tests/hub-checks`) merged (PR #5). Step 3a (the modules for other game versions removed:
   Mythic+, retail loot council, TBC attunements, retail data; none was used on Forever) merged (PR #6). Step 3b
   (the website's features removed: founding, the officers' setup reminder, guild achievements; the website link
   itself stays until C4b, because the Raid night Invite button is built from it; in-game checks CW1 to CW11
   passed) merged (PR #7). Step 3c (the alliance with other guilds removed; the guild chat feed keeps its grouping, copied
   into its own file; in-game checks CA1 to CA10 passed) merged (PR #8). Step 3d (the recruiting network removed: posts,
   welcome, auto-invite, scanner, beacon, guild finder, join requests, the realm-wide crafter search and the gossip; Trials
   stays unreachable, as before, until C4 gives it a home; in-game checks CR1 to CR14 passed) merged (PR #9). Step 3e
   (the hub's own guild map removed, GuildLedger draws the guild on the world map; the hub's guild chat module stays,
   the Guild > Chat tab uses it; in-game checks CM1 to CM9 passed) merged (PR #10). Step 3f (the presence mesh removed: the
   hidden "hello, I run Amazing Hub" every hub sent the guild, its two helper libraries and `/amazing probe channel`; the
   update notice and Audit > Sync's outdated count keep their version check; in-game checks CN1 to CN9 passed) merged
   (PR #11). Step 4 (the temporary damage meter probe GLMeterProbe deleted, never run; the damage meter question stays
   open in OPEN.md) on `cleanup/c3-4-meter-probe`: in-game checks CP1 to CP4 and the whole SMOKE_TEST round passed, pull request
   open. Next: the C3 docs (step 5). Nothing from C2 to C4 goes to CurseForge before it is checked in game; the first release with them is 0.10.0. Questions A to C run on their
   defaults: the hidden loot models stay, GLMeterProbe goes in C3 (done in step 4, the admin confirmed), the large hub files stay whole.
2. **Bot and companion to the current version:** deploy the bot (`.\tools\deploy.ps1`), then push the tag of the
   current version so the officers' companions update (never before the bot is deployed).
3. **Officers:** `/collector invite` for the two officers (bot needs *Manage Webhooks* in `#gl-ingest`).
4. **In-game checks still open** for 0.9.2 to 0.9.6, raids, loot, guests and the item database:
   [docs/dev/OPEN.md](docs/dev/OPEN.md) sections 1, 8, 9 and 10.
5. **Discord checks** after the deploy: OPEN.md section 3. Monitoring webhook for `#gl-ops`.
6. Raid bugs come first: fixed on `main`, released from there, then merged into the open cleanup branch.

## Known limits

The collection system's limits (chat text only when someone saw the line live, history about 27 h, roster
changes from the comparison have a time window): [docs/dev/SPEC_GUILDLEDGER.md](docs/dev/SPEC_GUILDLEDGER.md)
section 11.
