---
paths:
  - "addon/AmazingHub/**"
  - "addon/AmazingHubDev/**"
  - "tools/make-hub-art.py"
  - "tools/build-catalog.py"
  - "addon/tests/test_hub*.py"
  - "addon/tests/hub-checks/**"
  - "tools/code-map.py"
  - "addon/tests/hub_*.lua"
---

# Amazing Hub

**The hub is our own code** (decided 2026-12-09, in effect since cleanup C2, 2026-12-12): edit `addon/AmazingHub/` directly, upstream's files
and ours alike. It is based on GuildOS 1.40.0 (MIT credit: `LICENSE`, `THIRD_PARTY.md`, the TOC's `X-Upstream`
line). No re-pins to newer GuildOS; a useful upstream fix is copied by hand. What we changed in GuildOS's files,
and why: `docs/dev/archive/HUB_PATCHES.md` (the retired build script beside it holds the exact texts).

- Generated files are not edited by hand: `Data/ItemCatalog.lua`, `RecipeLearn.lua`, `ItemSources.lua` come from
  `tools/build-catalog.py` (`docs/dev/DATABASE.md`); our `.tga` art in `Media/` from `tools/make-hub-art.py`.
- In game nothing says GuildOS or its author (`test_no_upstream_names_left`).

## Layout

Since cleanup C4a (2026-12-14) one folder per feature: `Features/<Name>/` (Raids, Loot, Roster, Leadership, Crafts,
Bank, Guild, Journal, Groups, Web, Search, Tour, Now, Ledger, Compat, Pack), each with a `README.md` (what it does, its
files, saved keys, messages, checks); a panel named like its module sits in the feature's `UI/`. `Core/` is the frame
(config, data, comms, commands, the guard, probe, self-test), `UI/` the window shell and shared widgets, `UI/Style/`
the style files; `Libs/`, `Locales/`, `Data/` (generated), `Media/` and `Inbox.lua` (the companion writes it there)
stay at the top. Old path to new: `docs/dev/archive/C4-moves.md`. Read `docs/dev/CODE_MAP.md` before searching and
rerun `python tools/code-map.py` after changing a Lua file or the TOC.

`AmazingHub.toc` is the load order: `Libs/`, `Inbox.lua`, `Core/Config.lua`, `Locales/`, the rest of `Core/`, then
the original hub's feature files and panels (the folders interleave), with `Data/` files placed just before the file
that needs them. Our own files are the TOC's last part, under the comment `# Amazing Forever Guild Pack (our own
files)`; a new one goes there. `.luacheckrc` lints every hub file but `Libs/`, `Locales/`, `Data/` and `Inbox.lua`
(since cleanup C6; upstream's too); CI fails on a warning not in `tools/luacheck-baseline.txt`
(`tools/luacheck-baseline.py`; a lower count asks for `--update`). With luacheck on the PATH the edit hook reports
every warning of the file, old ones too: compare with the baseline. The pack zip leaves out the feature READMEs (`tools/package-collector.ps1`). A file's
place in the TOC sequence changes only with a test that loads it in the new order.

**New work** (cleanup C6): a new feature gets a folder under `Features/`, a `README.md`, a test file, a
`docs/dev/checks/<feature>.md` and one line in `STATUS.md`; a change to another feature goes into that feature's file,
not into a wrapper. A new hub file stays at or below 800 lines (today's larger ones are on `LARGE_ALLOWED`), and every
file the TOC loads lies in `Core/`, `UI/`, `Features/<Name>/`, `Data/`, `Libs/` or `Locales/` (`Inbox.lua` excepted):
`addon/tests/test_hub_structure.py`.

Something a feature adds to the main window once it is made registers with `UI:OnMainWindow(fn)` (`UI/Window.lua`,
cleanup C4b): never wrap `UI:GetMainWindow` again. The Classic look's own step
after a widget builder, the paint, the palette or the window's layout: that function ends with
`Style:After("<its name>", ...)` (`Core/Style.lua`), which runs `Wire.After[<its name>]` in `UI/Style/StyleWire.lua`,
the look's one entry file; never wrap one of them again (`UI:CreateInput` runs the search's "×" first, then the look).
**No file of ours wraps or replaces another file's function** (cleanup C4b, done 2026-12-14): a function that needs a
step of one of our features calls it by name at the same point, guarded by `if AmazingHub.<Name> and
AmazingHub.<Name>.<Step> then` or, as in most calls, `if AmazingHub.<Name> then` (a feature's table is whole once its
file has loaded; the original hub's checks load files without ours); a function with several exits keeps its body as a
file-local and calls the step after it. Each feature's `README.md` ("Joined to the rest"; Pack's "Called by other
files") lists its calls.
Guards: `addon/tests/test_hub_wraps.py` (the whole hub loaded file by file: what a later file changes; and the text check
`wrappers_in` over every feature folder).

## Must hold

- **The chat guard**: `Core/Compat.lua` `GuardedChat` and `AllowedOutbound` (guild, officer and group channels,
  whispers to guild members only; guests of other guilds are reached only by guest mode's hidden addon messages,
  `Guest.lua`, prefix `AmzHubGuest`, `shared/schema.md` 5), and the file-local shadows of
  `SendChatMessage`, `JoinChannelByName`, `JoinTemporaryChannel`, `ChatFrame_OpenChat`, `ChatFrame_SendTell` in the
  first five lines of every file that names them. Nothing writes these in any more: a file that starts to name one
  needs the exact line from `SHADOW_LINES` by hand. Tests: `test_every_direct_chat_call_is_shadowed`,
  `test_raw_addon_sends_only_in_guarded_places` in `addon/tests/test_hub_guard.py`.
  `Compat.SendWhisper` asks `AllowedOutbound` first; `Compat.SendChannelMessage` and `Compat.JoinPrivateChannel`
  do nothing (`do return false end`): the hub never writes into or joins a channel.
- **Which game**: `AmazingHub.Client` (`Core/Compat.lua`) tells TBC Anniversary and retail apart by the project id and
  the interface together; every other client is WoW: Forever. Never branch on `WOW_PROJECT_ID` alone: Forever has no
  id of its own and may answer the mainline one (`Client.projectId` is for diagnostics only).
- **The dev gate**: tools that act for the player only with `AmazingHubDevFeatures` (`AmazingHub.DEV`, set by
  `addon/AmazingHubDev`). `DEV_ONLY` in `test_hub.py` lists the checks that need it.
- **Wire compatibility**: prefixes (`AmzHub…`, `AMAZINGHUB…`), message formats and `CommSystem.LEGACY_ALT_MAX`
  stay; a client of the last release and a new one must work in the same guild.
- **Saved data**: every key in `AmazingHubDB` stays; removed features leave their keys untouched.
- Optional dependency only: the hub works without GuildLedger (`LedgerPanel` reads `GuildLedgerAPI` if present).
- **Version**: one number for the whole pack, in `AmazingHub.toc` (`## Version:`), `Core/Config.lua`
  (`AmazingHub.VERSION`), `GuildLedger.toc` and GuildLedger's `Store.lua` (`test_one_version_for_the_whole_pack`).

## Tests

`python -m pytest addon/tests -q`. `test_upstream_checks` runs GuildOS's own scripts in
`addon/tests/hub-checks/` (with their fixtures); `EXPECTED_FAIL` and `DEV_ONLY` say which fail on purpose. The baseline of
those sets is `docs/dev/cleanup-baseline.md`; a check that starts to pass or fail on its own is a behaviour change.

Reading: search `Locales/*.lua` for a key (edit only `enUS.lua`); never open `Libs/`, `Media/` or `Data/` whole.
How the hub differs from GuildOS: `docs/dev/archive/HUB_PATCHES.md` (every patch), `docs/dev/archive/HUB_AUDIT.md` (why, history).
