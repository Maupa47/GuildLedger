# Search

The search box in the title bar: members, items, recipes and settings as you type, and the "×" that clears a search
field.

**Files, in load order**: the original hub's `Search.lua`; ours `ClearBox.lua`, `SearchBox.lua`.

**Joined to the rest** (cleanup C4b, wraps nothing; `test_search_wraps_no_function_of_another_file`): `UI:CreateInput`
(`UI/Helpers.lua`) ends with `PackClear.Attach` (the ×) and then the Classic look's step (the magnifier, margins set
last); the title-row box registers with `UI:OnMainWindow`; `Search:Show` (`Search.lua`) asks `PackSearch.Open` first.

**Saved data** (in `AmazingHubDB`, per guild unless said): none; reads `members`, `recipes`, `lootHistory`.

**Messages**: none.

**Checks**: Passed: `docs/dev/archive/checks-done-2026.md`: Hub round H (H2, H3), CT2 to CT7. `SMOKE_TEST.md` steps 7 to
9. Tests: `addon/tests/test_hub_search.py` (`hub_search_hooks.lua`: on the whole hub).
