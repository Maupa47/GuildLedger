# What is not tested, not measured or not built yet

Written 2026-12-05 (after 0.9.0 was committed). The checks themselves are in `docs/dev/checks/<feature>.md` under the
names given here (list: [checks/README.md](checks/README.md)); `STATUS.md` says what each part is. Tick a line off by
writing its result into the round; a finished round moves to `docs/dev/archive/checks-done-2026.md`.

## 1. The addon's in-game rounds

All passed on 2026-12-24 (admin: "tested the addon over the last few days and everything worked"): every round
that was open in `checks/hub.md`, `now.md`, `compat.md`, `raids.md`, `loot.md`, `roster.md` and `crafts.md` (U3,
P9, P10, V1, ND, RX, W, K3/K4, O1 to O5, the raid evening RE, OF, L1, L2, L3, L5, PS, LR, P11, B0 to B6). They are
in `archive/checks-done-2026.md`; the rows were not reported one by one. What they asked to write down and was not
(numbers, near or far) stays in section 2 and section 12; their rows that need the bot or Discord are in section 3.

## 2. Not measured on WoW: Forever (each can change how a feature works)

The rounds named in the last column passed on 2026-12-24 (section 1), but these answers were not written down: they
are still open. The check ids now point into `archive/checks-done-2026.md`.

| Question | Where it matters | How to find out |
|---|---|---|
| Does a raid unit's name carry the surname, and is it ever secret inside an instance? | the raid tracker's attendance (we read "came" from the group instead) | the loot/raid round, ORG_AUDIT item 9 |
| Does a boss kill reach the points' automatic award? | loot: 10 points per boss by themselves | L6 check 7; fallback: Award Raid |
| Is an item handed over directly or only by trade? | loot | L6 check 8 |
| Are `SetRaidSubgroup` / `SwapRaidSubgroup` protected? | the "arrange groups" step of the invite stepper | O5-2 |
| Does a 0.8.0 client show our calendar events with their note? | members who did not update | O4-12 |
| What does result 9 of `SendAddonMessage` mean, and when does it come? `/amazing errors` shows "Addon message on GUILD was not sent (result 9)" (0.9.5 ×10; 0.9.6 ×3, last 2026-12-12, seen in CW7, already there before cleanup C3 step 3b; again in a raid on 2026-12-13 on the 3e build, ×8, last 15:58, CM9; ×12, last 2026-12-14 14:26, in the report sent with the C4b Compat checks) and on WHISPER (0.9.0 ×4); `SPEC_GUILDLEDGER.md` 2 names only 0, 3, 8 and 11 | the hub's addon messages: such a message is dropped, not retried, and the reason recorded once per session (`Core/Compat.lua` `onResult`), so ×3 means three sessions, not three messages | note what you were doing when the count goes up (raid, zone change, many members online) |
| What does the game's own damage meter (`C_DamageMeter`) give an addon after a fight: are other players' names and amounts readable or secret, and does `ENCOUNTER_END` give the boss? Never measured: the probe `GLMeterProbe` (checks M1 to M6) was deleted unrun in cleanup C3 step 4 (2026-12-14). Until it is measured nothing may use `C_DamageMeter` (CLAUDE.md hard rule 1) | a guild damage meter for Discord (feature request 2026-11-17) | restore the probe with `git checkout b7545a2 -- addon/GLMeterProbe`, install it, run M1 to M6 (archive/checks-done-2026.md, "Damage meter probe") |
| What did the game forbid in "ADDON_ACTION_FORBIDDEN: AmazingHub tried UNKNOWN()"? Seen once on 2026-12-13 on the 3b build (main after PR #7, with the alliance still in it), in a raid group, shown right after "… has joined the raid group". Again on 2026-12-13 on the 3e build (alliance, recruiting network and the hub's map gone), in a raid, ×5, last 16:06 (CM9), next to "result 9" ×8: so none of the removed groups caused it. ×8, last 2026-12-14 13:50, in the report sent with the C4b Compat checks. The game names no function ("UNKNOWN()" is its own text; `Core/Probe.lua` records the event's two values as they come). Earlier only "tried Invite()" (0.9.0 ×1) | a protected action the game blamed on the hub (or taint the hub spread to Blizzard's raid code); the action did not happen | note whether it comes again, when (someone joining, in combat, a ready check, the Raid night button) and on which build; `/amazing errors` shows its count and version |

## 3. Discord, the bot and the collectors (after deploying)

| What | Checks |
|---|---|
| Fixes from the community round (refused link codes explained, `/linkapprove` in time, `/main`, role panel) | F0-1 to F0-5 |
| Community round left over | C9, C13 to C18 |
| Loot outside the game (bot + companion) | D0 to D5 |
| Easy collector setup (packages, self-update, autostart) | E1 to E8 |
| The companion as one file (your PC, then an officer's) | CF-1 to CF-11 |
| The archive receives raid sign-ups, weeks and counts | P9-9 |
| Left over from the addon rounds that passed on 2026-12-24 (they need the bot, a collector or Discord; the rows are in `archive/checks-done-2026.md`): `/dkp`, `/loot`, `/catalog status` and the loot channel after a raid; `/dkp` for an alt; the catalog's sources and the raid's awards; `/item` and `/craft`; a member's error report in the daily `#gl-ops` report (needs monitoring on) | RE-20, L5-8, B3-1, B3-2, B6-1, B6-2, K-6 |
| Character and profession forum rounds run into Discord's edit limit (HTTP 429) | noted only; slows those rounds |

## 4. Older rounds still marked pending

None in the game since 2026-12-24: hub round U3, the Now page's W12 and round W-b, other addons K3/K4 passed with
the rest (section 1). Every open round is listed in [checks/README.md](checks/README.md). Closed in cleanup C5 (2026-12-14): UI redesign R2 and R3 to R5 were replaced
by A1 to A22, which passed; the damage meter probe was deleted unrun in C3 step 4 (its question is in section 2);
rounds with no result recorded were archived as they are (phase 7, test round 2, the pack round, the Bridge round,
C3 step 3a's CG1 to CG7: admin's go), in `archive/checks-done-2026.md`.

Cleanup C3's closing round: SMOKE_TEST passed on 2026-12-14; the two-client test (0.9.6 and the cleaned build
online together) passed on 2026-12-15 as round RV1 to RV6 (`archive/checks-done-2026.md`, "Release 0.10.0").

## 5. Still to build

| Part | What | Notes |
|---|---|---|
| Sign-up 2 | built, **off until `/setup signup state:on`**; safe to deploy | docs/discord/SERVER.md 3, round S0 to S20 |
| Hub display faults of 2026-12-15, fixed; round V1 passed in game 2026-12-24 | Modern: a popup without background, footer links and Settings sub-tabs too narrow on a font's first use, the sign-up's rules touching the boxes. Both: sign-up in a narrow window, Loot > Rules and a dragged window, scroll bars cut on the right. Classic: the chosen UI scale, section bars and number boxes, black corners. Left as it is (admin): the title's online count is cut in a narrow window. Same risk as the footer, not touched (the sub-tabs of Crafts, Guild and Leadership are among them; right in the admin's screenshots): widths measured once in `FeaturePanels.lua`, `GroupsPanel.lua`, `CommunityPanel.lua`, `ManagementPanel.lua`, `Agora.lua`, `Dashboard.lua`, `Helpers.lua` (`fitToLabel`, badge, metric chip) | archive/checks-done-2026.md, V1 |
| UI preview | compared with the game 2026-12-15, both looks. Not compared: a small screen (`--scale 1`), Crafts, Bank, Guild, Groups, Leadership, Ledger | tools/ui-preview/README.md |
| Tutorial | the Start here list, the practice roll, the "?" (part 1, 2026-12-26; replaces the guided tour) | round ST in docs/dev/checks/tour.md. Wishlist lesson and the officers' two entries built 2026-12-26 (part 2); the search and the Crafts tab 2027-01-01. Before the release three members try it |
| Leadership > Audit Log | fix: every refresh makes new rows and only hides the old ones (`ManagementPanel.lua` `BuildLogSub`, `ClearContent`), until `{ content:GetChildren() }` overflows the stack; reuse the rows as Ranks does (`MakeVirtualList`, #371) | `/amazing compat`: "ManagementPanel ×7, stack overflow", last 2026-12-14 18:06, on a cleanup build; the same code is in 0.9.6 (the cleanup did not change it), the removed Engagement tab had the same fault (1426× on 7/11) |

## 6. Questions waiting for an answer

The full sheet, open and answered: [QUESTIONS.md](QUESTIONS.md).

- **After the test of 2026-12-24:** questions 17 to 24 of [QUESTIONS.md](QUESTIONS.md) (the two-version round, guests, the button bar, the bot's version, four things to write down at the next raid).
- **Discord server tags:** a bot cannot give Discord's own guild tags; it could reward wearing one with a role. Wanted?

## 7. Releasing

**0.16.0** also carries the instant link with a matching key (2026-12-29): deploy the bot before the companion's tag, then
round IK (`docs/dev/checks/discord.md`). Not measured in game yet: whether `UnitFullName` gives exactly the member list's
name for every character (a wrong name only means the key does not match; the old way still links).

**0.15.0** (link codes kept while no officer is online; the bot reads late `!link` lines) is on
CurseForge, the bot is deployed, the GitHub release `v0.15.0` is out (2026-12-25). Left: round LK (`docs/dev/checks/discord.md`).

**0.14.0** (website sign-ups, raid weeks and seat answers in the game) is on CurseForge (admin, said 2026-12-25);
the GitHub release `v0.14.0` too (2026-12-25), after the bot was deployed. Nothing left.

0.13.0 is on CurseForge (admin, said 2026-12-24); the GitHub release `v0.13.0` too (2026-12-24); the bot is not deployed yet. Its rounds ND, V1 and RX passed on 2026-12-24 with all the addon's
rounds (RX, a 0.11.0 client beside 0.13.0, only in the admin's general answer, not reported as its own run). The order: merge; deploy the bot
(`tools/deploy.ps1`); push the tag (the officers' companions then update themselves: never before the bot is
deployed); upload the Pack zip to CurseForge. Details: the skill `release-pack`.

## 8. Guest mode (built for 0.9.3 on 2026-12-08, tested in game 2026-12-24)

Checks P11-1 to P11-12 passed on 2026-12-24 (section 1; archive/checks-done-2026.md). Not written down, so still
not measured on Forever: addon messages in a party, hidden whispers between players of different guilds, how names
with a surname must be written there, the loot popup for a guest, the invite step for a guest.

## 9. Item and recipe database (built for 0.9.4 on 2026-12-08, tested in game 2026-12-24)

Checks B0-1 to B5-6 passed on 2026-12-24 (section 1); the Discord ones (B3-1, B3-2, B6-1, B6-2) are in section 3. Drop sources are empty until the first raid or dungeon. **Deploy the
bot before the companion 0.9.4 is released.** Not built: the comparison with a loot addon (B8, optional) and a CI job
that checks for new game data by itself (ask the admin first). Decision D (members share drops in game): yes, built (DropShare.lua).

2026-12-26: rebuilt on build 1.60.1.71619 with the open raids' drops from public lists. Open: round DB (`checks/crafts.md`);
`/catalog export` was never merged (`seen.json` is empty); raid items have no quality or item level in the database
(`docs/dev/DATABASE.md`): the client could be asked for them in game (not built); `GroupActivities.lua` gives Hyjal
Summit and The Barrow Deeps 40 players, public guides say 20 and 10.

## 10. Carried over from STATUS.md (2026-12-12)

The version notes and the old "Next steps" of `STATUS.md` moved to `docs/dev/archive/DONE-2026.md`; what they still
had open and this file did not list:

| What | Checks or where |
|---|---|
| 0.9.2: hub whispers open the hub's own box, member picker "I would like to raid with", tour fixes | P10-1 to P10-10 passed 2026-12-24 |
| 0.9.5: closed nights, who is left out, data editor `/amzfix`, raids only for those seated, date order, short alt tag | C10 to C14 in `docs/dev/TEST_NOW.md` (not the community round's C10 to C14): ok 2026-12-24 |
| 0.9.6: officers are ranks 0 to 3 | C15 in `docs/dev/TEST_NOW.md`: ok 2026-12-24 |
| Community round, the rest | C0 to C18 (checks/discord.md, "Community round 0.7.0"); section 3 lists C9, C13 to C18 |
| Other addons in game | K-1 to K-7 passed 2026-12-24, except K-6's Discord half (section 3) |
| Officers: `/collector invite` for the two officers (the bot needs *Manage Webhooks* in `#gl-ingest`) | ADMIN.md section 3 |
| Monitoring: `#gl-ops` webhook (`[ops] webhook` is empty) | ADMIN.md section 5 |

## 11. Raid and loot wishes (built and tested in game 2026-12-15, 0.11.0)

| What | Checks or where |
|---|---|
| Rounds RW, RW2 and L7 all passed (admin, 2026-12-15, 0.11.0 build); still open: a client of 0.10.0 beside 0.11.0 (needs a second PC) | docs/dev/archive/checks-done-2026.md |
| Raids are 3 hours: this version reads a stored 2 as 3; an officer's client of this version writes 3 into the officers' settings once (when they arrive, or after answering a member), so 0.10.0 clients show 3 too; until then a 0.10.0 client shows 20:00 to 22:00. A guild where no officer ever saved the settings has none to change: there clients of 0.10.0 still say 2 until an officer saves them once | RW-12 |
| A plan republished by an officer on pack 0.10.0 drops each raid's own start hour (`st`): its calendar events go back to the guild's time. All officers should update | shared/schema.md 8 |
| A raid whose hours run past midnight (window starting 00:00 to 05:00) is dated the next day in the calendar; not seen in game | RW-13 |
| A tank or healer with one role (allowed since the second 2026-12-15 row): a client of 0.10.0 refuses such a sign-up, so an officer on 0.10.0 does not see it. All officers should update | RW2-2 |

## 12. The December notes (built 2026-12-15 for 0.13.0, tested in game 2026-12-24)

| What | Checks or where |
|---|---|
| Round ND (the hub) passed 2026-12-24; round DR (the bot's raid posts) still open | archive/checks-done-2026.md, docs/dev/checks/discord.md |
| Not measured: do the loot lines of other raid members (`CHAT_MSG_LOOT`) reach us in a raid, from how far, and is the name in them the first name or with the surname? Without them the drop list holds what this player's own loot window showed, with "not seen" for who got it | ND-12 |
| Not measured: `C_AddOns.IsAddOnLoaded` with DBM's and BigWigs' folder names (`DBM-Core`, `BigWigs`) on this client | ND-14 |
| After a game crash or a killed client no logout is seen, so the login window can tell that session's news once more | known limit |
| Officers on 0.11.0: they plan with the first of the three names only, and date a raid starting 06:00 to 09:00 a day early. All officers should update | shared/schema.md 8 |
| A member on 0.11.0 who had switched their tag off keeps it off until they update | ND-5 |
| Modern's colours: the game's own art and a few small text boxes keep their colour | ND-16 |
| The calendar's "New Event" as an officer (admin's note): the code lets ranks 0 to 3 create events since 0.9.6, before that only ranks 0 and 1; tested now for rank 3. Possible cause left: a client where somebody once set the officer ranks keeps that older number (it was stamped and travels) until an officer sets it again in Settings > Guild rules; only the guild master's client sends 3 by itself, and only when its own number differs. If it still fails in game: which button, which message, which ranks are ticked? | ND-17 |
| A Discord message to players who are moved after publishing: not decided (today: the Raid News card) | DECISIONS 2026-12-15 |

## 13. Sync, sign-ups and the draft (built 2026-12-16 for 0.13.0; short in-game round passed the same day)

| What | Checks or where |
|---|---|
| Rounds OF (sign-ups and draft) and PS (points between officers): passed 2026-12-24 | archive/checks-done-2026.md |
| All officers must update together: an officer on 0.11.0 who changes a loot setting still sends their whole list of points and overwrites the others on 0.11.0; clients of 0.13.0 merge it and lose nothing | PS-8 |
| A loot setting changed by an officer on 0.11.0 may not reach the officers on 0.13.0 (its revision counter is too low); change it again on 0.13.0. Tried on this PC with the real code of both versions: points stay, no error | RX8 |
| Points that were already overwritten on every officer's PC do not come back; an officer corrects them by hand (Loot > Points) | known limit |
| Only the balances catch up. The list of point movements and the loot history have no catch-up: who was offline does not see those lines | known limit |
| Two officers who each missed a different award of the same player: the row with more earned and spent wins, the other award is missing from it | known limit; correct by hand |
| A member on 0.11.0 does not see an officer's change on their own "My sign-up"; officers see the changed one, until the member saves or confirms the old one | OF-14 |
| A player taken off the sign-up stays in plans already published, until an officer changes the plan; the note under the list names the raids | OF-5 |
| luacheck did not run on the PC this was built on (not installed); CI runs it on the pull request. A new warning there must be fixed before merging | tools/luacheck-baseline.py |

## 14. The highest roll wins, everybody sees the rolls, calendar from Monday (built 2026-12-20 for 0.13.0, tested in game 2026-12-24)

| What | Checks or where |
|---|---|
| The whole round passed 2026-12-24 | archive/checks-done-2026.md, LR |
| The loot master's addon picks the winner: a loot master on 0.11.0 still gives items by points first | known limit; all officers update together |
| The 20-point refusal: a test on the real answer path gives exactly "[Loot] Ann: not in this roll (20 points; needs 30)" with the old code when the loot master's addon reads the name without the surname and the points were kept under that short name; the new code lets the member roll. Round LR passed on 2026-12-24 (the line itself was not reported); a member floor saved as 0 would give the same line | LR-10 |
| A player outside the guild who shares a member's first name gets the member's floor (-30) | known limit |
| Rolls typed with /roll are not in the live list (they have no echo) | known limit |
| The list and the item card's rolls show only raids this PC was in; nothing is shared between PCs (admin's choice) | known limit |
| luacheck did not run on this PC; CI runs it on the pull request | tools/luacheck-baseline.py |

## 15. The website (live since 2026-12-24; round 3 of 2026-12-25 not deployed)

Spec: `docs/dev/WEB_SPEC.md`. Checks: `docs/dev/checks/web.md`: W11, W17, W19 of round W1, round W2's answers, then round W3 (no game needed).

| Open | Why | How it closes |
|---|---|---|
| The door (2026-12-25): who is on the Discord server | the website reads the bot's `server_members`. Until the bot with that table runs, it lets in whom the bot knows (link, claim, guest, linking week): a Guild Member the bot has no row for sees the page with the invite. Bot and website were deployed together on 2026-12-25 | round W8 (W92: a Guild Member without a character gets in or sees "One step left") |
| Cloudflare in front of the server | asked 2026-12-25 with the door (protection against floods), not answered | the admin's word |
| Route into the game (sign-ups, weeks, answers) | round W5 passed 2026-12-25. Left: does an update through CurseForge put the empty `Inbox.lua` back (the companion then writes it again within 5 minutes)? | the first pack update after 0.14.0 on an officer's PC |
| Routes into Discord (mirror, messages, raid channels) | not built: switches in `/admin`, off | `docs/dev/WEB_ROUND_BOT.md` |
| Votes seen by two collectors | round W6 passed 2026-12-25. Left: a vote has no time, so when two collectors saw different votes of one member, the row uploaded last counts | somebody reports a wrong count |
| The website's planner against the hub's Propose | the same week for the same sign-ups since 2026-12-25 (tests). The archive does not hold: the officers' planner settings (the website uses the defaults), the approved leads (everybody who offered counts), pins, closed nights, who was away for two weeks, accepted guests (seated by hand) | round W7; uploading settings and leads when an officer misses them |
| Calendar button on Brave for Android | W14: `webcal://` opened nothing there. Two more ways were added (Google Calendar link, file download); neither could be tried here on a real phone | W27 |
| Shapes of the real archive | Crafts crashed on the live site because the made-up guild had the wrong shapes for professions, chat streams and class words. The made-up guild now copies what the live site showed; tables the live test did not touch may still differ | W21 to W25; any error page: paste its address |
| Roster columns the admin named and the archive does not hold | race, zone, item level, public and officer note are not uploaded | bot round (upload), addon round |
| A character's picture from Blizzard | the sheet's real proportions were read off one screenshot (figure about half the sheet's height, a little below the middle) and tried on a stand-in; the build machine cannot fetch the real picture. `--doll-zoom` in `parts.css` sets it | W37 |
| Classic against the game | the frames, the red button and the tabs are drawn to match, the font is a look-alike (Philosopher); how close it feels is the admin's eye | W31 |
| `docs/dev/DECISIONS.md` summary | longer than its 80 lines since the website's rows (about 100) | the admin's word on what to shorten |
| Left out of the build | push, 3D, auction prices, roster from Blizzard, Discord gallery import, heat map, raid briefing, points changes by officers, languages | `WEB_SPEC.md` 12; each on the admin's word |

## 16. Item database and wishlists (built 2026-12-26, not released)

- Rounds DB (`docs/dev/checks/crafts.md`), WL, WR and WG (`docs/dev/checks/wishes.md`).
- Guests have no wishlist on the website: it knows a guest's Discord name, not their character.
- Who can wear what comes from public guides (`WearRules.lua`); not measured. Unsure: a second weapon for shamans.
- To confirm by the admin: the whole guild sees every wishlist (Claude's choice).
- Raid sizes: the game's group list (`Data/GroupActivities.lua`) gives Hyjal Summit and The Barrow Deeps 40 players, public
  guides say 20 and 10. Not measured; nothing was changed.

## Cleanup leftovers

Things a cleanup phase left on purpose, with the reason (`docs/dev/archive/cleanup-instructions.md` section 5 item 8).

- C1 (2026-12-12), **closed in C2**: the old `docs/dev/<name>-instructions.md` paths in Lua comments now read
  `docs/dev/archive/…`. Kept on purpose: "CLAUDE.md 2/5.x" in 12 GuildLedger comments and 2 test docstrings (`CLAUDE.md`
  says they mean the sections of `docs/dev/SPEC_GUILDLEDGER.md`); the one "CLAUDE.md 8 Phase 6"
  (`GuildLedger/Compat.lua`) means the build order of `docs/dev/archive/SPEC-2026-11.md`.
- C2 (2026-12-12): history still names `addon/hub-extra/` and `tools/rebrand-hub.py`: `docs/addon/*_AUDIT.md`,
  `docs/dev/DECISIONS.md` (never rewritten), `COMPAT_REPORT.md`, `cleanup-baseline.md`. Our hub files are now
  `addon/AmazingHub/UI/<same name>`; the script is `docs/dev/archive/rebrand-hub.py.txt`. C5 moved the audits
  to `docs/dev/archive/` (history, not rewritten).
- C2/C6: luacheck warnings are not fixed (a cleanup changes no code). Since C6 CI runs luacheck 1.2.0 on GuildLedger,
  `AmazingHubDev` and the whole hub's `Core/`, `UI/`, `Features/` and allows the 2204 warnings of 2026-12-14
  (`tools/luacheck-baseline.txt`): about 1060 reads of client globals not listed in `.luacheckrc` (nearly all in
  upstream's files; each one to be checked against hard rule 1 before it is listed), about 750 unused arguments, 190
  shadowed `self`s, a few unused locals and long lines; no error. A fix lowers a count: then
  `python tools/luacheck-baseline.py --update`. The admin's PC has no luacheck, so the edit hook falls back to a
  syntax check.
- C3 step 3a (2026-12-12, other game versions): the modules for retail and TBC (`MythicPlus`, `TradeCouncil`,
  `AttunementTracker`, the retail data files) are gone, but the guarded spots that ask "is this module here?" stay:
  `Core/Commands.lua` (help lines, `/amazing offer`, `/amazing attune`), `Core/Utils.lua`, `Core/CommSystem.lua`,
  `DataCollector.lua`, `ExportImport.lua`, `Readiness.lua`, `CompanionExport.lua`, `Features/Raids/AuditPanel.lua`,
  `FeaturePanels.lua`, `LootWindow.lua`, `MemberDetail.lua`, `OfficerSheet.lua`, `RosterFrame.lua` (keystone column).
  On Forever the answer was already "no", so nothing changes; removing them means edits in features the guild uses
  (admin's choice). Also kept: the retail branches in `Core/Compat.lua` (`MythicPlus`, `RequestMythicPlus`), the
  retail API names in `Core/Probe.lua`, the locale keys, and the `ProfCatalogRetail.lua` line in
  `.claude/settings.json`'s read block (the admin's to remove with `/permissions`). The checks `retail-professions`
  and `retail-consumables` keep their names but test Forever and Anniversary only.
- C3 step 3b (2026-12-12, web companion): the founding, the officers' setup reminder (`Activation`) and guild
  achievements are gone. **The website link stays** (admin's choice): `Inbox.lua`, `Features/Web/CompanionExport.lua`,
  `CompanionImport.lua`, `SiteLoot.lua`, `Features/Web/WebPanel.lua`. The Raid night Invite button (`Features/Raids/OrgNight.lua`) is
  WebPanel's raid stepper (`UI:CreateRaidStepper`) driving CompanionImport's `RaidStart`, `CanInvite`, `CanOrganize`,
  `InviteAll`, `OrganizeGroups`; and 28 check scripts load CompanionExport. To go in C4b (Raids): first move the
  stepper and the invite steps into our Org code (OrgNight's `Import:CanInvite` wrapper folds in), then delete the
  five files and their checks. Look at two things then: `Features/Loot/LootWindow.lua`'s `fromSite` turns nil (hides, as now),
  and CompanionImport's `PlainName`, used by `AmzHubGossip` and `JoinRequests` (groups removed in later C3 steps).
  Guarded spots that stay, as in 3a: `Features/Now/Digest.lua` (founding, achievement and setup lines), `Features/Now/Dashboard.lua`
  (the setup card, which `Features/Now/NowWidgets.lua` already hid), `UI/Window.lua` (renown in the title), `Features/Roster/RosterFrame.lua`
  and `Features/Roster/MemberDetail.lua` (founder badge, achievement lines), `UI/SettingsPanel.lua` (the founding button),
  `Core/Core.lua` (the founding letter's timer), `Core/Utils.lua`, `Core/CommSystem.lua`, `CompanionExport.lua`.
  Also kept: `founding` and `foundingSelf` in `SyncService`'s domain lists (an old client's messages still pass the
  same checks, then find no handler: `addon/tests/hub_removed.lua`), `founding` in `OFF_UNTIL_TESTED`
  (`test_defaults_and_names` pins that line), the locale keys, the saved keys (`db.founding*`, `db.activation`,
  `db.digest.achievementsSeen`), and the 12 insignia images `Media/renown-{alliance,horde}-1..6.tga`, now unused
  (Claude may not touch `Media/`). Check scripts whose group lines stand after their known first failure keep them,
  since they never run: `window-shell`, `dashboard-countdown`, `dashboard-layout`, `client-detection`,
  `launch-flags` (it fails on the founding's own line, "founding is off until tested").
- C3 step 3c (2026-12-13, alliance): `Modules/Alliance.lua`, `AllianceSync.lua`, `AllianceChat.lua`, `AllianceLink.lua`
  and `UI/AlliancePanel.lua` are gone. The guild chat feed's grouping (`groupLog`, `GROUP_WINDOW`) was copied word for
  word into `Features/Guild/CommunityPanel.lua` (admin's choice; `addon/tests/hub_chatfeed.lua`). Guarded spots that stay, as in
  3a and 3b (nothing changes: no guild of ours was ever in an alliance, CA1): `Core/Commands.lua` (the `/amazing ally`
  line, admin's choice, and the allied crafters in `/amazing craft`), `Core/Utils.lua` (the `ally:` key),
  `Features/Raids/Calendar.lua` (allied events, cross-guild sign-ups and their conflict lines; `_ReceiveSignup` is reached
  only through the alliance's `EVT` op, which nothing registers now), `Digest.lua`, `GuildChat.lua`, `LFGBoard.lua`,
  `Mesh.lua` (the caps' guild and tag), `PugInspector.lua`, `Features/Raids/AuditPanel.lua`, `CalendarPanel.lua` (the "Share with
  the alliance" box), `CommunityPanel.lua` (an allied guild's tag on a chat line), `CraftFinder.lua`, `GroupsPanel.lua`
  (the scope button), and a comment in `UI/Window.lua`. Also kept: `alliance`, `allyboard`, `allyhide`, `allylink`
  in `SyncService`'s domain lists (an old client's messages find no handler: `addon/tests/hub_removed.lua`, which also
  holds the mesh prefix `AmzHubAlly`, now registered by nothing), `alliance` in `OFF_UNTIL_TESTED`
  (`test_defaults_and_names` pins that line), the locale keys, and the saved keys (`db.alliance`, `allianceData`,
  `allianceBoard`, `alliancePrefs`, `allianceChatLog`, `allianceHidden`, `allianceLink`, `allianceLinkLearned`,
  `allianceLinkBlocked`, `guildChatAllyLog`, the groups board's `allianceScope`). Not this group: the website's shared
  bans (`Features/Leadership/BanList.lua`, the Management screen, `alliance-bans.lua`) stay with the website link (3b). The probe
  no longer checks `CHANNEL_UI_UPDATE` and `CHAT_MSG_CHANNEL`, which only the alliance registered (63 events).
  `window-shell` keeps its alliance lines after its known first failure, and `whisper-not-found` its scan line that
  counts `Modules/Alliance.lua`'s whispers (line 290), since they never run.
- C3 step 3d (2026-12-13, recruiting network): `Modules/RecruitmentSystem.lua`, `RecruitEngagement.lua`, `CraftNet.lua`,
  `AmzHubGossip.lua`, `GuildFinder.lua`, `RecruitBeacon.lua`, `JoinRequests.lua`, `RecruitScanner.lua`, `UI/RecruitBeacon.lua`,
  `UI/GuildFinder.lua`, `UI/JoinRequests.lua` and the Recruitment tab's screen in `Features/Roster/RosterFrame.lua` are gone, with the
  unused Engagement sub-panel (`Features/Leadership/ManagementPanel.lua`), the recruitment lines and channel-probe button in Raids > Audit >
  Sync, the minimap's join requests and ring alert, and the website import's `RecruitDirectory`, `OwnRecruitAd`,
  `SiteJoinRequests`. Left on purpose (admin's choices, DECISIONS 2026-12-13): **Trials has no host**: its screen
  (`AmazingHub:CreateTrialsPanel`, `UI/FeaturePanels.lua`), its registry entry `trials` (`UI/Features.lua`) and its
  Settings checkbox stay, but it opens nowhere, as before; give it a home in C4 (Leadership or Roster). The Now page's
  **Recruitment card** (`Features/Now/Dashboard.lua` `fillRecruit`, `Features/Now/NowWidgets.lua` `recruit`) stays until C4: removing it
  shifts the card numbers (`test_hub_now.py` pins the order). Guarded spots that stay: `Core/Commands.lua` (`/amazing
  recruit`, `autoinvite`, `scout`, `beacon`, `lfg`: they do nothing), `Features/Now/Dashboard.lua` (the card's guarded calls),
  `Features/Roster/Guest.lua` (its wrapper of `OpenGuildFinder`, which now prints "Not in a guild"). Kept for the presence-mesh step:
  `Core/Probe.lua`'s `/amazing probe channel` (its button went with the recruitment lines), `WhisperQueue:Realm`,
  `Compat.ConnectedRealms`, `Libs/LibAmzHubMesh.lua`'s `FAMILY` list (it names `AmzHubRecruit` and `AmzHubCraft`, now
  registered by nothing). Also kept: the CommSystem names `WELCOME_INTENT`, `WELCOME_CLAIM`, `RECRUIT_INFO`,
  `RECRUIT_STATS` (codes `WI`, `WC`, `RI`, `RE`, reserved; nothing handles them: `addon/tests/hub_removed.lua` and
  `comm-trust.lua`), `recruitment` in `OFF_UNTIL_TESTED` and `modules.recruitment = false` (pinned by
  `test_defaults_and_names`), `Core.lua`'s clearing of `guildRecruitment` on the guildless db, the locale keys, and the
  saved keys (per guild: `recruitment`, `guildRecruitment`, `recruitParticipate`, `recruitRelay`, `recruitAds`,
  `recruitBeacon`, `joinRequests`, `myRecruitStats`, `recruitStats`, `recruitScanner`; account-wide: `guildFinder`,
  `recruitOutbox`, `recruitOutboxWire`, `recruitAudit`). Not this group: `Features/Crafts/CraftFinder.lua` (Find a Crafter and craft
  orders; only its realm-wide search went), `Features/Leadership/TrialTracker.lua`, `Features/Roster/Joined.lua`, GuildLedger's `/gl welcome`. The
  probe no longer checks `WHO_LIST_UPDATE`, which only the scanner registered (62 events). `roster-table` and
  `window-shell` keep their recruitment lines after their known first failures, since they never run.
- C3 step 3e (2026-12-13, replaced by GuildLedger): `Modules/GuildMap.lua` and `UI/GuildMap.lua` are gone, with their
  check `minimap-dots`, the minimap's setup call for the zone dots, the switched-off Settings box for them, and
  CommSystem's `MP` handler and login send. **`Features/Guild/GuildChat.lua` stays** (admin's choice, DECISIONS 2026-12-13):
  only its logging of /g is off (GuildLedger keeps the chat); `Features/Guild/CommunityPanel.lua` `CreateGuildChatFeed` (Guild >
  Chat and the Now page's chat card) uses the rest unguarded. In C4 it moves with the chat feed; its alliance parts
  (`AlliedLog`, `AddAllied`, `Merge`, the guarded `AllianceLink` call in `Send`) and its switched-off logging
  (`Initialize` after `do return end`, `_OnMessage`, `db.guildChatLog`) can go then, together with the checks
  `guild-chat`, `secret-values` and `window-shell` that load it (the TOC comment above it, "Cross-guild
  federation", went in C4a). Kept on purpose: `/amazing map`, the minimap menu's Guild Map and Settings' Open world map (they run
  `Features/Ledger/LedgerPanel.lua`'s `ToggleGuildMap`, which opens the world map), the CommSystem name `MAP_POS` (code `MP`,
  reserved; nothing handles it: `addon/tests/hub_removed.lua`), the locale keys, and the saved keys (`guildMapPrefs`,
  `mapPeers`). Now called by nothing: `Compat.GetShownMapID`, `SetShownMapID`, `GetWorldMapCanvas`, `GetWorldMapFrame`,
  `GetMapName` (and, with GuildChat's logging off, `Compat.WatchGuildChat`, `IsGuildClub`, `SendGuildStream` are
  reached only from GuildChat); left for C4. The probe still checks 62 events: the map's two zone events are
  registered elsewhere too.
- C3 step 3f (2026-12-13, presence mesh): `Libs/LibAmzHubMesh.lua`, `Modules/AmzHubNet.lua`, `AmzHubNetWire.lua`,
  `Mesh.lua`, `Libs/AceComm-3.0.lua`, `Libs/CallbackHandler-1.0.lua`, `/amazing probe channel` (its part of
  `Core/Probe.lua`, `Probe:Initialize` and the start-list entry, the route and help line) and the check `probe-channel`
  are gone, with `WhisperQueue:Realm` and its realm bucket, the roster's and member detail's mesh reads, and Audit > Sync's
  mesh line (admin's go, DECISIONS 2026-12-13). The version compare lives on in `Core/CommSystem.lua` (copied word
  for word); `Features/Roster/RosterFrame.lua` holds a third copy of the same function: one shared helper is for C4. Of what 3d kept
  for this step: `WhisperQueue:Realm` went; `Compat.ConnectedRealms` stays, called by nothing. Kept on purpose: the
  saved keys (`meshPeers`, `alertDismissed`, `probeChannel`, `probeChannelOpen`), the locale keys ("Maupa mesh: …", the
  probe channel's texts), and the TOC comment above `Features/Guild/GuildChat.lua` ("rides the shared mesh", wrong now;
  removed in C4a). Now called by nothing: `Compat.JoinChannel`, `ChannelId`, `LeaveChannel` (only the
  channel probe used them); left for C4. `whisper-not-found` keeps its fake `AmzHubMesh` and `AmzHubNet` and its
  `VENDORED` entry for `Modules/AmzHubNet.lua`: it is EXPECTED_FAIL, and the fakes run before its known failure, so
  trimming them could change it. The empty strip where Audit > Sync's mesh line stood stays (the list's place is
  fixed; moving it is layout, not cleanup). The probe checks 61 events (`UPDATE_MOUSEOVER_UNIT` went); its API list
  still names `UnitIsGhost`, which only the mesh read (harmless: it only reports whether the client has it).
- C3 step 5 (2026-12-14, docs; C3 is done): `.claude/settings.json` still denies reading
  `addon/AmazingHub/Data/ProfCatalogRetail.lua`, deleted in 3a; harmless, and only the admin edits permissions
  (`/permissions`). `docs/dev/archive/GUEST_AUDIT.md` and `LOOT_AUDIT.md` still name files C3 deleted (`GuildFinder`,
  `LibAmzHubMesh`, `TradeCouncil`): history, left for C5, which moved the audits to the archive (2026-12-14).
- C4a (2026-12-14, moves only; table `docs/dev/archive/C4-moves.md`): `Features/Roster/Look.lua` (appearance read in the
  barber's chair) loads but nothing calls it: C4b. No test file of ours yet for Bank, Journal, Groups, Web (the
  original hub's checks cover them). The TOC's section headings `# Data Modules` and `# UI` still describe the old
  layout; `addon/tests/hub-checks/loot-window.lua` reads the former `UI/` files from the `# UI` part (and checks there are
  90): change both together in C4b. Kept on purpose with the old paths: the translation files' section comments (only
  `enUS.lua` is edited; they already named files C3 removed), the archive and DECISIONS, the cleanup plan, and the error
  stacks copied from the game into SMOKE_TEST.md and the check lists (now `docs/dev/checks/` and the archive). `docs/dev/CODE_MAP.md` has to be regenerated
  (`python tools/code-map.py`) after any Lua or TOC change, or `tools/tests/test_code_map.py` fails: the price of a map
  that is never stale. Graphify is not installed (step 7 skipped; C6 step 4 decides). The error log's kinds
  (`Features/Compat/CompatGuard.lua`) include the file path from the error stack, so after updating, an old error from a
  moved file shows once more as a new kind in `/amazing errors` and the compat report; `FeatureOf` still names the file
  (fixed in C4a for any folder depth, `hub_compat.lua` section 0).
  Three expected-fail checks of the original hub stop early at a file C3 deleted (`window-shell.lua` loads
  `Modules/AllianceChat.lua` and `UI/AchievementsPanel.lua`, `roster-table.lua` `Modules/RecruitmentSystem.lua`,
  `dashboard-countdown.lua` `UI/AchievementsPanel.lua`), so what follows in them never runs, the moved paths included:
  drop those loads in C4b and update the baseline with what they then show.
  `test_every_hub_path_fits_in_an_error_message` caps hub paths at 52 characters (stock Lua 5.1); whether the Forever
  client cuts paths at all was measured in CF7 (2026-12-14): a 59-character path showed in full, so the client does
  not cut at 52. Its real limit is unknown: the cap stays as a safe margin; relax it only if a longer path is needed.
- C4b step 1, Compat (2026-12-14): the self-repair no longer wraps `UI:GetMainWindow`; it registers with the window's
  new hook `UI:OnMainWindow` (`UI/Window.lua`). Five of our files still wrap `UI:GetMainWindow`, each to go with its own
  feature's C4b step: `Features/Search/SearchBox.lua`, `UI/Style/StyleForever.lua`, `Features/Tour/Tour.lua`,
  `Features/Roster/Guest.lua` and `Features/Now/ServerClock.lua`. Until then the self-repair's step runs before
  SearchBox's and StyleForever's (they still wrap from outside); neither touches the window's OnShow script or its
  footer text, so nothing shows it. Tour and Guest use a once-per-session flag where the hook runs once per window
  (one window per session in the game; only tests make a second). The plan's C4b order (Compat, Style, Pack,
  Search, Tour, Crafts, Roster, Loot, Raids) has no place for `Now` (ServerClock), `Ledger`, `Bank`, `Guild`, `Journal`,
  `Groups`, `Web` and `Leadership`: the admin decides when C4b reaches them. Correction to the C4a row above:
  `window-shell.lua` never reaches its load of `Modules/AllianceChat.lua` (line 1336); it ends at line 388, its first
  failed check (the slash commands renamed to `/amazing`, #120; `check` exits the script), so it never builds a window.
  The new `addon/tests/hub_window.lua` builds the real window instead.
- C4b step 2, Style (2026-12-14): the Classic look's steps after the widget builders (`UI/Helpers.lua`), `Style:Paint`,
  `AmazingHub:RepointColors` and the window's layout run through `Style:After` (`Core/Style.lua`) into `Wire.After`
  (`UI/Style/StyleWire.lua`, the look's one entry file). Left for the Search step: the two wrappers of `UI:CreateInput`,
  `Features/Search/ClearBox.lua`'s (the ×, margins 6 and 22) and StyleWire's (the magnifier, margins 22 and 6, set last);
  fold both into `Helpers:CreateInput` together, in that order. Seen on the way, older than the cleanup (0.8.0): in the
  Classic look a search field's right margin is 6, so long text runs under the ×; that fold can give it 22 on both
  sides. Four of our files still wrap `UI:GetMainWindow` now (SearchBox, ServerClock, Tour, Guest). The Classic frame's
  step runs before SearchBox's since (the title row is the same: `hub_window.lua` section 4) and before the
  self-repair's footer mark, as in 0.9.6 (the window lays itself out again when it opens). Also wrapping from outside,
  for their own steps: `Features/Pack/SettingsPlus.lua` (the Settings frame's `F.Layout`) and the `CreateCheckbox` wrap
  named in `docs/dev/archive/HUB_AUDIT.md` (**both closed in C4b step 3**, below). `StyleProbe.lua` is in the developer addon; `loot-window.lua` counts 89 files in
  the TOC's `# UI` part (the probe left; the headings still wait). `COMPAT_SURFACE.md` was regenerated: its sections 7
  and 8 carry line numbers that `--check` skips by design, and had drifted since C4a.
- C4b step 3, Pack (2026-12-14): Pack wraps no function any more; its 13 wrappers became a call by name inside the
  function they wrapped, at the same point, and the one function it replaced outright (`AmazingHub:OpenWhisper`, found
  by the review) hands over to `PackOpenWhisper` (list: `addon/AmazingHub/Features/Pack/README.md`; guard
  `test_pack_wraps_no_function_of_another_file`). This closes two leftovers of step 2: SettingsPlus's `F.Layout` (the
  Form's own `Layout` now shows the click areas) and the `CreateCheckbox` wrap (`UI/Helpers.lua` hooks the click).
  Roster's `ChatTweaks:Initialize` and `AltRoster:ShortTag` call Pack's steps (admin's choice: now, not in Roster's
  step). Changed behind the scenes, admin's go: the first Settings page of a session is built once, not twice (the
  hidden first copy came from the wrapping); a fresh page is still laid out, then given the pack's sections and laid
  out again, as before (what shows is the same: `hub_pack_hooks.lua` section 6, CP5 to CP7). The Form keeps the field names
  `__amzHeads` and `__amzChecks`. Not wrappers, left as they are: Links' secure hooks on the game's
  `HandleModifiedItemClick` and `ChatEdit_InsertLink`, the Web tab hidden and Trials off by default (PackTweaks).
  Still wrapping from outside, for their own steps: LootPack's and Tour's `/amazing` commands, the four
  `UI:GetMainWindow` wrappers (SearchBox, ServerClock, Tour, Guest) and the two `UI:CreateInput` wrappers (Search).
  `docs/dev/archive/HUB_AUDIT.md` still describes the old wrappers (history; C5).
- C4b steps 4 and 5, Search and Tour (2026-12-14, one pull request at the admin's request): they wrap no function
  any more. Search: `UI:CreateInput` (`UI/Helpers.lua`) ends with the × and then the Classic look's step, in the old
  order (closes step 2's `UI:CreateInput` leftover); the title-row box registers with `UI:OnMainWindow`, so it is fitted
  before the Classic frame's step again, as in 0.9.6 (`hub_window.lua` section 4: the same title row either way);
  `Search:Show` asks `PackSearch.Open` first. Tour: the window's step through `UI:OnMainWindow` (once per window, was
  once per session: one window per session in the game), `ShowOnboarding` ends with `PackTour.FollowWizard`, the
  `/amazing` command asks `PackTour.Command` first. The margin quirk of step 2 is fixed (admin's go): a Classic search
  field keeps 22 on the right for the ×. Still wrapping from outside, for their own steps: the `UI:GetMainWindow`
  wrappers of ServerClock (Now) and Guest (Roster), Guest's replacements of `ShowOnboarding`, `MaybeShowOnboarding` and
  `PackTour.Start`/`MaybeStart` for a guest, and LootPack's `/amazing` command. Not checked in game: guest mode's
  hidden title-row box (tests only, `hub_guest.lua`). The test frames for the whole hub are now in two copies
  (`hub_frames.lua` for Search and Tour, its older twin inside `hub_pack_hooks.lua`): join them when a later step
  touches Pack's test. Seen by the review, older than the cleanup, left alone: a guest who types `/amazing search ma`
  gets the result list under the title-row box guest mode hid (`PackSearch.Open` fills the hidden box; for Roster's
  step: fall back to the original search window, or nothing, for a guest); and `Wire.Input` would take the top and
  bottom margins of a multi-line field whose hint says "search" (none exists).
  Order on the window's OnShow, changed and harmless: the tour's hook now comes before ServerClock's (it came after);
  the tour's only schedules its start 0.3 seconds later, the clock's only updates its text.
- C4b, the rest (2026-12-14, Crafts, Loot, Raids, Roster with guest mode, Now; one pull request at the admin's request):
  **no file of ours wraps or replaces another file's function any more** (`addon/tests/test_hub_wraps.py`:
  `STILL_WRAPPED` is empty, and `wrappers_in` runs over every feature folder; the five original-hub helpers it reports
  are first definitions, listed there). Each feature's README says what calls it ("Joined to the rest"). Corrections to
  earlier rows: `Features/Roster/Look.lua` is not dead: `Core/Core.lua`'s module list starts it, it reads the look in
  the barber's chair, sends it with the member data and prints a line about the guild website; it goes with the website
  link (next). The three expected-fail checks' dead loads (`window-shell`, `roster-table`, `dashboard-countdown`) all
  stand after each check's first failure (lines 388, 275 and 44), so dropping them changes nothing in the baseline: left
  as they are, with their comments. Still open:
  - **The website link stays** (admin's choice, DECISIONS 2026-12-14; it replaces part 2 of the 2026-12-12 decision):
    `Inbox.lua`, `Features/Web/` (CompanionExport, CompanionImport, SiteLoot, WebPanel) and `Look.lua` keep their
    places, the Web tab stays hidden, the Raid night's Invite button keeps using WebPanel's stepper. Should it ever go,
    the inventory below is the map. **Inventory (2026-12-14, before any edit): more than the Invite button stands on
    these files**. `CompanionImport` also carries `/amazing roster` and `/amazing raid start`
    (`Core/Commands.lua`), the Now page's raid button (`Features/Now/Agora.lua`), the login raid prompt
    (`Features/Now/Digest.lua`, `Core/Core.lua`), the calendar's and raid plan's site data, the cores from the
    companion or **pasted** (`CoreManager.lua`; `UI/FeaturePanels.lua` `ShowImportPopup` is the only paste box),
    `RaidTracker`'s `RaidFor`, Discipline's Discord warnings, the addon reminder's Discord links and BanList's
    shared bans; `SiteLoot` is asked by the wishlist, soft reserve and loot master. Most of these only test that the
    table exists, so the files must go whole (a half-kept `CompanionImport` would break them). The Invite path to
    move: `WebPanel.lua` 149-240 (the stepper) and `CompanionImport.lua`'s `RaidStart` (1517-1648) with `CanInvite`,
    `CanOrganize`, `InviteAll`, `OrganizeGroups` and their helpers (about 400 lines, all group changes through
    `Compat`, no chat). About 25 hub checks test the website link and would go (21 of them pass: the floor of 100
    passing checks in `test_hub.py` keeps a margin of about 10); 7 more load a Web file for another feature;
    `hub_raids_hooks.lua` calls `CompanionImport:CanInvite`. `Look.lua`: its barber events are not in the probe's
    pinned 61; the `look` field rides the member data (`DataCollector.lua` 732) and is read only by the export.
  - Splitting the large files (C4b item 4: `Org.lua`, `OrgPlan.lua`, `SettingsPlus.lua`): not done; only at a real seam.
  - The C3 leftovers that said "C4": Trials has no home (admin's choice: Leadership or Roster), the Now page's
    Recruitment card (removing it shifts the card numbers), GuildChat's alliance parts and switched-off logging, the
    unused `Compat` functions (`GetShownMapID`, `SetShownMapID`, `GetWorldMapCanvas`, `GetWorldMapFrame`, `GetMapName`,
    `JoinChannel`, `ChannelId`, `LeaveChannel`, `ConnectedRealms`), the third copy of the version compare
    (`Features/Roster/RosterFrame.lua`).
  - The whole-hub test frames in two copies (`hub_frames.lua`, its twin in `hub_pack_hooks.lua`), and a guest's
    `/amazing search ma` filling the hidden title-row box (from the Search row above).
  - Mutation runs that survived, harmless: a `return nil` at a function's end (`Guest.Outbound`), and two lines moved
    word for word that no test reached before either (the 20-guest cap in `Guest.Published`, the tab refresh when a
    guest's window is made).
- C5 (2026-12-14, the docs): `INGAME_TESTS.md` split into `docs/dev/checks/<feature>.md` (open rounds) and
  `docs/dev/archive/checks-done-2026.md`; the compat reports in `docs/dev/compat/`; the five audits in the archive, their
  rules still in force in the feature READMEs; DECISIONS has a summary on top; `tools/tests/test_doc_links.py` checks
  every link. Left on purpose:
  - History keeps the old paths (the archive, DECISIONS' log, `cleanup-instructions.md`, `cleanup-baseline.md`, the old
    text inside `COMPAT_REPORT.md` part 1); the link test checks file names written as code only in the documents that
    describe today.
  - Hub comments that cite an audit by name and item ("ORG_AUDIT item 4", "LOOT_AUDIT section 8") stay: the files keep
    their names in `docs/dev/archive/`, and the rule itself is now in the feature's README.
  - `TEST_NOW.md` and `QUESTIONS.md` stay in `docs/dev/` (still open, named in sections 6 and 10).
  - Check ids repeat across rounds (CP, H, B, M, C, R, G); they were kept, as the plan says.
