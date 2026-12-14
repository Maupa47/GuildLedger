---
paths:
  - "addon/**/*.lua"
  - "addon/**/*.toc"
---

# Lua in the addons

- Lua 5.1, no `require`: the files of an addon share one table (`ns` in GuildLedger via `local ADDON, ns = ...`,
  the global `AmazingHub` in the hub) and load in the order of the `.toc`. A new file goes into the `.toc` after
  the files it uses; moving a file must not change its place in the sequence.
- GuildLedger and Amazing Hub must each work alone (`## OptionalDeps`). They never share code; GuildLedger offers
  the read-mostly bridge `GuildLedgerAPI` (`addon/GuildLedger/API.lua`).
- Every Blizzard API call sits behind an existence check; a missing API switches the feature off. No Lua error on
  login, ever.
- Event handlers run guarded: `xpcall` in GuildLedger; `AmazingHub.GuardFeature` / `AmazingHub:SafeCall` in the hub.
- Never replace a Blizzard global (taint). File-locals only. Globals GuildLedger may write are listed in `.luacheckrc`.
- Chat leaves only through the hub's guard (`Compat.GuardedChat`); GuildLedger never sends chat. Addon messages only
  through GuildLedger's `Comms.lua` or the hub's comm layer, with the prefixes and budgets in `shared/schema.md` 5.
- Secret Values: check first (`issecretvalue`, `Compat.IsSecret`), then return.
- Silent by default: nothing printed unless the player asked (`/gl messages`, `/gl dev`, hub setting `chatMessages`).
- Names can carry a surname; never split a name on `-` or a space to find a realm. Prefer GUIDs as keys.
- Texts the player sees in the hub go through `AmazingHub.L`; add the key to `Locales/enUS.lua` only.
- Before using a client function new to this repo: hard rule 1 in `CLAUDE.md`.
- Tests: `python -m pytest addon/tests -q`; the harness is `addon/tests/game.py` + `wowstub.lua`, the hub's
  Lua checks are `addon/tests/hub_*.lua`, run from `test_hub.py` and `test_hub_<feature>.py`.
