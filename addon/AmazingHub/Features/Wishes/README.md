# Wishes

Raids > Wishlists: every character wishes for items of the raids that are open, and sees who else wishes for them.

**Files, in load order**: `Wishes.lua` (data, sync), `WishPanel.lua` (the screen). They load after `Features/Crafts/ItemDB.lua`,
which knows the raids, bosses and drops, and `ItemCard.lua`, whose icon and tooltip helpers the screen uses.

**What can be wished for**: items the database places in an open raid (`Data/ItemSources.lua`, plus what the guild's own raids
saw), without green ones. 30 wishes for each character, in order, each for the main or the off spec.

**Who sees what**: `W.VISIBLE` in `Wishes.lua`, `"guild"` (now) or `"officers"`. The one place to change it in the addon; on
the website it is the switch "Everybody sees all wishlists".

**Saved data** (in `AmazingHubDB`, per guild): `wishBook = { lists, sent }`. The old hub's `wishlists` and `guildWishlists` are
neither read nor changed.

**Messages**: hub sync domain `wish` (`shared/schema.md` 5b). The website's lists come through `Inbox.lua` (section 10);
the companion uploads the lists (section 8, `wish`).

**Rules in force**: a wish is information only. No roll, no points and no loot rule reads it (admin, 2026-12-26;
`docs/dev/DECISIONS.md`). Guests have no wishlists.

**Tests**: `addon/tests/test_hub_wishes.py` with `hub_wishes.lua`. **Checks**: `docs/dev/checks/wishes.md`, round WL.
