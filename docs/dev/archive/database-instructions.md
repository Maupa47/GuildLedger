# Item and recipe database — build instructions for Claude Code

Revision 1, 2026-12-08. Checked against this repository at commit `15e5190` (pack 0.9.1; hub pinned to GuildOS
1.40.0; catalogue generated from game build 1.60.1.71037). Extends `CLAUDE.md`; the rules of
`docs/dev/archive/PLAN_COMMUNITY.md` section 5 and `docs/dev/loot-instructions.md` section 4 stay (no invented API,
never edit `addon/AmazingHub` by hand, nothing on the player's behalf by default, tests with synthetic data, stop
after each phase). Save this file as `docs/dev/database-instructions.md`. It continues phase C of the community
plan (C1 to C4 are built); it does not replace the loot or the organisation file.

Loot (L3 to L6) and raid organisation (O6) are still open and also change `tools/rebrand-hub.py`: one phase of one
file per session, never two sessions at once.

---

## 1. Why

The admin, 2026-12-04: the guild addon needs **one database of every item and recipe of WoW: Forever**. Three
complaints and wishes:

1. Recipe levels look wrong: numbers above 300 are shown although professions end at 300.
2. The database must be Forever's own data, and it must be brought up to date as soon as raiding starts (the
   raids open on Wednesday 2026-12-09), with the raid and dungeon items and where they drop.
3. Get the data from somewhere reliable, or from another addon that keeps track of it; and use the database for
   more than search.

## 2. What the analysis found (build on these, do not rediscover them)

1. **The numbers above 300 are not broken data. The Crafts list prints the wrong numbers as if they were a level.**
   Upstream's `Data/ProfCatalogForever.lua` (2490 recipes) keeps three skill numbers per recipe: `yellow`, `grey`
   and `reqSkill` (`F = { line = 1, yellow = 2, grey = 3, …, reqSkill = 7, …, src = 10, recipeItem = 11 }`).
   The list column is painted as `yellow–grey` (`UI/ProfessionsPanel.lua`, the `row.t2:SetText` of the recipes
   mode, e.g. "315–330"), and the list is sorted by `yellow` (`Modules/ProfDirectory.lua`, `hub-extra/TableSort.lua`
   key `skill`). `yellow` is above 300 in 522 recipes and `grey` in 727 (highest 325 and 365): these say when a
   recipe stops giving skill points, and for high recipes that is "never before the cap".
2. **The level a player means, the skill needed to learn the recipe, is only partly in the data.** `reqSkill` is
   never above 300, but it is 0 for 714 recipes: all 487 with `src = 1`, all 33 with `src = 3`, and 195 of the 1970
   with `src = 2` (those have a recipe item). It is shown only inside the opened recipe (`metaText`, "skill 275").
3. **Our own recipe file is worse.** `tools/build-catalog.py` writes `skill = MinSkillLineRank` into
   `shared/catalog/recipes.json`: 2502 of 2518 recipes say `1`. The bot prints it (`community/crafts.py`,
   "skill 1"). It also lists lines that are no professions for this purpose ("Poisons" 26, "Comprehension",
   "Survival"); upstream's catalogue has 12 professions.
4. **Where the data comes from today, and it is the right source:** wago.tools exports of Blizzard's own tables
   for the product `wowf` (`https://wago.tools/db2/<Table>/csv?build=<build>`), standard library only. Upstream
   builds its recipe catalogue from the same site. Both catalogues are pinned to build **1.60.1.71037**; the UI
   work already ran on client 1.60.1.71139, so the data is at least one build behind.
5. **The game files do not say which boss drops what.** Forever has no Encounter Journal tables (checked
   2026-11-24, recorded in the generator's docstring), and loot tables live on Blizzard's servers. The files do
   have instances and bosses: upstream read `Map` and `DungeonEncounter` for `Data/ForeverDungeons.lua`. Raids that
   are not open are encrypted in the exports: rows appear after they open.
6. **The item catalogue** (`addon/hub-extra/Data/ItemCatalog.lua`, 256 KB of a 400 KB limit): equippable items,
   uncommon or better, `id = { name, quality, slot, item level }`. `hub-extra/ItemCatalog.lua` hands it to
   `Wishlist.catalog`; the search box finds the items (`hub-extra/SearchBox.lua`, `itemRows`), but since loot L2 a
   click on an item goes to the bank or nowhere.
7. **What the guild already records about drops, with no new code:**
   - `lootHistory` (`Modules/LootTracker.lua`): every item awarded by the master looter (`RecordMLAward`):
     item, player, time, raid name. No boss. `CHAT_MSG_LOOT` is not tracked on Forever.
   - `raidTracker.sessions[…].encounters[i] = { id, name, startTime, endTime, success }`
     (`Modules/RaidTracker.lua`, from `ENCOUNTER_END`). **Not verified on Forever** (`docs/dev/OPEN.md` section 2).
   - `Modules/LootMaster.lua` reads the open loot window (`GetNumLootItems`, `GetLootSlotInfo`,
     `GetLootSlotLink`), rare or better and every bind-on-equip item, on officers' clients only (L1).
   - `Modules/DungeonLog.lua`: each character's own clears of the new dungeons, by instance and encounter ID.
   - The companion uploads `loot` rows and `raid` rows with `bosses: [{ id, name, ok, t }]`
     (`shared/schema.md` 7). **Award time and boss kill times are both in the archive already**, so the server
     can work out the boss of an award.
8. **Other addons** hold hand-made Forever loot tables: AtlasLoot Classic Forever (GPLv2), Forever Atlas (a fork
   of it), NeedRoll (licence not checked). This repository is MIT. Their data cannot be copied into the pack, and
   reading another addon's tables while the game runs would tie us to their internals. LibItemDB lists data for
   Classic Era only.
9. **No test covers the generator** (`pytest addon/tests companion/tests bot/tests` in CI; nothing imports
   `build-catalog.py`).
10. **Loot decisions that limit what the database may be used for** (loot-instructions section 2 and L1):
    wishlists, priorities and soft reserves are hidden; there is one price for every item, no price by slot.

## 3. Decisions the admin must make

Ask A to G in one message at B0. Until answered use the default and say so in `STATUS.md`.

| # | Question | Default |
|---|---|---|
| A | What does the Crafts list show instead of "315–330"? | **Learn**: the skill needed to learn it, or "Trainer" while unknown (item 2). The difficulty (orange, yellow, green, grey) as a colour for the viewer's own skill, and in words inside the opened recipe. No number above the cap is printed anywhere |
| B | Show raid and dungeon items that the game files contain but nobody in the guild has seen drop? | yes, in a group "Source not seen yet" |
| C | Where is the items browser? | Loot > **Items** (a new sub-tab beside Rules, Points, History) |
| D | May members' clients share what they saw (drops, trainer levels) with each other in game? It needs a new addon message with a budget | no for now: sources reach members with each pack release; only collectors' observations reach the server |
| E | A price per slot or item level from the database? | no (L1: one price) |
| F | In the loot table, mark a recipe that nobody in the guild knows? | yes, officers only (helps loot decision F: recipes go to the bank character and officers hand them out) |
| G | Record silently what a profession trainer's window says about required skill? | yes; nothing is sent in game |

## 4. Rules (additions)

1. **Forever only.** Every fact comes from an export of a Forever build or from what a Forever client showed.
   Never Classic Era lists, never numbers typed from a website.
2. **Nothing is copied from another addon or site** (item 8). Phase B8 compares, a person decides.
3. **Two kinds of fact, kept apart.** `files`: read from the game tables, replaced whole at every rebuild.
   `seen`: observed by the guild (a drop's source, a trainer's level, an item the files hide), kept in
   `shared/catalog/seen.json`, committed, and never deleted or overwritten by a rebuild. Where both know a fixed
   property of an item (name, slot), `files` wins; `seen` fills what `files` lacks.
4. **One constant for the cap** (`SKILL_CAP = 300`) in the generator, written into every output's header. No
   other place knows the number.
5. Generated files carry build, date and "do not edit"; the same inputs give the same bytes. Raw CSV stays in a
   cache folder outside git. The network is used only when the admin runs the generator; tests use small CSV
   fixtures.
6. Data files in the pack load on Forever only and drop their global after reading (the pattern of
   `hub-extra/ItemCatalog.lua`). Report every data file's size; `ItemCatalog.lua` keeps its 400 KB limit, each
   new file at most 150 KB. Over a limit: stop and ask.
7. WoW names marked "candidate" are leads: check them in `/vendor-ref`, with `Core/Probe.lua`, or in the game,
   and record the result in `docs/dev/API_FINDINGS.md`. Reading tooltips, loot and trainer windows follows the
   guards of `docs/dev/compat-instructions.md`.
8. Upload rows are written into `shared/schema.md` first; the bot is deployed before any companion that sends
   something new. No new in-game message without decision D and a budget row in `shared/schema.md` 5.

## 5. Order and dates

```
B0 read and report ─► B1 recipe skill numbers ─► release (small, any day)
Thu 2026-12-10, after the first raid night:  B2 rebuild on the newest build ─► B3 sources from the archive ─► release
then: B4 exact sources in the addon ─► B5 the database in the hub ─► B6 Discord ─► B7 keeping it current ─► B8 compare
```

Nothing here can ship before the first raid. What the first night needs from people (tell the admin, put it
into the raid lead's steps): award every item through the loot table, and have one collector `/reload` after
the raid. Then B3 has the night's awards and boss kills.

## 6. Phases

### B0 — Read and report (docs only)

Write `docs/addon/DATABASE_AUDIT.md`:

1. Confirm items 1 to 3. List every place that shows or sorts by a recipe's skill number: the list column and
   its header, `metaText`, the sort keys in `TableSort.lua` (`skill`, `req`), recipe tooltips, craft orders,
   the search box, the tour's texts; in the bot `crafts.py` and the profession forum.
2. How upstream fills `yellow`, `grey`, `reqSkill` and `src`: find its generator (`tools/prof_catalog.py` in
   upstream's repository or `/vendor-ref/GuildOS`) and name the table and column of each. Expected, to confirm:
   `SkillLineAbility.TrivialSkillLineRankLow` and `…High`, and the recipe item's required skill from
   `ItemSparse`. Why are 195 recipes with a recipe item at `reqSkill` 0? What do `src` 1, 2 and 3 mean?
3. Is the level at which a **trainer** teaches a recipe in any table of the export? Look through the table list
   of the newest `wowf` build. Expected: no (trainer lists are server data).
4. The newest `wowf` build on wago.tools against 1.60.1.71037: how many items and recipes are new, changed or
   gone; are the three raids' maps and bosses readable (`Map`, `DungeonEncounter`); is `JournalEncounterItem`
   still absent.
5. In game (a command `/amzdb` in `addon/AmazingHubDev`, results pasted back by the admin; checks B0-1 to B0-6
   in `docs/dev/INGAME_TESTS.md`). Candidates: does `ENCOUNTER_END` fire in a dungeon and in a raid; does
   `GetLootSourceInfo(slot)` exist, and is the source's GUID readable or secret inside an instance; what
   `GetInstanceInfo` returns in a raid; with a profession trainer open: `GetNumTrainerServices`,
   `GetTrainerServiceInfo`, `GetTrainerServiceSkillReq`, the event `TRAINER_SHOW`, whether a character without
   the profession sees the list, and how a service maps to a spell ID.
6. Does an extra key on a `lootHistory` entry survive: `RecordMLAward`, the sync between officers, the
   500-entry trim, and `companion/guildledger/loot.py`?
7. After the first raid night, from the archive (read only): for 20 real awards, the boss the time rule of B3
   gives, checked by the admin.

Ask A to G. **Stop.**

### B1 — Recipe skill numbers (generator, hub, bot)

1. **Generator.** Each recipe gets `learn`, `yellow`, `green`, `grey`, `learn_src` (`item`, `seen`, `none`) and
   `recipe_item`; `skill` goes. `yellow` and `grey` from the columns B0 item 2 named; `green` = the middle
   between them (the classic rule, a candidate: check three recipes of one profession in game at the skill where
   the colour turns). `learn` = the recipe item's required skill, else the trainer level from `seen.json`, else 0.
   Only the 12 professions upstream lists (item 3). `SKILL_CAP` in the header.
2. **One pure module** `addon/hub-extra/RecipeSkill.lua` (add to `EXTRAS`), and the same logic in
   `bot/guildledger_bot/catalog.py`:
   - `Learn(e)` → number or nil (upstream's `reqSkill`, else our own table of item 4 below);
   - `Colour(e, skill)` → orange, yellow, green or grey for a crafter's skill;
   - `Steps(e)` → the difficulty in words, clipped at the cap: "always orange" when `yellow` ≥ cap; "orange to
     285, then yellow" when only `green` ≥ cap; "orange to 180, yellow to 195, green to 210" otherwise; empty for
     the few recipes that give no skill (both numbers 0).
3. **Hub screens** (decision A): the list column shows `Learn` or "Trainer", coloured by `Colour` for the
   viewer's own skill in that profession (plain when the viewer does not have it); the column header says
   "Learn"; the opened recipe shows "Learn 275" and the `Steps` line. One patch replaces the `row.t2:SetText`
   expression by a call into `RecipeSkill`; everything else by wrapping. The list's order stays as it is (by
   `yellow`, which every recipe has); the `skill` sort key sorts by `Learn` with unknown ones last.
4. **Data** `addon/hub-extra/Data/RecipeLearn.lua` (generated): `spell = learn` only for recipes where upstream
   has 0 and we know better (from `seen.json`, or from the files if B0 item 2 finds the 195).
5. **Trainer levels** (decision G), `addon/hub-extra/TrainerSeen.lua`: when a profession trainer's window is
   open, read each service's spell and required skill by the names B0 item 5 confirmed; keep them in the hub's
   saved data (`packSeen.trainer[spell] = skill`). Silent: no chat, no message. They reach `seen.json` in B3.
6. **Bot:** `/craft` and the forum print "learn 275" or "trainer", never `skill 1`, never a number above the cap.

Tests: the generator on a fixture (the four numbers, the profession filter, no `learn` above the cap,
`learn ≤ yellow ≤ green ≤ grey` or a listed exception, same bytes twice) in a new `tools/tests/`, added to the
pytest paths in both workflows and in `CLAUDE.md`; `RecipeSkill` under lupa for six cases (below yellow, between
each pair, above grey, `yellow` above the cap, no skill at all); the list builds with "Learn" and no "–" range;
`crafts.py` output. In game (B1-1 to B1-4): three recipes whose colour is known, a recipe with `yellow` 315, a
trainer visit fills "Trainer" rows after `/reload`.

### B2 — The generator becomes the database; rebuild

1. **Build handling.** `--build latest` asks wago.tools for the newest `wowf` build (how: B0 item 4).
   `--check` prints the pinned and the newest build and the counts that differ, exit code 1 when behind.
   Every run writes `docs/dev/catalog-changes/<build>.md`: items and recipes new, gone, renamed, numbers changed.
2. **More tables:** `Map` and `DungeonEncounter` → `shared/catalog/instances.json`: every dungeon and raid of
   Forever with its bosses (instance ID, name, kind, size where the table says it; encounter ID, name). Matched
   by ID, never by name (upstream's note: a name can arrive secret or translated).
3. **Items** keep their format and gain what the browser needs as further fields (armour or weapon kind, binds
   on pickup or equip). `hub-extra/ItemCatalog.lua` reads fields 1 to 4 today and must keep working.
4. **`seen.json` is merged in:** items the guild saw that the files do not have are added to the item outputs,
   marked seen; sources go to `addon/hub-extra/Data/ItemSources.lua` (instances, bosses, and per item its
   sources with count and last date) and stay in `seen.json` for the bot.
5. Rebuild on the newest build once the raids are open. Report in `STATUS.md`: build, counts, sizes, how many
   raid items are readable.

Tests: fixtures for a hidden item that `seen.json` adds, a source kept across a rebuild, a build with a renamed
item, the size limits, `--check` with a fake build list.

### B3 — Sources from what the archive already has (bot)

1. `bot/guildledger_bot/collection/sources.py`: from the tables `loot` and `raids`, for every award the boss
   whose successful kill is the newest one at most 10 minutes before the award in the same raid night (the
   window is one constant; set it after B0 item 7); otherwise the instance alone. Each client stamps an award on
   arrival (schema 7: ±300 s), so the rule is an estimate: store `exact = 0`.
   Table `item_sources(guild, item_id, instance_id, encounter_id, encounter_name, exact, count, first_ts, last_ts)`.
   For an item with several sources, the one with the most observations is shown first.
2. New upload row types through `companion/guildledger/hubdata.py`: `trainer` (spell, skill, seen) from
   `packSeen.trainer`, and in B4 `drop`. Schema first, bot first.
3. Commands for officers: `/catalog status` (the catalogue's build, items and recipes, sources known, awarded
   items the catalogue does not know, newest raid night counted) and `/catalog export`, which attaches
   `seen.json` (trainer levels, sources, unknown items with what the award row knows: name, quality, link).
   The admin saves it as `shared/catalog/seen.json` and runs the generator. The bot still opens no port.
4. Loot posts and `/loot` name the boss when it is known.

Tests: the time rule (inside and outside the window, two raids the same night, a kill with `ok` false, an award
before the first kill), merge of exact over estimated, export shape, no change when run twice.

### B4 — Exact sources (addon)

`addon/hub-extra/DropSeen.lua`, silent, Forever only:

1. When a hub client opens a loot window inside a dungeon or raid (wrap `LootMaster:OnLootOpened`, or an own
   event frame if members' clients never reach it): the instance, the source (the creature's ID from the loot
   source's GUID if B0 item 5 found it readable; else the newest successful encounter of the running session,
   when it ended at most 10 minutes ago), the time, and the item IDs of uncommon quality or better. Kept in a
   ring of 300 in `packSeen.drops`. One corpse counts once per client.
2. At an award, stamp the entry with instance and encounter if B0 item 6 says extra keys survive; else keep
   them in `packSeen` under the award's ID.
3. The companion uploads them as `drop` rows (`id` built from instance, source, item and the time rounded to
   five minutes; insert-if-absent). In `sources.py` an exact row replaces the estimate for that award.

Only collectors' clients reach the server (decision D). Tests under lupa with a stubbed loot window: a boss, a
trash creature, a chest with no creature, a secret GUID, the same corpse opened twice.

### B5 — The database in the hub

1. **Item card** (one popup built with `UI:StylePopup`): icon, name, slot, kind, item level; where it drops
   ("Hyjal Summit · boss name · seen 3 times, last 12 Dec"); who crafts it (a click opens the recipe in Crafts);
   how many the bank holds; the last five members who won it (loot history). Opened from: an item result in the
   search box (replacing "the bank or nowhere"), Loot > History rows, bank items, the loot table's rows.
   No wishlist, no reserve, no price (item 10).
2. **Loot > Items** (decision C): instance → boss → items, a slot filter and a text filter, the group "Source
   not seen yet" (decision B). A row opens the item card; Shift + click links the item (`hub-extra/Links.lua`).
3. **Crafts:** the opened recipe says where its recipe item drops when a source is known. In the loot table
   (officers), a recipe item carries "nobody in the guild knows this" or "known by N" (decision F), from
   `ProfDirectory`.
4. **Tooltip line** "Amazing: instance · boss" on items with a known source: a setting, on by default, under
   the compat guards; off costs nothing.
5. Tour and `docs/addon/README.md`: one line each for the card and the browser.

Tests: the card's text for an item with two sources, a crafted item, an unknown item; the browser's tree from a
fixture; nothing of the hidden loot features is reachable from the card.

### B6 — Discord

`/item query:` (autocomplete over `items.json`): slot, item level, where the guild saw it drop, who crafts it,
how many the bank holds. `/craft` already has the new numbers (B1). `docs/discord/MEMBERS.md`. `/wish` stays
behind its switch (L4).

### B7 — Keeping it current

`docs/dev/DATABASE.md`, a runbook for the admin, five steps: `/catalog export` → save `seen.json` →
`python tools/build-catalog.py --build latest` → read `catalog-changes/<build>.md` → tests, release the pack,
deploy the bot (it reads `shared/catalog`). When: after every raid night of the first two weeks, after every
game patch, and whenever `/catalog status` lists awarded items the catalogue does not know. `/catalog status`
runs once a day by itself and writes one line to `#gl-ops` when that list is not empty (only when `#gl-ops` is
configured). Ask before adding a scheduled workflow that calls wago.tools from CI.

### B8 — Compare with a loot addon (optional, a developer tool)

`tools/compare-catalog.py --addon-dir <AddOns folder>`: reads the data files of a loot addon installed on the
admin's PC, as far as their format is plain, and prints items they place at a boss for which we have no source,
and sources that disagree with ours. The output goes to the console or a git-ignored file. Nothing of theirs is
committed, shipped or uploaded (rule 2); a difference is settled by a drop the guild sees.

## 7. Known limits (tell the admin, do not hide them)

- The level at which a trainer teaches a recipe is not in the game files. Those recipes say "Trainer" until a
  collector has stood at that trainer once (B1 item 5). One tour of the profession trainers fills most of them.
- In the first week a drop's boss is worked out from times and can be wrong for items from trash. B4 makes it
  exact for raids where the master looter is a collector.
- Members get new sources with a pack release, not the same evening (decision D).
- Items of content that is not open are hidden in the files and unknown until they are opened or seen.
- Dungeon drops are learned only from collectors' own runs until decision D changes.
- Search finds English item names; the client's own language only for items it has already loaded.

## 8. Later (not in this plan)

Wishes and soft reserves on top of the database, and a price by slot, if the officers reverse loot decision 4 or
L1; sharing observations between members in game (decision D); a consumables list per raid with crafters and
bank stock; marking bank items that are materials for recipes the guild can craft.
