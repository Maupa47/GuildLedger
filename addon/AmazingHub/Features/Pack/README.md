# Pack

What makes the hub the guild's pack: hidden tabs, the pack's own settings sections, saved data moved to the realm key,
windows that come to the front and reopen whole, shift-click links everywhere, whispers without the game's chat box,
and sorting a table by its column heading.

**Files, in load order**: ours `PackMigrate.lua`, `PackTweaks.lua`, `TableSort.lua`, `SettingsPlus.lua`, `Windows.lua`,
`Links.lua`, `WhisperBox.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): `chatTweaks` (with Roster); account-wide
`AmazingHubDB._packRealmMerged`. Settings: `packChatDefaults` (4 since 2026-12-15: the
short alt tags switched on once more for everybody, own tags cleared); it reads the window's `settings.window`.

**Messages**: none.

**Called by other files** (cleanup C4b step 3: Pack wraps no function, `test_pack_wraps_no_function_of_another_file`):
`AmazingHub:Print` asks `AmazingHub:ChatQuiet()` first (`Core/Core.lua`); the `/amazing` command (`Core/Commands.lua`)
and the hub's buttons and checkboxes (`UI/Helpers.lua`) call `AmazingHub.UserActed`; `AmazingHub:InitModules` ends with
`PackOfficersToThree`; `UI:StylePopup` ends with `PackWindows.Front`, `UI:ToggleMain` (`UI/Window.lua`) brings the window
forward, unfolds it and ends with `PackWindows.Scan`; `ChatTweaks:Initialize` starts with `PackChatDefaults` and
`AltRoster:ShortTag` asks `PackShortTag` (Roster); the Settings Form (`UI/SettingsPanel.lua`) records its headings and
switches, lays out the fold-out click areas, and calls `SettingsPlus.Extend` on a fresh page; `AmazingHub:OpenWhisper`
(`Core/Utils.lua`) hands over to `PackOpenWhisper`, the whisper box. Also called by name:
`PackMigrate` (`Core/Core.lua`), `OFF_BY_DEFAULT` (`IsFeatureEnabled`), `TableSort` (Loot's points, Crafts' tables),
`PackLinks`, the whisper box (the chat-box lines of `Core/Utils.lua`, `GroupsPanel.lua`, `RosterFrame.lua`).

**Screens it hides**: the Web tab (everywhere); Trials is off until a player ticks it.

**Checks**: Open: `docs/dev/checks/hub.md` (0.9.2 fixes, P10: the whisper box). Passed:
`docs/dev/archive/checks-done-2026.md`: Hub round H, cleanup C4b step 3 (CP1 to CP13). `SMOKE_TEST.md` step 16. Tests:
`addon/tests/test_hub_pack.py` (with `hub_pack_hooks.lua`: the whole hub in TOC order, `hub_settings.lua`).
