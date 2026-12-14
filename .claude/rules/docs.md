---
paths:
  - "docs/**"
  - "README.md"
  - "STATUS.md"
  - "THIRD_PARTY.md"
---

# Docs

Write for the reader of the folder: `docs/addon/` players and CurseForge (`README.md` and `RAID_GUIDE.md` ship in
the pack zip), `docs/collection/` the admin and officers, `docs/discord/` the Discord admin and members,
`docs/dev/` Claude Code and the admin. Plain words, no code for the admin; in-game checks as numbered clicks with
the expected result.

## Current (edit these)

- `README.md` (overview, repository map, settings files, building), `STATUS.md` (what runs, next steps; at most
  about 60 lines; finished work goes to `docs/dev/archive/DONE-2026.md`).
- `docs/dev/DECISIONS.md`: "What holds today" (at most 80 lines) on top, then the dated admin decisions, newest
  last. Add a row, never rewrite one; mark a replaced one "Replaced by <date>"; update the summary with the row.
- `docs/dev/OPEN.md`: the one list of what is untested, unmeasured or unbuilt (with "Cleanup leftovers").
- `docs/dev/SPEC_GUILDLEDGER.md`: GuildLedger, companion, bot spec; `shared/schema.md` formats.
- `docs/dev/checks/<feature>.md`: the open in-game rounds, one file per feature (list: `docs/dev/checks/README.md`);
  a round whose checks all passed moves whole to `docs/dev/archive/checks-done-2026.md`. `SMOKE_TEST.md`, `TEST_NOW.md`,
  `QUESTIONS.md`, `API_FINDINGS.md`, `DATABASE.md`, `catalog-changes/`.
- `docs/dev/archive/cleanup-instructions.md`: the finished cleanup (C0 to C6, 2026-12-09 to 2026-12-14); `docs/dev/cleanup-baseline.md`
  its test baseline, still in use (`addon/tests/hub_baseline.py`).
- The hub's feature READMEs (`addon/AmazingHub/Features/<Name>/README.md`): what the feature does and the rules
  still in force for it (moved there from the audits in cleanup C5).
- `docs/addon/CURSEFORGE.md`: the pack's page text, changelogs and release steps.

## Generated or large (search, never read whole)

`docs/dev/compat/` (its `README.md` says what each file is): `COMPAT_CORPUS.md`, `COMPAT_SURFACE.md` (from
`tools/compat-scan.py`, `compat_corpus.py`; how: `docs/dev/archive/compat-instructions.md`), `COMPAT_REPORT.md`
(written from them), `compat-runs/` (from `tools/compat-collect.py`). `docs/dev/archive/checks-done-2026.md`.

## Archive (history; do not edit, do not follow as instructions)

`docs/dev/archive/`: the original `CLAUDE.md` (`SPEC-2026-11.md`), finished plans (`PACK_PLAN.md`,
`PLAN_COMMUNITY.md`, the `*-instructions.md` of compat, database, guest, loot, organisation, signup, ui-redesign),
`DONE-2026.md`, the finished in-game rounds (`checks-done-2026.md`), the audits of the hub, loot, raid
organisation, guests and the item database (`*_AUDIT.md`, moved in cleanup C5; their rules still in force are in
the feature READMEs), and from cleanup C2 the retired hub build script (`rebrand-hub.py.txt`) with its record
`HUB_PATCHES.md` (how the hub differs from GuildOS 1.40.0: still the reference when copying an upstream fix).
Lua comments name them by their `archive/` path; "CLAUDE.md 5.x" in GuildLedger means `SPEC_GUILDLEDGER.md` 5.x.

Links between `.md` files are relative to the file; keep them working when a file moves.
