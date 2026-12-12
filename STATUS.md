# Status

Last updated: 2026-11-26. Keep this file current when something changes. Overview of the project: [README.md](README.md).

## What runs right now

| | Where | State |
|---|---|---|
| **Part 1: addon pack** | | |
| Admin PC | CurseForge copies in the AddOns folder (no longer linked from the repo: the CurseForge app deleted repo files through the links on 2026-11-24) | 0.7.0 |
| Players | CurseForge "Amazing Forever Guild Pack" | 0.7.0, published 2026-11-26 |
| **Part 2: collection system** | | |
| Bot | the VPS (`<server>` = `[deploy] ssh` in `bot\config.toml`), systemd `guildledger-bot` | 0.7.0 (deployed 2026-11-26, before D7: `/setup show` has no counters line yet); 3 collector webhooks |
| Collectors | the admin and two officers | officers: `/collector invite` still to do (bot needs *Manage Webhooks* in `#gl-ingest`) |
| Backups | VPS, daily 04:30, 14 days | restore check passed 2026-11-12 |
| Monitoring | `#gl-ops` | **off**: `[ops] webhook` empty (docs/collection/ADMIN.md section 5) |
| Code | GitHub `Maupa47/GuildLedger` (public) | CI runs every test on push; release `v0.6.0` published |
| **Part 3: Discord community** | | |
| Link, roles | the same bot | `/link`, `/roles`, lookups run since 0.4.0; link chain not yet verified in game (Phase 0 below) |
| Sign-up, role menus, character forum | the same bot | deployed with 0.7.0; profession forum and guild bank set up and checked (P1-P5, G1-G5) |

Discord can only be as current as the last `/reload` or logout of any collector (WoW writes addon data only
then); the bot then holds chat 60 s before posting.

## Next steps (in order)

**Everything not tested, not measured or not built yet, in one list: `docs/dev/OPEN.md` (2026-12-05).**

**0.9.2 (2026-12-05): hub whispers open the hub's own box (a /ginvite after a hub whisper was blocked), a member
picker for "I would like to raid with", tour fixes; checks P10-1 to P10-10. **

**0.9.3 (2026-12-08): guest mode built, checks P11-1 to P11-12 pending (OPEN.md 8). Loot L3 built (checks L3-1 to L3-9); Loot L4 built (Discord without `/wish` and `/wishlist`; deploy
the bot, check D0); Loot L5 built (points per player, L5-1 to L5-8);
L6 and O6 built (docs/addon/RAID_GUIDE.md,
round "Raid evening" RE-1 to RE-20); release steps: OPEN.md 7. The first raid is on Friday 2026-12-11 (admin, 2026-12-08).**

**0.9.4 (2026-12-08): the item and recipe database (docs/dev/DATABASE.md), build 1.60.1.71309, 5217 items, 2491 recipes,
0 drop sources yet; item file 298 KB. The plan's default answers A to G are in use. Checks B0-1 to B6-2 pending. Deploy
the bot before releasing the companion.**

**Cleanup (docs/dev/cleanup-instructions.md), phase C0 built 2026-12-10: the safety net (docs/dev/cleanup-baseline.md,
the load test, docs/dev/SMOKE_TEST.md). Open: the admin runs SMOKE_TEST.md once on the current CurseForge version. Questions A to C
run on their defaults: hidden loot models stay, GLMeterProbe goes in C3, the large hub files stay whole. Next: C1.**

**0.9.6 (2026-12-10): officers are guild ranks 0 to 3 (check C15).**

**0.9.5 (2026-12-10): raids only for those seated (calendar, This week), raids in date order, closed nights, tanks
first and five classes in a 10, who has no raid in Draft, the short alt tag on again, officers may cancel any craft
order; the admin's data editor `/amzfix` (developer addon). Checks C10 to C14 in docs/dev/TEST_NOW.md.**

**0.9.0 released 2026-12-05 (CurseForge). 0.9.1 (2026-12-05): the guided tour (`addon/hub-extra/Tour.lua`, Tour.VERSION 2,
so everyone sees it once more); checks P9-1 to P9-1k.**

**Sign-up 2 in Discord (docs/dev/archive/signup-instructions.md): F0 to F5 built (F2 to F5 on 2026-12-08), not deployed, not
tested.** `community/signup_ui.py` (the conversation), `titles.py` (class and menu roles), `roles.sync_roles` (the one
place that decides roles), `/setup signup`, characters shown as "not verified". **Off until
`/setup signup state:on`**, so a deploy changes nothing for members; without the Server Members Intent the bot starts
anyway. To use it: SERVER.md section 3 and the round "Sign-up
round 2" (S0 to S20). Also open: the admin's answer on Discord server tags (Discord's own guild tags cannot be given by
a bot; the bot could reward wearing one with a role).

**Now (2026-12-01):** loot (docs/dev/archive/loot-instructions.md, phases L0 to L6) and raid organisation
(docs/dev/archive/organisation-instructions.md, phases O0, O2, O1, O3 to O6). Raids open 2026-12-09.
L0 and O0 done 2026-12-01: docs/addon/LOOT_AUDIT.md, docs/addon/ORG_AUDIT.md; decisions of both files in
DECISIONS.md; the solver prototype moved to tools/roster-sim/. Answers recorded in DECISIONS.md (off spec 20, floor -30
for guild members and 0 for outside players, start at 30, 20 per raid night, sign-up per character). Next: O2,
then L1.
O2 built 2026-12-01, not released, not tested in game: `addon/hub-extra/Org.lua` (the sign-up in the member data,
checks, officers' receipts and relays), `OrgPanel.lua` (Raids > Organisation, "My sign-up"), the sub-tab patch
(tools/rebrand-hub.py section 10), Raids on by default, Cores, Raiders and Core Sign-up hidden; budgets in
shared/schema.md 5b; checks O2-1 to O2-12 in docs/dev/INGAME_TESTS.md. Next: the admin runs O2 in game, then the
pack is released (target Friday 2026-12-04), then O1 (solver) and L1.
O2 in game 2026-12-03 (admin, one account): O2-1 to O2-4 passed; O2-5 to O2-12 wait for a second player.
O1 built 2026-12-03, not tested in game: `addon/hub-extra/OrgSolver.lua`, the port of tools/roster-sim/solver.py
(same plan and value as the prototype on 30 made-up guilds; every hard rule checked; 150 raiders in under 20 ms
a solve under lupa); `tools/roster-sim/sim.py fixtures`; `/amzorg` in AmazingHubDev times it in the game
(O1-1 to O1-3). One change from the prototype: a raid with a pinned night is formed before new raids, so a pin
cannot be outbid by an unpinned raid (without pins the plans are identical).
O1 in game 2026-12-03: 60 raiders 12.1 ms longest frame; 150 raiders 112.6 ms (too long). Fixed: a solve now
pauses when a frame's 15 ms are up and goes on next frame (run:Step(timeUp)); /amzorg shows it (O1-2 again).
O3 built 2026-12-03, not tested in game: Raids > Organisation > Planning for officers (`OrgPlanning.lua`): the week
to plan, the pool in numbers and its bottleneck line, nights against roles, the settings (seats, minimums,
weights, tries, times, levels, old sub-tabs), the list of sign-ups with a filter and Approve/Remove lead;
`OrgPool.lua` (pool and numbers, pure); in Org.lua the officers' `cfg` and `leads` documents and the catch-up
(`digest` with the answer to a request, `want`, one answer per thing); checks O3-1 to O3-9; 2026-12-03 the admin checked alone what one account can (all fine), the rest waits for
other players. Committed and pushed 2026-12-03 (b9e3ff7).
O4 built 2026-12-03, not tested in game: Raids > Organisation gets "This week" (everyone: my raids with I'll be
there / Can't make it, where I am a backup, why I got no raid, open seats with Put in for officers and raid leads,
the whole plan) and "Draft" (officers: Propose fresh or keep groups, raid cards with a menu per seat (pin, take
out, move, swap), Add, a raid's night and its pin, Drop, rule problems in red, raiders without a raid and why,
Publish after one confirmation). `OrgPlan.lua` (plans, checks, publish, answers, Put in, catch-up of plans and
answers, the calendar events re-sent every 10 minutes for clients that missed them), `OrgDraft.lua`, `OrgWeek.lua`,
the Now widget "My raids". Publishing makes one calendar event per raid ("Barrow Deeps · group 1", 20:00 server
time, a note with the seats for older packs); a change updates it, a dropped raid cancels it. Checks O4-1 to
O4-12. The admin is the only one signed up so far: Propose finds no raid; O4 waits for other players.
L1 built 2026-12-04, not tested in game: `addon/hub-extra/LootPack.lua`. Every client plays points with a fixed
price whatever it saved (system, guild or raid-team rule, night's rule); MS 30, OS 20 (67 %), labels "MS · 30" /
"OS · 20" on every raider's popup; floor -30 for guild members, 0 for outsiders (at the floor or below a raider
cannot ask; one point above they can); recipes to the bank character; nobody asked: no automatic destination;
no wishlist or priority shortcuts; one points pool (the guild's), one price (no price by slot, no entry cost);
the loot table and Alt + click only for officers. Once per account: Loot Master on, the pack's numbers (30 per
item, cap 90, 10 per boss automatic, 20 per raid, start 30, reason Standby 10) where the hub's defaults were.
Loot tab on by default. Officers' changes to off-spec %, floors and attendance travel in the points snapshot
(packOsPct, packFloor, packFloorOut, packAtt). Checks L1-1 to L1-9.
O5 built 2026-12-04, not tested in game: `addon/hub-extra/OrgNight.lua`, the view "Raid night" (officers and raid
leads): per published raid of this and next week the hub's own raid stepper (invite who is seated, online and not
in the group; make a raid; invite the rest; arrange groups; one step per click; leader or assistant only; the web
companion's switch does not apply to our rosters), who is missing (online / offline), Close the night (who is in the
lead's group counts as came; the counts seated, yes, no in time, no less than 12 h before, no-show, came go out as
the officers' "stats" and show in Planning's list), Add a second night (behind its switch per size in Planning >
Settings; ranked by how many of the raid are free; same seats, its own calendar event). "Came" is read from the
group, not from the raid tracker (ORG_AUDIT item 9: unmeasured surname and secret-name risks). Checks O5-1 to O5-7.
L2 built 2026-12-04, not tested in game: the Loot window shows only the guild's rule. Hidden (code and saved data
stay): the Lists sub-tab (wishlists, priorities, soft reserves); on Rules the choice of raid team, the model picker,
the rule editor and the switches auto-announce, wishlist auto-council, attendance tiebreaker, penalize received
items; on Points the choice of raid team, Apply Decay, the mode, weekly decay, decay rounding, entry cost and
refund, the EPGP fields; the loot table's ATT% column while no minimum attendance is set; the popup's "Not on your
lists"; wishlist lines on tooltips, in the roster and member detail; [SR] lines; the Wishlist feature;
`/amazing wish`, `softres`, `open wishlist` answer "Not part of this guild's loot rules."; the search box sends an
item to the guild bank only. Sub-tabs renamed Rules and Points. 14 small patches in tools/rebrand-hub.py section
11, each asking AmazingHub.LootHidden. Checks L2-1 to L2-6. Next: L3 (the rules card, price preview, settings
pages), L4 (Discord), the release.
0.9.0 prepared 2026-12-04 (not committed, not tested in game): the sign-ups are safe (kept whole in the archive by
the companion and the bot: raid_signups, raid_plans, raid_stats; later fields kept by older clients; own sign-ups
mirrored account-wide and restored after /amazing reset); the tour (`addon/hub-extra/Tour.lua`, once per account,
`/amazing tour`; since 2026-12-05 a guided tutorial that has to be gone through: a frame on each feature, the
player clicks search, tabs and My sign-up themselves, no close button, ends on the raid sign-up; checks P9-1 to P9-1k); roster without the left panel, rank a default column; role icons in guild chat; search with
words in any order, members by rank or class, every settings page indexed, places; craft orders without the
materials step and the trade bars, "Ask them" whispers for an enchant; the compat report's "What to do" apart and
in gold. Versions 0.9.0; changelog in docs/addon/CURSEFORGE.md; README updated. Checks P9-1 to P9-9.
Next: the admin checks P9, commits, tags v0.9.0 and publishes; deploy the bot (the new archive tables).

**Sign-up 2 (docs/dev/archive/signup-instructions.md), phase F0 built 2026-12-01, not deployed:** what the bot's log showed
for the community round (names left out): the codes of C5 and C8 arrived and were refused because that character
was already linked to the tester's other Discord account, and nobody was told; `/linkapprove` (C10) failed with
"Unknown interaction" (Discord's 3 seconds ran out); every few minutes the character and profession forum rounds
run into Discord's edit limit (HTTP 429, about 5 s per edit) and finish late, which only slows those rounds.
Fixed: commands and buttons say "thinking" before any database call; uploads, the log posting and the #gl-ops
report run on their own thread and connection; autocomplete names come from memory; a refused link code is
explained to its owner by private message, or by /link and "Get my link code" when private messages are closed;
`/main` describes that it suggests only your own characters; SERVER.md says where Discord blocks member commands.
Phase F1 built 2026-12-01: `bot/guildledger_bot/community/signup.py` (claims, the class question with its limits,
protected ranks, guests, pending entries approved by an officer or by a later member list, a link displacing a
claim, release after leaving the server), `link.main_of` and `/main` know claimed characters; tests in
bot/tests/test_signup.py. F2 to F5: see above.

**Built after 0.7.0, not released, not tested in game (2026-11-26):** the Now page as widgets
(`addon/hub-extra/NowWidgets.lua`, Settings > Interface > Now page), "Search members", no website link,
"Classic Guild UI"; redesign phase R0, the art probe (`/amazing style probe`), run by the admin; redesign phase
R1, the window's chrome (`addon/hub-extra/StyleForever.lua`: stock frame, title band, emblem medallion, dark
parchment page, leather footer, watermark; textures from `tools/make-hub-art.py`). Checks W1-W12 and R1-1 to
R1-17 in docs/dev/INGAME_TESTS.md: R1 passed. Redesign phase R2, the components
(`addon/hub-extra/StyleKit.lua`: well, card, header bar, dividers, secondary button, segmented toggle, row
marks, chips, bars, search field) and the kit page (`/amazing style kit`, `addon/AmazingHubDev/Kit.lua`), built;
and, at the admin's wish in one go, on every screen through the shared factories
(`addon/hub-extra/StyleWire.lua`: cards, wells, buttons, toggles, header bars, chips, the Roster's rows). Not
seen in game yet. The whole redesign is built (containers are our own cut-corner pieces, `piece-*.tga`; rows,
selection, sub-tabs, scroll bars, progress bars, bank slots, the shade toward the frame, the guide's layout ideas 1
to 4). Tested by the admin in one session (2026-11-30): A1 to A22 pass.

**Other addons (docs/dev/archive/compat-instructions.md), 2026-11-30:** K0 snapshot of the admin's installed addons (736 folders, about 400 addons)
(git-ignored; manifest docs/dev/COMPAT_CORPUS.md); K1 done: our surface (docs/dev/COMPAT_SURFACE.md,
`tools/compat-scan.py`), every global read and write checked from the compiled code (`addon/tests/test_compat.py`),
findings F1 to F9 in docs/dev/COMPAT_REPORT.md. F1 closed by decision D1. K2 done (2026-11-30): 736 folders, 306 projects
scanned in under 4 minutes (`python tools/compat-scan.py --corpus ...`): no hard conflict, 23 "likely" read by hand
(COMPAT_REPORT part 3), one fixed on our side (guild bank bars and bag addons). K3 and K4 built together
(2026-11-30, decisions D2, D3, D5): guarded entry points with stacks, the saved black box and `/amazing compat`
(Settings > Data > Other addons), one shift-click hook, a LibDataBroker launcher and the addon compartment, self-repair
ladders with a breaker and probation, a registry (ClassicUI Forever, EllesmereUI's skins, the hub's upstream take the
guild key), and error reports to the collectors (kind E) counted in the daily `#gl-ops` report. Not seen in game yet:
checks K-1 to K-7. K5 built (2026-11-30): the lab (`/amazing lab`, addon/AmazingHubDev/Lab.lua: 45 sets from the
corpus, smoke run through every tab, manual steps per set, bisect, restore) and `tools/compat-collect.py` (reports in
docs/dev/compat-runs/). The guild key now steps back for EllesmereUI only while its own Guild & Communities skin is
on (read through its public getter). In-game round (2026-12-01): S0 and all UI suites (S1a-S1j)
clean; S2-S10 left to the field (error reports). Pack, companion and bot 0.8.0. Open by decision (D2): side
tabs in place of the tab row.

The community plan is complete and pack 0.7.0 is public. Checked 2026-11-26: hub round H-c (H48-H52), hub data
upload (X1-X3), professions (P1-P5) and guild bank (G1-G5) in Discord.

1. **Redeploy the bot** (`.\tools\deploy.ps1`) so it has D7 (counter channels moved, not duplicated; listed in
   `/setup show`).
2. **Community round** checks C0-C18 in docs/dev/INGAME_TESTS.md (link chain, sign-up check, welcome, role menus,
   character forum, `/whois`, `/joined`): no results recorded yet.
3. **Monitoring:** `#gl-ops` webhook (ADMIN.md section 5): the bot check and role menus report there.
4. **Officers:** `/collector invite` for the two officers (bot needs *Manage Webhooks* in `#gl-ingest`).
5. Companion release tag `v0.7.0`, if not pushed yet, so collectors' companions update themselves.
6. GLMeterProbe: run `/glmeter` (M1–M6) so the result can be recorded and the probe removed.

Defaults in use until the admin decides otherwise (docs/dev/archive/PLAN_COMMUNITY.md section 4): nickname = the main's
whole name (2); interests Raids, Dungeons, PvP, Levelling, Crafting, Social (3); everyone with the linked-member
role may look up others (5); Joined column officers only (6); no public "joined" line (12, `/setup announce`).
`!link CODE` in guild chat: kept, codes from guild chat live 10 minutes, the member still confirms in Discord,
our log channels mask the code (Blizzard's own Discord bridge does not; it is not working at the moment).
`/link approve` is named `/linkapprove`: Discord does not allow sub-commands under a command that is used on
its own (`/link`).

## Done (newest first)

- **0.7.0 community round (2026-11-24, built, not deployed, not tested against Discord or in game):**
  bot split into `collection/` and `community/`; hub sources in `addon/hub-extra/`. Discord: Verify button with a
  bot check, private welcome with a *Get my link code* button, `/setup …` (gate, welcome, addon, nickname,
  announce, rolemenu, directory, armory, show), `/main`, `/linkapprove`, `!link CODE` in guild chat, role menus for
  interests and 20 languages, right-click → Apps → Characters, `/whois` with suggestions and armory links, and a
  character forum kept up to date. GuildLedger: greeting after 30 s, map dots every 3–10 s with gliding, collectors
  see waiting link requests (hub: *Send now*), join dates from the first guild chat line (`GetJoined`, bot `/joined`).

- **0.6.0, easy collector setup (2026-11-19, not deployed, not tested on Windows or against Discord):**
  `/collector invite @officer` → the officer presses a button → the bot creates their webhook, registers it
  and hands them a zip with a finished `config.toml` (`/collector remove`, `/collector list`). The companion
  finds the WoW data files itself (every account, so alts on a second account count), installs Python through
  winget if missing, asks once about autostart, sends a test upload ("… is connected" in Discord) and updates
  itself from the GitHub release (settings never touched). Collector switch in the hub: Settings → Collector
  (officers). To switch on: `deploy.ps1`, give the bot **Manage Webhooks** in `#gl-ingest`, push tag `v0.6.0`
  (docs/collection/ADMIN.md sections 3 and 4). Checks E1–E8 in docs/dev/INGAME_TESTS.md.

- **Loot outside the game (2026-11-18, not deployed):** the companion also reads `AmazingHub.lua` (points log,
  standings, loot history, wishlists, raid nights); the bot archives it, posts to a loot channel (`[loot] webhook`)
  and answers `/dkp`, `/loot`, `/wishlist`, `/wish add|remove|list|export`; the hub's wishlist window imports the
  `/wish export` line. Order: bot first (`deploy.ps1`), then the officers' new collector zip (an old bot refuses
  the new upload files). Checks D1–D8 in docs/dev/INGAME_TESTS.md.
- **0.5.4 (2026-11-17/18):** login greeting with the guild message of the day (`/gl welcome`), own map dot off by
  default (`/gl map me`), sortable DKP and Professions columns, Settings → Loot opens on LOOT SYSTEM, wishlist import;
  and from 2026-11-17: developer mode (`/gl dev`, Settings → Chat messages): readable relay reports (history
  found, asked for, received from whom, still missing, complete); follow-up ask rounds ~65 s apart while lines keep
  coming; `/gl status` shows the missing text and who filled it.
- **0.5.3 (2026-11-15):** quiet chat by default with a Settings switch (`/gl messages`); map options: show
  members anywhere / on my continent / in my zone, dots per kind of map, names, "who sees me: my zone only".
- **0.5.2 (2026-11-15, on CurseForge):** Settings sections fold out; World map section with the dot look (shape, size,
  outline, class colours), map switches moved there from the Ledger tab; zips with standard paths.
- **0.5.1 (2026-11-14):** hub in the game's Classic look by default (Modern in Settings); Raids,
  Loot, Trials tabs off by default (Settings → Modules); docs sorted into addon / collection / dev; config examples
  rewritten with where-to-find-it comments (companion: `[general]` section, old layout still read); dead code
  and the Phase 0 probe addon removed.
- **Names and tabs:** nothing in game says GuildOS (hub = Amazing Hub, maker = Maupa; MIT notice kept in
  LICENSE, TOC metadata, THIRD_PARTY.md); Achievements, Alliance, Recruitment, Web tabs hidden; Discord link box.
- **Phase 10, bridge:** `GuildLedgerAPI` and the hub's Ledger tab (status, map switches, update notice).
- **Phase 9, Amazing Hub (0.5.0):** GuildOS fork generated by `tools/rebrand-hub.py`; talks only to guild,
  group and guild members; chat-posting features off. Hub test round passed (2026-11-14).
- **0.4.0 pack plan** (docs/dev/archive/PACK_PLAN.md): message queue (`Comms.lua`), roster upload, world-map dots,
  Discord link (schema 3) with roles, activity commands `/seen`, `/joined`, `/activity`, `/inactive`.
- **0.2–0.3:** member/collector roles with relay of missed chat text (schema 2), `/gl who`, plain-language
  `/gl status`, silent by default, CurseForge package, `#gl-ops` report, CI, companion autostart.
- **Phases 0–6 (v1, verified):** chat capture, roster capture, companion, bot, VPS deployment with backups,
  hardening.

## Working on it from another machine

- `git clone https://github.com/Maupa47/GuildLedger.git`; tests: `pip install pytest lupa discord.py`, then
  `python -m pytest addon/tests companion/tests bot/tests` (no game, Discord or secrets needed).
- **Not in git (secrets):** `bot\config.toml` and `companion\config.toml`. Copy them over yourself (never via
  git or chat) to deploy or collect; also your SSH key for `<server>`.
- Never run `deploy.ps1 -FirstTime` again (setup refuses to replace the archive).

## Known limits

- Chat text exists only for lines a collector or member saw live and outside a boss fight; the rest is
  archived as "who wrote when". Server history reaches ~27 h back.
- Roster changes seen only by the roster comparison have a time window, not an exact time.
- Collectors and members are trusted to send real text; relayed lines are checked against the server's
  message ID, author and time, and marked with who relayed them.
