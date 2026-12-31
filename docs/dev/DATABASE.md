# Updating the item and recipe database

When: after every raid night of the first two weeks, after every game patch, and when `/catalog status` (or the daily
line in `#gl-ops`) lists items the database does not know.

Before step 1, after a raid: one collector types `/reload` in game with the companion running. That uploads what
was seen.

1. **Discord:** type `/catalog export` (officers). Download the file the bot answers with.
2. **PowerShell**, with the path of that file (`$HOME\Downloads\seen.json` if it was saved there):

   ```powershell
   cd $HOME\Documents\GuildLedger
   python tools/build-catalog.py --build latest --seen $HOME\Downloads\seen.json
   ```

   Only a game patch and no new export: leave out `--seen` and the file. What earlier exports held is kept.
3. **Read** the newest file in `docs/dev/catalog-changes/`: new, gone and renamed items. Many gone at once means the
   download went wrong: do not release it.
4. **Test** (step 2 already wrote the hub's data files in `addon/AmazingHub/Data/`):

   ```powershell
   git add addon shared
   python tools/compat-scan.py --self
   python -m pytest -q addon/tests
   python -m pytest -q companion/tests
   python -m pytest -q bot/tests
   python -m pytest -q tools/tests
   ```

   Expected: every run ends with "passed" and no "failed".
   After a game patch also `python tools/build-raid-buffs.py`: flasks, elixirs, food and buffs for the raid lead window.
5. **Release** the pack (docs/addon/CURSEFORGE.md) and deploy the bot (docs/collection/ADMIN.md). Members get new drop
   sources with the pack; Discord with the deploy.

## Raid items: what the game files hide (measured 2026-12-26, build 1.60.1.71619)

After the raids opened, the files name Hyjal Summit and The Barrow Deeps with their bosses, but not the items: `Item` has
a row for each (slot, kind), `ItemSparse` (name, quality, item level) has none. Their names come from

1. `seen.json`: what our raids saw (`/catalog export`), with the quality;
2. else `shared/catalog/listed.json`: public loot lists, entered by hand (admin, 2026-12-26). Such an item has no
   item level in the database and counts as epic, like every raid item our raids saw; another quality: write `"quality": 3`
   beside it. Tokens, recipes and quest items take the quality of the game files.

A new raid: add its bosses and items to `listed.json` (instance and encounter IDs from `instances.json`, 0 = trash, `by` =
which lists name it), then run the generator; a test checks every ID. The addon, the website and `/item` say "listed" until
the guild has seen the drop.

`python tools/build-catalog.py --check` only says whether there is a newer build. The workflow
`.github/workflows/catalog-check.yml` asks that once a day and opens an issue on GitHub for a new one.
