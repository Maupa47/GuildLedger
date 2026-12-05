# What is not tested, not measured or not built yet

Written 2026-12-05 (after 0.9.0 was committed). The checks themselves are in `docs/dev/INGAME_TESTS.md` under the
names given here; `STATUS.md` says what each part is. Tick a line off by writing its result into INGAME_TESTS.md.

## 1. Before the first raid week (published Monday 2026-12-07, raids from Wednesday 2026-12-09)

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
| Loot outside the game (bot + companion) | D1 to D8 (D7 and `shared/schema.md` 7 still say the in-game wishlist import is not built; fix in L4) |
| Easy collector setup (packages, self-update, autostart) | E1 to E8 |
| The archive receives raid sign-ups, weeks and counts | P9-9 |
| Character and profession forum rounds run into Discord's edit limit (HTTP 429) | noted only; slows those rounds |

## 4. Older rounds still marked pending

Hub round U3 (GuildOS 1.40.0); UI redesign R2 and R3 to R5; other addons K3/K4 (with the lab); the damage meter
probe (temporary, probably no longer needed).

## 5. Still to build

| Part | What | Notes |
|---|---|---|
| Loot L3 | the rules card for raiders, the price preview before an award, the settings pages (off-spec %, floors, Standby), the guild's own list of special items, a prompt for items nobody asked for | the hub's exceptions are ignored since L1 |
| Loot L4 | Discord: `/wish` and `/wishlist` only behind a switch; docs for `/dkp` and `/loot`; correct D7 and schema 7 | deploy the bot afterwards |
| Loot L5 | points per player (alts share one balance) | **ask the admin first** |
| Loot L6 | the loot round in game, guides, release | |
| Raids O6 | guides for raiders, raid leads and officers; the organisation round; release notes | |
| Sign-up 2 F2 to F5 | the Discord sign-up conversation, roles, character display, guides | paused by the admin on 2026-12-01 |
| Tour | the guided tour | built for 0.9.1 (2026-12-05); checks P9-1 to P9-1k |

## 6. Questions waiting for an answer

- **Loot floor:** today a guild member at -30 or below cannot ask for items, at -29 they can (and may fall to -59).
  Should -30 instead be a hard limit, so an item that would take someone below -30 cannot be won? (officers)
- **Discord server tags:** a bot cannot give Discord's own guild tags; it could reward wearing one with a role. Wanted?
- **Points per player (L5):** start it, or wait until after the first raid weeks?
- **Hub first-run wizard:** its texts still mention choosing a loot model and wishlists (upstream's). Change them?

## 7. Release steps left for 0.9.1

Tag `v0.9.1` and push the tag, upload `dist\Amazing-Forever-Guild-Pack-0.9.1.zip` to CurseForge with the 0.9.1
changelog (docs/addon/CURSEFORGE.md). 0.9.0 is published.
