---
name: update-catalog
description: Update the item and recipe database (shared/catalog and the hub's generated Data/*.lua) after raid nights, a game patch, or when /catalog status lists unknown items. Use when the admin mentions the catalog, the item database, seen.json, /catalog export or build-catalog.
---

# Update the item and recipe database

Source (it wins): `docs/dev/DATABASE.md`. The generated files (`shared/catalog/*.json`, `addon/AmazingHub/Data/*.lua`)
are never edited by hand and never read whole (some are blocked for Claude); `tools/build-catalog.py` writes them.

## Steps (the admin runs the game and Discord parts; Claude may run the commands)

1. After a raid: one collector types `/reload` in game with the companion running (uploads what was seen).
2. Discord: `/catalog export` (officers); save the file the bot answers with (for example `$HOME\Downloads\seen.json`).
3. PowerShell in the repository:
   `python tools/build-catalog.py --build latest --seen $HOME\Downloads\seen.json`
   (a game patch without a new export: leave out `--seen`; earlier exports are kept).
   `--check` instead only says whether something would change.
4. Read the newest file in `docs/dev/catalog-changes/` (it is small: new, gone and renamed items). Many items gone at
   once means the download went wrong: stop, do not release.
5. Test: `git add addon shared`, `python tools/compat-scan.py --self`, then
   `python -m pytest -q addon/tests companion/tests bot/tests tools/tests`. Every run ends "passed".
6. Commit on a branch, pull request. Members get the new data with the next pack (skill `release-pack`),
   Discord with the next bot deploy (`.\tools\deploy.ps1`).

Tell the admin in plain words: how many items are new, gone, renamed (from the change file), and whether a release is
needed now.
