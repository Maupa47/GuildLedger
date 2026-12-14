# Journal

The guild's journal (a sub-tab of the Guild tab): this week for the guild, the first clear of each dungeon, and your
own dungeon log.

**Files, in load order**: the original hub's `Journal.lua`, `DungeonLog.lua`, `JournalPanel.lua`.

**Saved data** (in `AmazingHubDB`, per guild unless said): `journal`, `profile`.

**Messages**: hub sync domain `journal`.

**Checks**: `SMOKE_TEST.md` step 6. No test of ours yet; the original hub's `journal*.lua` checks run in `test_hub.py`.

`Data/ForeverDungeons.lua` loads just before `DungeonLog.lua`.
