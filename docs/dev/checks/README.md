# In-game checks

Checks that need the game (or Discord, or an officer's PC), one file per feature. Each file holds only the
rounds that are not finished yet; a round whose every check passed moves whole to
[../archive/checks-done-2026.md](../archive/checks-done-2026.md). Until cleanup C5 (2026-12-14) all rounds were in
one file, INGAME_TESTS.md; the check ids were kept. Ids repeat across rounds (CP, H, B, M, C, R, G): name
the round with the id. The 15-minute round after every change is [../SMOKE_TEST.md](../SMOKE_TEST.md).

| File | Open rounds |
|---|---|
| [crafts.md](crafts.md) | DB raid items and where they drop (DB-1 to DB-6), SK sort the recipes by skill (SK-1 to SK-7) |
| [wishes.md](wishes.md) | WL wishlists in the game and on the website (WL-1 to WL-13); WR filters, search, 60 wishes, regular ask (WR-1 to WR-12); WG the Loot tab and guests (WG-1 to WG-14); SR soft reserves (SR-1 to SR-15) |
| [collection.md](collection.md) | CF the companion as one file (CF-1 to CF-11); loot outside the game (D0 to D8), easy collector setup (E1 to E8) |
| [discord.md](discord.md) | community round 0.7.0 (C0 to C18), sign-up 2 F0, sign-up round 2 (S0 to S20), DR the bot's raid posts, RC raid channels and raid messages (RC-1 to RC-12) |
| [loot.md](loot.md) | RO the rolls reach everybody (RO-1 to RO-9); BI bidding, 60 and 40 (BI-1 to BI-14); LL a raid loot leader (LL-1 to LL-9); VL Veterans and the raid's lead (VL-1 to VL-11) |
| [raidlead.md](raidlead.md) | RW the raid lead window (RW-1 to RW-20) |
| [looks.md](looks.md) | LK1 the three looks on trial (NL-1 to NL-11); RN Raid night by role (RN-1 to RN-6) |
| [roster.md](roster.md) | RM no rank changes in the member menu (RM-1, RM-2) |
| [raids.md](raids.md) | VR a raid without an officer is reported (VR-1 to VR-11); EX numbers by date and the second night (EX-1 to EX-9); UN unusual sign-ups (UN-1 to UN-8); NS no-shows until worked off (NS-1 to NS-3); SV Save where you look, calendar and This week (SV-1 to SV-10); TB fewer tabs, "Call /roll", Shift + click on loot (TB-1 to TB-11); SU the sign-up in steps (SU-1 to SU-14); OP all on one page, a raid's own time (OP-1 to OP-12); DT60 single dates and 12 weeks (DT60-1 to DT60-6); AL one sign-up for all characters (AL-1 to AL-12); DN a seat given back is not "sat out" (DN-1); NR the record of a raid night (NR-1 to NR-3); DT Leadership > Data (DT-1 to DT-9); RW strikes in the roster (RW-1 to RW-5) |
| [settings.md](settings.md) | OP the page Settings > Officers (OP-1 to OP-12); DT60 single dates and 12 weeks (DT60-1 to DT60-6) |
| [tour.md](tour.md) | ST the Start here list, the practice roll, "Help" on every page (ST-1 to ST-32) |
| [web.md](web.md) | WP the week as a picture (WP-1 to WP-6); the guild website: W1 first deploy (W11, W17, W19 left), W7 the roster builder with hours and style (W80 to W85), W8 the website behind the Discord sign-in (W86 to W95), W9 the points entries with names (W96, W97), W10 the officers' Data page (W98, W99), W11 strikes in the roster builder (W100 to W102), SW the sign-up in steps (SW-1 to SW-9) |

The hub's other files (hub, now, compat) have no open round: all their earlier rounds passed on
2026-12-24 (admin: tested the addon over several days, everything worked) and are in the archive. The few rows of
those rounds that need the bot or Discord are listed in `docs/dev/OPEN.md` section 3.

**A new round** goes into the feature's file (a new file for a new feature, plus a row here): numbered checks, each
one click by click with the expected result, and a "Result:" line. `docs/dev/OPEN.md` names what is still open.

Also open in [discord.md](discord.md): round IK, the instant link with a matching key (IK-1 to IK-7, 0.16.0); round LK, link codes without an officer (LK-1 to LK-5, 0.15.0); round LW, the linking week (LW-1 to LW-8), before the announcement.
