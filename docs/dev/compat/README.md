# Other addons: what the pack shares with them

Reports on where the pack (GuildLedger and Amazing Hub) touches what other addons also touch: globals, Blizzard
functions we hook, frames, slash commands, addon message prefixes. How they were made: phases K0 to K6 of
[../archive/compat-instructions.md](../archive/compat-instructions.md). All are generated or written once; search
them, never read them whole. They moved here from `docs/dev/` in cleanup C5 (2026-12-14).

| File | What | Made by |
|---|---|---|
| [COMPAT_SURFACE.md](COMPAT_SURFACE.md) | our own surface: TOC facts, globals, hooks, frames, prefixes | `python tools/compat-scan.py --self`; `addon/tests/test_compat.py` fails when its sections 2 to 6 are stale (sections 7 and 8 carry line numbers and are not checked) |
| `COMPAT_CORPUS.md` | the manifest of a snapshot of about 400 other addons (closed to Claude Code in `.claude/settings.json`) | `tools/snapshot-addons.ps1`, then `python tools/compat-scan.py --manifest DIR` |
| [COMPAT_REPORT.md](COMPAT_REPORT.md) | part 1 our own code (K1), part 1b what K3 and K4 built, part 2 the snapshot crossed with our surface (K2: likely, watch, clean), part 3 the likely ones read by hand | parts 1 and 3 by hand; part 2 by `python tools/compat_corpus.py` |
| `compat-runs/` | one report per in-game lab run (sets S0, S1a to S1j, 2026-11-30) | `python tools/compat-collect.py` after a lab round |

What the hub does about them: `addon/AmazingHub/Features/Compat/` (its `README.md`; the known addons'
list in `CompatLadder.lua` comes from the report's part 3). The other addons' code itself is never committed
(`vendor-ref/`). Open in-game checks for this area: [../checks/compat.md](../checks/compat.md).
