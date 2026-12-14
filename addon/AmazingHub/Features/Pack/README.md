# Pack

What makes the hub the guild's pack: hidden tabs, the pack's own settings sections, saved data moved to the realm key,
windows that come to the front and reopen whole, shift-click links everywhere, whispers without the game's chat box,
and sorting a table by its column heading.

**Files, in load order**: ours `PackMigrate.lua`, `PackTweaks.lua`, `TableSort.lua`, `SettingsPlus.lua`, `Windows.lua`,
`Links.lua`, `WhisperBox.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): `chatTweaks` (with Roster); account-wide
`AmazingHubDB._packRealmMerged`. Settings: `packChatDefaults`; it reads the window's `settings.window`.

**Messages**: none.

**Checks**: `docs/dev/INGAME_TESTS.md`: Hub round H, 0.9.2 fixes (P10: the whisper box). `SMOKE_TEST.md` step 16.
Tests: `addon/tests/test_hub_pack.py`.
