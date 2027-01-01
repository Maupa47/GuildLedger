# In-game checks: wishlists

Not finished rounds only; see [README.md](README.md).

## Round WL: wishlists in the game and on the website (2026-12-26)

Needs the next pack version on two characters of the guild (WL-1 to WL-7), then the new bot, website and companion (WL-8 to
WL-12). A second person or a second account plays "the other player".

| # | Do | Expected |
|---|---|---|
| WL-1 | `/amazing`, click **Raids**, then **Wishlists** | Left the items of one open raid by boss, right **My wishlist (0)** |
| WL-2 | Choose each raid in the first list, then one boss in the second | Only raids that are open are there; the items belong to that boss. Point at an item: its tooltip |
| WL-3 | Click **Wish** on three items | They stand on the right, sorted by raid and boss; the button now says **Remove** |
| WL-4 | Click **x** on one | The item is gone from the right. No **Up**, no **Main/Off** and no numbers anywhere (changed 2026-12-31) |
| WL-5 | Wait ten seconds. The other player (online, new pack) opens Wishlists and clicks **Raiders** | Your character with the number of wishes; a click on it shows your list |
| WL-6 | The other player wishes for one of your items; after ten seconds click **2 wishes** beside it | Both names |
| WL-7 | `/reload`, open Wishlists again | Your list is unchanged. BugSack: no new Lua error, no chat line |
| WL-8 | Website: **Loot > Wishlist** after the companion uploaded (after a `/reload`) | The same list as in the game |
| WL-9 | Website: add an item, remove another | The page shows it at once |
| WL-10 | Website, **Admin**: switch on **Send website wishlists into the game**. The officer with the companion waits two minutes, then `/reload` | About a minute later the change from WL-9 is in Raids > Wishlists |
| WL-11 | Website: open an item somebody wishes for | "Wished by" with the names |
| WL-12 | Website, **Admin**: switch off **Everybody sees all wishlists**, look as a member who is no officer, switch it on again | While it is off the member sees only their own lists |
| WL-13 | Raids > Wishlists: go through the three raids; then the same on the website | No white name. Purple for almost all, orange for Undying Leaf, blue for the Corrupted ... Shards and a few class books, green for Tome of Tranquilizing Shot and Onyxia Hide Backpack |

Result: (pending)

## WR: wishlist round (2026-12-31)

A is you, B another player of the guild, both on the new version; B reserves two items first. WR-7 and WR-8 need a time when no officer but
you is online, or skip them.

| # | Do | Expect |
|---|---|---|
| WR-1 | **Raids > Wishlists**, type a part of an item's name that drops in another raid than the one chosen | The item is found; the line above it names the raid and the boss |
| WR-2 | Empty the search, choose **All raids**, then a slot in the list beside the search, for example **Trinkets** | Only trinkets on the left |
| WR-3 | **All slots** again, press **Can wear** | Only what your class can wear or use, on the left. Tell us any item that is wrongly there or missing |
| WR-4 | Press **My class** | Only items somebody of your class wishes for; the numbers count that class only |
| WR-5 | Click **Raiders**, then a player of another class | Both buttons are now for that player's class (the line beside them names it), the second says **Same class** |
| WR-6 | Switch both off. Look at an item B reserved, point at it | "1 reserved" beside it; the tooltip says "Reserved by: B"; pointing at the number shows the names too |
| WR-7 | Log in with a character C of a third account that never had the pack (or whose list is empty), while only a member with the pack is online | After about two minutes C sees the lists under **Raiders** |
| WR-8 | Stay online while somebody changes a list on the website and an officer's companion brings it in | At the latest after about 20 minutes everybody online has it |
| WR-9 | Add wishes until more than 30 | No stop before 60 |
| WR-10 | In a raid the loot master starts an item that is on your list, then one you reserved | The window says **On your wishlist**, then **You reserved this item** |
| WR-11 | Website, **Loot > Wishlists**: the filters on top, for your list and for another raider's | The same as in the game; "reserved" with the names when you point at it |
| WR-12 | BugSack | No new Lua error |

Result: (pending)

## WG: the Loot tab and guests (2026-12-31)

A is in the guild (officer, master looter), G is a character outside the guild with the pack, on this version. WG-7 to WG-9 before 6 January: A needs the developer
addon and `/run AmazingHub.LootPack.TEST = true` (never in a real raid).

| # | Do | Expect |
|---|---|---|
| WG-1 | A: `/amazing` > **Loot** | The last page is **Wishlists**; **Items** is gone |
| WG-2 | A: press **Wish** there, then open **Raids > Wishlists** | The same page with the same list |
| WG-3 | A: type "wishlist" and then an item from a dungeon in the hub's search | The page is found; the item still opens its card |
| WG-4 | G: `/amazing` | **Raids** and **Loot**, both with **Wishlists**; only G's own list, no "Raiders", no numbers of others |
| WG-5 | G: wish for three items of one raid, **Reserve** two of them, then the third | Two say **Reserved**; the third: "2 of 2 reserved in ..." |
| WG-6 | A invites G. Wait half a minute. A: **Wishlists > Raiders** | "G (guest)" with 3 wishes, two reserved; the item's tooltip says "Reserved by: G (guest)" |
| WG-7 | A makes it a raid, waits, starts an item G reserved (reserved before the raid started). G presses a button | As for members: G rolls, "Reserved by G", nobody else's answer counts |
| WG-8 | A: **Award** to G. G looks at the wishlist | The item is still a wish, **Reserve** is free again |
| WG-9 | A: **Hand over**, import a softres.it sheet with G on it | G's row says "reserved in the addon: that counts instead" |
| WG-10 | G in the group: remove a wish; A looks again half a minute later | One less |
| WG-11 | G: `/reload` | The list is still there |
| WG-12 | A: on **My wishlist** choose a raid, then a slot in the two lists above it; then open another raider's list | Only those wishes; the line under them says how many of how many, and how many reserved in that raid. The left side does not change |
| WG-13 | A signed-up character, two days after the last save (or `/run AmazingHub.Org.Mine().ok = GetServerTime() - 3 * 86400`, then wait a minute outside a fight) | The window "Can you still raid on these days?" has a line about your wishlist and **Adjust my wishlist**, which opens it |
| WG-14 | BugSack on both | No new Lua error |

Result: (pending)

## SR: soft reserves (2026-12-29)

Before 6 January 2027 a reserve gives nothing. To try it earlier: A needs the developer addon and types
`/run AmazingHub.LootPack.TEST = true` (off again with `/reload`; never in a real raid). A is the master looter, B and C raiders of the
guild, all on this version. Use an item from an open raid's list that A can link from the bags or that drops; if there is none, do SR-5 to SR-14 in the first raid.

| # | Do | Expect |
|---|---|---|
| SR-1 | B: **Raids > Wishlists**, press **Wish** beside three items of one raid | Three rows on the right, each with **Reserve** |
| SR-2 | B: press **Reserve** on two of them, then on the third | Two say **Reserved**; the third: "2 of 2 reserved in ..." |
| SR-3 | C, half a minute later: **Raiders**, click B | The two items say "reserved" |
| SR-4 | B: `/reload`, look again | Still reserved |
| SR-5 | A, before 6 January and without TEST: Alt + click the reserved item, start it. B presses a button | A normal roll; nothing about reserves |
| SR-6 | A: `/run AmazingHub.LootPack.TEST = true`. B and C reserve the same item (until 6 January any time counts; after it, before the raid started). A starts it | The usual window for everybody, with **Main spec · 60** and **Off spec · 40**; nothing says it is reserved |
| SR-7 | A player who did not reserve it bids | The bid counts and shows, as always |
| SR-8 | B: press **Off spec** | A normal `/roll` from B, 1 to 100; raid chat, from B: "[Reserved] B, C reserved [item]. Only they roll for it now ..." |
| SR-9 | Look at all windows | The time starts again; "Reserved by B, C"; C has a button **Roll**; B "You rolled"; the others "your bid or roll no longer counts" and only **Close** |
| SR-10 | C: press **Roll** | A `/roll`; the list shows both as "reserved" with their number, above the bids |
| SR-11 | A: let the time run out, press **Award** | The higher roll of B and C wins and pays 40, whatever was bid; "[WINNER] name - reserved (number)" |
| SR-12 | The winner: **Raids > Wishlists** | The item is still a wish, **Reserve** is free again. After A's **Undo** it says **Reserved** again |
| SR-13 | A: start a reserved item again; nobody who reserved it presses | The highest bid wins, as always |
| SR-14 | A: **Loot > Rules**, "Soft reserves: Off"; B looks at the wishlist | No **Reserve** button; a reserved item is bid for as any other. Switch it on again |
| SR-15 | BugSack on all; after a collector's upload the website, **Loot > Wishlists** | No new Lua error; the reserved items are marked "reserved" |

Result: (pending)
