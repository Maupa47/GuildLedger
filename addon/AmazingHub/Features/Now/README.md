# Now

The Now tab, the first page: widgets the player picks (next raid, chat, bank money, new members and more), the cards,
the login digest ("since your last login") and the server clock in the footer.

**Files, in load order**: the original hub's `Digest.lua`, `Agora.lua`, `Dashboard.lua`; ours `NowWidgets.lua`,
`ServerClock.lua`.

**Joined to the rest** (cleanup C4b, wraps nothing): the server clock registers with `UI:OnMainWindow`; the Now
page (`AmazingHub:CreateNowPanel`, `Agora.lua`) hands over to `NowWidgets.Panel`. Tests: `hub_now_hooks.lua` (on the
whole hub).

**Saved data** (in `AmazingHubDB`, per guild unless said): `digest`. Settings: `nowOrder`, `nowSpan` (which widgets, in
what order, how wide).

**The login window** tells what is new since the last logout (`Digest.lua`, `OnLogout`; admin, 2026-12-15), not since the last
time it was shown. After a crash no logout is seen, so that session's news can come once more.

**Messages**: none of its own; reads what other features keep.

**Checks**: Passed (2026-12-24): `docs/dev/archive/checks-done-2026.md` (Now page as widgets: W12, round W-b). `SMOKE_TEST.md` steps 5, 6 and 9.
Tests: `addon/tests/test_hub_now.py`.

The Recruitment card stays until a decision (`docs/dev/OPEN.md`): removing it shifts the card numbers.
