---
paths:
  - "addon/AmazingHub/**"
  - "addon/AmazingHubDev/**"
  - "tools/make-hub-art.py"
  - "tools/build-catalog.py"
  - "addon/tests/test_hub.py"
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

`AmazingHub.toc` is the load order: `Libs/`, `Inbox.lua`, `Core/Config.lua`, `Locales/`, the rest of `Core/`,
then `Modules/` (upstream features) and `UI/` (upstream panels, then ours), with `Data/` files placed just before
the module or panel that needs them. Our own files are the TOC's last part, under the comment
`# Amazing Forever Guild Pack (our own files)`; a new one goes there and into `HUB_OURS` in `.luacheckrc` (with luacheck
installed the lint hook checks only our files, not upstream's; without it, it syntax-checks every Lua file). A file's place in the TOC sequence must not change during the cleanup
until C4b, and then only with a test that loads it in the new order.

## Must hold

- **The chat guard**: `Core/Compat.lua` `GuardedChat` and `AllowedOutbound` (guild, officer and group channels,
  whispers to guild members only; guests of other guilds are reached only by guest mode's hidden addon messages,
  `Guest.lua`, prefix `AmzHubGuest`, `shared/schema.md` 5), and the file-local shadows of
  `SendChatMessage`, `JoinChannelByName`, `JoinTemporaryChannel`, `ChatFrame_OpenChat`, `ChatFrame_SendTell` in the
  first five lines of every file that names them. Nothing writes these in any more: a file that starts to name one
  needs the exact line from `SHADOW_LINES` by hand. Tests: `test_every_direct_chat_call_is_shadowed`,
  `test_raw_addon_sends_only_in_guarded_places` in `addon/tests/test_hub.py`.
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
How the hub differs from GuildOS: `docs/dev/archive/HUB_PATCHES.md` (every patch), `docs/addon/HUB_AUDIT.md` (why).
