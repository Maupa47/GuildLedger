# Compat

Living with other addons: the black box that records errors and what was loaded, self-repair that steps back a feature
that keeps failing, `/amazing compat`, and other ways to open the hub (the addon compartment).

**Files, in load order**: ours `CompatGuard.lua`, `CompatLadder.lua`, `CompatLauncher.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): account-wide `AmazingHubDB.compat` (`session`, `strikes`).

**Messages**: none of its own; error reports go through GuildLedger's `E` (`shared/schema.md` 5).

**Checks**: `docs/dev/INGAME_TESTS.md`: Other addons K0 to K6. `SMOKE_TEST.md` steps 1 and 20. Tests:
`addon/tests/test_hub_compat.py`.
