# Wishes

Raids > Wishlists and Loot > Wishlists (the same page twice; admin, 2026-12-31): every character wishes for items of the raids that are open, sees who else wishes for them, and reserves two a raid.

**Files, in load order**: `Wishes.lua` (data, sync), `Reserves.lua` (which wishes are reserved), `WearRules.lua` (who can wear what, the slot filter), `GuestWishes.lua` (guests' lists), `WishPanel.lua` (the screen), `WishTips.lua` ("Reserved by", "Wished for by" on item tooltips; admin, 2026-12-31). They load after `Features/Crafts/ItemDB.lua`,
which knows the raids, bosses and drops, and `ItemCard.lua`, whose icon and tooltip helpers the screen uses.

**What can be wished for**: items the database places in an open raid (`Data/ItemSources.lua`, plus what the guild's own raids
saw), without green ones. 60 wishes for each character (30 until 0.16.0). No order and no main or off spec since 2026-12-31: the lists show the
reserved ones first, then by raid and boss.

**Finding items**: the search looks in all raids. Raid, boss, slot, **Can wear** and **My class** are for the items on the left; the last two go by the character being looked at:
my own, or the raider whose list is open. A list on the right has its own two filters, raid and slot (admin, 2027-01-01). The class rules come from public guides; what is unknown is shown. `web/amazing_web/wear.py` has the
same rules, a test compares the two.

**The roll and bid window** says "On your wishlist" or "You reserved this item" (`R.Mark`, `LootMaster:ShowRollPopup`).

**Who sees what**: `W.VISIBLE` in `Wishes.lua`, `"guild"` (now) or `"officers"`. The one place to change it in the addon; on
the website it is the switch "Everybody sees all wishlists".

**Saved data** (in `AmazingHubDB`, per guild): `wishBook = { lists, sent }`. The old hub's `wishlists` and `guildWishlists` are
neither read nor changed.

**Messages**: hub sync domain `wish` (`shared/schema.md` 5b). Every client asks after the login and then every 10 to 20 minutes whether it
misses a list. An officer answers first, else a member; a list a member passed on (`m`) counts less than the player's or an officer's word
and can never take away what a player reserved on their own client. The website's lists come through `Inbox.lua` (section 10);
the companion uploads the lists (section 8, `wish`).

**Rules in force**: a wish that is not reserved is information only. A reserved one goes first when the item drops (admin, 2026-12-29;
`Features/Loot/LootReserves.lua`, `Features/Loot/README.md`). `R.PER_RAID` = 2 a raid instance and character, picked with **Reserve** on My
wishlist, kept until changed or won (`R.Won`). A reserve is stored with the time it was set (`r` beside `w`): only one set before the raid
started counts that night. From 6 January 2027 (`LP.START`); an officers' switch in Loot > Rules hides the button and stops the
effect.

**Guests** (admin, 2026-12-31; `GuestWishes.lua`): a guest with the pack has both pages, with nothing but their own list. It lies with the
guest's data (`packGuest.wishBook`), goes to the group they are in (`AmzHubGuest`, `a = "w"`, `shared/schema.md` 5b) and is kept by the members'
hubs there as `wishBook.guests`: 14 days, not passed on, not uploaded. Members see it under Raiders as "Name (guest)"; the two reserves count like a
member's and go before the same guest's softres.it entry. Guests without the pack reserve on softres.it
(`Features/Loot/GuestReserves.lua`). The website has none for guests: it does not know a guest's character. Who joins the guild takes the
list along (`W.GuestStart`).

**Tests**: `addon/tests/test_hub_wishes.py` with `hub_wishes.lua`, the screen in `hub_wishpanel.lua`, guests and the Loot tab in `hub_guest_wishes.lua`; what a reserve does: `hub_loot_reserves.lua`. **Checks**: `docs/dev/checks/wishes.md`, rounds WL, WR, WG and SR.
