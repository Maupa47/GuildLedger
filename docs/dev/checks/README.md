# In-game checks

Checks that need the game (or Discord, or an officer's PC), one file per feature. Each file holds only the
rounds that are not finished yet; a round whose every check passed moves whole to
[../archive/checks-done-2026.md](../archive/checks-done-2026.md). Until cleanup C5 (2026-12-14) all rounds were in
one file, INGAME_TESTS.md; the check ids were kept. Ids repeat across rounds (CP, H, B, M, C, R, G): name
the round with the id. The 15-minute round after every change is [../SMOKE_TEST.md](../SMOKE_TEST.md).

| File | Open rounds |
|---|---|
| [collection.md](collection.md) | loot outside the game (D0 to D8), easy collector setup (E1 to E8) |
| [discord.md](discord.md) | community round 0.7.0 (C0 to C18), sign-up 2 F0, sign-up round 2 (S0 to S20), DR the bot's raid posts |
| [hub.md](hub.md) | rounds across the hub: U3 (H13, H17, H18 and U3c), 0.9.0 before distributing (P9), 0.9.2 fixes (P10), V1 display faults and answer colours, ND the December notes, RX 0.13.0 beside 0.11.0 |
| [now.md](now.md) | Now page as widgets: W12 and round W-b (W13 to W17) |
| [compat.md](compat.md) | other addons K3 and K4 (K-5 to K-7) |
| [raids.md](raids.md) | raid organisation O1 to O5, the raid evening (L6 and O6, with the loot round), OF correct a sign-up and the draft by hand |
| [loot.md](loot.md) | loot L1, L2, L3, L5, PS points between officers, LR highest roll and everybody's rolls (the raid evening's loot round is in raids.md) |
| [roster.md](roster.md) | 0.9.3 guests (P11) |
| [crafts.md](crafts.md) | 0.9.4 the item and recipe database (B0 to B6) |

**A new round** goes into the feature's file (a new file for a new feature, plus a row here): numbered checks, each
one click by click with the expected result, and a "Result:" line. `docs/dev/OPEN.md` names what is still open.
