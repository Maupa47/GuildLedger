# Compat

Living with other addons: the black box that records errors and what was loaded, self-repair that steps back a feature
that keeps failing, `/amazing compat`, and other ways to open the hub (the addon compartment).

**Files, in load order**: ours `CompatGuard.lua`, `CompatLadder.lua`, `CompatLauncher.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): account-wide `AmazingHubDB.compat` (`session`, `strikes`).

**Messages**: none of its own; error reports go through GuildLedger's `E` (`shared/schema.md` 5).

**Where it reaches into the rest of the hub**: the window, once it is made, through `UI:OnMainWindow` (`UI/Window.lua`;
the footer's "N off" and the one line on the first open; cleanup C4b). The guards it hears from sit in `Core/Core.lua`
(`AmazingHub:RecordError`, `SafeCall`, `GuardFeature`, the guarded core events and guild key), the blocked-action
records in `Core/Probe.lua`, and its page in Settings > Data > Other addons in `Features/Pack/SettingsPlus.lua`.

**Checks**: Open: `docs/dev/checks/compat.md` (K3 and K4). Passed: `docs/dev/archive/checks-done-2026.md`: Other addons
K0, K1, K5, K6, cleanup C4b CK1 to CK7. `SMOKE_TEST.md` steps 1 and 20. Tests: `addon/tests/test_hub_compat.py` (with
`hub_compat.lua`, `hub_window.lua`, `hub_lab.lua`).
