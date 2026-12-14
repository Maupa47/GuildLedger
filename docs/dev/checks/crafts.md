# In-game checks: Hub, professions and the item database (Crafts)

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

## 0.9.4: the item and recipe database (2026-12-08)

`/amzdb` needs the developer addon AmazingHubDev; it prints to your own chat only.

| # | Do | Expect |
|---|---|---|
| B0-1 | `/amzdb` in a city | "place: ...", no Lua error |
| B0-2 | open a profession trainer, `/amzdb` | a number of trainer lines, three of them with a skill number (the spell may say "none") |
| B0-3 | the same at a trainer of a profession you do not have | paste what it prints |
| B0-4 | inside a dungeon, after a boss dies, `/amzdb` | "last boss fight": number, name, success 1, creatures |
| B0-5 | open that boss's loot, `/amzdb` | "last loot": the item and "from Creature-..."; paste it if SECRET or missing |
| B0-6 | B0-4 and B0-5 in a raid | the same |
| B1-1 | Crafts, any profession you have | column LEARN: a number up to 300 or "Trainer", in the recipe's colour for your skill; no "315-330" |
| B1-2 | three recipes of your profession: compare the colour with the game's own window | the same colour (paste names and your skill if not) |
| B1-3 | open a recipe of the highest level | "Learn ..." and the difficulty in words; no number above 300 |
| B1-4 | a recipe saying "Trainer": open that trainer once, look again in Crafts, `/reload`, look again | a number in place of "Trainer", also after the `/reload` |
| B4-1 | after a dungeon boss's loot (uncommon or better), `/amzdb` | "kept so far": the drops went up |
| B5-1 | type an item in the search field, click it | the item card: what it is, where it drops, crafters, bank, winners |
| B5-2 | Loot > Items; type; pick a slot; click a row; Shift + click a row | the list narrows; the card opens; the item is linked in chat |
| B5-3 | left click in the bank list and in Loot > History; right click on an item in the loot table | the card |
| B5-4 | after B4-1: Loot > Items, then the item's tooltip | under that dungeon and boss; the tooltip line "Amazing: ..." |
| B5-5 | Settings > General: untick "Item tooltips say where the item drops" | the tooltip line is gone |
| B5-6 | officer, loot table with a recipe in it | "Nobody in the guild knows this." or "Known by N members." |
| B3-1 | after a raid, a collector's `/reload`, bot deployed: `/catalog status` | build 1.60.1.71309, sources above 0 |
| B3-2 | 20 awards of the first raid in Discord | the boss is right (trash items may be wrong when nobody with the companion looted) |
| B6-1 | Discord: `/item query:` and type an item | suggestions; what it is, where it drops, crafters, bank |
| B6-2 | `/craft` for a high recipe | "learn ..." or "trainer"; no "skill 1" |
