# Tour

The guided first look at the hub (once per account, and on command), and the first-run welcome that lets a new player
pick a style.

**Files, in load order**: the original hub's `Onboarding.lua`; ours `Tour.lua`.

**Joined to the rest** (cleanup C4b, wraps nothing; `test_tour_wraps_no_function_of_another_file`): the window's
OnShow step registers with `UI:OnMainWindow`; `AmazingHub:ShowOnboarding` (`Onboarding.lua`) ends with
`PackTour.FollowWizard`; the `/amazing` command (`Core/Commands.lua`) asks `PackTour.Command` first. Guest mode
(`Features/Roster/Guest.lua`) still replaces `PackTour.Start` and `MaybeStart` for a guest (Roster's step).

**Saved data** (in `AmazingHubDB`, per guild unless said): account-wide `AmazingHubDB.packTour`, `AmazingHubDB.style`.

**Messages**: none.

**Checks**: Open: `docs/dev/checks/hub.md` (0.9.0 before distributing: the tour). Passed:
`docs/dev/archive/checks-done-2026.md`: CT8 to CT11. `SMOKE_TEST.md` steps 17 and 18. Tests:
`addon/tests/test_hub_tour.py` (`hub_tour_hooks.lua`: on the whole hub).
