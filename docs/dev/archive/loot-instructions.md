# Loot, one system — build instructions for Claude Code

Revision 1, 2026-12-01. Checked against this repository at commit `535a4f9` (pack, companion and bot 0.8.0; hub
pinned to GuildOS 1.40.0). Extends `CLAUDE.md`; the rules of `docs/dev/archive/PLAN_COMMUNITY.md` section 5 stay
(no invented API, never edit `addon/AmazingHub` by hand, nothing on the player's behalf by default, tests with
synthetic data, stop after each phase). Save this file as `docs/dev/loot-instructions.md`.

A second file, `docs/dev/organisation-instructions.md` (raid sign-up and rosters), is built alongside. Both change
`tools/rebrand-hub.py` and `addon/hub-extra/PackTweaks.lua`: work on one phase of one file per session, never two
sessions at once.

---

## 1. Why

The officers chose the guild's loot system on 2026-12-01: **points with a fixed price per item**. No bidding, no
decay, a cap. The hub's Loot window offers twelve models and a rule editor; for this guild all of that is noise,
and on WoW: Forever a wrong setting on one master looter's PC silently changes who wins. Wanted: one system that
is the same on every client, screens that show only what belongs to it, and the rest hidden.

The raids open on Wednesday 2026-12-09. Phases L0 to L4 and the in-game round (L6) have to be done before that;
L5 (points per player) comes after the first raid week unless the admin says earlier.

## 2. Decisions (admin and officers, 2026-12-01) — write them into `docs/dev/DECISIONS.md`

| # | Decision |
|---|---|
| 1 | One model for the whole guild: points with a fixed price (the hub's `dkp`). No model per raid team. |
| 2 | Who gets an item: the answer first (main spec before off spec), then the most points, then the roll. |
| 3 | Numbers to start with, changeable by officers: 10 points per boss kill, paid automatically; 30 points per item; a cap of 90; new raiders start at 0; no decay. |
| 4 | Not used and hidden: bidding (open and sealed), EPGP, loot council, Suicide Kings, karma, +1, wishlists, priority lists, soft reserves, TMB, the rule editor, a points pool per raid team. |
| 5 | Hidden, not deleted: the code and the saved data stay; only the pack's screens, commands and defaults change. |
| 6 | Raid leads have an officer rank, so they can award and charge points (section 3 item 7). |
| 7 | Points belong to the player, not to the character: all of a player's characters share one balance. Phase L5. |

Defaults chosen by the author of this file (tell the admin; change if they say so):

- The Loot tab and the Loot Master are **on by default** for every player. This reverses the hub decision of
  2026-11-14 ("lootMaster off, officers switch it on") for this one module: the guild adopted the loot system, and
  a raider whose Loot Master is off gets no roll popup.
- The loot table opens by itself only for officers. Only they can charge points.

Open questions from the officers' discussion. Ask them in one message at L0; until answered use the default and
say so in `STATUS.md`:

| # | Question | Default |
|---|---|---|
| A | Off spec costs 15 (half) or 20? | half; stored as a percentage of the item's price |
| B | May a balance go below zero? Without limit, or down to a floor (for example -30)? | yes, without limit |
| C | Points for attending a raid night, also when no boss dies? How many? | 0; the setting "Points per raid" exists |
| D | Points for raiders who showed up and had to sit out? | a ready-made reason "Standby", 10 points, awarded by an officer's click |
| E | Bind-on-equip items: for own use through the normal roll; one nobody asks for goes to the bank character to be sold for the guild | as written, as far as the hub's exceptions can say it (L0 item 3) |
| F | Recipes: priority for named profession representatives | recipes go to the bank character; officers hand them out |
| G | "Main spec" means the role a raider fills in that raid | text in the rules card only |

## 3. What the analysis found (build on these, do not rediscover them)

1. **On Forever nothing about the loot rule is shared between clients.** `AmazingHub:PublishLootSystem`,
   `AmazingHub:OnLootSystemSync`, `LootRule:Publish` and `LootRule:OnSync` all return unless `Client.isRetail`.
   Each client keeps its own `settings.lootSystem` (default `"rolls"`) and its own `settings.lootRule`. The
   master looter's client decides and sends its rule with each roll.
2. `AmazingHub:BaseLootSystem(coreName)` (`Core/Core.lua`) returns the core's own system when it has one, else
   `GetSetting("lootSystem") or "rolls"`. `AmazingHub:GetLootSystem(coreName)` asks the night's rule first
   (`LootRule:Night()`, `LootRule:SystemOf`). `AmazingHub.LOOT_SYSTEMS` lists the twelve;
   `AmazingHub:LootSystemsHere()` filters them per client.
3. `LootRule:FromLegacy("dkp", cfg)` builds: answers MS and OS, both `ask = "roll"`, both `cost = 1` (**off spec
   pays the full price today**); order `response`, `points`, `roll`; an entry cost adds a `points` filter with
   `act = "block"`. An answer's `cost` is a factor (`numberIn(r.cost, 0, COST_MAX)`); the price charged is
   `floor(price * cost + 0.5)`.
4. Filters: `points { min }` accepts a minimum from `-AMOUNT_MAX` upward, so a debt floor can be said in the rule.
5. Points (`Modules/Points.lua`). Defaults set in `Points:Initialize`: `bossAward` 10, `onTimeAward` 0,
   `startingPoints` 0, `decayPct` 0, `autoAward` false, `itemCost` 0. More keys in `CONFIG_NUMBERS`: `raidAward`,
   `lateAward`, `stayedAward`, `leftEarlyAward`, `cap`, `entryCost`, `gpRefIlvl`, `baseGP`, `minEP`; percentages
   `decayPct`, `refundPct`; switches `autoAward`, `raidEndAwards`. `Points:SetConfigKey` is for officers, refuses
   unknown keys and calls `BroadcastSnapshot`. A snapshot carries mode, config and standings, and
   `Points:OnSync` takes the config table whole (`pool.config = d.config`): **a key of our own in that table
   travels with it.**
6. A balance can go below zero: `Points:ApplyEntry` adds the delta and has no floor.
7. Only officers move points (`Points:Adjust`, `AwardRaidGroup`, the charge on an award). Officer = guild rank
   index up to `settings.officerMaxRank` (default 1), shared as `guildcfg` / `officers`.
8. The boss-kill award (`Points:OnBossKill`) needs `config.autoAward`, an officer, and that officer leading the
   group. Not verified on Forever that the encounter's end reaches it (the client restricts fight data): the
   round in L6 checks it; the fallback is the **Award Raid** button.
9. Pack switches today: `tools/rebrand-hub.py` patches `lootMaster = false` into the hub's module defaults;
   `hub-extra/PackTweaks.lua` has `AmazingHub.OFF_BY_DEFAULT = { raids = true, loot = true, trials = true }`,
   applied while a player never touched the switch (`mods[id] == nil`). With Loot Master off the module is not
   initialised and a roll announcement is dropped.
10. Screens: feature `loot` with the sub-tabs `rule`, `accounts`, `lists`, `history` (`UI/Features.lua`,
    `UI/LootWindow.lua`); background features `dkp` and `wishlist` open its sub-tabs; the points screen is
    `UI/PointsPanel.lua`. The Rule tab holds "1 · MODEL", "2 · SETTINGS OF THE MODEL", "HOW PLAYERS WILL READ IT"
    and the editors (answers, order, who decides, what the winner pays, exceptions).
11. Loot settings (roll time, quality threshold, disenchanter, bank character, minimum attendance,
    auto-announce) are written by `LootMaster:SetLootSetting` through `CoreManager:SetLootConfigKey(key, value, "")`.
    Whether they reach other officers on Forever is not checked: L0 item 2.
12. Wishlists and reserves are reached from: the Lists sub-tab, `/amazing wish`, `AmazingHub:ShowWishlistFrame`,
    `hub-extra/WishImport.lua`, the wishlist's tooltip hook (`Wishlist:HookTooltips`), `hub-extra/SearchBox.lua`
    (an item result opens the wishlist), `Modules/SoftResSystem.lua`, and in Discord `/wish` and `/wishlist`
    (`bot/guildledger_bot/community/lootcmds.py`).
13. A raid team (core) can carry its own loot system, rule and points pool (`CoreManager:SetLootSystem`, the
    pools `points:<core>`, the Cores panel's Rule sub-tab).
14. The loot master was never used in a raid by this guild, and the Discord checks D1 to D8 in
    `docs/dev/INGAME_TESTS.md` are pending. Whether Forever hands an item over directly or only by trade is
    unknown (`LootMaster` tries the direct way and falls back to a queued trade).
15. Two notes are out of date: `INGAME_TESTS.md` D7 and `shared/schema.md` section 7 say the in-game wishlist
    import is not built; it exists since 0.5.4.

## 4. Rules (additions to `CLAUDE.md` 10 and the community plan's section 5)

1. **Hide, never delete.** No hub module is removed from the pack, no saved table is cleared. A hidden feature
   stops being reachable; its data stays.
2. **One own file first:** `addon/hub-extra/LootPack.lua` (add it to `EXTRAS`). Wrap hub functions from it. A
   patch in `tools/rebrand-hub.py` only where no hook exists, each applying exactly once, each with its reason.
3. **Every client reaches the same rule without being told.** What decides a winner or a price must not depend
   on a value saved on one PC. Fixed parts are constants of the pack; changeable numbers travel in the points
   snapshot (section 3 item 5).
4. **One table of pack defaults** at the top of `LootPack.lua`; no number of section 2 anywhere else.
5. Chat: nothing leaves that is not the result of the master looter's own click (the existing guard).
6. Tests under lupa with synthetic data; pure text and price functions apart from frames.
7. After each phase: tests green, the checks a person must run added to `docs/dev/INGAME_TESTS.md`, `STATUS.md`
   updated, a summary, then **stop and wait**.

## 5. Phases

### L0 — Read and report (docs only)

Write `docs/addon/LOOT_AUDIT.md`:

1. Every control of the Loot window, the points screen, the loot part of Settings, the loot table, the roll
   window and the raider's popup, with a verdict: keep, hide, change. Name the function that builds each, and
   whether a hook exists or a patch is needed.
2. Section 3 item 11: do the loot settings reach other officers' clients on Forever? If not, which of them must
   be equal for two master looters to rank alike (roll time and names need not be).
3. Decision E: what the exception categories (`recipe`, `boe`, `mount`, `legendary`, `tier`, `trash`,
   `unclaimed`) can express. Can a rule say "an unclaimed bind-on-equip item goes to the bank character, an
   unclaimed bound item to the disenchanter"? If not, the closest rule and what the master looter does by hand.
4. Where the rule in force is put together when a roll opens (the path from `LootRule:Night` and
   `FromLegacy` to the announcement), and the single best place to substitute the pack's rule.
5. Does the raider's popup show the price of each answer and the raider's balance today?
6. Which patches of `tools/rebrand-hub.py` touch loot now, and which become unnecessary.

Ask questions A to G in one message. **Stop.**

### L1 — One model for everyone (`LootPack.lua`)

1. Pack defaults: `system = "dkp"`, `osPercent = 50`, `floor = nil`, `itemCost = 30`, `cap = 90`,
   `bossAward = 10`, `autoAward = true`, `startingPoints = 0`, `decayPct = 0`.
2. **Every client answers `dkp`,** whatever `settings.lootSystem`, `settings.lootRule` or a core hold. Do it by
   wrapping what L0 item 4 names (expected: `AmazingHub.BaseLootSystem` and `AmazingHub.LootSystemsHere`, and
   whatever returns the guild's or a core's own rule), not by rewriting saved values: with `LootPack.lua` taken
   out, the hub behaves as upstream again.
3. **The rule in force** is `FromLegacy("dkp")` with two changes: the off-spec answer's `cost` =
   `osPercent / 100`; and when `floor` is a number, one more filter `{ k = "points", min = floor + 1, act =
   "block" }` (a raider at the floor cannot ask until they earned again). Check the filter's comparison in the
   source and adjust the `+ 1` so that "floor -30" means: at -30 or below, no more items.
4. **Changeable numbers that must be equal on every master looter's client** and are not hub settings
   (`osPercent`, `floor`): keep them in the guild pool's config as `packOsPct` and `packFloor`, set by an own
   officer-only setter that writes the key and calls `Points:BroadcastSnapshot("")`. They then travel like the
   price and the cap do. Read them through one function that falls back to the pack default.
5. **Defaults, once per account** (marker `settings.packLoot = 1`, the pattern of `settings.packChatDefaults`):
   where the guild pool's config still holds upstream's defaults (`itemCost` 0, no `cap`, `autoAward` false),
   write the pack's. Do not broadcast from this; an officer's next change sends the whole config.
6. **Switches:** take `loot` out of `OFF_BY_DEFAULT`. Make `lootMaster` on: change the rebrand patch of section 3
   item 9 to leave it on, and, because existing installs saved `false` from the old default, switch it on once
   under the same marker. A player who switches it off afterwards keeps that.
7. **The loot table opens by itself only for an officer**, and Alt + click on a bag item starts a roll only for
   an officer (wrap `LootMaster:OnLootOpened` and `LootMaster:RollFromBagClick`). `/amazing lm` still answers
   everybody.
8. Pools: every charge and award goes to the guild's pool; a core's own pool is never chosen (section 3 item 13).

Tests (`addon/tests/hub_loot.lua`, driven from `test_hub.py`): with `lootSystem` saved as `rolls`, `epgp` or
`dkpbid`, or a core with its own system, the system in force is `dkp`; a custom `settings.lootRule` changes
nothing; off spec at 50 % of 30 costs 15, at 67 % costs 20; the floor blocks at the floor and not one point
above; order is answer, points, roll; the defaults are written once and not again after an officer changed a
number; a member cannot set `packOsPct`; a snapshot received carries both pack keys; Loot Master is on after the
one-time step and stays off when switched off later; the loot table does not open by itself for a member.

Acceptance: two test clients with different saved loot settings rank the same candidates the same way and charge
the same price.

### L2 — Hide what does not belong

Hide, each by the mildest means L0 found (a feature condition, a wrapped builder that returns early, a patch last):

| Where | Hidden |
|---|---|
| Loot > Rule | the model picker; the editors for answers, order, who decides and what the winner pays; bid settings; "Wishlist Auto-Council"; "Penalize Players Who Received Items This Lockout" and "Attendance tiebreaker" (they do nothing in this rule) |
| Loot > Accounts | the EPGP fields (base GP, minimum EP, GP of a chest piece, reference item level); weekly decay, its rounding and **Apply Decay**; cost to enter a roll and the share given back; counters, queues and bonus accounts; any mode switch |
| Loot > Lists | the whole sub-tab (wishlists, priorities, soft reserves) |
| Loot table and roll window | the columns for priority and wish; attendance only while a minimum attendance is set |
| Features | `wishlist` never opens; `dkp` keeps opening Loot > Points |
| Commands | `/amazing wish…`, `/amazing softres…`, `/amazing open wishlist` answer one line: "Not part of this guild's loot rules." |
| Elsewhere | the wishlist's tooltip lines; the **Import from Discord** button (`WishImport.lua`); in the search box an item result leads to the bank or nowhere, never to a wishlist |
| Raids > Cores | a core's Rule sub-tab and its points-pool setting |

Keep: the loot table, the roll window, the popup, **Award**, **Undo last award**, **Send to Disenchant**, the
trade queue, standings, movements, **Award**, **Charge**, **Award Raid**, the raid-end awards, the named reasons,
exceptions for special items, history, equity, export, `/amazing points`, `/amazing lm`, `/amazing lm undo`,
`/amazing equity`, `/amazing export`.

Tests: build the Loot window under the stub as a member and as an officer and assert that none of the hidden
labels is shown and every kept one is; the three commands answer the line and open nothing.

### L3 — The three screens

Rename the sub-tabs for the pack: "Rule" becomes **Rules**, "Accounts" becomes **Points**. History stays.

1. **A raider.** Loot > Rules opens on one card in plain words, built from the numbers in force by one pure
   function: what a boss kill pays, what an item costs for main spec and off spec, the cap, how the winner is
   found, whether a balance may go below zero, and decision G's sentence. Under it: the raider's own balance,
   earned, spent and place. The popup's answer buttons carry their price ("MS · 30", "OS · 15") and one line says
   "You have N points", if L0 item 5 found them missing.
2. **The master looter.** Roll window: player, answer, points, roll, and the reason line. Before the award a
   preview: "Anna pays 30, 80 → 50".
3. **An officer.** Loot > Points > settings shows exactly: points per boss and the automatic switch, points per
   raid, on time, late, stayed until the end, left early, the named reasons (with "Standby" ready-made, decision
   D), starting points, cost per item, off-spec price in %, cap, debt floor (empty = none). Loot > Rules >
   settings shows: time to answer, from which quality items are listed, disenchanter, bank character, minimum
   attendance for main spec, special items.

Texts are plain English, as the pack's other own strings. Tests: the rules card for three sets of numbers
(default; off spec 67 %, floor -30, cap 0; points per raid 20); the preview line; the settings page lists
exactly the named controls.

### L4 — Discord

- The `/wish` group and `/wishlist` are not registered unless `[loot] wishlists = true` in the bot's config
  (default false). `/dkp` and `/loot` stay. The archive tables stay; the companion is not changed.
- `docs/discord/MEMBERS.md`, `docs/collection/ADMIN.md`: the two commands that remain, the loot channel's setup,
  no wishlist text. Correct the two notes of section 3 item 15.
- Tests: the command list with and without the switch. Deploy the bot (`tools/deploy.ps1`).

### L5 — Points per player (decision 7)

Ask the admin to confirm before starting; the officers had no opinion.

- **A player** is a group of characters joined by the hub's alt links (`AltRoster:GetMain(key, links)`; since
  hub 1.39 each link is synced on its own with author and time). One function `LootPack.Owner(key)` returns the
  main's key, or the key itself.
- **Writes:** every points entry made on this client is made on the owner's key, at the lowest common point L0
  found (expected: where `Points:MakeEntry` and `Points:EarnEntry` take the key). The character that earned or
  paid is kept for display (an extra field if entries tolerate one, else in the reason).
- **Reads:** `Points:Get`, a candidate's balance in the loot master and the cap all resolve the owner.
  Standings show one row per player: the main's name and "+N" for the alts, their names in the tooltip.
- **Agreement between clients:** an entry carries the key its writer resolved; receivers apply it as written and
  never resolve again. Two clients with different alt tables still hold the same balances.
- **A link made later:** an officer action **Merge alts' points** moves what sits on an alt's own key to its
  main, as a pair of entries with ids derived from the alt's key and the entry they cancel, so two officers
  pressing it change nothing twice. Officers see a notice when a linked alt holds points of its own.
- **An unlink** moves nothing; an officer corrects by hand.
- A raid with two characters of one player pays that player once per award.
- Bot: `/dkp character:` for an alt answers with the main's balance and says so; the standings list players.
  The alt links reach the bot as `altlink` rows (`shared/schema.md` 8).
- Tests: owner of a main, an alt, an unlinked character; an award to an alt lands on the main; the cap counts
  the shared balance; merge twice equals merge once; two clients with different alt tables end equal; the bot's
  answer for an alt.

Known limit to tell the admin: a raider must link their alts (`/amazing myalts`) before their first raid on an
alt, and all officers must run the new pack, or points land on the character and wait for a merge.

### L6 — The loot round and the release

Add a round "Loot round" to `docs/dev/INGAME_TESTS.md`, each check with what to click and what to expect:

1. Alone: Settings > Diagnostics > Test functions show the popup, the loot table and the roll window.
2. A second account that touched no setting gets the popup.
3. Two raiders answer main spec with different balances; then with equal balances; one answers off spec.
4. The price charged for main spec and off spec; the balance below zero; the floor, if set.
5. **Undo last award** gives the points back.
6. The cap: an award above it is not added, and the history says so.
7. A boss kill pays by itself with the officer leading the raid. If it does not on Forever, write that into
   `docs/dev/API_FINDINGS.md` and the README: the raid lead presses **Award Raid**.
8. How the item reaches the winner: directly or by trade.
9. A member sees the rules card and their balance; none of the hidden things.
10. After a collector's `/reload`: `/dkp` and `/loot` in Discord, and the loot channel (D1 to D6).

Then: `docs/addon/README.md` (the players' loot section, the raid lead's steps), `docs/addon/CURSEFORGE.md`
(changelog), `STATUS.md`, `DECISIONS.md`. Released as the next pack version.

## 6. Known limits (tell the admin, do not hide them)

- **One award per boss for every raid size.** A boss pays 10 points to each of 10 or of 40 players, while the
  items it drops do not grow as fast. In the 40 most raiders may sit at the cap, and the roll decides. Watch
  earned against spent per raid in the first weeks; an award per raid size would be a later change.
- A raider on an older pack, or who switched Loot Master off, gets no popup; the master looter types their
  answer in.
- A changed number reaches another officer's client only when both were online since. Before a raid the lead
  can read the numbers in force on the rules card.
- "Bind-on-equip only for own use" is a rule for people: the addon cannot see what happens to an item later.
- What is hidden still exists in the saved data and in the code; a later decision can bring any of it back.
