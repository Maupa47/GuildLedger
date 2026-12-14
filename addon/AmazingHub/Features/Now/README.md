# Now

The Now tab, the first page: widgets the player picks (next raid, chat, bank money, new members and more), the cards,
the login digest ("since your last login") and the server clock in the footer.

**Files, in load order**: the original hub's `Digest.lua`, `Agora.lua`, `Dashboard.lua`; ours `NowWidgets.lua`,
`ServerClock.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): `digest`. Settings: `nowOrder`, `nowSpan` (which widgets, in
what order, how wide).

**Messages**: none of its own; reads what other features keep.

**Checks**: `docs/dev/INGAME_TESTS.md`: Now page as widgets (round W). `SMOKE_TEST.md` steps 5, 6 and 9. Tests:
`addon/tests/test_hub_now.py`.

The Recruitment card stays until a decision (`docs/dev/OPEN.md`): removing it shifts the card numbers.
