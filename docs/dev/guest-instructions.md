# Guest mode: plan (2026-12-05)

Asked by the admin on 2026-12-05; answers in `docs/dev/DECISIONS.md` (2026-12-05, "Guest mode").

**Goal.** A player outside the guild who raids with us installs the pack and can sign up for raids, see their raids
and see their points. Everything else of the hub stays hidden, and the hub does not take over the guild key (J opens
the game's own window).

## Decisions (admin, 2026-12-05)

1. Route: while the guest is in a party or raid with a guild member who has the hub, the sign-up travels over the
   group's addon channel, and that member's hub passes it on to the officers (the existing `org` relay). The
   guest's hub remembers the officers it saw in the group and later sends changes to them directly (hidden addon
   whisper).
2. An officer accepts a new guest once. Until then the guest shows in Planning as "guest, waiting".
3. Guests only fill seats the guild cannot fill (Raids 11).
4. Guests are in the points system as outsiders (Loot B: floor 0, start 30).

## What has to be found out first (G0, audit, no game needed)

- How the hub behaves with `IsInGuild()` false: which modules start, which tabs show, what errors (lupa run with
  no guild). Which tabs a guest keeps: Raids > Organisation (My sign-up, This week) and Loot > Points (own line).
- The guild key: how the hub takes over J (`autoOpen`-like setting) and how to leave it to the game for a guest.
- `Compat.AllowedOutbound`: today whispers and addon whispers go to guild members only. A guest needs addon
  whispers to the officers it learned; a member's hub needs the group channel. Both must stay narrow.
- (Settled 2026-12-08: the guild is the one named "Amazing", fixed in the pack.) Which guild is "ours" for a guest: learned from the group (a member's hub says its guild); a guest grouped with
  hub users of two guilds keeps the one whose officer accepted them.
- The solver: how to mark guests so they only fill seats left empty (OrgSolver.lua, OrgPool.lua).
- Loot: how an outsider's points are read and shown today (LootPack.lua, AnswerFor).

## Phases (stop after each for in-game checks)

| Phase | What |
|---|---|
| G0 | The audit above, written to `docs/addon/GUEST_AUDIT.md` (done 2026-12-06; questions for the admin there) |
| G1 (built 2026-12-08) | Guest hub: detection, everything hidden except sign-up, This week and own points; J left to the game; a short guest tour |
| G2 (built 2026-12-08) | Transport: group channel both ways (sign-up, receipts, the guest's raids and points), relay by members, officers remembered, direct addon whispers to them; budgets in `shared/schema.md` 5b |
| G3 (built 2026-12-08) | Officers: "guest, waiting" and Accept in Planning; guests only fill empty seats; guests in the archive (companion/bot rows) |
| G4 | In-game round with a real guest; guides; release |

Needs two players for every check from G2 on: a guest (a character outside the guild) and a member or officer.
