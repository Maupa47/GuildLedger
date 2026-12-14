# Loot

The Loot tab: one loot system for the whole guild (LootPack), the rules in plain words, each player's points (one
balance for all their characters, LootAlts), wishlists and the history of what dropped. The loot master's roll window
and the loot council vote run in a raid.

**Files, in load order**: the original hub's `WishlistSystem.lua`, `SoftResSystem.lua`, `LootTracker.lua`,
`LootRule.lua`, `LootMaster.lua`, `LootCouncil.lua`, `Points.lua`, `LootEquity.lua`, `LootWindow.lua`,
`PointsPanel.lua`, `UI/LootCouncil.lua`; ours `WishImport.lua`, `LootPack.lua`, `LootScreens.lua`, `LootAlts.lua`.

**Joined to the rest** (cleanup C4b, wraps nothing): the hub's loot functions (`Core.lua`, `LootRule.lua`,
`LootMaster.lua`, `Points.lua`, `SoftResSystem.lua`, `WishlistSystem.lua`, `CoreManager.lua`, `LootWindow.lua`,
`PointsPanel.lua`, `Commands.lua`) call the steps by name, in the old order: `LootPack` (`SystemsHere`, `Registering`,
`Floor`, `Refusal`, `RefuseAward`, `GuildPointsDB`, `Cfg`, `Officer`, `NotHere`, `Command`, `ApplyDefaults`), then
`LootScreens` (`RuleTab`, `LootTable`, `RollFrame`, `Blocked`, `RaidEndOn`), `LootAlts` (`OwnerKey`, `Entry`,
`Earning`, `Applying`, `PayingOnce`, `PayingTonight`, `Rows`, `Synced`), and Roster's `Names` and Crafts' `ItemCard`
where they add to a loot screen. Tests: `hub_loot_hooks.lua` (on the whole hub).

**Saved data** (in `AmazingHubDB`, per guild unless said): `lootHistory`, `lootMaster`, `points`, `lootPrios`,
`guildWishlists`, `wishlists`, `softRes` (with `softRes.distributed`). Settings: `packLoot`, `lootRuleAt`,
`rollDuration`.

**Messages**: hub sync domains `points`, `guildcfg` (the rule); comm types `LP`, `WL`. The eleven hidden loot models
stay in the code (decision 5 of 2026-12-01).

**Checks**: Open: `docs/dev/checks/loot.md` (L1, L2, L3, L5) and the raid evening (L6) in `docs/dev/checks/raids.md`.
`SMOKE_TEST.md` steps 13 and 14. Tests: `addon/tests/test_hub_loot.py`.
