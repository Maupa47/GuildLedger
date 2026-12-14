# Loot audit: one system for the guild (phase L0)

2026-12-01. Source: `addon/AmazingHub` at commit `535a4f9` (pack 0.8.0), the rebranded GuildOS **1.40.0** that
`tools/rebrand-hub.py` generates. Every `file:line` below is in `addon/AmazingHub/` unless it names another
folder. Outside the patched hunks (section 6) the files match `vendor-ref/GuildOS-140` with the names changed.
Lines in `Core/Core.lua` sit a few lines lower than upstream's because of the patches. This audit answers L0
items 1 to 6 of `docs/dev/archive/loot-instructions.md` and checks its section 3.

Legend for "how to reach":
- **M**: a method on a global table, looked up at call time (`AmazingHub:X()`, `LootMaster:X()`,
  `AmazingHub.LootRule:X()`). Wrapping it from `hub-extra/LootPack.lua` works.
- **R**: a whole builder that is such a method. It can be replaced from our own file.
- **W**: the built frame keeps the widget in a field (`f.heads`, `tab.key`, ...). It can be hidden after it is built.
- **P**: a rebrand patch is needed, because the thing is a `local` table or a closure.

## 0. Key findings

1. **The loot settings never leave the client on Forever** (item 2). `CoreManager:SetLootConfigKey` writes
   locally and nothing publishes it. The guild's loot system and rule do not travel either (retail-only
   guards). **A core's own loot system and rule do travel**, as the `core.roster` action `loot`, with no
   retail guard. This is a nuance that section 3 item 1 does not mention.
2. **Every core has its own points pool by default.** This is not an option. `CoreManager:GetPointsDB`
   (`Features/Raids/CoreManager.lua:857-891`) creates `core.points` the first time a core's pool is read. The raid's
   active core is detected from the roster (`CoreManager:GetActiveName` → `RaidTracker:GetCurrentGroup`,
   `:491-496`). Once the organisation work creates raid teams, charges and awards split per team unless L1
   forces the guild pool. Cores also override the loot settings (`lmField`, `:609-620`).
3. **Substitution point** (item 4): wrap `AmazingHub.LootRule.For` (every scope → the pack rule) and
   `AmazingHub.LootRule.Night` (→ nil). `LootRule:Active` calls both as `self:` methods, and
   `AmazingHub:GetLootSystem` calls `LR:Night()`. Add `AmazingHub.BaseLootSystem` → `"dkp"`.
   `LootSystemsHere` is optional. All of these are called as methods, so wraps from our own file take effect.
   **The rule alone is not enough.** In a non-"whole" rule (`LootRule:PlaysWhole`, `Features/Loot/LootRule.lua:853`
   is false for dkp), `LootMaster:AnnounceItem` still checks the officers' priority lists and the wishlists. A
   tie on a saved wishlist starts a *restricted* roll that only the tied players may join
   (`Features/Loot/LootMaster.lua:1017-1083`). L1 must also neutralise `LootMaster.ResolvePrioList`,
   `ResolveWishlistCouncil` and `PrioListFor`, plus `wishlistOnlyMode` (all **M**).
4. **The floor comparison** is `fails = (c.dkp or 0) < f.min` (`Features/Loot/LootRule.lua:1416`). "Floor −30 = at
   −30 or below no more items" therefore needs `min = floor + 1` (−29). This works because every balance is a
   whole number: every delta is floored or rounded where it is made.
5. **The popup** (item 5) shows the balance ("Points: N.") only when the *raider's own* rule spends points
   (`Features/Loot/LootMaster.lua:4009`, `:3004-3013`). Today a raider on the default `rolls` sees no balance. After
   L1 every raider sees it. **It never shows a price.** The labels of the answer buttons travel on the wire,
   though (`LootRule:Encode`, `:1083-1104`, up to 24 bytes, no `|` or `;`). A pack rule whose responses are
   labelled "MS · 30" / "OS · 15" puts the price on every raider's popup, older packs included, with no
   change to the popup.
6. **Section 3 item 3 is confirmed.** Off spec pays full price today (`defaultResponses`, `:79-84`, both
   `cost = 1`).
7. **Exceptions edited in the hub would be lost under L1.** `LootRule:AddException` saves a *custom guild
   rule* (`settings.lootRule`, `:2011-2036`). That rule is not shared on Forever, and the L1 wrap ignores
   it. The pack needs its own shared storage for special items (see section 3).
8. **Two rules for charging that the pack must close.** (a) The charge on an award happens only when the
   master looter is an officer (`Features/Loot/LootMaster.lua:2331-2332`). (b) `Points:ChargeEntry` charges
   *everyone who asked* whenever the pool's `entryCost` > 0 (`:2335-2343`, `Features/Loot/Points.lua:822-857`).
   This is independent of the rule. A saved `entryCost`, or `gpRefIlvl` > 0, which changes the price by slot
   (`Points:PriceOf`, `:791-805`), must be forced to 0 by the pack.

## 1. Every control, with a verdict

Verdicts follow decisions 1-5 of the instructions and the L2/L3 tables. "keep" means unchanged. "change"
means kept with a new text or behaviour.

### 1.1 Loot window frame (`Features/Loot/LootWindow.lua`)

| Control | Built by | Verdict | How to reach |
|---|---|---|---|
| Sub-tab "Rule" | `CreateLootWindow` `:1244`, `SUBS` `:1251-1256` | change: "Rules" | **P** (`SUBS` is local) or **W**: tabs are children of `subBar` with `tab.key` (`:1314`); the label is set inside `UI:CreateTab` |
| Sub-tab "Accounts" (absent without Points) | same | change: "Points" | same |
| Sub-tab "Lists" (absent without Wishlist and SoftRes) | same | hide | same. Also wrap `container.SelectSub` (`:1323`) so that "lists" falls back to "rule" |
| Sub-tab "History" | same | keep | — |

`AmazingHub:CreateLootWindow` is itself **R**: `Features.lua:36` calls it as a method. A wrapper can call the
original and then walk the frame. A one-line patch of `SUBS` is cleaner.

### 1.2 Loot > Rule (`AmazingHub:RefreshLootRuleTab`, `Features/Loot/LootWindow.lua:698-813`)

This tab is **R** as a whole: it is called as a method at `:706` and `:1271`. Its helpers `drawModels`,
`settingsLabels` and `drawLootSettings` are locals, so they cannot be wrapped one by one. L3 rebuilds this
tab anyway. **Recommended:** replace `AmazingHub.RefreshLootRuleTab` from `LootPack.lua` with the pack's own
builder: the rules card, plus the settings for officers.

| Control (label) | Built at | Verdict |
|---|---|---|
| "RULE OF" + core dropdown | `:712-721` | hide (one rule, one pool) |
| "%s follow the guild." | `:720-731` | hide |
| "1 · MODEL" + model chips (12 systems) | `:739`, `drawModels` `:563-604` | hide |
| "Model: %s" (members), site text | `:740-747` | change → rules card |
| "External" text | `:748-749` | hide (never in force after L1) |
| "Loot Council" button | `:757-766` | n/a on Forever (`TradeCouncil` returns on non-retail, `Modules/TradeCouncil.lua:23`) |
| "2 · SETTINGS OF THE MODEL" | `:769-780` | change → "settings" of L3 |
| Roll duration (sec) | `drawLootSettings` `:669` | keep ("time to answer") |
| Min attendance % for MS | `:670` | keep (L3), but see section 2 |
| Auto-announce loot when ML opens loot window | `:671` | hide. It only decides whether the loot table opens (`OnLootOpened` `Features/Loot/LootMaster.lua:708`). The pack should treat it as on |
| Wishlist Auto-Council | `:673` | hide, and ignore the saved value (section 2) |
| Attendance tiebreaker / Penalize Players Who Received Items This Lockout | `:674-675` | hide. They do nothing in dkp: `FromLegacy` returns at `Features/Loot/LootRule.lua:1153`, before it reads them at `:1225-1227` |
| Min bid / Bid duration | `:677-680` | hide (shown only for bid models anyway) |
| Loot threshold | `:681-692` | keep |
| Disenchanter / Bank character | `:693-694` | keep |
| Rule editor `AmazingHub:BuildLootRuleEditor` (**M**, `:142`, called `:778`): "How raiders answer" with the answer rows, Up, Down, Remove and Add answer | `:191-268` | hide |
| — "Time to answer" (writes a custom rule) | `:271-276` | hide (duplicates roll duration) |
| — Bids, minimum bid, bid step, "The winner pays" | `:279-300` | hide |
| — "Counter … starts over", "Queue …" | `:303-312`, `:376-388` | n/a (dkp has none) |
| — "Who decides" + council fields | `:318-372` | hide |
| — "Exceptions" list, Add exception, Another order | `:392-512` | change: keep the capability but store it as the pack's own (section 3) |
| — "Back to the loot system's rule" | `:515-528` | hide |
| "This model spends points…" + Open Accounts | `:781-790` | change ("Points") |
| "HOW PLAYERS WILL READ IT" (`LR:Describe`) | `:793-809` | change → rules card (L3) |

### 1.3 Loot > Accounts, the points screen (`AmazingHub:BuildLootAccounts`, `Features/Loot/PointsPanel.lua:72-587`)

The builder is **R** (called as a method at `Features/Loot/LootWindow.lua:1276`). The field list `NUMBER_FIELDS`
(`:51-70`) and the settings page `drawSettings` (`:445-565`) are file locals and closures. Hiding single rows
needs a **P**: one filter hook in the `NUMBER_FIELDS` loop (`:486`), the Mode block (`:474-485`) and
Apply Decay. The alternative is replacing the whole builder. Two existing patches (TableSort, section 6) live
inside it.

| Control | Built at | Verdict |
|---|---|---|
| "CORE" dropdown | `:96-99` | hide (L1 item 8) |
| "ACCOUNT" dropdown | `:101-105` | nothing to do: hidden while the rule keeps no own accounts (`:316-319`) |
| Summary line | `:106-110` | keep |
| Who / Reason / Times (Points) / note / **Award** / **Charge** | `:117-169` | keep |
| **Award Raid** (pays `bossAward`) | `:173-180` | keep |
| **Apply Decay** | `:181-187` | hide |
| Sync (snapshot) | `:188-192` | keep |
| Account settings / Back to the standings | `:194`, `:567-573` | keep |
| Standings (#, name, current, earned, spent) | `STAND_COLS` `:41-47` | keep |
| MOVEMENTS | `:233` | keep |
| Settings: Mode (DKP / Loot Council / EPGP) | `:474-485` | hide |
| Points per boss, per raid, on time, late, stayed until the end, left early | `NUMBER_FIELDS` `:52-57` | keep |
| Weekly decay (%) | `:58` | hide |
| GP of a chest piece, Reference item level, Base GP, Minimum EP (EPGP only) | `:59-62` | hide. `gpRefIlvl` must also be held at 0 (finding 8) |
| Starting points, Points cap, Cost per item | `:63-67` | keep |
| Cost to enter a roll, Back to whoever loses (%) | `:68-69` | hide, and hold at 0 (finding 8) |
| Decay rounding | `:508-513` | hide |
| Pay the raid-end awards; Auto-award on boss kill | `:524-525` | keep |
| OTHER REASONS TO EARN POINTS (list, Remove, Reason, Points, Per week, Add reason) | `:528-563` | keep (add "Standby", decision D) |
| (new) Off-spec price in %, debt floor | — | add (L1 item 4, L3) |

### 1.4 Loot > Lists (`buildLists`, `Features/Loot/LootWindow.lua:819-1000`, local)

The verdict for the whole sub-tab is **hide** (see 1.1). It contains: Wishlists `:825`, Soft Reserves `:827`,
the officers' wishlist panel with "My Wishlist" and Manage prios (`Features/Roster/RosterFrame.lua:2307-2320`), Import from
softres.it `:847`, and Clear `:849`.

### 1.5 Loot > History (`buildHistory`, `Features/Loot/LootWindow.lua:1170-1240`)

History `:1176`, Equity `:1178`, Export `:1180` and the master looter's status line `:1184` are all
**keep**. Offer `:1108-1119` is retail-only.

### 1.6 Settings, the loot parts

| Control | Built at | Verdict | How |
|---|---|---|---|
| Modules: Loot tab | `UI/Features.lua:33-37`; text `hub-extra/PackTweaks.lua:28` | change: on by default, new text | own file |
| Modules: DKP (opens Loot > Accounts) | `Features.lua:41-44` | keep | — |
| Modules: Wishlist (opens Loot > Lists) | `Features.lua:46-49` | hide | `def.condition = never` (PackTweaks pattern). **But** `UI:OpenWindow` does not read `condition` for an `opens` feature (`UI/Window.lua:739-757`), so the command needs its own guard |
| Modules: Loot Master ("Master Loot with wishlist auto-council") | `Features.lua:151`; toggle `UI/SettingsPanel.lua:664-666` | change: on, new text | own file (`def.desc`) |
| Modules: Loot Tracker | `Features.lua:150` | keep | — |
| Profile: Guild info on item tooltips ("…who wishes for it and who reserved it") | `SettingsPanel.lua:476-490` | keep; change the description | Form wrap as `hub-extra/SettingsPlus.lua:81-91` does |
| Diagnostics: Test Roll Popup | `SettingsPanel.lua:968-972` | keep | — |
| Diagnostics: Test Wishlist Council | `:974-986` | hide | Form wrap (`Form.Action`) |
| Diagnostics: Test Roll Tracker (sample rows carry prio and wishlist) | `:987-1001` | keep | — |
| Diagnostics: Test Loot Frame | `:1002-1010` | keep | — |

### 1.7 Loot table = roll window (one frame: `LootMaster:BuildLootTable` `Features/Loot/LootMaster.lua:3212`, `RefreshRollFrame` `:3522`; both **M**)

| Control | Built at | Verdict | How |
|---|---|---|---|
| Title "Loot table" + "%s · %s" (core · model) | `:3232-3235`, `:3530-3531` | keep (it will read "The guild · DKP (fixed price)") | — |
| BOSS ITEMS list + state (rolling, awarded, "exception: …") | `:3264`, `ItemState` `:3961` | keep | — |
| DELIVERED TONIGHT | `:3268`, `:3594-3613` | keep | — |
| **Undo last award** | `:3271-3277` | keep | — |
| Answer for someone: name, answer, bid, Enter answer | `:3302-3318` | keep (the bid box hides itself without bids, `:3625`) | — |
| Your roll: two buttons | `:3321-3339` | keep | — |
| Columns `TABLE_COLS` `:3134-3142`: #, PLAYER, ANSWER, WHY THEY ARE HERE ("N points", `WhyHere` `:3925`), ROLL | | keep | — |
| Column +1 | `:3643-3646` | nothing to do (dropped without counters) | — |
| Column ATT% | `:3139`, `:3720-3722` | change: only while a minimum attendance is set | **P** at the column filter `:3644-3647`; or **W**: hide `f.heads.att` and `row.cells.att` after `RefreshRollFrame`, leaving a 40 px gap |
| "Lists" mode before a roll (PRIO / WISH rows, "priority #", "wishlist #", "absent") | `TableCandidates` `:3187`, `InterestFor` `:3160`, rows `:3714-3717` | hide | **M**: `LootMaster.InterestFor` → `{}` |
| Decision sentence ("… is first on the lists", "%s leads: …") | `:3377-3381`, `:3750-3766`, `DecisionText` `:3878` | keep; L3 adds the price preview | **M** `DecisionText`, or set `f.decision` after refresh |
| **Award** / "Award to %s" | `:3388-3415`, `:3769` | keep | — |
| End now / Open Roll / **Disenchant** (tooltip) / Cancel | `:3391-3466` | keep | — |
| Restricted roll, council result frame | `StartRestrictedRoll` `:1248`, `ShowCouncilResultFrame` `:1305` | unreachable after the L1 wraps | **M** |
| Loot council vote (`Features/Loot/UI/LootCouncil.lua`) | — | unreachable (dkp has no council) | — |

### 1.8 Raider's popup (`LootMaster:ShowRollPopup`, `Features/Loot/LootMaster.lua:2914-3101`, **M**)

| Control | Built at | Verdict | How |
|---|---|---|---|
| LOOT, clock, close, item, item line, YOU WEAR | `:2933-2975` | keep | — |
| WHERE YOU STAND: chips for reserve, officer prio and wishlist | `:2984-2986` (`Standing` `:3986`) | hide | **M**: the data wraps in 1.9 empty them |
| Chip "Not on your lists" | `:2988` | change (it means nothing here) | **P**, or **W**. The badges are not kept on `f`, only their texts (`f.standing`) |
| "Points: N." | `:3003-3013` | keep. It appears once the raider's own rule spends points | L1 |
| Answer buttons (from the master looter's `ASK`) | `BuildAnswerControls` `:2804`, labels `:2845` | change: "MS · 30" | rule labels (section 5) |
| Fallback MS / OS / Pass by /roll (master looter on an older version) | `:3028-3047` | keep | — |
| "Rule of %s: %s. …" | `:3049-3057` | keep | — |

### 1.9 Elsewhere

| Surface | Where | Verdict | How |
|---|---|---|---|
| `/amazing wish …` | `Core/Commands.lua:580-606` | one line | wrap `SlashCmdList.AMAZINGHUB` (as `hub-extra/PackTweaks.lua:60-66` does) |
| `/amazing open wishlist` | `Commands.lua:867-882` → `UI/Window.lua:739` | one line | same |
| `/amazing softres` | **no such verb in 1.40.** Only the pattern in `RETAIL_ABSENT` (`:203`); today it answers "Unknown command" and opens the roster | one line | same |
| `AmazingHub:ShowWishlistFrame` | `UI/FeaturePanels.lua:2044` | answer the line | **M** |
| Wishlist lines on item tooltips | `Wishlist:HookTooltips` `Features/Loot/WishlistSystem.lua:526-558`, which calls `self:GetItemInterest` | hide | **M**: `Wishlist.GetItemInterest` → `{}` (this also empties `InterestFor`, `ResolveWishlistCouncil` and `Standing`) |
| Wishlist lines in the roster tooltip; wishlist section of member detail | `Features/Roster/RosterFrame.lua:2259-2270`; `Features/Roster/MemberDetail.lua:623-640` | hide | **M**: `Wishlist.ListFor` → nil. **Not in section 3 item 12** |
| Search box: an item result opens the wishlist | `hub-extra/SearchBox.lua:90-94` | change (bank or nothing) | own file |
| Import from Discord (wishlist window) | rebrand patch `UI/FeaturePanels.lua` | unreachable once the window is | — |
| `[SR] Soft reserved by` line on announce | `AnnounceSoftReserves` `Features/Loot/LootMaster.lua:1234-1246` | hide | **M**: `SoftRes.GetInRaidReserves` and `GetReserves` → `{}` |
| Roster column DKP | `Features/Roster/RosterFrame.lua:284-287` (offered when `LootSystemShowsDKP`) | keep. It becomes available to every player after L1 | — |
| Raids > Cores: sub-tab "Rule" | `Features/Raids/CorePanel.lua:288-293`, `BuildRule` `:672-700` | hide | **P** (`TABS` is a local in a closure) or **W** (`tb.key`) |
| Raids > Cores: points pool | `Features/Raids/CorePanel.lua:226-230` | **no in-game setting exists.** Only a label for a group that uses its parent's pool (`pointsPool`, set from the Discord tree, `Features/Raids/CoreManager.lua:1861`) | L1 forces the guild pool (section 4) |
| Discord `/wish`, `/wishlist` | `bot/guildledger_bot/community/lootcmds.py:114-188` | L4 | — |

## 2. Do the loot settings reach other officers on Forever?

**No.** The path is `LootMaster:SetLootSetting` (`Features/Loot/LootMaster.lua:170-198`) →
`CoreManager:SetLootConfigKey(key, value, "")` (`Features/Raids/CoreManager.lua:746-756`). That function writes
`core.lootMaster[key]` or `db.lootMaster[key]` and publishes nothing. No `guildcfg` or `core.roster` action
carries these keys: the list of all `guildcfg` publishers has no loot settings in it. Along the rest of the
path, every guard on Forever stops the sharing:

| Guard | Where | On Forever |
|---|---|---|
| `AmazingHub:PublishLootSystem` / `OnLootSystemSync` | `Core/Core.lua:1517-1540` (`not self.Client.isRetail` at `:1518`, `:1527`) | return. The guild's system stays each client's own |
| `LootRule:Publish` / `OnSync` | `Features/Loot/LootRule.lua:1781-1803` (`:1782`, `:1791`) | return. `settings.lootRule` stays local |
| `CoreManager:PublishLoot` / `OnLootSync` | `Features/Raids/CoreManager.lua:708-744` | **no guard.** A core's own system and rule travel between officers |
| `Client.isRetail` | `Core/Compat.lua:23-24` | false (interface 16001 < 100000) |

The master looter's client alone ranks and prices. Raiders' clients only draw buttons from the `ASK` wire,
which carries no order, filter or price (section 4). The settings that must be equal for two master looters to
rank and charge alike under the dkp rule:

| Setting | Why |
|---|---|
| `minAttendancePct` | becomes the rule's filter "attendance below N: MS counts as OS" (`LootRule.lua:1141-1144`). Also the attendance figure itself (`att25`, from each master looter's own raid tracker data, `GetPlayerContext` `LootMaster.lua:400`) is per client: it can differ even with the same setting |
| `wishlistOnlyMode` | changes `AnnounceItem`'s path: a direct award prompt or a restricted roll by wishlist or priority (`:1015-1083`). It must be neutralised, not merely made equal |
| `lootThreshold` | which items the table lists (`OnLootOpened` `:718`) and what counts as "trash" for exceptions (`ItemFacts` `:4147`). It changes what is rolled, not who wins |
| `disenchanter`, `bank` | where a destination exception or **Disenchant** sends an item. They change the recipient, not the ranking |
| The guild's / core's loot system and rule, the night's rule | the rule itself (forced by L1) |
| Points config (shared by snapshot): `itemCost`, `cap`, `startingPoints`, `entryCost`, `gpRefIlvl`, `itemPrices` | price and filters. They travel, but only once the officers have exchanged a snapshot |

They need not be equal: `rollDuration` (time only), `autoAnnounce` (the table opening), `attTiebreaker` and
`recvPenalty` (not read by dkp), `dkpMinBid` and `dkpBidTime` (bid models only).

**Recommendation for L1:** move `minAttendancePct` into the guild pool's config as a pack key, next to
`packOsPct` and `packFloor`, so that it travels. Treat `wishlistOnlyMode` as false. Leave the threshold,
disenchanter and bank as they are, and tell the raid leads to set them alike.

## 3. Exception categories (decision E)

The rule's `exceptions` (`Features/Loot/LootRule.lua:599-652`, `:722-785`) hold up to 20 entries. Each has
`on = { items?, boss?, cat?, raid? }`, where all the named keys must match, and either `to = "bank"|"de"` (no
roll, nobody pays) or `set` (swaps the blocks filters, responses, order, decide, effects). The most specific
entry wins: item id, then boss, then category, then raid. `on.cat` takes **one** value.

| Category | Matches | Notes |
|---|---|---|
| `recipe` | item class 9 | told from `GetItemInfo`, at announce |
| `mount` | class 15, subclass 5 | same |
| `boe` | `bindType == 2` | same |
| `legendary` | quality 5 | same |
| `trash` | quality below the master looter's **local** `lootThreshold` | same |
| `tier` | id in `LootRule.TIER_ITEMS.FOREVER` | **the list is empty** (`:720`), so it matches nothing on Forever |
| `unclaimed` | read at the roll's end when nobody asked (`EndRolling` `LootMaster.lua:2187-2194`) | never at announce |

An item the client has not read yet is played by the general rule (`:977-986`).

**"Unclaimed BoE → bank, unclaimed bound → disenchanter" cannot be said with categories.** `unclaimed` and
`boe` are both values of the single `on.cat` (`ExceptionFor` `:761`, `:767`).

- The closest the data allows: `{ on = { cat = "unclaimed", items = { …BoE ids… } }, to = "bank" }` plus
  `{ on = { cat = "unclaimed" }, to = "de" }`. The id list wins on specificity and allows up to 40 ids per
  exception. The hub's editor cannot build this combined form, because it offers one kind per exception
  (`AddException` `:2011-2036`). The pack would need a list of Forever's BoE drops.
- **Better, with no data:** wrap `LootRule.ExceptionFor` (**M**). When `unclaimed == true`, return a
  synthesised `{ name = "nobody asked", to = item.bindType == 2 and "bank" or "de" }`. `ItemFacts` already
  carries `bindType`.
- **Caution:** an unclaimed destination fires from the roll's *timer*. `SendToDestination` then sends its
  raid line with `SafeSendChat`, not `…Auto` (`:4165-4190`), and calls `AwardLoot` → `GiveMasterLoot`. All of
  this happens with no click, against rule 5, and on Forever an automated chat line is dropped
  (`Compat.NeedsClick`, `Core/Compat.lua:2245`). Safer: no automatic unclaimed destination. Show a decision
  line ("nobody asked: BoE → bank / bound → Disenchant") and let the master looter click.
- **What the master looter does by hand today:** for a bound item nobody wants, press **Disenchant**. For an
  unclaimed BoE there is no "to the bank" button in the table: use the game's own master-loot menu, or award it
  from the bag later. "Answer for someone" with the bank character's name would charge points, unless the
  officer charges them back.
- Decision F (recipes → bank character) **can** be said: `{ on = { cat = "recipe" }, to = "bank" }`.
- **Storage:** exceptions must not live in `settings.lootRule`. L1 ignores that rule, and Forever does not
  share it. Keep the pack's own exception list as a pack constant or as a pool config key (for example
  `packExc`) that travels with the snapshot, and add it to the pack rule in `For`.

## 4. Where the rule in force is put together, and where to substitute

Path on the master looter's client:

1. `LootMaster:AnnounceItem` (`Features/Loot/LootMaster.lua:937`) → `AmazingHub.LootRule:Active()` (`:953`) and
   `AmazingHub:GetLootSystem()` (`:954`). Both are stored on `activeLoot` (`rule`, `system`). From then on,
   `LootMaster:Rule()` and `System()` (`:215-223`) return them for this item.
2. `LootRule:Active` (`LootRule.lua:1283-1288`): `self:Night()` (the site roster's rule, `:1338-1365`), else
   `self:For(activeCore)`.
3. `LootRule:For` (`:1267-1279`) tries, in order: the core's own valid rule, the core's own system via
   `FromLegacy`, the guild's valid `settings.lootRule`, and finally
   `self:FromLegacy(AmazingHub:GetLootSystem(""), legacySettings(core))`. `legacySettings` (`:1244-1262`) reads
   the active core's loot settings plus the pool's `entryCost`.
4. `AmazingHub:GetLootSystem` (`Core/Core.lua:1426-1433`) → `LR:Night()` → `SystemOf`, else `self:BaseLootSystem`
   (`:1436-1443`): the core's own system if `lootSystemHere`, else `GetSetting("lootSystem") or "rolls"`.
   `lootSystemHere` (`:1414`) calls `AmazingHub:LootSystemsHere()` as a method.
5. `LootRule:ForItem` (`:778-785`) applies an exception. Then, unless the rule is the night's or
   `PlaysWhole`, the priority and wishlist shortcuts run (`LootMaster.lua:1015-1083`). Then `DoNormalAnnounce`
   (`:1094`) sends the raid warning (`AnnounceLine` `:1148`: "[DKP] … highest DKP wins" when the responses are
   the plain MS/OS), then `ASK|sid|<Encode(rule)>` (`SendAsk` `:1193-1198`) and `ANNOUNCE|link|dur|id|0`.
6. **Receivers do not rank.** A raider's client keeps the `ASK` from the raid's master looter only
   (`OnAddonMessage` `:1461-1468`, `Decode` `LootRule.lua:1106-1135`). The wire holds time, bids flag, min,
   step, and each response's key, ask, label and note. **No order, no filter, no cost.** The client draws the
   buttons and answers with `ANS|…` (`SendAnswer` `:2000`). The master looter's `RegisterRollNow` reads each
   candidate's balance (`ctx.dkp = P:Get(pKey)`, in the item's pool, `:1628-1633`). It applies the filters
   (`LootRule:AnswerFor` `:1406-1430`), sorts with `LootRule:Sort` (`EndRolling` `:2113-2115`), and charges
   with `LootRule:PriceFor` on `Points:PriceOf` (`AwardLootNow` `:2352`).

**The single best place to substitute** is `AmazingHub.LootRule.For` (any `coreName` → the pack rule), plus
`AmazingHub.LootRule.Night` → nil. Reasons:

- `Active` reaches both through `self:` (`:1284`, `:1287`). The UI reads `LR:For(scope)` directly
  (`Features/Loot/LootWindow.lua:148`, `:735`, `:774`; `Features/Loot/PointsPanel.lua:85`; `Features/Raids/CorePanel.lua:681`;
  `UI/FeaturePanels.lua:151`). `Stamp`, `SavedAt`, `IsCustom` and `Draft` follow.
- Add `AmazingHub.BaseLootSystem` → `"dkp"`. Then `GetLootSystem` (the stored `system`, the announce line,
  `LootSystemUsesPoints` and its charge gate `LootMaster.lua:2331`, `PriceOf`'s system, feature conditions
  `Features.lua:43`, `:48`, the roster column) says dkp everywhere. It also overrides a saved `"external"`, so
  `LootSystemActive` and `IsModuleEnabled` (`Core.lua:1459`, `LootMaster.lua:266-277`) cannot silence the
  module.
- Wrapping `AmazingHub.LootSystemsHere` to return only dkp is optional. It only feeds the hidden model picker
  and `IsLootSystemHere` (core systems are then refused, which does no harm).
- All of these are method lookups on the global tables (`AmazingHub.LootRule = LootRule`, `LootRule.lua:24`;
  the core table `AmazingHub`). A wrap installed at file load from `LootPack.lua`, which comes after the hub in
  the TOC, is in place before any module calls it.

To force the guild pool (L1 item 8), wrap `Points.ActiveCore` → `""` (`Features/Loot/Points.lua:110`, also used by
`MakeEntry` for the entry's `core` tag), `Points.PoolOf` → `""` (`:155`), `Points.GetDB` →
`CoreManager:GetPointsDB("")` (`:83`, also covers `InCore`/`InPool` scopes), and `LootMaster.ActiveCore` /
`LootPool` → `""` / `""` (`LootMaster.lua:231-249`). Do **not** wrap `Points.GetDBForCore`. A snapshot for a
core (`d.core`) routes through it (`:1517`) and would overwrite the guild pool. For the loot settings, wrap
`LootMaster.GetCfg` → `CoreManager:GetLootConfig("")` (`:136`).

Building the pack rule: `LootRule:FromLegacy("dkp", cfg)` (`:1138-1154`) with `cfg.entryCost = 0` and
`cfg.minAttendancePct` = the pack's value. Then:

- `responses[2].cost = packOsPct / 100`. `PriceFor` makes it `floor(price * cost + 0.5)` (`:1067-1069`): 50 %
  of 30 = 15, 67 % of 30 = `floor(20.6)` = 20.
- Labels "MS · 30" and "OS · 15", each at most 24 bytes, from `Points:PriceOf`'s base and the pack's numbers.
- When `packFloor` is a number, add `{ k = "points", min = packFloor + 1, act = "block" }`.

Checked: `numberIn(min, -AMOUNT_MAX, AMOUNT_MAX)` accepts negatives (`:410`). Order stays
`response, points, roll` (`:1152`).

**The floor's comparison**, exactly: `elseif f.k == "points" then fails = (c.dkp or 0) < f.min`
(`LootRule.lua:1415-1416`). This is a strict less-than on the candidate's balance as the master looter's client
holds it. With `min = floor + 1`, a balance of −30 fails (−30 < −29) and −29 passes. Balances are whole
numbers: awards are floored (`SetConfigKey` `Points.lua:566`, `AwardRow` `:546`), prices are floored
(`PriceFor`), and decay is rounded (`:618-623`). So "+1" is right. A pass is never refused (`:1411-1412`).

## 5. Does the raider's popup show prices and the balance today?

- **Balance:** yes, but only when the raider's **own** rule spends points. `Standing` (`LootMaster.lua:3986-4021`)
  sets `out.points = P:Get(key)` only `if LootRule:UsesPoints(rule)` (`:4009`). The popup prints "Points: N."
  (`:3003-3013`), or the entry-cost sentence when `entryCost` > 0. `rule` is `self:Rule()` on the raider's
  client (`:2917`), so a raider on the default `rolls` sees nothing. The figure is the raider's own copy of the
  standings, in the raider's active core's pool. After L1 (dkp everywhere, guild pool) every raider sees it.
  The wording is "Points: N.", not "You have N points".
- **Price per answer:** no. Neither `Encode` nor the popup carries a cost. The button text is the response's
  label from the wire (`:2845`), so pack labels "MS · 30" / "OS · 15" show the price with no popup change.

## 6. Patches in `tools/rebrand-hub.py` that touch loot

| Patch (its "why" string) | Anchor | After L1-L3 |
|---|---|---|
| "chat-posting modules start off" (`Core/Core.lua`) | `lootMaster = true,\n consumableChecker = true,\n recruitment = true,` → `lootMaster = false, …` (`rebrand-hub.py:155-160`; result `Core/Core.lua:60`) | **change** (L1 item 6): leave `lootMaster` on; keep the other two lines. Existing installs saved `false` (defaults are copied into the saved file, `Core.lua:42-67`, `:214-216`), hence the one-time switch |
| "Raids, Loot, Trials tabs off until switched on" (`Core/Core.lua`, `IsFeatureEnabled`) | `if OFF_UNTIL_TESTED[id] and …` (`:161-169`; result `Core.lua:1355-1358`) | keep the patch. L1 only removes `loot` from `OFF_BY_DEFAULT` in `hub-extra/PackTweaks.lua:17` (and its text `:28`) |
| "shift-click: loot master" (`Features/Loot/LootMaster.lua`) | `hooksecurefunc("HandleModifiedItemClick", function(_, itemLocation)` (`:578-581`) | keep. Alt + click calls `LootMaster:RollFromBagClick` by method (`LootMaster.lua:371`), so the officer-only wrap needs no new patch |
| "Loot equity: …" ×3 (`Features/Loot/LootWindow.lua`) | equity count text, "dry", "well-fed" (`:610-615`) | keep (History > Equity stays) |
| "wishlist window: Import from Discord" (`UI/FeaturePanels.lua`) | `f.syncBtn = syncBtn\n` (`:729-737`) | **unnecessary** once the wishlist window is unreachable. It is harmless and can stay (hide, never delete) |
| "DKP standings headings are sort buttons", "DKP standings sorted by the chosen column" (`Features/Loot/PointsPanel.lua`) | `:738-761` | keep while the hub builds the standings. If L3 replaces `BuildLootAccounts`, the new builder must call `TableSort` itself, and these two become unnecessary |
| Outbound guards: `Compat.AllowedOutbound`, `GuardedChat`, SHADOW of `SendChatMessage` in `LootMaster.lua` (its first two lines) | `:60-125`, `:1062-1078` | keep. RAID and RAID_WARNING are allowed (`GUILD_ONLY`, `:64`) |
| `tools/site-loot.lua` fixtures (3 in `PATCHES`, 2 in `PATCHES_ALL`) | `:203-206`, `:1042-1044` | keep (tests of `SiteLoot`) |

New patches L2 likely needs, each because the target is a local: `SUBS` (`LootWindow.lua:1251-1256`);
`NUMBER_FIELDS`, Mode and Apply Decay (`PointsPanel.lua`); the ATT% column filter
(`LootMaster.lua:3644-3647`); the cores' `TABS` (`CorePanel.lua:288-293`); and the "Not on your lists" chip
(`LootMaster.lua:2986`). Each has a frame-walk alternative (**W**) noted above.

## 7. Section 3 of the instructions, checked

| # | Result |
|---|---|
| 1 | **Confirmed** for the guild's system and rule (`Core.lua:1518`, `:1527`; `LootRule.lua:1782`, `:1791`); default `"rolls"` at `Core.lua:1442`. **Addition:** a core's own system and rule *are* shared on Forever (`CoreManager.lua:708-744`, wired at `:2236-2246`, no retail guard) |
| 2 | **Confirmed** (`Core.lua:1389-1443`) |
| 3 | **Confirmed** (`LootRule.lua:79-84`, `:1146-1153`, `:1067-1069`; `cost` checked `numberIn(r.cost, 0, COST_MAX)`, `COST_MAX = 10`). The entry filter is added only for dkp, not EPGP |
| 4 | **Confirmed** (`:409-410`). The comparison is the strict `<` of section 4 |
| 5 | **Confirmed**: defaults `Points.lua:173-186`; `CONFIG_NUMBERS`/`PERCENTS`/`SWITCHES` `:555-561`; `SetConfigKey` officer-only, refuses unknown keys, calls `BroadcastSnapshot` `:563-582`; snapshot `:1555-1576` (`config = pool.config`, `:1568`); `OnSync` `pool.config = d.config` (`:1526`). **Additions:** `decayRound` is a further accepted key (`:575`). `SetConfigKey` clamps every number to ≥ 0 (`:567`), so a negative floor cannot be stored through it (the own setter is needed anyway) |
| 6 | **Confirmed** (`ApplyEntry` `:309-358`, `s.current + e.delta` at `:323`, no floor) |
| 7 | **Confirmed** (`Adjust` `:497-515`, `AwardRaidGroup` `:585-609`; charge gate `LootMaster.lua:2331-2332`; `IsOfficer` `Core.lua:1088-1094`; `guildcfg`/`officers` published with no retail guard `:1124-1128`). **Addition:** the award charge is skipped silently when the master looter is no officer |
| 8 | **Confirmed** (`Points:OnBossKill` `:653-674`). It is also reached only through `RaidTracker:OnEncounterEnd` with a tracked raid session (`Features/Raids/RaidTracker.lua:722-744`) |
| 9 | **Confirmed** (`rebrand-hub.py:155-169`, `PackTweaks.lua:17`). The module flag is read live (`LootMaster:IsModuleEnabled` `:266-277`), and when the flag is off the module is first initialised on switch-on (`SetEnabled` `:383-395`) |
| 10 | **Confirmed.** The editors sit inside section 2, and an officer sees them only there. There is no editor for the main order: only "Another order" inside exceptions |
| 11 | Answered in section 2: the settings do **not** reach other officers |
| 12 | **Confirmed, incomplete:** add the roster tooltip's wishlist lines (`RosterFrame.lua:2259-2270`), member detail's wishlist (`MemberDetail.lua:623-640`), the officers' wishlist panel with its "My Wishlist" button (`RosterFrame.lua:2307-2310`), the popup's chips, the loot table's "lists" mode, the `[SR]` raid line, and wishlist sync (`CommSystem.lua:408-415`, which keeps running: data stays). There is no `/amazing softres` verb (section 1.9) |
| 13 | **Corrected:** a core's own pool is the **default**, not a choice (finding 2). There is no in-game pool setting |
| 14 | **Confirmed** (`AwardLootNow` `:2233-2263`: `GiveMasterLoot` when the loot window is open and the API exists, else `QueueForTrade`) |
| 15 | **Confirmed** (`docs/dev/INGAME_TESTS.md:428`, `shared/schema.md:195`) |

## 8. Points config: key names and the snapshot

Exact keys in the pool's `config`, as written by the hub:

- Numbers: `bossAward`, `raidAward`, `onTimeAward`, `lateAward`, `stayedAward`, `leftEarlyAward`,
  `startingPoints`, `cap`, `itemCost`, `entryCost`, `gpRefIlvl`, `baseGP`, `minEP`.
- Percentages: `decayPct`, `refundPct`.
- Switches: `autoAward`, `raidEndAwards`.
- Other: `decayRound` (`near`, `up` or `down`), `reasons` (list of `{ key, name, value, weekly }`, via
  `SetReason` `:400-420`), `itemPrices` (`[itemId] = price`, via `SetItemPrice` `:807-816`; no screen sets
  it).
- `Points:Initialize` writes only `bossAward` 10, `onTimeAward` 0, `startingPoints` 0, `decayPct` 0,
  `autoAward` false and `itemCost` 0, and only into the guild pool `db.points` (`:173-186`). A core pool
  copies any guild key it lacks (`CoreManager.lua:880-885`).

**Unknown keys travel:** `BroadcastSnapshot` sends `config = pool.config` as is (`Points.lua:1568`). `OnSync`
replaces it whole with `if d.config then pool.config = d.config end` (`:1526`), when the revision is newer
(`ShouldApply`, `:1524`). The domain `points` is an officer domain over GUILD (`Core/SyncService.lua:33-34`,
`:303-313`), so **raiders' clients receive it too**, and the keys `packOsPct` and `packFloor` would reach
them. The own setter writes `pool.config.packOsPct` (or `packFloor`) directly, then calls
`Points:BroadcastSnapshot("")`. For `""`, `ownerOf("")` is `""`, which resolves to the guild pool
(`:1559-1563`, `CoreManager.lua:857-862`).

## 9. What L1-L3 will trip over

1. **The wishlist and priority shortcuts in `AnnounceItem`** (finding 3) run under dkp. Without the wraps, a
   saved wishlist tie restricts the roll.
2. **Per-core pools and per-core loot settings** (finding 2). Wrap as in section 4. Entries from an
   older-pack officer still carry `core = "<team>"` and land in that core's pool on the receivers.
3. **Mixed versions.** An officer on an older pack who never received `packOsPct` / `packFloor` replaces the
   whole config with a snapshot of their own (Sync button, `SetConfigKey`, `SetReason`). The pack keys then
   vanish on every client, which falls back to the pack defaults. The read function's fallback covers this,
   but a changed off-spec % can silently revert.
4. **`entryCost`, `refundPct`, `gpRefIlvl`, `itemPrices`** still act through `ChargeEntry` and `PriceOf` even
   when hidden (finding 8). Force them to 0 or nil, or wrap `Points.PriceOf` → `itemCost` and
   `Points.ChargeEntry` → `{}`.
5. **Exceptions** saved through the hub editor are ignored under L1 (section 3). The L3 "special items" setting
   needs its own shared storage.
6. **The pack defaults written locally** (L1 item 5) change the price only on that client's display. The
   price that counts is the master looter's, and it equals the others' only after a snapshot. The popup labels
   come from the master looter's rule, so they are consistent.
7. **`autoAnnounce == false` saved on an officer** keeps the loot table from opening by itself
   (`OnLootOpened` `:708`). If L2 hides the switch, the L1 wrap of `OnLootOpened` should ignore it.
8. **A non-officer master looter charges nothing** (`:2331-2332`). The raid lead must be the master looter, or
   an officer must charge by hand.
9. **The unclaimed exception's automatic path** fires from a timer and sends chat with no click (section 3).
10. **Texts that read badly with a floor:** "Whoever holds fewer than -29 points may not ask."
    (`filterLine`, `LootRule.lua:1670`) and "[Loot] X: not in this roll (-35 points, -29 needed to enter)"
    (`BlockedLine`, `LootMaster.lua:1793-1797`, which goes to raid chat). L3 should word it from the floor
    (wrap `BlockedLine`, a method).
11. **Sub-tab hiding**: `UI:OpenWindow("loot", "lists")` is still called by the wishlist feature's `opens`,
    by `/amazing open wishlist`, and by SearchBox. `SelectSub` must fall back, and `OpenWindow` does not check
    `condition` (`Window.lua:739-757`).
12. **The roster's DKP column** becomes offered to every player after L1 (`LootSystemShowsDKP`). That is
    probably wanted, but it is a new visible change.
13. **The night's rule (`db.lootNight`)** may still hold a rule from an old roster import. It is ignored once
    `Night` returns nil, and `SiteLoot:Prios` is ignored once `PrioListFor` is wrapped.
14. For L5 later: `ApplyEntry` copies only `ts`, `key`, `name`, `delta`, `reason`, `author`, `kind` and `rk`
    into the history (`Points.lua:349-353`). An extra "character" field on an entry would be lost there.
    Every entry passes through `Points:MakeEntry` (`:293`), and `EarnEntry` calls it.

## Questions for the officers

Until they are answered, the defaults apply. They are recorded in `STATUS.md`.

| # | Question | Default |
|---|---|---|
| A | Off spec costs 15 (half) or 20? | half; stored as a percentage of the item's price |
| B | May a balance go below zero? Without limit, or down to a floor (for example -30)? | yes, without limit |
| C | Points for attending a raid night, also when no boss dies? How many? | 0; the setting "Points per raid" exists |
| D | Points for raiders who showed up and had to sit out? | a ready-made reason "Standby", 10 points, awarded by an officer's click |
| E | Bind-on-equip items: for own use through the normal roll; one nobody asks for goes to the bank character to be sold for the guild | as written, as far as the hub's exceptions can say it (section 3: the pack's own rule for "nobody asked" is needed) |
| F | Recipes: priority for named profession representatives | recipes go to the bank character; officers hand them out |
| G | "Main spec" means the role a raider fills in that raid | text in the rules card only |
