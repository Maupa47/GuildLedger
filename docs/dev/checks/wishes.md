# In-game checks: wishlists

Not finished rounds only; see [README.md](README.md).

## Round WL: wishlists in the game and on the website (2026-12-26)

Needs the next pack version on two characters of the guild (WL-1 to WL-7), then the new bot, website and companion (WL-8 to
WL-12). A second person or a second account plays "the other player".

| # | Do | Expected |
|---|---|---|
| WL-1 | `/amazing`, click **Raids**, then **Wishlists** | Left the items of one open raid by boss, right **My wishlist (0)** |
| WL-2 | Choose each raid in the first list, then one boss in the second | Only raids that are open are there; the items belong to that boss. Point at an item: its tooltip |
| WL-3 | Click **Wish** on three items | They stand on the right as 1, 2, 3; the button now says **Remove** |
| WL-4 | Click **Up** on the third, **Main** on another, then **x** on one | The order changes, Main turns to **Off**, the item is gone |
| WL-5 | Wait ten seconds. The other player (online, new pack) opens Wishlists and clicks **Raiders** | Your character with the number of wishes; a click on it shows your list |
| WL-6 | The other player wishes for one of your items; after ten seconds click **2 wishes** beside it | Both names |
| WL-7 | `/reload`, open Wishlists again | Your list is unchanged. BugSack: no new Lua error, no chat line |
| WL-8 | Website: **Loot > Wishlist** after the companion uploaded (after a `/reload`) | The same list as in the game |
| WL-9 | Website: add an item, change its spec, remove another | The page shows it at once |
| WL-10 | Website, **Admin**: switch on **Send website wishlists into the game**. The officer with the companion waits two minutes, then `/reload` | About a minute later the change from WL-9 is in Raids > Wishlists |
| WL-11 | Website: open an item somebody wishes for | "Wished by" with the names |
| WL-12 | Website, **Admin**: switch off **Everybody sees all wishlists**, look as a member who is no officer, switch it on again | While it is off the member sees only their own lists |
| WL-13 | Raids > Wishlists: go through the three raids; then the same on the website | No white name. Purple for almost all, orange for Undying Leaf, blue for the Corrupted ... Shards and a few class books, green for Tome of Tranquilizing Shot and Onyxia Hide Backpack |

Result: (pending)
