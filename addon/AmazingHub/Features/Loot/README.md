# Loot

The Loot tab: one loot system for the whole guild (LootPack), the rules in plain words, each player's points (one
balance for all their characters, LootAlts), wishlists and the history of what dropped. The loot master's roll window
and the loot council vote run in a raid.

**Files, in load order**: the original hub's `WishlistSystem.lua`, `SoftResSystem.lua`, `LootTracker.lua`,
`LootRule.lua`, `LootMaster.lua`, `LootCouncil.lua`, `Points.lua`, `LootEquity.lua`, `LootWindow.lua`,
`PointsPanel.lua`, `UI/LootCouncil.lua`; ours `WishImport.lua`, `LootPack.lua`, `LootScreens.lua`, `LootAlts.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): `lootHistory`, `lootMaster`, `points`, `lootPrios`,
`guildWishlists`, `wishlists`, `softRes`, `distributed`. Settings: `packLoot`, `lootRuleAt`, `rollDuration`,
`officerMaxRank`.

**Messages**: hub sync domains `points`, `guildcfg` (the rule); comm types `LP`, `WL`. The eleven hidden loot models
stay in the code (decision 5 of 2026-12-01).

**Checks**: `docs/dev/INGAME_TESTS.md`: Loot L1, L2, L3, L5, Raid evening (L6). `SMOKE_TEST.md` steps 13 and 14. Tests:
`addon/tests/test_hub_loot.py`.
