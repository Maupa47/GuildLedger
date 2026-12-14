# Search

The search box in the title bar: members, items, recipes and settings as you type, and the "×" that clears a search
field.

**Files, in load order**: the original hub's `Search.lua`; ours `ClearBox.lua`, `SearchBox.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): none; reads `members`, `recipes`, `lootHistory`.

**Messages**: none.

**Checks**: `docs/dev/INGAME_TESTS.md`: Hub round H (H2, H3). `SMOKE_TEST.md` steps 7 to 9. Tests:
`addon/tests/test_hub_search.py`.
