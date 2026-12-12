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
5. **Release** the pack (docs/addon/CURSEFORGE.md) and deploy the bot (docs/collection/ADMIN.md). Members get new drop
   sources with the pack; Discord with the deploy.

`python tools/build-catalog.py --build latest --check` only says whether something would change.
