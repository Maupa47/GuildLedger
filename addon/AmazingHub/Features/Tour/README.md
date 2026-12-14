# Tour

The guided first look at the hub (once per account, and on command), and the first-run welcome that lets a new player
pick a style.

**Files, in load order**: the original hub's `Onboarding.lua`; ours `Tour.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): account-wide `AmazingHubDB.packTour`, `AmazingHubDB.style`.

**Messages**: none.

**Checks**: `docs/dev/INGAME_TESTS.md`: 0.9.0 before distributing (the tour). `SMOKE_TEST.md` steps 17 and 18. Tests:
`addon/tests/test_hub_tour.py`.
