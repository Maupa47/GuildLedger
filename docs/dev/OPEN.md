# What is not tested, not measured or not built yet

Written 2026-12-05 (after 0.9.0 was committed). The checks themselves are in `docs/dev/INGAME_TESTS.md` under the
names given here; `STATUS.md` says what each part is. Tick a line off by writing its result into INGAME_TESTS.md.

## 1. Before the first raid (Friday 2026-12-11)

**Run "Raid evening" (RE-1 to RE-20) in INGAME_TESTS.md; it stands for most rows below.** Guide: docs/addon/RAID_GUIDE.md.

Needs other players; the admin alone has checked what one account can.

| What | Checks | Who is needed |
|---|---|---|
| Raid sign-up: an officer receives it, receipts, withdraw, per character, below level 58, Raids switched off | O2-5 to O2-11 | one member + one officer |
| The reset day really is Wednesday on Forever | O2-12 (`/amazing selftest`, line `raidtracker.weekly_reset`) | any officer |
| Solver frames under 50 ms after the fix | O1-2 again (`/amazing` dev addon, `/amzorg 150`) | admin |
| Planning: numbers, nights, list, Approve lead, settings travel, catch-up after a login | O3-1 to O3-9 | two officers + a member with a sign-up |
| Propose, draft edits, Publish, calendar events, answers, Put in, Now widget | O4-1 to O4-12 | an officer + members with sign-ups (an approved lead, a tank, a healer on the same night) |
| Raid night: invite stepper, missing list, Close the night, counts, second night | O5-1 to O5-7 | in a group with seated raiders |
| 0.9.0 itself: the guided tour, roster columns, role icons, search, enchant whisper, orders, compat report, sign-up survives a reset, the archive holds the sign-ups | P9-1 to P9-9 (P9-1 to P9-1k for the tour) | admin; P9-9 needs a collector and the bot |
| Loot: one rule, prices, floors, only officers open the loot table | L1-1 to L1-9 | L1-7 and L1-8 need a raid |
| Loot screens: what is hidden | L2-1 to L2-6 | admin |
| Loot L5: points per player (Loot > Points > Alts) | L5-1 to L5-8 | L5-1 to L5-5 the admin alone |
| Loot L3: the rules page, settings, special items, price preview, unclaimed items, raid-night points | L3-1 to L3-9 | admin; L3-6 to L3-9 need a raid |

## 2. Not measured on WoW: Forever (each can change how a feature works)

| Question | Where it matters | How to find out |
|---|---|---|
| Does a raid unit's name carry the surname, and is it ever secret inside an instance? | the raid tracker's attendance (we read "came" from the group instead) | the loot/raid round, ORG_AUDIT item 9 |
| Does a boss kill reach the points' automatic award? | loot: 10 points per boss by themselves | L6 check 7; fallback: Award Raid |
| Is an item handed over directly or only by trade? | loot | L6 check 8 |
| Are `SetRaidSubgroup` / `SwapRaidSubgroup` protected? | the "arrange groups" step of the invite stepper | O5-2 |
| Does a 0.8.0 client show our calendar events with their note? | members who did not update | O4-12 |

## 3. Discord, the bot and the collectors (after deploying)

| What | Checks |
|---|---|
| Fixes from the community round (refused link codes explained, `/linkapprove` in time, `/main`, role panel) | F0-1 to F0-5 |
| Community round left over | C9, C13 to C18 |
| Loot outside the game (bot + companion) | D0 to D5 |
| Easy collector setup (packages, self-update, autostart) | E1 to E8 |
| The archive receives raid sign-ups, weeks and counts | P9-9 |
| Character and profession forum rounds run into Discord's edit limit (HTTP 429) | noted only; slows those rounds |

## 4. Older rounds still marked pending

Hub round U3 (GuildOS 1.40.0); UI redesign R2 and R3 to R5; other addons K3/K4 (with the lab); the damage meter
probe (temporary, probably no longer needed).

## 5. Still to build

| Part | What | Notes |
|---|---|---|
| Sign-up 2 F2 to F5 | the Discord sign-up conversation, roles, character display, guides | paused by the admin on 2026-12-01 |
| Tour | the guided tour | built for 0.9.1 (2026-12-05); checks P9-1 to P9-1k |

## 6. Questions waiting for an answer

- **Loot floor:** today a guild member at -30 or below cannot ask for items, at -29 they can (and may fall to -59).
  Should -30 instead be a hard limit, so an item that would take someone below -30 cannot be won? (officers)
- **Discord server tags:** a bot cannot give Discord's own guild tags; it could reward wearing one with a role. Wanted?
- **Hub first-run wizard:** its texts still mention choosing a loot model and wishlists (upstream's). Change them?

## 7. Releasing 0.9.4 (contains 0.9.1 to 0.9.3)

In this order: commit and push; deploy the bot (`tools/deploy.ps1`); push the tag `v0.9.4` (the officers' companions then
update themselves: never before the bot is deployed); upload `dist\Amazing-Forever-Guild-Pack-0.9.4.zip` to CurseForge
with the changelogs of every version not uploaded yet. All officers update before the first raid.

## 8. Guest mode (built for 0.9.3 on 2026-12-08, not tested in game)

Checks P11-1 to P11-12 (docs/dev/INGAME_TESTS.md); P11-1 to P11-4 need only a character outside the guild.
Not measured on Forever: addon messages in a party, hidden whispers between players of different guilds, how names
with a surname must be written there, the loot popup for a guest, the invite step for a guest.

## 9. Item and recipe database (built for 0.9.4 on 2026-12-08, not tested in game)

Checks B0-1 to B6-2 (docs/dev/INGAME_TESTS.md). Drop sources are empty until the first raid or dungeon. **Deploy the
bot before the companion 0.9.4 is released.** Not built: the comparison with a loot addon (B8, optional) and a CI job
that checks for new game data by itself (ask the admin first). Decision D (members share drops in game): no for now.
