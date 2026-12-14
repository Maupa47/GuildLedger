# Cleanup and restructure — build instructions for Claude Code

**Finished** 2026-12-14 (C6 moved this file to the archive). What each phase did: [DONE-2026.md](DONE-2026.md);
what holds today: [../DECISIONS.md](../DECISIONS.md). History: paths below name the layout of their time.

Revision 2, 2026-12-10. Checked against this repository at commit `7eaee3d` (pack 0.9.5; hub built from
GuildOS 1.40.0). Revision 1 was written on 2026-12-09 against `8c8c074` (0.9.4); the numbers and the file lists
below are those of 0.9.5. If `main` has moved on since, recount them in C0 and say what differs. Save this file as `docs/dev/cleanup-instructions.md`.

This file **replaces three older rules** (admin, 2026-12-09, section 2): "never edit `addon/AmazingHub` by hand",
"change a rule in `tools/rebrand-hub.py` and run it again", and "small files, no UI beyond slash commands" as a
description of the project. Everything else in `CLAUDE.md` section 2 (platform facts) and section 10 (rules) stays
in force and is carried into the new `CLAUDE.md` in phase C1.

No new features, no fixes "on the way", no change to what a player sees or to what is saved or sent. A cleanup
phase that changes behaviour has failed, even if the tests pass.

---

## 1. Why

The repository grew in three layers: the GuildLedger logger, then a patched copy of GuildOS as the hub, then our
own features loaded on top of that copy. The code works and is well tested (CI runs every test on each push), but:

- `CLAUDE.md` is 45 KB, loads into every session, and still describes the project of 2026-11-11 (version 0.1.0,
  non-goals "raid tools, loot, in-game UI beyond slash commands"). The pack is at 0.9.5 with raids, loot and a
  full window. Every session starts with about 11,000 tokens that contradict the work.
- The hub is edited through text patches inside a Python script. Every hub change costs three reads: the script,
  the generated file and the intent.
- Our 51 hub files sit in one flat folder and change hub behaviour by wrapping or replacing hub functions after
  the fact.
- About 35 GuildOS files the guild does not use still load, and about 190 GuildOS check scripts (61,000 lines) and 10
  translation files (37,000 lines) sit where every search finds them.

The admin does not read code. The goal is a repository where one feature is one folder, Claude Code starts each
session with a short and true picture, and a change to the hub is an ordinary edit.

## 2. Decisions (admin, 2026-12-09) — write them into `docs/dev/DECISIONS.md` in C0

| # | Decision |
|---|---|
| 1 | The hub is our own code from now on. No more re-pins to newer GuildOS versions; a useful upstream fix is copied by hand. The MIT credit stays (`addon/AmazingHub/LICENSE`, `THIRD_PARTY.md`, the TOC's `X-Upstream` line, now meaning "based on"). |
| 2 | The hub keeps 7 languages: enUS, deDE, frFR, esES, itIT, ptBR, ruRU. koKR, zhCN and zhTW are removed. |
| 3 | The cleanup starts on 2026-12-09, in the phases of this file, one phase at a time. |
| 4 | Plan only becomes build: the plan is the Claude Doc "Guild addon cleanup plan"; this file is its build order. |

Defaults chosen by the author of this file (tell the admin in the C0 summary; change if they say so):

- **Nothing from C2, C3 or C4 goes to CurseForge before the first raid evening (Friday 2026-12-11) is over.** C0 and C1 do not
  touch the addon and can merge at once. C2 to C4 are built and merged on `main` only after their in-game check;
  the first release that contains them is 0.10.0, after the first raid evening.
- **Raid bugs come first.** If the admin reports a bug while a cleanup branch is open: fix it on `main` in the
  layout `main` has, release it, then merge `main` into the cleanup branch. Never fix a bug inside a cleanup pull
  request.
- Saved data keys of removed features stay in `AmazingHubDB` untouched. Nothing is migrated or deleted.
- The loot decision 5 of 2026-12-01 stands ("hidden, not deleted" for the eleven unused loot models). Removing
  that code is question A below.

Open questions. Ask them in one message at C0; until answered use the default and say so in `STATUS.md`:

| # | Question | Default |
|---|---|---|
| A | Delete the code of the eleven hidden loot models and the rule editor (C4b), or keep it hidden? | keep it (decision 5 of 2026-12-01) |
| B | `addon/GLMeterProbe` (the temporary damage meter probe, `docs/dev/OPEN.md` section 4): delete? | delete in C3 |
| C | Split the largest upstream files (`Modules/LootMaster.lua` 4,261 lines, `UI/RosterFrame.lua` 3,932, `UI/FeaturePanels.lua` 2,683, `Core/Compat.lua` 2,686)? | no; only folded and moved. Offer it again after C6 with a concrete seam per file |

## 3. What the analysis found (build on these, do not rediscover them)

1. **`addon/AmazingHub` is committed build output and already holds everything.** `tools/rebrand-hub.py` copies
   GuildOS from `vendor-ref/GuildOS` (git-ignored), renames it, applies 193 `PATCHES` (each anchor exactly once)
   and 6 `PATCHES_ALL` across 54 files, prepends the chat guard (`shadow()`), rewrites the TOC header and copies
   the 51 `EXTRAS` from `addon/hub-extra` into `UI/` and `Data/` plus 11 `.tga` files into `Media/`. Most patched:
   `UI/RosterFrame.lua` 24, `UI/PointsPanel.lua` 12, `UI/LootWindow.lua` 11, `Core/Compat.lua` 10, `Core/Core.lua` 10.
2. **At `7eaee3d` every file in `addon/hub-extra` (48 Lua files, 3 data files, 11 `.tga`) is byte-identical to its copy** in `addon/AmazingHub/UI/`,
   `Data/` or `Media/`. So "owning the hub" changes no shipped byte: the copies become the originals.
3. **The chat guard is the pack's most important promise** (nothing leaves our guild: `Core/Compat.lua`
   `GuardedChat`, `AllowedOutbound`; file-local shadows of `SendChatMessage`, `JoinChannelByName`,
   `JoinTemporaryChannel`, `ChatFrame_OpenChat`, `ChatFrame_SendTell` in front of every file that names them).
   Today the script adds the shadows. `addon/tests/test_hub.py` checks three of the five names
   (`test_every_direct_chat_call_is_shadowed`) and raw addon sends (`test_raw_addon_sends_only_in_guarded_places`).
   After C2 only the tests keep this promise.
4. **GuildOS's check scripts are the hub's safety net.** `addon/AmazingHub/tools/*.lua` (192 files, most of them
   `dofile(ADDON .. "/Core/…")` the real hub files) run in `test_upstream_checks` with the working directory set
   to the hub. `EXPECTED_FAIL` (36 entries) and `DEV_ONLY` (10) in `test_hub.py` say which fail on purpose.
   `tools/package-collector.ps1` leaves the `tools` folder out of the zips.
5. **Unused upstream modules** are listed in `docs/addon/HUB_AUDIT.md` ("Upstream modules the pack does not
   use"): presence mesh, alliance, recruiting network, web companion, replaced by GuildLedger (`Modules/GuildChat`,
   `Modules/GuildMap`, `UI/GuildMap`), other game versions. The audit warns: "deleting the files for good would
   need edits in ~18 files each". The group "Posts in chat (usable)" is **in use** (partly behind
   `AmazingHubDev`) and is not removed.
6. **Our companion reads `AmazingHubDB`** (`companion/guildledger/loot.py`, `hubdata.py`, `__main__.py`). It does
   not write `Inbox.lua`. `Modules/CompanionImport.lua` is loaded by 25 check scripts; check what else needs it
   before the web-companion group goes.
7. **Tools that write into `addon/hub-extra`:** `tools/make-hub-art.py` (`Media/`), `tools/build-catalog.py`
   (`Data/`, and `tools/tests/test_build_catalog.py`). Tests that read it: `test_hub.py` lines near 107, 413, 1032.
8. **`.luacheckrc` excludes `addon/AmazingHub/**`** and luacheck is not run in CI. Our own hub files are
   therefore unchecked the moment `addon/hub-extra` is gone, unless C2 adds them back.
9. **GuildLedger and the hub are two addons that must each work alone** (`OptionalDeps`). `GuildLedger/Compat.lua`
   and the hub's `CompatGuard`/`CompatLadder`/`CompatLauncher` do related jobs but cannot share code. Do not merge
   them; describe the boundary in the new docs.
10. **The docs by audience are already right** (`docs/addon`, `docs/collection`, `docs/discord`; README table).
    The clutter is in `docs/dev` (640 KB: seven finished `*-instructions.md`, `COMPAT_CORPUS.md` 116 KB,
    `INGAME_TESTS.md` 112 KB, `COMPAT_REPORT.md` 108 KB, `COMPAT_SURFACE.md` 85 KB) and in `docs/addon/*_AUDIT.md`
    (190 KB). `STATUS.md` says "last updated 2026-11-26" above entries of 2026-12-08.
11. The bot and the companion are cleanly structured (`collection/`, `community/`, `*_ui.py` beside logic).
    They change in this file only where a path or a doc reference moves.

## 4. What must not change (check after every phase)

1. Addon folder names, TOC `Title`, `Interface: 16001`, slash commands (`/gl`, `/amazing`, `/amazinghub`), key
   bindings, the minimap and compartment entries.
2. Saved data: `GuildLedgerDB`, `AmazingHubDB`, every key in them, `schema` numbers. No migration is added.
3. Everything on the wire: addon message prefixes (`AmzHub…`, `AMAZINGHUB…`, GuildLedger's), message formats,
   budgets in `shared/schema.md`, version comparison (`LEGACY_ALT_MAX`). A 0.9.5 client and a cleaned client must
   work in the same guild. A message of a removed feature arriving from an old client is ignored without an error.
4. The guard (section 3 item 3) and the `AmazingHubDev` gate (`AmazingHubDevFeatures`, `DEV_ONLY`).
5. The rules of `CLAUDE.md` section 10: no invented WoW API (your training data predates Forever), the Secret
   Values rule, no network/file/OS access from Lua, synthetic test data only, no real chat or `config.toml` in git.
   Also: never replace a Blizzard global (taint); file-locals only.
6. The order in which the TOC loads files. A file may move to another folder; its place in the sequence may not
   change before C4b, and in C4b only with a test that shows why it is safe.
7. Bot and companion behaviour, the release workflow (`v*` tag builds the companion package), `bot/deploy`.

**The baseline.** In C0 write `docs/dev/cleanup-baseline.md`: the pytest summary line, and for
`test_upstream_checks` the exact sets "passed", "expected fail", "dev only". After every later commit these sets
are the same, minus scripts deleted together with their module (name each in the commit message). A check that
starts to pass or fail without its module being touched is a behaviour change: stop and find it.

## 5. How to work (every phase)

1. **One phase per session, one branch per phase** (`cleanup/c1-rulebook`, …), one pull request per phase; C3
   and C4 use one pull request per step. Never two cleanup sessions at once, and none while a feature session
   edits the same files.
2. **Plan first.** Start in plan mode, read only what the phase names, show the plan, wait for the admin's go.
3. **Advisor.** If an advisor model is configured (section 6), consult it: before you commit to the phase's
   plan; before each deletion of a module group in C3; when the same test fails twice for the same reason; and
   before you say a phase is done. If the advisor's advice contradicts what the files or tests show, say so and
   follow the evidence.
4. **Search with subagents** for "who uses X" questions, so the main conversation holds answers and not file
   dumps. Never read `Locales/*.lua` (except `enUS.lua` when adding a text), `Data/*.lua`, `shared/catalog/*.json`,
   `Libs/*` or the `COMPAT_*` reports whole: grep them.
5. **Move with `git mv`**, and keep moves and edits in separate commits, so history follows the file and a
   review shows real changes only.
6. **Tests:** after a failure re-run only what failed; the whole suite once before the pull request.
   `python -m pytest addon/tests companion/tests bot/tests tools/tests -q`.
7. **End of phase:** tests green, baseline compared, `STATUS.md` updated, then one summary for the admin: what
   changed in plain words, every moved or deleted path as a list, the in-game checks to run (numbered, each one
   click-by-click, with the expected result), and what you were unsure about. Then wait. The admin merges.
8. **If something is tangled:** leave it, write it into `docs/dev/OPEN.md` under "Cleanup leftovers" with the
   reason, and go on. A smaller clean step is better than a clever risky one.

## 6. Tools (the admin sets them up once; Claude Code writes the files in C1)

| Tool | When | Setup |
|---|---|---|
| **Advisor** (built into Claude Code, experimental) | From C0 on, every phase. Most useful in C3 and C4, where a wrong plan costs the most. | Admin's choice (2026-12-09): **Opus as the main model, Fable as the advisor.** Update the Claude Code extension first (Fable 5.2 as advisor needs v2.1.321 or later). Then, once, in the Claude Code chat: `/model opus`, then `/advisor fable`. It is saved for all sessions; `/advisor off` stops it. If the `/model` picker marks Fable with "Requires usage credits", `/advisor fable` is not saved until the admin has run `/model fable` once, accepted the consent, and switched back with `/model opus`; on such plans the advisor's use is billed to usage credits. Without Fable access, or if no credits should be spent: `/advisor opus` (a second Opus checks the first). Nothing forces a consultation; section 5 item 3 and the sentence in section 8 are the lever. |
| **Effort** | Every phase. | `/effort` sets how hard the main model thinks (low, medium, high, xhigh, max); it does not apply to the advisor. `/effort high` for the cleanup phases; `/effort xhigh` for C3 step 3 and C4b, where code is removed or rewired; `medium` for small fixes afterwards. `max` is rarely worth it. |
| **Plan mode**, a fresh conversation per phase | Start of every phase. | `/plan` or Shift+Tab. `/compact keep the C3 group list and what is already deleted` when a phase runs long. `/rewind` when a step went wrong, instead of arguing it back. |
| **Read blocks, pre-approved commands, Lua check after every edit** | From C1. | `.claude/settings.json` and `.claude/hooks/lint_lua.py` in the repository (appendix A). The check needs `luacheck` on the PATH; without it the hook falls back to a syntax check. |
| **Path rules** | From C1. | `.claude/rules/*.md` with a `paths:` block: loaded only when matching files are touched (appendix A). |
| **wowlua-ls** (VS Code extension by the TradeSkillMaster team: a Lua language server with WoW API lists, including WoW: Forever) | Trial in C1 on `addon/GuildLedger`; a per-phase check from then on if the trial is useful. | The admin installs the extension. Claude Code writes `.wowluarc.json` at the root (ignore `Libs/`, the Forever flavor; **take the exact flavor name and keys from the extension's configuration reference, do not guess them**). It flags calls to functions that do not exist in the chosen game version, which checks rule "no invented WoW API" by machine. Acceptance check where it is in use: no new entry in VS Code's Problems panel. Expect noise on the hub at first; baseline it, do not fix upstream code for it. |
| **`/code-review`** | Before each pull request of C2 to C4. | Built in. |
| **Graphify** (code map as a `/graphify` skill) | Built after C4a, used as a hint in C4b, kept or dropped in C6. Not earlier: before C2 the map would hold every hub-extra file twice, and the files of a WoW addon are linked through the global `AmazingHub` table and the TOC order, not through `require`, so many links are guesses until the code is grouped by feature. | The admin installs it: needs Python 3.11+ and `uv`; `uv tool install graphifyy`, then `graphify install` (Windows is detected). Code is parsed on the PC without tokens. |
| **`docs/dev/CODE_MAP.md`** (our own generated map) | From C4a. | `tools/code-map.py` (C4a step 5): per Lua file, in TOC order, one line of purpose from its header comment, its public functions and its size. Claude reads 300 lines instead of searching 400 files. |
| Not used | | RTK (shortens terminal output only; this repository's cost is file reading; its Windows hook is unreliable). Search servers such as Serena (overlap with the tools above). Terse-output prompts (the admin needs the explanations). Memory plugins (`DECISIONS.md` and auto memory cover it). Agent teams (many times the tokens). |

Graphify rules for this repository:

- After C4a (only if the admin has installed it): `/graphify addon --code-only --no-viz`, with a
  `.graphifyignore` that lists `Libs/`, `Locales/`, `Data/`, `Media/`, `addon/tests/hub-checks/`, `docs/`,
  `shared/catalog/`, `vendor-ref/`. `graphify-out/` goes into `.gitignore`.
- **The map is a hint, grep is the proof.** Every "nothing uses this" and every "only these call it" is confirmed
  with a search for the table name (`AmazingHub.<Name>`), the file name in the TOC and in the check scripts, the
  settings keys and the message types.
- C6 step 4 decides whether it stays.

## 7. Phases — stop after each one

### C0. Safety net (no code change)

1. Tag the current state: `git tag pre-cleanup` (the admin pushes the tag). Recount the numbers of section 3
   on the tagged commit.
2. Run the whole suite; write `docs/dev/cleanup-baseline.md` (section 4).
3. If `vendor-ref/GuildOS` is checked out, run `test_hub_matches_the_script` and record that it **passed** (not
   skipped). If it is skipped, re-verify section 3 item 2 with a byte compare and record that instead.
4. Write `docs/dev/SMOKE_TEST.md`: one in-game round of at most 15 minutes for one account, as numbered clicks
   with expected results: login without Lua errors (`/console scriptErrors 1`), `/gl status`, `/amazing`, every
   visible tab opens, search bar finds a member, an item and a setting, Raids > Organisation sign-up saves and
   survives `/reload`, Loot window opens with points, Crafts shows a recipe with materials, Settings opens every
   section, the tour starts from Settings, `/amazing selftest`, `/amazing compat`, logout and login again. Take
   the wording of existing checks from `docs/dev/INGAME_TESTS.md`; do not invent UI names.
5. If no test does this yet, add `addon/tests/test_toc_load.py`: for each addon's `.toc`, load every listed file
   in order on the stub client (`addon/tests/wowstub.lua`, or the hub checks' own stub where that one is too
   thin) and fail on any Lua error; once as a member, once with `AmazingHubDevFeatures`. Moving files breaks load
   order first, and this test sees it without the game. If the stub cannot carry the whole hub, load as far as
   it can, list what is skipped and why, and say so in the summary.
6. Add the decisions of section 2 to `docs/dev/DECISIONS.md`; ask questions A to C.

In game (admin): run `SMOKE_TEST.md` once on the current CurseForge version and note anything that already fails.

### C1. A new rulebook for Claude Code (no addon change)

Appendix A holds drafts for steps 2 to 5, written on 2026-12-09 against `8c8c074`. Use them as the starting text:
check every path and name in them against the repository, correct what is off, and keep them short.

1. `git mv CLAUDE.md docs/dev/archive/SPEC-2026-11.md` (unchanged, for history). Copy what is still valid into
   `docs/dev/SPEC_GUILDLEDGER.md`: section 2 (platform facts), sections 5 to 7 (GuildLedger, companion, bot) and
   section 11 (known limits), with a first line "as of 2026-11-11; where the code or `DECISIONS.md` differs, they
   win". Leave out what is no longer true: the goal's non-goals, "no UI beyond slash commands", version 0.1.0,
   the build order of section 8.
2. Write the new `CLAUDE.md` from appendix A.1. **At most 150 lines**, true for today. It must hold: what the
   project is and its names; that the admin does not read code and gets plain-language summaries with in-game
   checks; a repository map of at most 20 lines (updated at the end of C2, C3 and C4); the hard rules (section 4
   items 3 to 5 of this file, one or two lines each); how to test and release; where decisions and status live;
   what is never read whole; the working style (plan first, one topic per conversation, answer first, advisor
   before a plan and before "done", stop after each phase). No history, no version notes, no API tables.
3. Write `.claude/rules/` from appendix A.2 (`lua-addon.md`, `guildledger-addon.md`, `python.md`) and add
   `hub.md` (`addon/AmazingHub/**`: how the hub is laid out, the TOC order rule, the guard, the dev gate; in C1 it
   still says "generated, edit `addon/hub-extra` and run the script"; rewritten at the end of C2 and of C4) and
   `docs.md` (`docs/**`: which file is current, what is archive). Each under 80 lines.
4. Write `.claude/settings.json` from appendix A.3. Add the translation files except `enUS.lua` to the read
   blocks (one line per file if the syntax has no "except"), and `git mv` to the allowed commands. **Check the
   current settings and hook syntax in the Claude Code documentation before committing it; do not trust the draft
   or your memory.** Say in the summary how the admin lifts a block for one task.
5. Write `.claude/hooks/lint_lua.py` from appendix A.4 and extend it: when `luacheck` is not installed, compile
   the edited file with the Lua runtime the tests already use (`lupa`) and report syntax errors the same way. It
   must work on Windows (the admin's PC) and on Linux. Add tests for both paths in `tools/tests`.
6. `STATUS.md`: correct the date, keep "What runs right now" and "Next steps" (at most 60 lines), move the
   "Done" log to `docs/dev/archive/DONE-2026.md`.
7. `git mv` the seven finished `docs/dev/*-instructions.md` to `docs/dev/archive/`; this file stays in
   `docs/dev/` until C6. Fix the links that pointed to them.
8. wowlua-ls trial (section 6), if the admin has installed the extension: `.wowluarc.json`, run it on
   `addon/GuildLedger`, report how many findings are real. Skip without comment if it is not installed.
9. Measure: `/context` at the start of a fresh session before and after C1; put both numbers in the summary.

Check (admin): read the new `CLAUDE.md`. Does it describe the project as you see it? Then start a fresh
conversation and ask one simple question about the addon; the answer should come faster and to the point.

### C2. The hub becomes our own code (no shipped byte changes)

1. Generate `docs/dev/archive/HUB_PATCHES.md` from `tools/rebrand-hub.py`: one row per patch (file, the "why"
   text, section heading), the rename table, the shadow rule and the TOC header. It is the record of how the hub
   differs from GuildOS 1.40.0, for copying an upstream fix by hand later.
2. `git rm -r addon/hub-extra`. The copies in `addon/AmazingHub/UI`, `Data`, `Media` are the originals now.
3. `git mv tools/rebrand-hub.py docs/dev/archive/rebrand-hub.py.txt`. Remove `test_hub_matches_the_script`, the
   byte compare near line 107 and `VENDOR` from `test_hub.py`; repoint the reads near lines 413 and 1032.
4. Guard tests (section 3 item 3): extend `CHAT_GLOBALS` to all five names; keep the "in the first five lines"
   rule; add a test that the hub contains no old name (`OLD_NAMES` of the script) outside the credit places.
   These tests replace what the script enforced.
5. Repoint `tools/make-hub-art.py` → `addon/AmazingHub/Media`, `tools/build-catalog.py` and its test →
   `addon/AmazingHub/Data`. Run `build-catalog.py` and confirm it rewrites the three data files identically.
6. The hub version now lives in `addon/AmazingHub/AmazingHub.toc` (`## Version:`) and wherever the patch section
   "4. Version shown and synced" put it in `Core`; find every place, list them in `docs/addon/CURSEFORGE.md`
   (release steps: the "rebuild the hub" step goes) and add a test that they agree.
7. In our 48 Lua files, delete the header line "Copied in by tools/rebrand-hub.py from addon/hub-extra/; edit it
   there." and change "(hub-extra/X.lua)" / "(tools/rebrand-hub.py …)" in comments to the file's real path.
   Comments only; the baseline must not move.
8. `.luacheckrc`: stop excluding the whole hub; exclude the upstream folders and lint our 48 Lua files by an explicit
   list (it becomes `Features/**` in C4). Fix nothing but real errors; list warnings in the summary.
9. Update `README.md` (repository map, building), `THIRD_PARTY.md` ("based on GuildOS 1.40.0, maintained on our
   own since 2026-12-09"), `tools/package-collector.ps1` comment, `tools/install.ps1` comment,
   `.claude/rules/hub.md` (now: "our own code, edit it directly"), the paths in `.claude/settings.json` and the
   other rules, the `CLAUDE.md` map, and the `test_hub.py` docstrings that name `hub-extra`.

Proof for the pull request: `git diff pre-cleanup -- addon/AmazingHub` shows comment lines only.
In game (admin): `SMOKE_TEST.md`.

### C3. Remove dead weight (one step = one pull request)

Order, easiest first. After each step: baseline compare, then the next.

1. **Languages.** `git rm` `Locales/koKR.lua`, `zhCN.lua`, `zhTW.lua`; remove their TOC lines; fix the comment
   in `Locales/Locale.lua` and the check script `tools/locales.lua`. A client in those languages shows English
   (the `__index` fallback).
2. **Check scripts out of the addon.** `git mv addon/AmazingHub/tools addon/tests/hub-checks` (scripts and
   fixtures). The scripts find the hub through `ADDON`; set it to the hub's path in `_run_lua`, fix
   `test_upstream_checks` (glob, working directory) and every relative fixture path. Remove the "except tools"
   filters in `test_hub.py` and `package-collector.ps1` that are no longer needed. Baseline sets identical.
3. **Module groups**, one pull request each, in this order: other game versions; web companion; alliance;
   recruiting network; replaced by GuildLedger; presence mesh. For each group:
   1. List every reference: TOC lines, `AmazingHub.<Name>` reads and calls, tab and sub-tab registries, minimap
      menu, Settings index (`SettingsPlus`, search), slash commands, selftest, `OFF_UNTIL_TESTED` and module
      defaults in `Core/Core.lua`, message types and handlers in `CommSystem`/`SyncService`, `PackTweaks`' hide
      lists, locale keys (leave those), check scripts and their `EXPECTED_FAIL`/`DEV_ONLY` entries.
   2. Show the admin-readable list and the edit count. **If a group needs edits in code of a feature the guild
      uses that are more than removing a call behind an `if Module then` guard, or if you cannot show that
      behaviour stays the same, stop and ask**; the default is to leave that part and note it in `OPEN.md`.
      Known knots: the Trials tab and `welcomeEnabled` belong to recruitment; `CraftNet` sits in the recruiting
      group but is named like a crafting feature; `CompanionImport` (section 3 item 6); `Libs/LibAmzHubMesh.lua`
      is tested by name (`PREFIX_ROOT`) and other modules may use the mesh for version or presence data.
   3. Delete the files, the references, the group's check scripts and their expected-fail entries; update
      `test_defaults_and_names` only where it names a removed thing.
   4. Add or keep a test: a message of the removed type from an old client is dropped without an error.
4. `addon/GLMeterProbe` per question B. `addon/AmazingHubDev` stays (it holds the admin's data editor, `Fix.lua`
   and `FixUI.lua`, since 0.9.5).
5. Update `docs/addon/HUB_AUDIT.md` (a short "removed on 2026-12-…" table), `THIRD_PARTY.md` if a library went,
   the `CLAUDE.md` map.

In game (admin), after the last step: `SMOKE_TEST.md`; a login with the usual other addons enabled
(`/amazing compat` shows no new entry); if possible one character on the current CurseForge version and one on the new
build online together: roster, raid sign-up and loot points still sync both ways.

### C4. Group by feature

**C4a. Moves only (one pull request).** Target inside `addon/AmazingHub/`:

```
Core/        the frame of the addon: config, data, comms, commands, Compat (guard), probe
UI/          the window shell and shared widgets; UI/Style/ = the style files
Features/
  Raids/     Org, OrgSolver, OrgPool, OrgPlan, OrgPlanning, OrgDraft, OrgWeek, OrgNight, OrgPanel, RaidNews,
             RaidFixes
             + the hub's raid files (RaidTracker, RaidPlan, CoreManager, Calendar, …)
  Loot/      LootPack, LootScreens, LootAlts, WishImport + LootMaster, LootRule, LootTracker, Points,
             LootWindow, PointsPanel, …
  Roster/    Guest, Joined, ChatTag, Names + RosterFrame, MemberDetail, alt modules, MemberHistory, …
  Crafts/    ItemDB, ItemCard, ItemCatalog, RecipeSkill, TrainerSeen, DropSeen, DropShare, Materials,
             OrderWhisper
             + professions, recipes, craft orders
  Bank/      GuildBank, GuildBankPanel, …
  Search/    SearchBox, ClearBox
  Tour/      Tour
  Now/       NowWidgets, ServerClock
  Ledger/    LedgerPanel (the bridge to GuildLedger)
  Compat/    CompatGuard, CompatLadder, CompatLauncher
  Pack/      PackTweaks, PackMigrate, SettingsPlus, Windows, WhisperBox, Links, TableSort
Data/  Libs/  Locales/  Media/
```

The lists name our files exactly; for the hub's own files decide by each file's header comment and put what
serves several features in `Core/` or `UI/`. Write the full old-path → new-path table first
(`docs/dev/archive/C4-moves.md`) and show it before moving.

1. Apply the table with `git mv` by a small script; rewrite the TOC paths, the `dofile(ADDON .. "…")` paths in
   `addon/tests/hub-checks` and the harness files `addon/tests/hub_*.lua`, `tools/*`, `.luacheckrc`, docs.
2. Test: the sequence of file base names in the TOC is identical before and after. Baseline sets identical.
3. Split `addon/tests/test_hub.py` (70 KB) into one test file per feature folder plus `test_hub_guard.py`;
   same tests, same names.
4. Add a `README.md` of at most 30 lines to each `Features/<Name>/`: what the feature does for a player, its
   files in load order, its saved-data keys, its message types, its in-game checks.
5. Add `tools/code-map.py` and its output `docs/dev/CODE_MAP.md` (section 6), with a test that fails when the
   map is older than the TOC or a listed file. Point `CLAUDE.md` to it ("read the map before searching").
6. Update the paths in `.claude/settings.json`, `.claude/rules/*` and `test_toc_load.py`.
7. If Graphify is installed: build the map (section 6) for use in C4b.

In game (admin): `SMOKE_TEST.md`.

**C4b. Untangle, one feature per pull request.** Order: Compat, Style, Pack, Search, Tour, Crafts, Roster, Loot,
Raids (the raid features last, when the first raid weeks are over). For each feature:

1. List every place where one of our files wraps or replaces a hub function after the fact (`local base = X.fn`
   then `X.fn = function…`, about 20 places), every "Amazing Hub:" patch island in the hub's files of that
   feature, and every hidden-by-`PackTweaks` screen that belongs to it.
2. Fold each wrapper into the function it wraps, when the result is the same call order and the same output.
   Keep a wrapper where the wrapped function belongs to another feature; then make it an explicit, named hook.
3. Style: merge `StyleKit`, `StyleForever`, `StyleWire` into `UI/Style/` with one entry file; `StyleProbe` is a
   dev tool and moves to `addon/AmazingHubDev` if nothing in the pack calls it.
4. Split one of our files only at a real seam (data, logic, panel) and only above about 800 lines
   (`Org.lua` 45 KB, `SettingsPlus.lua` 34 KB, `OrgPlan.lua` 33 KB). Upstream giants: question C.
5. Load order may change here, only inside the feature, with a test that loads the feature's files in the new
   order on the stub client (`addon/tests/wowstub.lua`).
6. The feature's tests and its checks in `INGAME_TESTS.md` are the proof; name the checks in the summary.

In game (admin): the feature's own checks, then `SMOKE_TEST.md`.

### C5. Tidy the docs

1. `docs/addon`, `docs/collection`, `docs/discord` keep their names. Player and admin guides are only updated
   where a path changed.
2. `docs/dev`: split `INGAME_TESTS.md` into `docs/dev/checks/<feature>.md` (open checks) and
   `docs/dev/archive/checks-done-2026.md` (passed rounds); keep check ids. Move the `COMPAT_*` reports and
   `compat-runs/` to `docs/dev/compat/` with a 20-line `README.md` on top. Move the `*_AUDIT.md` files whose
   content is history to `docs/dev/archive/`; what is still a rule goes into the feature's `README.md`.
3. `DECISIONS.md`: keep every decision. Put a "What holds today" summary by topic on top (at most 80 lines);
   below it the dated log; decisions that a later one replaced are marked "replaced by …", not deleted.
4. `OPEN.md` stays the one list of what is untested or unbuilt; add "Cleanup leftovers".
5. `README.md`: repository map and building section for the new layout. Every link in every `.md` resolves
   (add a test in `tools/tests`).

### C6. Keep it clean

1. CI: run `luacheck` on `addon/GuildLedger`, `addon/AmazingHub/Features`, `addon/AmazingHub/Core`, `UI` (with
   the globals the hub really writes listed in `.luacheckrc`); warnings that exist today go into a baseline file,
   new ones fail.
2. A test: a new `.lua` file in the hub above 800 lines fails unless it is on an allow list (today's large files).
   A test: every file the TOC loads lies in `Core`, `UI`, `Features/<Name>`, `Data`, `Libs`, `Locales`.
3. `CLAUDE.md` and `.claude/rules/hub.md`: final map, and the rule for new work: "a new feature gets a folder
   under `Features/`, a `README.md`, a test file, a `checks/<feature>.md` and one line in `STATUS.md`; a change
   to another feature goes into that feature's file, not into a wrapper".
4. Graphify (if installed): rebuild the map on the final structure. Ask ten real questions from the last weeks'
   work three ways: with Graphify, with `CODE_MAP.md` only, with neither (for example "what calls the loot point
   award?", "what runs when a raid sign-up is saved?", "who reads `settings.lootRule`?"). Report tokens and
   correctness in a table the admin can read. Keep Graphify only if it beats the code map: then
   `graphify claude install --project`, `graphify hook install`, `.graphifyignore` committed, one line in
   `CLAUDE.md` ("the map is a hint, grep is the proof"). Otherwise remove `graphify-out/` and say so.
5. Skills for repeated jobs, as `.claude/skills/` (loaded only when used): `release-pack` (version, tests,
   package script, CurseForge text, `STATUS.md`; from `docs/addon/CURSEFORGE.md`), `ingame-checklist` (write the
   in-game checks for a change in the admin's wording), `update-catalog` (`docs/dev/DATABASE.md`),
   `explain-change` (what changed, what to click to see it, what could break, for a non-programmer).
6. Move this file to `docs/dev/archive/`. Release 0.10.0 by the release steps.

## 8. What the admin types

Per phase, in a fresh session:

> Do phase C2 of `docs/dev/cleanup-instructions.md`. Read sections 1 to 6 first. Plan first, consult the advisor
> on the plan before the first edit, and show me the plan. No new features. Before you report the phase as done,
> consult the advisor again, run `/code-review`, and finish with the summary of section 5 item 7.

When something breaks in game: paste the Lua error, name the phase. Each phase is one pull request, so undoing
it is one revert.

---

## Appendix A. Drafts for C1 (starting text, written 2026-12-09 against `8c8c074`, 0.9.4)

Paths name the layout before C2. They follow the folders when a later phase moves them.

### A.1 `CLAUDE.md`

```markdown
# GuildLedger / Amazing Forever Guild Pack

Guild tools for one WoW: Forever guild (client 1.60.1, Interface `16001`). The admin (Maupa) does not read code:
explain in plain words, answer the question first, then details.

## Parts

| Part | Path | Language |
|---|---|---|
| GuildLedger addon (silent chat helper, `/gl`) | `addon/GuildLedger/` | Lua 5.1 |
| Amazing Hub (guild window, `/amazing`) | `addon/AmazingHub/`, own files in `addon/hub-extra/` | Lua 5.1 |
| Companion (officer PCs) | `companion/` | Python, stdlib only |
| Bot (collection + Discord community) | `bot/guildledger_bot/` | Python, discord.py |
| Shared formats, generated catalog | `shared/` | md, json |
| Scripts | `tools/` | Python, PowerShell |

Full map: `README.md`. What runs and what is next: `STATUS.md`. Open work: `docs/dev/OPEN.md`.

## Hard rules

1. **Do not invent WoW API.** Your training data predates Forever. Use a function or event only if it is in
   `docs/dev/API_FINDINGS.md`, `docs/dev/SPEC_GUILDLEDGER.md` section 2, `vendor-ref/` (branch `forever`), or
   already used in this repo. If unsure, say so and ask for an in-game check.
2. **Secret values:** check with `Compat.IsSecret`, then return. Never compare, concatenate, index with or store one.
3. No network, file or OS access from Lua. No screen reading, input injection or clientless bots anywhere.
4. Tests use synthetic data. Never commit real chat, `config.toml`, databases, logs or webhook URLs.
5. A schema change needs a `schema` bump and a migration in Lua, companion and bot; update `shared/schema.md` first.
6. Admin decisions are in `docs/dev/DECISIONS.md` (newest last). A decision there beats any older text.
   Search it for the topic; do not read it whole.

## Working here

- Tests (no game needed): `python -m pytest -q addon/tests companion/tests bot/tests tools/tests`.
  Run only the folder you touched while working; all four before saying a change is done.
- Lint: `luacheck <file>`.
- After a change the game must confirm: add the checks to `docs/dev/INGAME_TESTS.md` and list them in your answer.
- Generated, never edit by hand, never read whole: `shared/catalog/*.json`, `addon/*/Data/ItemCatalog.lua`
  (made by `tools/build-catalog.py`, see `docs/dev/DATABASE.md`).
- Translations (`addon/AmazingHub/Locales/`): search for the key, never open a locale file whole.
- Big reports (`docs/dev/COMPAT_*.md`, `INGAME_TESTS.md`): search, do not read whole.
- Consult the advisor before choosing an approach for anything that touches more than two files, and before
  reporting a multi-step task as done.

## Compact instructions

When compacting, keep: the admin's request in their words, decisions taken, files changed, in-game checks still open.
```

### A.2 `.claude/rules/`

`lua-addon.md`:

```markdown
---
paths:
  - "addon/**/*.lua"
  - "addon/**/*.toc"
---

# Lua in the addons

- Lua 5.1, no `require`: files share one table per addon (`ns` in GuildLedger, the global `AmazingHub` in the hub)
  and load in the order of the `.toc`. A new file must be added to the `.toc` after the files it uses.
- Every Blizzard API call sits behind an existence check; a missing API switches the feature off, never errors.
  No Lua error on login, ever.
- Event handlers run guarded (`xpcall`; in the hub `AmazingHub.GuardFeature` / `SafeCall`).
- Chat leaves only through the guarded send (`AmazingHub.Compat.GuardedChat`). Addon messages only on the channels
  and with the budgets in `shared/schema.md` section 5.
- Silent by default: nothing printed to chat unless the player asked.
- Names can carry a surname; never split a name on `-` or a space. Prefer GUIDs as keys.
- Texts the player sees go through the locale table (`AmazingHub.L`); add the key to `enUS.lua`.
- Before using a client function new to this repo: hard rule 1 in `CLAUDE.md`.
```

`guildledger-addon.md`:

```markdown
---
paths:
  - "addon/GuildLedger/**"
  - "companion/**"
  - "bot/guildledger_bot/collection/**"
  - "shared/schema.md"
---

# Chat and roster collection

The specification (platform facts on C_Club, chat lockdown, roster, SavedVariables schema, relay, merge rules) is
`docs/dev/SPEC_GUILDLEDGER.md`. Read the section for the file you change before editing; its section 2 holds
measured facts that must not be contradicted. Row formats and ID rules: `shared/schema.md`.
```

`python.md`:

```markdown
---
paths:
  - "bot/**/*.py"
  - "companion/**/*.py"
  - "tools/**/*.py"
---

# Python

- Python 3.11+. The companion uses the standard library only (it ships to officers' PCs without installs).
- `bot/guildledger_bot/collection/` never imports from `community/` (`bot/tests/test_structure.py`).
- Discord output: `allowed_mentions = none`, escape markdown, neutralise `@everyone` / `@here`.
- Never log or store a webhook URL.
- Each change comes with a pytest test on synthetic data.
```

### A.3 `.claude/settings.json`

```json
{
  "permissions": {
    "allow": [
      "Bash(python -m pytest *)",
      "Bash(luacheck *)",
      "Bash(git status)",
      "Bash(git diff *)",
      "Bash(git log *)",
      "Bash(python tools/compat-scan.py --self)"
    ],
    "deny": [
      "Read(./shared/catalog/**)",
      "Read(./addon/hub-extra/Data/**)",
      "Read(./addon/AmazingHub/Data/ItemCatalog.lua)",
      "Read(./addon/AmazingHub/Data/ItemSources.lua)",
      "Read(./addon/AmazingHub/Data/RecipeLearn.lua)",
      "Read(./addon/AmazingHub/Data/ProfCatalogForever.lua)",
      "Read(./addon/AmazingHub/Data/ProfCatalogRetail.lua)",
      "Read(./addon/AmazingHub/Libs/**)",
      "Read(./addon/**/Media/**)",
      "Read(./docs/dev/COMPAT_CORPUS.md)",
      "Read(./docs/dev/archive/**)",
      "Read(./dist/**)"
    ]
  },
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "Edit|Write",
        "hooks": [
          { "type": "command", "command": "python .claude/hooks/lint_lua.py" }
        ]
      }
    ]
  }
}
```

### A.4 `.claude/hooks/lint_lua.py`

```python
"""After Claude edits a Lua file: run luacheck on it and hand any findings back to Claude.

Reads the hook's JSON from stdin. Exit 2 with text on stderr makes Claude see the findings and fix them.
Does nothing (exit 0) for other files, or when luacheck is not installed.
"""
import json
import shutil
import subprocess
import sys

try:
    path = (json.load(sys.stdin).get("tool_input") or {}).get("file_path") or ""
except ValueError:
    sys.exit(0)
if not path.lower().endswith(".lua") or not shutil.which("luacheck"):
    sys.exit(0)
run = subprocess.run(
    ["luacheck", path, "--no-color", "--codes", "--formatter", "plain"],
    capture_output=True, text=True,
)
if run.returncode != 0:
    lines = (run.stdout or run.stderr).strip().splitlines()
    sys.stderr.write("luacheck:\n" + "\n".join(lines[:40]) + "\n")
    sys.exit(2)
```
