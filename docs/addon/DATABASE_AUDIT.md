# Item and recipe database: what was found (B0, 2026-12-08)

For docs/dev/archive/database-instructions.md. Built in 0.9.4; how to update it: docs/dev/DATABASE.md.

## The "315-330" in Crafts

| Upstream field | Comes from | Meaning |
|---|---|---|
| `yellow`, `grey` | `SkillLineAbility.TrivialSkillLineRankLow`, `...High` | the skill at which the recipe turns yellow / grey. Past the cap of 300 for high recipes, hence 315 |
| `reqSkill` | lowest `ItemSparse.RequiredSkillRank` of the items that teach it | the skill to learn it, for recipes taught by an item |
| `src` | upstream's generator | 1 trainer or unknown, 2 an item, 3 learned by itself |

- 195 recipes have a recipe item but `reqSkill` 0: about 178 because that item has no `ItemSparse` row (it is not
  in the game), about 16 because one of several items is missing and the minimum becomes 0. Ours takes the known ones.
- 15 recipes have a learn skill above their yellow skill. That is Blizzard's data; it is shown as it is.
- The skill at which a **trainer** teaches a recipe is in no table. It is learned at the trainer (TrainerSeen.lua).
- `green` = the middle between yellow and grey: not measured (check B1-2).

## Build 1.60.1.71309 against 71037

5217 items, 2491 recipes (1803 with a learn skill), 45 dungeons and raids. The differences are in
docs/dev/catalog-changes/1.60.1.71309.md (the recipes gone are no profession's: poisons and the like).
Onyxia's Lair (map 249) is readable; the maps and bosses of Barrow Deeps and Hyjal Summit are not yet. There is no
`JournalEncounterItem`: no file says what a boss drops, so every source comes from what the guild sees.

## The game's functions (docs of the forever branch; nothing measured in game yet)

| Name | State |
|---|---|
| `ENCOUNTER_END` with `encounterUnitStatus[].creatureID`, `GetInstanceInfo`, `LOOT_OPENED`, `LOOT_READY` | documented |
| `GetNumTrainerServices`, `GetTrainerServiceInfo`, `GetTrainerServiceSkillReq`, `IsTradeskillTrainer`, `TRAINER_SHOW`, `TRAINER_UPDATE` | used by Blizzard's trainer window |
| `C_TooltipInfo.GetTrainerService` | documented |
| `GetLootSourceInfo`, `GetTrainerServiceItemLink` | only seen in other Forever addons; used behind an existence check |

## Differences from the plan

- Awards get no extra key (B0 item 6, B4 item 2): the bot matches an award to the drop it saw, so nothing in
  upstream's loot history changes.
- "Source not seen yet" lists rare or better items that bind on pickup and are not crafted: the files do not say
  which items are raid loot. 200 rows at once; the filters narrow them.
- Not built: B8 (compare with a loot addon, optional), the tour line, a scheduled CI job. B0 item 7 (20 real awards)
  needs a raid.
