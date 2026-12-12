---
paths:
  - "addon/AmazingHub/**"
  - "addon/hub-extra/**"
  - "addon/AmazingHubDev/**"
  - "tools/rebrand-hub.py"
  - "tools/make-hub-art.py"
  - "addon/tests/test_hub.py"
  - "addon/tests/hub_*.lua"
---

# Amazing Hub

**Until cleanup phase C2 the hub is generated.** `tools/rebrand-hub.py` copies GuildOS 1.40.0 from
`vendor-ref/GuildOS` (git-ignored), renames it, applies its `PATCHES` / `PATCHES_ALL` (each anchor must match
exactly once), puts the chat-guard shadows in front of files that need them (`shadow()`), rewrites the TOC header
and copies `addon/hub-extra/` into `UI/`, `Data/` and `Media/`. So:

- Our own hub files: edit them in `addon/hub-extra/`, never only the copy in `addon/AmazingHub/`.
- An upstream file: change or add a patch in the script (with its "why" text), never only the generated file.
- Then `python tools/rebrand-hub.py`. `test_hub_matches_the_script` (needs `vendor-ref/GuildOS`) proves the
  committed hub equals the script's output; without the checkout it is skipped.

C2 makes the hub our own code (edit it directly); this file is rewritten then.

## Layout

`AmazingHub.toc` is the load order: `Libs/`, `Inbox.lua`, `Core/Config.lua`, `Locales/`, the rest of `Core/`,
then `Modules/` (upstream features) and `UI/` (upstream panels, then ours), with `Data/` files placed just before
the module or panel that needs them. Our files are the `EXTRAS` list in
the script; a header line in each says so. A file's place in the TOC sequence must not change during the cleanup
until C4b, and then only with a test that loads it in the new order.

## Must hold

- **The chat guard**: `Core/Compat.lua` `GuardedChat` and `AllowedOutbound` (guild, officer and group channels,
  whispers to guild members only; guests of other guilds are reached only by guest mode's hidden addon messages,
  `Guest.lua`, prefix `AmzHubGuest`, `shared/schema.md` 5), and the file-local shadows of
  `SendChatMessage`, `JoinChannelByName`, `JoinTemporaryChannel`, `ChatFrame_OpenChat`, `ChatFrame_SendTell` in the
  first lines of every file that names them. Tests: `test_every_direct_chat_call_is_shadowed`,
  `test_raw_addon_sends_only_in_guarded_places` in `addon/tests/test_hub.py`.
- **The dev gate**: tools that act for the player only with `AmazingHubDevFeatures` (`AmazingHub.DEV`, set by
  `addon/AmazingHubDev`). `DEV_ONLY` in `test_hub.py` lists the checks that need it.
- **Wire compatibility**: prefixes (`AmzHub…`, `AMAZINGHUB…`), message formats and `CommSystem.LEGACY_ALT_MAX`
  stay; a client of the last release and a new one must work in the same guild.
- **Saved data**: every key in `AmazingHubDB` stays; removed features leave their keys untouched.
- Optional dependency only: the hub works without GuildLedger (`LedgerPanel` reads `GuildLedgerAPI` if present).

## Tests

`python -m pytest addon/tests -q`. `test_upstream_checks` runs GuildOS's own scripts in
`addon/AmazingHub/tools/` (not shipped); `EXPECTED_FAIL` and `DEV_ONLY` say which fail on purpose. The baseline of
those sets is `docs/dev/cleanup-baseline.md`; a check that starts to pass or fail on its own is a behaviour change.

Reading: search `Locales/*.lua` for a key (edit only `enUS.lua`); never open `Libs/`, `Media/` or `Data/` whole.
How the hub differs from GuildOS: `docs/addon/HUB_AUDIT.md`.
