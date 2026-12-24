# Crafts

The Crafts tab: who in the guild makes what, every recipe with its materials and the skill it needs, craft orders (an
order to one crafter also whispers them), how many of a material the guild bank holds, and the item database: what an
item is, where it drops (seen by members and shared), what a trainer teaches.

**Files, in load order**: the original hub's `RecipeTracker.lua`, `CraftOrders.lua`, `Professions.lua`, `ProfSync.lua`,
`ProfDirectory.lua`, `RecipesPanel.lua`, `ProfessionsPanel.lua`, `CraftFinder.lua`, `CraftOrdersPanel.lua`; ours
`Materials.lua`, `OrderWhisper.lua`, `ItemCatalog.lua`, `RecipeSkill.lua`, `TrainerSeen.lua`, `DropSeen.lua`,
`ItemDB.lua`, `ItemCard.lua`, `DropShare.lua`.

**Joined to the rest** (cleanup C4b, wraps nothing; `test_no_feature_folder_wraps_a_function_of_another_file`):
`CraftOrders:Place` calls `PackOrderWhisper.Tell` (the whisper to the crafter); the order screen's detail
(`CraftOrdersPanel.lua`) calls `PackMaterials.Decorate` (the bank's count of each material) at both of its ends.

**Saved data** (in `AmazingHubDB`, per guild unless said): `recipes`, `recipeScanTimes`, `professions`, `craftOrders`,
`craftReagents`, `craftYield`, `packSeen`.

**Messages**: hub sync domain `drop` (which boss drops what: `shared/schema.md` 5); comm type `RC` (recipes).

**Checks**: Open: the Discord rows of 0.9.4 (B3-1, B3-2, B6-1, B6-2; `docs/dev/OPEN.md` section 3). Passed:
`docs/dev/archive/checks-done-2026.md`: Hub round H (H9 materials), 0.9.4 the item and recipe database (2026-12-24). `SMOKE_TEST.md` steps 8 and 15. Tests:
`addon/tests/test_hub_crafts.py`.

The generated catalogues sit in `Data/` (`ItemCatalog`, `RecipeLearn`, `ItemSources`, `ProfCatalogForever`;
`docs/dev/DATABASE.md`); the TOC loads each just before the file that needs it.
