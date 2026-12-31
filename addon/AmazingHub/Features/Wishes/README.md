# Wishes

Raids > Wishlists: every character wishes for items of the raids that are open, sees who else wishes for them, and reserves two a raid.

**Files, in load order**: `Wishes.lua` (data, sync), `Reserves.lua` (which wishes are reserved), `WishPanel.lua` (the screen), `WishTips.lua` ("Reserved by", "Wished for by" on item tooltips; admin, 2026-12-31). They load after `Features/Crafts/ItemDB.lua`,
which knows the raids, bosses and drops, and `ItemCard.lua`, whose icon and tooltip helpers the screen uses.

**What can be wished for**: items the database places in an open raid (`Data/ItemSources.lua`, plus what the guild's own raids
saw), without green ones. 30 wishes for each character, in order, each for the main or the off spec.

**Who sees what**: `W.VISIBLE` in `Wishes.lua`, `"guild"` (now) or `"officers"`. The one place to change it in the addon; on
the website it is the switch "Everybody sees all wishlists".

**Saved data** (in `AmazingHubDB`, per guild): `wishBook = { lists, sent }`. The old hub's `wishlists` and `guildWishlists` are
neither read nor changed.

**Messages**: hub sync domain `wish` (`shared/schema.md` 5b). The website's lists come through `Inbox.lua` (section 10);
the companion uploads the lists (section 8, `wish`).

**Rules in force**: a wish that is not reserved is information only. A reserved one goes first when the item drops (admin, 2026-12-29;
`Features/Loot/LootReserves.lua`, `Features/Loot/README.md`). `R.PER_RAID` = 2 a raid instance and character, picked with **Reserve** on My
wishlist, kept until changed or won (`R.Won`). A reserve is stored with the time it was set (`r` beside `w`): only one set before the raid
started counts that night. From 6 January 2027 (`LP.START`); an officers' switch in Loot > Rules hides the button and stops the
effect. Guests have no wishlists; they reserve on softres.it (`Features/Loot/GuestReserves.lua`). In a window under 700 wide the row keeps Reserve and x, not Main/Off and Up.

**Tests**: `addon/tests/test_hub_wishes.py` with `hub_wishes.lua`; what a reserve does: `hub_loot_reserves.lua`. **Checks**: `docs/dev/checks/wishes.md`, rounds WL and SR.
