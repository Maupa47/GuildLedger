# GuildLedger / Amazing Forever Guild Pack

Guild tools for a WoW: Forever guild, made by Maupa. The project has **four parts**:

| Part | What it is | Who uses it | Code | Guide |
|---|---|---|---|---|
| **1. The addon pack** | Two in-game addons: **GuildLedger** (silent chat helper) and **Amazing Hub** (guild window, `/amazing`). Published on CurseForge as *Amazing Forever Guild Pack*. | every player | `addon/` | [docs/addon/README.md](docs/addon/README.md) |
| **2. The collection system** | Turns what the addon sees into a permanent archive and Discord log: a **companion** program on officers' PCs and the **bot** on the server. Never public. | officers (collectors) and the admin | `companion/`, `bot/guildledger_bot/collection/` | officers: [companion/README.md](companion/README.md) · admin: [docs/collection/ADMIN.md](docs/collection/ADMIN.md) |
| **3. The Discord community** | What members see and do in the guild's Discord: sign-up with a bot check, link their characters, nickname and roles, role menus, character lookups and a character forum. The same bot. | every Discord member; the admin sets it up | `bot/guildledger_bot/community/` | members: [docs/discord/MEMBERS.md](docs/discord/MEMBERS.md) · admin: [docs/discord/SERVER.md](docs/discord/SERVER.md) |
| **4. The website** | `amazing-forever.com`: what the addon and the bot collect, for members in a browser, and what needs no game client: raid sign-up, roster builder, craft orders, guides, gallery. A second service on the bot's server; it only reads the archive. Built 2026-12-24, routes into the game and Discord follow. | every member; the admin deploys it | `web/` | members: [docs/web/MEMBERS.md](docs/web/MEMBERS.md) · admin and officers: [docs/web/ADMIN.md](docs/web/ADMIN.md) |

```
 PART 1: in the game (every player)       PART 2: outside the game (officers + server)       PART 3: Discord
 ┌───────────────────────────────┐        ┌──────────────────────┐    ┌──────────────────┐    ┌───────────────┐
 │ GuildLedger addon  Amazing Hub│ data   │ companion (officer PC)│──► │ bot: collection  │──► │ bot: community│
 │  members keep recent chat     │ file   │  reads the file,      │#gl-│  merges, archives│    │  sign-up, link│
 │  lines; collectors also log   │──────► │  uploads new rows     │ing.│  posts to the log│    │  roles, forum,│
 │  history and roster; hidden   │/reload └──────────────────────┘    │  channels        │    │  /whois, /seen│
 │  addon messages fill gaps     │ logout                             └──────────────────┘    └───────────────┘
 └───────────────────────────────┘
```

Players need only part 1. Without part 2 the addons still work; nothing reaches Discord. Part 3 reads the
archive of part 2 (one bot process, one database), so links and character lists are as current as the last
collector upload.

> **Names.** **GuildLedger**: the silent addon (`/gl`). **Amazing Hub**: the guild window (`/amazing`; some call it
> "the guild ledger" too). **The pack**: both addons together, *Amazing Forever Guild Pack* on CurseForge.
> **The bot**: our one Discord bot on the server (parts 2 and 3). **Collector**: an officer whose PC runs the
> companion and whose GuildLedger is switched to the collector role.

## Repository map

| Path | Part | Contents |
|---|---|---|
| `addon/GuildLedger/` | 1 | the GuildLedger addon (Lua) |
| `addon/AmazingHub/` | 1 | Amazing Hub, our own code based on GuildOS 1.40.0: `Core/` (the frame, the chat guard), `UI/` (the window shell, `UI/Style/`), one folder per feature in `Features/<Name>/` with a `README.md` (what it does, its rules, saved keys, messages, checks), `Data/` (generated), `Libs/`, `Locales/`, `Media/`; every file in load order: [docs/dev/CODE_MAP.md](docs/dev/CODE_MAP.md) |
| `addon/AmazingHubDev/` | 1 | the admin's developer addon (never packed) |
| `addon/tests/` | 1 | addon tests (the real Lua against a stub game client); GuildOS's own check scripts in `hub-checks/` |
| `companion/` | 2 | the program on officers' PCs: `companion.py` (one file, says itself what it reads and sends), `start-companion.cmd`, `README.md` |
| `bot/guildledger_bot/archive/` | 2 | the archive: tables, merge rules, log texts |
| `bot/guildledger_bot/collection/` | 2 | the bot's collection side: uploads, log posts, collectors, monitoring, backups, loot |
| `bot/guildledger_bot/community/` | 3 | the bot's community side: sign-up, link, `/setup`, roles and role menus, character forum, lookups |
| `bot/` | 2+3 | `__main__.py`, `client.py`, `config.py`, `store.py` (shared), `config.example.toml`, server files in `bot/deploy/` |
| `web/` | 4 | the guild website (`amazing_web`: Python, server-rendered; reads the archive, own data in `web.db`), its tests and server files in `web/deploy/`: [web/README.md](web/README.md) |
| `shared/` | all | `schema.md`: data formats and ID/merge rules shared by addon, companion and bot; `catalog/`: the item and recipe catalog (generated) |
| `tools/` | — | `install.ps1` (put the addons into the game), `package-collector.ps1` (build both zips), `deploy.ps1` (update the bot on the server), `deploy-web.ps1` (the website), `build-catalog.py` (item database), `make-hub-art.py` (the hub's textures), `web-art.py` (the same textures as pictures for the website's Classic look), `code-map.py` (`docs/dev/CODE_MAP.md`), `luacheck-baseline.py` (+ `luacheck-baseline.txt`: CI fails on a new luacheck warning), `compat-scan.py`, `compat_corpus.py`, `compat-collect.py`, `snapshot-addons.ps1` (other addons: `docs/dev/compat/`), `roster-sim/` (the raid planner in Python), `ui-preview/` (the hub's window as a picture without the game: [README](tools/ui-preview/README.md)) |
| `docs/addon/` | 1 | the player README and `RAID_GUIDE.md` (both shipped in the zip), CurseForge text and publishing |
| `docs/collection/` | 2 | admin guide (the officer guide is `companion/README.md`, it ships in every package) |
| `docs/discord/` | 3 | the server admin guide (`SERVER.md`) and the members' guide (`MEMBERS.md`) |
| `docs/web/` | 4 | the website's guides: `MEMBERS.md`, `ADMIN.md` (deploy, switches, what officers do there) |
| `docs/dev/` | — | for development: every admin decision ([DECISIONS.md](docs/dev/DECISIONS.md), what holds today on top), what is open ([OPEN.md](docs/dev/OPEN.md)), measured game behaviour (`API_FINDINGS.md`), the specification (`SPEC_GUILDLEDGER.md`), open in-game checks by feature ([checks/](docs/dev/checks/README.md)), the 15-minute round (`SMOKE_TEST.md`), the other-addons reports ([compat/](docs/dev/compat/README.md)), history: finished plans, passed check rounds, the audits and how the hub differs from GuildOS (`archive/`) |
| `STATUS.md` | — | what runs right now and what is next |
| `CLAUDE.md`, `.claude/` | — | rules for Claude Code: a short overview, topic rules by path, settings, the Lua check hook, skills for repeated jobs (`.claude/skills/`) |

## Settings files

Only part 2 has settings. Each has an example file with a comment on every value saying where to get it;
the real files are git-ignored because they hold secrets.

| Copy this … | … to this | Filled in by |
|---|---|---|
| (made by the bot) | `config.toml` in the officer's package | nobody: `/collector invite` in Discord builds it ([ADMIN.md](docs/collection/ADMIN.md) section 3); by hand: start the companion once, it makes an empty one |
| `bot/config.example.toml` | `bot/config.toml` (sent to the server with `deploy.ps1 -UpdateConfig`) | the admin ([ADMIN.md](docs/collection/ADMIN.md)) |
| `web/deploy/web.example.toml` | `/etc/guildledger/web.toml` on the server (written by `deploy-web.ps1 -FirstTime` from your answers; never in the repository) | the admin ([ADMIN.md](docs/web/ADMIN.md)) |

## Building and testing

```
pip install pytest lupa discord.py
pip install -e web                                                        # the website's packages
python -m pytest addon/tests companion/tests bot/tests tools/tests web/tests
python -m amazing_web demo .demo-site                                     # (in web/) the website on a made-up guild
powershell -ExecutionPolicy Bypass -File .\tools\install.ps1 -Copy           # the addons into the game
python tools/ui-preview/preview.py roster                                 # a tab as a picture, no game
powershell -ExecutionPolicy Bypass -File .\tools\package-collector.ps1   # dist\ zips
```

GitHub runs the same tests on every push (`.github/workflows/tests.yml`). The tests need no game: `addon/tests` runs
the addons' real Lua against a stub client, `tools/tests` also checks that every link between the documents resolves, that luacheck finds no warning beyond
`tools/luacheck-baseline.txt`
and that `docs/dev/CODE_MAP.md` is current (after changing a Lua file or a TOC: `python tools/code-map.py`). What only
the game can show is in `docs/dev/checks/` and `docs/dev/SMOKE_TEST.md`. All test data is synthetic. Never commit `config.toml`, databases, logs or real chat.
Publishing on CurseForge: [docs/addon/CURSEFORGE.md](docs/addon/CURSEFORGE.md).

### Working on it from another machine

- `git clone https://github.com/Maupa47/GuildLedger.git`, then the two lines above (no game, Discord or secrets
  needed for the tests).
- **Not in git (secrets):** `bot\config.toml` and `companion\config.toml`. Copy them over yourself (never via git or
  chat) to deploy or collect; also your SSH key for the server.
- Never run `deploy.ps1 -FirstTime` again (setup refuses to replace the archive).

## Licence

MIT ([LICENSE](LICENSE)). Amazing Hub is based on GuildOS (MIT): [THIRD_PARTY.md](THIRD_PARTY.md).
