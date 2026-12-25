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
| [web.md](web.md) | the guild website: W1 first deploy (W11, W17, W19 left), W3 emblem, pictures, one shape (W34 to W40), W4 phone roster, newest first, search previews (W41 to W53), W6 from the game onto the website (W69 to W79, needs the game) |

The hub's files (hub, now, compat, raids, loot, roster, crafts) have no open round: all their rounds passed on
2026-12-24 (admin: tested the addon over several days, everything worked) and are in the archive. The few rows of
those rounds that need the bot or Discord are listed in `docs/dev/OPEN.md` section 3.

**A new round** goes into the feature's file (a new file for a new feature, plus a row here): numbered checks, each
one click by click with the expected result, and a "Result:" line. `docs/dev/OPEN.md` names what is still open.

Also open in [discord.md](discord.md): round LW, the linking week (LW-1 to LW-8), before the announcement.
