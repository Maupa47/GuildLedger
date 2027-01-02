# Loot

The Loot tab: one loot system for the whole guild (LootPack), the rules in plain words, each player's points (one
balance for all their characters, LootAlts), wishlists and the history of what dropped. The loot master's roll window
and the loot council vote run in a raid.

**Files, in load order**: the original hub's `WishlistSystem.lua`, `SoftResSystem.lua`, `LootTracker.lua`,
`LootRule.lua`, `LootMaster.lua`, `LootCouncil.lua`, `Points.lua`, `LootEquity.lua`, `LootWindow.lua`,
`PointsPanel.lua`, `UI/LootCouncil.lua`; ours `WishImport.lua`, `LootPack.lua`, `LootScreens.lua`, `LootBids.lua`, `LootLead.lua`, `LootAlts.lua`, `PointsSync.lua`, `PracticeRoll.lua` (the tutorial's pretend roll:
`LootMaster` calls `ask.practice` instead of sending an answer, `Features/Tour/`), `RaidDrops.lua`, `LootReserves.lua`, `GuestReserves.lua`, `HandOver.lua`, `LootDesk.lua`.

**Joined to the rest** (cleanup C4b, wraps nothing): the hub's loot functions (`Core.lua`, `LootRule.lua`,
`LootMaster.lua`, `Points.lua`, `SoftResSystem.lua`, `WishlistSystem.lua`, `CoreManager.lua`, `LootWindow.lua`,
`PointsPanel.lua`, `Commands.lua`) call the steps by name, in the old order: `LootPack` (`SystemsHere`, `Registering`,
`Floor`, `Refusal`, `RefuseAward`, `GuildPointsDB`, `Cfg`, `Officer`, `NotHere`, `Command`, `ApplyDefaults`), then
`LootScreens` (`RuleTab`, `LootTable`, `RollFrame`, `Blocked`, `RaidEndOn`), `LootAlts` (`OwnerKey`, `Entry`,
`Earning`, `Applying`, `PayingOnce`, `PayingTonight`, `Rows`, `Synced`), and Roster's `Names` and Crafts' `ItemCard`
where they add to a loot screen. Since 2026-12-15: `LootMaster` asks `LootPack.Pick`/`Missing` for the disenchanter and
bank character and keeps the rolls (`HeardRollsFor`, `OwnRollsFor`) on the history entry; `LootWindow`'s history row
calls `LootScreens.ShowRolls`. Since 2026-12-16: `Points:OnSync` hands the action `rows` to `PointsSync.OnRows`; `PointsSync` joins
the raid organisation's digest (`Org.DigestParts`, `Org.DigestChecks`, `Org.Answerers.pts`); `LootAlts.Separate` sends the alt's row with
`PointsSync.SendRows`. Tests: `hub_loot_hooks.lua` (on the whole hub).

**Saved data** (in `AmazingHubDB`, per guild unless said): `lootHistory`, `lootMaster`, `points`, `lootPrios`,
`guildWishlists`, `wishlists`, `softRes` (with `softRes.distributed`), `raidDrops`, `guestReserves`, `handOver`. Settings: `packLoot`, `lootRuleAt`,
`rollDuration`.

**Messages**: hub sync domains `points`, `guildcfg` (the rule); comm types `LP`, `WL`. The eleven hidden loot models
stay in the code (decision 5 of 2026-12-01).

**Rules in force** (moved from `docs/dev/archive/LOOT_AUDIT.md` in cleanup C5):

- One rule for everyone: every client's system is "dkp" (a fixed price per item); `LootRule:For` answers the pack's rule
  for the guild and for every raid team, `LootRule:Night` answers nil; wishlists and priority lists never narrow a roll
  (`wishlistOnlyMode` false). Every charge and award goes to the guild's points pool.
- Prices travel only inside the answers' labels ("MS · 60", the least bid where bids decide): at most 24 bytes (`LP.LABEL_MAX`), no `|` or `;`.
- No cost to enter a roll: `entryCost` and `gpRefIlvl` are held at 0, `Points:ChargeEntry` answers `{}`,
  `Points:PriceOf` the fixed price.
- The numbers officers change (`packOsPct`, `packFloor`, `packFloorOut`, `packAtt`, `packItems`, and since 2026-12-15
  the disenchanters and bank characters `packDE`, `packBank`: the first one in the raid gets the item; no disenchanter
  in the raid gives nothing, the bank falls back to the first of its list) live in the guild
  pool's config (`points.config`) and travel with the points snapshot. An officer on an older pack replaces the whole
  config with their own snapshot and drops them, so they are always read with a fallback to `LP.DEFAULTS` (`LP.Get`).
- The guild's points are merged, never replaced (`Points:MergeStandings`; admin, 2026-12-16): per player the row with more
  earned and spent wins (with a fixed price both only grow: an undo adds to earned, a decay to spent; code that ever
  lowers one breaks this rule); only a press on Sync decides ties. A changed setting travels without points. Officers compare
  their lists in the `org` digest (`pts`) and send each other what is missing (`PointsSync.lua`, action `rows`,
  `shared/schema.md` 5b). EPGP and named cores (both hidden) are still replaced whole. Not caught up: the list of movements, the loot history.
- An item nobody asked for has no automatic destination (`LootRule:ExceptionFor` answers nil): the master looter decides
  with a click.

- Every answer and roll of an awarded item is kept with its loot history entry (`rolls`, admin 2026-12-15): the
  master looter's own sorted rows, every raider's hub what it heard in the `ROLL` echoes; no new message. Loot >
  History shows them on a click (`LootScreens.ShowRolls`); so does a name under "Won by" on an item's card
  (`ItemCard.ShowDrops` asks `LootScreens.DropsOf`, `DropLine`; 2026-12-20).
- Bids (admin, 2026-12-28; `LootBids.lua`, `LP.Bids`): `LP.Rule` makes both answers bids with their own least one (`min`, 60 and 40), order
  answer, bid, roll, points, and the winner pays the bid. Open, a bid stands; the same bid as the best one counts too, and at the end `LB.DrawTies` draws
  a roll for everybody who shares a bid (admin, 2027-01-02); `LP.MaxBid` = balance minus the floor. An officers'
  setting (`packBids`) switches them off for the highest roll at `itemCost`. They start by themselves at `LP.START` (6 January 2027; admin, 2026-12-29):
  `LP.Bids()` = switched on and started. Before it `LP.Price()` is `itemCost` (30), after it `bidMin` (60); `itemCost` is never raised, because
  0.15.0 charges it (`LP.Upgrade` puts it back on a PC that ran the test version). `LP.TEST` with the developer addon tries them early.
- Soft reserves (admin, 2026-12-29; `LootReserves.lua`, loaded after `Features/Wishes/Reserves.lua`): everybody sees the usual window. The first
  press of somebody who reserved the item is a `/roll 1-100`; the master looter's addon then starts the time again (`JOIN`), takes only
  rolls of those who reserved it, and the highest wins for `LP.OsPrice()`, main and off spec alike (`softRes` first in `LP.Rule().order`).
  Who counts is settled at the announce (`LV.Names`: set before `LV.Lock()`, in the raid, not won since). The old `SoftResSystem.lua` stays off.
- Guests' reserves (admin, 2026-12-31; `GuestReserves.lua`): the master looter pastes a softres.it export ("Gargul" string or CSV,
  `SoftRes.Read`); it counts for players outside the guild only, not for a guest who reserved in the addon (`R.GuestHas`, state "own"), through `LV.Names`, two a raid (`R.Cap`), until 12 hours after the raid's
  start (without one: 48 hours). It stays on that PC. Names: without capitals, the surname may be missing when only one in the raid fits;
  `GR.Assign` for the rest. The raid's chat tells those guests to `/roll`, by the click on Open Roll. Gargul's code is not ours to use.
- Still to hand over (admin, 2026-12-31; `HandOver.lua`): `LootMaster.pendingTrades` is the saved `db.handOver` (24 hours); the time left
  is the item's tooltip line (`Compat.TradeTimeLeft`; not measured on Forever, else "given ... ago"). `LootDesk.lua` is the window of both
  (`/amazing softres`).
- A raid loot leader (admin, 2026-12-28 and 2026-12-31; `LootLead.lua`): `LootLead.Keeper()` = an officer, whoever has the rank just below the
  officers, the lead of a published raid around its time, or a member an officer named for a time. It opens
  the loot table, the charge, the undo, the bosses and the raid's end; every other gate stays `IsOfficer`. `LootLead.Admit` checks what
  others send; `Tell`/`TellAgain` keep the entries until an officer's hub has them. `Awarded` tells the officers who were not there what was
  handed out (`lootaward`). Bosses and the raid's end: `Place` orders the loot leaders in the raid, the next one pays after 30 seconds if nobody did.
- Rolls and bids are in chat at once, by the player's click: `LootBids.RollClick` makes the game's `/roll`, `bidClick` says the bid.
  The popup's `ANS` is only sent for a roll the master looter did not read.
- With "the highest roll", the winner (admin, 2026-12-20, replaces Loot 2): the answer (main spec first), then the roll, then the points
  (`LP.Rule` sets `rule.order`). The points also decide who may ask at all (`LP.Floor`, `LP.Refusal`). The loot master's
  client decides: one on 0.11.0 still orders by points.
- Who is in the guild for the floor (`LP.InGuild`): the roster key first; on Forever, with the surname on one side only,
  the first name (a roller can be read without the surname). A stranger sharing a member's first name gets the
  member's floor.
- The raider's roll popup lists everybody's answers live (`LootMaster:HeardRollsList`, `RefreshLiveRolls`; drawn by
  `LootScreens.AddLiveRolls`, `FillLiveRolls`, `LiveLines`; admin, 2026-12-20). It stays open after the player's own
  answer (`LootMaster:Answered` turns the buttons off) and when the time runs out with answers listed, until the award
  of its item (the `AWARD` message), the master looter's Cancel (`OVER`), the next item or the X. **Pass closes it**; the
  rolls heard afterwards still go into the history (admin, 2026-12-28). Every answer is listed, above 20 in two columns.
  Only a popup with the rule's buttons has the list: a loot master from before, by `/roll`, sends no echoes.
- A typed `/roll` that counts is echoed like a button's roll (`ProcessSystemRoll`; `ROLL`), so raiders on 0.15.0 see it too.
- The rolls the master looter's addon drew itself (raiders on an older pack) go into raid chat as "[Rolls] ..." (`RollLines`, as many lines as needed): at once after End now;
  after the timer they wait for the Award click (`SayRolls`, `activeLoot.unsaidRolls`), since Forever lets no line into
  the raid's chat without one (admin, 2026-12-28).
- Everything green or better that drops in a raid is kept on this PC only (`RaidDrops.lua`, `db.raidDrops`, a ring of 1,500;
  admin, 2026-12-15): from the loot window (`DropSeen.lua` calls `RaidDrops.FromWindow`) and the game's loot lines
  (`CHAT_MSG_LOOT`), one row per item. Shown in Loot > History > All drops and on Raid night's Loot page.

- "Call /roll" in the loot table (`LootMaster:CallForRolls`; admin, 2026-12-26) only says the item and "/roll" to the raid
  (raid warning from the leader or an assistant, else raid chat): it opens no roll. `/roll`s count only while a roll is open.
- Shift + left click on an item in the roll popup and the loot table links it (`HandleModifiedItemClick`).

**Checks**: Open: round TB in `docs/dev/checks/raids.md`. Passed (2026-12-24): `docs/dev/archive/checks-done-2026.md` (ND; L1, L2, L3, L5, PS, LR; the raid evening L6). Open: L5-8 and RE-20 in Discord (`docs/dev/OPEN.md` section 3).
`SMOKE_TEST.md` steps 13 and 14. Tests: `addon/tests/test_hub_loot.py` (with `hub_loot_live.lua`), `test_hub_loot_desk.py`, `test_hub_points_sync.py`.
