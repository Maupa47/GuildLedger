# Decisions

What the admin decided: a summary of what holds today on top, then the dated log in date order (newer rows override
older ones). `CLAUDE.md` keeps the hard rules and the repository map; the measured facts and the GuildLedger
specification are in [SPEC_GUILDLEDGER.md](SPEC_GUILDLEDGER.md) (until 2026-12-12 they were in `CLAUDE.md`, so
"CLAUDE.md 5.7" below means that file's section 5.7); the finished plans are in [archive/](archive/). Add a dated row
to the log whenever the admin decides something, then its line in the summary.

## What holds today (summary, as of 2026-12-15)

The dated log below, by topic, with dates; a dated row beats this line. New decision: dated row first, then here.

**The pack and the collection**
- One pack, *Amazing Forever Guild Pack*, MIT. Folders, saved data and commands keep their names: `GuildLedger`
  (`/gl`), `AmazingHub` (`/amazing`) (2026-11-13, 2026-11-14, 2026-11-30 D1).
- The bot runs on a small VPS and opens no port; the companion's `direct` mode is for tests (2026-11-11). The bot
  builds each officer's package; the companion finds the files and updates itself (2026-11-19).
- GuildLedger has two roles, member and collector (2026-11-13). Hidden addon messages on the guild channel only for
  uses with a budget in `shared/schema.md` 5 (2026-11-13).
- Silent by default: nothing in chat the player did not ask for (2026-11-13, 11-15, 11-17); the one exception is the
  login greeting with the message of the day (2026-11-18). Map sharing is on by default; positions are never stored
  (2026-11-14, decision 6).

**The hub**
- Our own code, based on GuildOS 1.40.0: no more re-pins, a useful upstream fix is copied by hand, the MIT credit
  stays, nothing in game names GuildOS (2026-11-14, 2026-12-09 cleanup 1). Seven languages (2026-12-09 cleanup 2).
- Tools that act for the player (group posts in /g, auto-invite, bulk rank changes, add-on reminders, chat alerts,
  bank cleanup, warning whispers) exist only with the admin's `AmazingHubDev` addon (2026-11-24, decision 7). One
  exception: a craft order to one crafter also whispers them, from the player's own Send click (2026-11-26).
- The hub's own chat log, roster log and map stay off, GuildLedger's are used (2026-11-14). Officers: ranks 0 to 3
  (2026-12-10). Own and officer alt links count the same (2026-11-24); short alt tags on (2026-12-09, 12-10); the
  same name is the same player (2026-12-09).
- The website link (`Inbox.lua`, `Features/Web/`, `Features/Roster/Look.lua`) stays; its tab stays hidden (2026-12-14).
- The look is a stock Forever window with our own plain art (2026-11-26, redesign rows); side tabs (D2) are not
  decided. The Now page is only widgets; the player picks which, how many per row and their order (2026-11-26).
- The tour is a guided tutorial everybody goes through, without a close button (2026-12-05).
- Other addons: a feature steps back by itself and silently when another addon or the gamepad UI owns the same thing;
  errors go to the guild's collectors without text or names (2026-11-30, D2, D3, D5).

**Loot** (2026-12-01 Loot 1 to 7 and A to G; 2026-12-08)
- One system for the whole guild: points with one fixed price per item (30; off spec 20). The winner is found by the
  answer (main spec first), then the most points, then the roll. Every other model is hidden, not deleted.
- 10 points per boss kill (automatic), 20 per raid night (paid unless an officer switches it off, 2026-12-08),
  Standby 10 by an officer's click; cap 90; everybody starts at 30; no decay. Officers can change the numbers.
- The floor is -30 for guild members and 0 for players outside the guild, a hard limit: nobody wins an item that would
  take them below it (2026-12-08, question 1).
- Points belong to the player; all their characters share one balance; an officer confirms each alt once (2026-12-08).
- Raid leads have an officer rank. The Loot tab and Loot Master show for every player; the loot table opens by itself
  only for officers. Unclaimed items go where the master looter clicks: bind-on-equip and recipes to the bank
  character, bound items to the disenchanter; both are guild-wide lists, the first one in the raid gets it; when the
  rolling ends the answers and rolls are kept in the loot history of the raid's members with the pack (2026-12-15).

**Raids** (2026-12-01 Raids 1 to 22; later rows)
- Sign-up in the addon, per character: level 58 to sign up, 60 to be seated; valid while confirmed in 21 days and
  seen in 14. One to three roles (tank or healer names a second), availability per weekday and per date, the raids
  wanted and the nights at most. Sign-up data outlives changes: kept whole in the archive (2026-12-04).
- The raid week runs Wednesday to Tuesday, raids 3 hours from 20:00 server time, published normally on Friday; times are
  also shown in the player's own time (2026-12-09). A sign-up gives the hours a player can raid; each raid's window
  goes where most of its members can come, hours never decide seats; a raid can be kept whole; Thursday's card asks
  level 60s whether their sign-up is still right; moved players learn it from the card (2026-12-15).
- Planning: the 40 first, then the 20s, then the 10s; seats per size; published only with 60, 90 and 90 % of the
  seats from the guild; five classes in a 10 and an empty tank seat weighs 40 (2026-12-09); whoever sat out last
  week first, then first come, first served (2026-12-08); raids are drafted without a lead too, with a "reserve
  raid lead" (2026-12-09); nights can be closed per week (2026-12-09). A second night is a switch per size, off.
- A published raid shows only to those seated in it (2026-12-09); raids always in date order (2026-12-10).
- Hidden, recording goes on: Cores, Raiders, the Core Sign-up button (2026-12-01), Sessions and Loot > History >
  Equity (2026-12-09).

**Guests** (2026-12-05, 2026-12-08)
- Players of other guilds install the pack as guests: they see the raid sign-up, their raids and their points; J
  stays the game's. Our guild is the one named "Amazing". A sign-up travels through a grouped guild member's hub to
  the officers, later by hidden whisper. An officer accepts a guest once; unaccepted, they leave the list after
  14 days. Guests only fill seats the guild cannot, never lead, have the floor 0 and points per character, get no
  tour; GuildLedger stays idle in other guilds.

**Items and crafts** (2026-12-08)
- Crafts shows the skill to learn a recipe; unseen items say "Source not seen yet"; the browser is Loot > Items;
  members' addons share which boss drops what (question 7); no price per item; trainer levels are recorded silently.
  Shift + click in Crafts links the item (2026-11-26).

**Discord** (2026-12-01 sign-up 2; 2026-12-08)
- No role per character; one class role for the main's class; a named but unlinked member gets voice and the guild
  chat channel only; "I am a guest" gives the Guest role; existing members keep what they have; the bot makes title
  roles itself. Class roles and the new sign-up stay off until `/setup` switches them on (2026-12-08, F2 to F5).

**The cleanup and releases**
- Cleanup C0 to C6 done (2026-12-09 to 14, `docs/dev/archive/cleanup-instructions.md`), removed features' saved data
  stays; 0.10.0 is its first release; CI fails on a new luacheck warning (per file and kind), no Graphify (2026-12-14).

## The dated log

### Collection system (CLAUDE.md, v1)

| Date | Decision | Where it shows |
|---|---|---|
| 2026-11-11 | The bot runs on a small VPS (systemd, no open port); `mode = "direct"` stays for tests | CLAUDE.md 7.5, 11 |
| 2026-11-13 | Hidden addon messages on the guild channel are allowed, for the relay only (later also map and link, each with a budget in shared/schema.md 5) | CLAUDE.md 1, 5.6, 5.7 |
| 2026-11-13 | Two roles in one addon: member (default) and collector; schema 2 | CLAUDE.md 5.2, 5.7 |
| 2026-11-13 | Silent by default: nothing in chat unless the player types a command | CLAUDE.md 5.6 |
| 2026-11-13 | `/gl status` in plain words for every player | CLAUDE.md 5.5 |
| 2026-11-15 | Unasked lines only with `/gl messages on` | CLAUDE.md 5.6 |
| 2026-11-17 | Reports of what is sent and received only in developer mode (`/gl dev on`) | CLAUDE.md 5.6 |
| 2026-11-18 | Exception: the login greeting with the message of the day, on by default (30 s after login since 0.7.0) | CLAUDE.md 5.6 |
| 2026-11-19 | Easy collector setup (0.6.0): the bot builds each officer's package, the companion finds the files and updates itself | CLAUDE.md 6, 7.1 |

### Pack 0.4–0.5 (from docs/dev/archive/PACK_PLAN.md section 0)

**Decisions by the admin (2026-11-13)**
- **Name:** CurseForge project **"Amazing Forever Guild Pack"** (under review). The addon folder stays
  `GuildLedger`, its SavedVariables `GuildLedgerDB`, its slash command `/gl`: nothing to rename, no
  `sv_path` changes for collectors.
- **No fork for now (decision 3).** **Replaced by 2026-11-14 (decision 3 revised, below).** Map, Discord link and activity are built **inside GuildLedger**. The hub
  (GuildOS fork, sections 7–8) is postponed; decide after the new modules run. Members who want the hub's
  features can install GuildOS itself from CurseForge next to the pack.
- **Version 0.4.0** for the first pack release (GuildLedger is already 0.3.0).
- **Testing:** the in-game relay check is not a precondition any more (section 2); relay, map, link and
  activity are tested together in one combined test round when the modules are built.
- **2026-11-14:** licence **MIT** (decision 2, `LICENSE`). Decision 5: linked guild members get the existing
  Discord role **guild-member**; rank roles are many and change (and use emojis), so the bot reads the server's
  roles and the guild ranks and officers set the mapping with `/roles` in Discord (saved in the archive, not in
  config.toml); nicknames: decided later (left alone). Decision 6: map sharing **on by default** with
  `/gl map share off` (overrides rule 8 "opt-in" for the map; positions are still never stored or uploaded).
  Decision 4 (GuildOS courtesy) and 7 (hub chat behaviour) only matter with a fork.
- **2026-11-14, decision 3 revised: fork GuildOS after all** (the admin wants its guild window: professions,
  recipes, recipe browser, roster). Phase 8 audit: docs/addon/HUB_AUDIT.md. Hub decisions: folder `AmazingHub`, title
  "Amazing Hub", slash `/amazing`; chat-posting features **off, officers can enable** (decision 7; **replaced by 2026-11-24, decision 7: only with the developer addon**); the hub's own
  guild chat log, roster log and map are **off** - GuildLedger's are used (bridge in Phase 10); the admin contacts the
  GuildOS author before publishing (decision 4). Sections 7–8 (Phase 9 fork, Phase 10 bridge) apply again; pack
  version with the hub: 0.5.0.

Hub decisions of 2026-11-14 ([HUB_AUDIT.md](archive/HUB_AUDIT.md) "Decisions"): folder `AmazingHub`, title
"Amazing Hub", slash `/amazing`; posting features off by default, officers can enable (**replaced by 2026-11-24, decision 7**); the hub's own chat log,
roster log and map off (GuildLedger's are used); nothing in game says GuildOS or its author (hub by "Maupa"); pack
version 0.5.0.

### Community plan, pack 0.7 (from docs/dev/archive/PLAN_COMMUNITY.md section 4)

Until a question was answered the default applied.

Ask each at the phase named; until answered use the default and say so in `STATUS.md`.

| # | Question | Default | Phase |
|---|---|---|---|
| 1 | Which role does the bot check give (the role Pandez gives today)? In which channel is the Verify button? | **Answered:** keep the two roles Pandez Guard set up, the one members get after the check and the one for bots. The admin renames the members' role; a rename keeps the role's ID, so channel permissions stay. `/setup gate role:` points at that role; the bots' role is not touched. Channel: the one Pandez uses today (assumed, confirm at D1) | D1 |
| 2 | Nickname: "Firstname Surname" of the main, or first name only? | whole name | D1 |
| 3 | Interest list | Raids, Dungeons, PvP, Levelling, Crafting, Social | D2 |
| 4 | Language list (which languages get a role) | **Answered:** all major European languages; the list is in D2 | D2 |
| 5 | Who may see other members' characters (right-click, forum)? | everyone with the linked-member role | D3 |
| 6 | Joined column for officers only (as upstream), or for every member (then the dates must also be synced to members' clients: extra work)? | officers | H10 |
| 7 | Which new upstream features that act for the player stay on (section 2 item 4)? | all off | U |
| 8 | Alt tag rule: shown only when the member chose a tag text or linked the alts themselves; a link only an officer entered shows no tag. Correct? | **Answered:** yes; revised 2026-11-24: both count the same (U1 found they cannot be told apart) | H6 |
| 9 | Linked Roles need a public web address on the server. Build it? | **Answered:** no. Not built: the nickname and the Characters command cover it, and the bot keeps opening no listening port | — |
| 10 | Which bots to remove (section 9) | none removed by us | D7 |
| 11 | Open your own character on the EU armory and paste the address | **Answered:** template `https://worldofwarcraft.blizzard.com/en-us/forever/eu/armory/character/{name}` (section 2 item 13) | D3 |
| 12 | A public line "X joined, main Y" after the first link: which channel? | none | D1 |

### Pack 0.7 (2026-11-24 to 26)

| Date | Decision | Where it shows |
|---|---|---|
| 2026-11-24 | Decision 7: the hub's tools that act for the player (group posts in /g, auto-invite, bulk rank changes, add-on reminders, chat alerts, bank cleanup, warning whispers) are hidden in the CurseForge pack and available in the admin's own install through the `AmazingHubDev` addon | HUB_AUDIT 10.11 |
| 2026-11-24 | Decision 8 revised: self-claimed and officer-entered alt links count the same | HUB_AUDIT 10.8 |
| 2026-11-24 | The hub's saved data without realm is copied to the realm key once | HUB_AUDIT 10.5 |
| 2026-11-24 | Re-pin the hub to GuildOS 1.40.0 | HUB_AUDIT 10.11 |
| 2026-11-25 | A column sort in the member list mixes online and offline members (setting to keep online first) | hub-extra/SettingsPlus.lua |
| 2026-11-26 | Shift + click in Crafts links the item; a recipe without an item links the recipe; the opened recipe also lists the recipe and what teaches it | hub-extra/Materials.lua |
| 2026-11-26 | Reset is always in the member toolbar | tools/rebrand-hub.py |
| 2026-11-26 | A craft order to one crafter also whispers them, in the CurseForge pack too (exception to "nothing on the player's behalf by default": only from the player's own Send click, guild members only) | hub-extra/OrderWhisper.lua |
| 2026-11-26 | Pack 0.7.0 is released with the re-pinned hub and phase H | docs/addon/CURSEFORGE.md |

### After 0.7.0 (next pack: 0.8.0)

| Date | Decision | Where it shows |
|---|---|---|
| 2026-11-26 | The Now page is only widgets. Next raid, Needs me and Activity are widgets like the rest; new widgets: craft orders, guild bank. The player chooses which show, how many sit in a row (1 to 4) and how tall they are (Settings > Interface > Now page) | hub-extra/NowWidgets.lua, SettingsPlus.lua |
| 2026-11-26 | The member list's search field says "Search members" | tools/rebrand-hub.py |
| 2026-11-26 | No guild website link in the hub's bottom bar | tools/rebrand-hub.py |
| 2026-11-26 | "Game guild window" is named "Classic Guild UI" | tools/rebrand-hub.py |
| 2026-11-26 | The hub is restyled to look like a stock Forever window: docs/dev/archive/ui-redesign-instructions.md. Phase R0, the art probe, is built and run | hub-extra/StyleProbe.lua |
| 2026-11-26 | Redesign D1: centred title and the guild's emblem in a medallion top-left. D3: the pack may ship generated textures (leather as in the mockup, dark parchment). D4: one emblem watermark bottom-right, with a setting. D2 (side tabs) stays open | hub-extra/StyleForever.lua, tools/make-hub-art.py |
| 2026-11-26 | Now page: the widgets' order can be changed (Up / Down in Settings); a widget "Adjust widgets" leads to those settings; the search finds them under "widget" | hub-extra/NowWidgets.lua, SettingsPlus.lua |
| 2026-11-26 | Redesign: no stitched seam on the leather footer (may come back later); the resize grip is larger and gold | hub-extra/StyleForever.lua |
| 2026-11-26 | Now page, the usual order of the widgets: Adjust widgets, Needs me, (Bulletin while a notice runs), Craft orders, Guild chat, Next event, Next raid, Guild pulse, Activity, Guild bank, Your loot, the raids countdown, Recruitment | hub-extra/NowWidgets.lua |
| 2026-11-26 | Redesign: the admin wants the whole look built in one go and judges it afterwards, instead of a screenshot round per phase. R3 to R5 are done through the hub's shared factories, one file | hub-extra/StyleWire.lua |
| 2026-11-26 | Redesign: no ornate game art on containers. Cards, insets, buttons and header bars are our own plain canvas with corners cut at 45 degrees (two angles per corner), nothing square behind them; ornaments can come later. Everything of every phase is built at once, adjustments at the end | tools/make-hub-art.py, hub-extra/StyleKit.lua, StyleWire.lua |
| 2026-11-26 | Redesign: one test session at the end, no rounds. Built for it: the guide's layout ideas 1 to 4 (a run of rank changes is one Activity line; the Roster's six tiles are one thin strip; one status word under an order's step bar; the officers' tabs last, after a gap), sub-tabs one size smaller, scroll-bar caps, the game's fill in progress bars, slot frames in the bank grid, a soft shade toward the frame, one selection wash for every table. Idea 5 (side tabs in place of the tab row) is not built: it is decision D2, still the admin's to make | hub-extra/StyleWire.lua, StyleForever.lua, NowWidgets.lua, tools/rebrand-hub.py |
| 2026-11-30 | Other addons, D1: the other addon called *Guild Ledger* is ignored (nobody in the guild uses it); our folder, saved data and command names stay | docs/dev/COMPAT_REPORT.md F1 |
| 2026-11-30 | Other addons: the admin installed about 400 addons (736 folders) for the scan instead of a hand-picked list | docs/dev/COMPAT_CORPUS.md |
| 2026-11-30 | Other addons, D2: the guild-key swap steps back by itself while the native gamepad UI is on or another addon owns the guild key or Blizzard's guild window (ClassicUI Forever, EllesmereUI's Blizzard skins, the hub's upstream) | hub-extra/CompatLadder.lua |
| 2026-11-30 | Other addons, D3: a feature that steps back does so silently; the footer says "N off", /amazing compat says why, one line the first time the hub opens afterwards | hub-extra/CompatLadder.lua |
| 2026-11-30 | Other addons, D5: errors are reported to the guild's collectors (the admin's wish): signature, feature, versions, addon-set hash, other addons in the stack; no text, no names; budget in shared/schema.md 5. The hub hands its errors to GuildLedger through one narrow write, GuildLedgerAPI.ReportError | addon/GuildLedger/Beacon.lua, companion/guildledger/beacons.py |
| 2026-11-30 | Other addons: K3 and K4 built together, as asked; the lab (K5) and the in-game round (K6) wait | docs/dev/archive/compat-instructions.md |
| 2026-12-01 | Sign-up 2, decision 1: no role per character (Discord allows 250 roles, the guild has about 600 characters); a character belongs to one Discord user in the bot's database, the nickname shows the main | docs/dev/archive/signup-instructions.md 2 |
| 2026-12-01 | Sign-up 2, decision 2: one class role per class, for the main's class, coloured like the class | docs/dev/archive/signup-instructions.md 4 |
| 2026-12-01 | Sign-up 2, decision 3: a member who named a character but has not linked in game gets voice channels and the Discord guild chat channel only; after the in-game link (Verified) access is normal | docs/dev/archive/signup-instructions.md 4 |
| 2026-12-01 | Sign-up 2, decision 4: existing members keep what they have; a reset is talked over with the guild master first | docs/dev/archive/signup-instructions.md 6 rule 7 |
| 2026-12-01 | Sign-up 2, decision 5: at the character step a second choice "I am a guest": Guest role, voice channels only | docs/dev/archive/signup-instructions.md 3 |
| 2026-12-01 | Sign-up 2, decision 6: language and interest roles stay; the bot creates and deletes title roles itself, without permissions, at the bottom of the role list | docs/dev/archive/signup-instructions.md 4 |
| 2026-12-01 | Sign-up 2, defaults until the admin says otherwise: characters all out of the guild past the grace period make a Guest; guild ranks 0 and 1 cannot be named in the sign-up; a character not on the member list goes to the officers for one click | docs/dev/archive/signup-instructions.md 2 |
| 2026-12-01 | Loot 1: one model for the whole guild, points with a fixed price per item (the hub's `dkp`); no model per raid team | docs/dev/archive/loot-instructions.md 2 |
| 2026-12-01 | Loot 2: the winner is found by the answer first (main spec before off spec), then the most points, then the roll | docs/dev/archive/loot-instructions.md 2 |
| 2026-12-01 | Loot 3: numbers to start with, changeable by officers: 10 points per boss kill, paid automatically; 30 points per item; cap 90; new raiders start at 0; no decay. **Starting points replaced by Loot B, the same day (everybody starts at 30)** | docs/dev/archive/loot-instructions.md 2 |
| 2026-12-01 | Loot 4: not used and hidden: bidding (open and sealed), EPGP, loot council, Suicide Kings, karma, +1, wishlists, priority lists, soft reserves, TMB, the rule editor, a points pool per raid team | docs/dev/archive/loot-instructions.md 2 |
| 2026-12-01 | Loot 5: hidden, not deleted: code and saved data stay; only the pack's screens, commands and defaults change | docs/dev/archive/loot-instructions.md 2 |
| 2026-12-01 | Loot 6: raid leads have an officer rank, so they can award and charge points | docs/dev/archive/loot-instructions.md 2 |
| 2026-12-01 | Loot 7: points belong to the player, not the character; all of a player's characters share one balance (phase L5) | docs/dev/archive/loot-instructions.md 2 |
| 2026-12-01 | Loot defaults until the admin says otherwise: the Loot tab and Loot Master on for every player (reverses 2026-11-14 for this module); the loot table opens by itself only for officers | docs/dev/archive/loot-instructions.md 2 |
| 2026-12-01 | Raids 1: raid sign-up happens in the addon; Discord comes later | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 2: a raider names one to three roles in order; whoever names tank or healer must name a second role | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 3: "I can lead a raid" is a tick an officer approves; every raid needs one approved lead. **Partly replaced by 2026-12-09: raids are drafted without a lead too, and a reserve lead leads when no approved one is in the raid** | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 4: a raider picks the raids they want (10, 20, 40) and how many nights a week at most | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 5: availability per weekday: want, can, backup only, no; a single date can override the weekday either way | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 6: raids run 20:00 to 22:00 server time; a group that wants other times agrees itself | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 7: the raid week runs from the weekly reset (Wednesday) to Tuesday; an officer publishes the next week, normally Friday evening; the first week on Monday 2026-12-07 | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 8: seats: 10 = 2 tanks, 2 healers; 20 = 3 to 4 tanks, 4 healers; 40 = 4 to 6 tanks, 8 healers; the rest damage; officers can change them | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 9: the 40 is planned first, then the 20s, then the 10s | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 10: a raid is published only with a minimum of seats filled from the guild: 40: 60 %, 20: 90 %, 10: 90 % (settings) | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 11: seats the guild cannot fill stay open; the raid lead fills them with outside players | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 12: a 10 should have at least six different classes. **Replaced by 2026-12-09 (five classes, an officers' setting)** | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 13: two ways to solve a week: fresh, and keep groups | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 14: groups are balanced by gear for now; a stacked first group comes later | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 15: whoever sat out last week is placed first | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 16: a seated raider can say "can't make it"; the lead then sees the backups for that night and role; a sign-up after publishing is a backup for that week | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 17: everyone who asked for a raid and got none sees a reason in plain words | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 18: a raider may name one person they would like to raid with | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 19: confirmations, cancellations and no-shows are counted from the first week | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 20: a second night for an unfinished raid is a switch per raid size, off for now | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 21: everyone sees the Raids tab; signing up needs a character of level 58 or higher | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids 22: the solver's weights are settings the officers can change | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids defaults until the admin says otherwise (**one sign-up per player replaced by the row "a sign-up is per character", the same day**): one sign-up per player for one character; seated only at level 60 (sign-up from 58 is for planning); a sign-up counts while confirmed in the last 21 days and the character was seen in the last 14; the class rule applies to 10s only | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Loot A: off spec costs 20 of an item's 30 (pack default `osPercent` 67) | docs/dev/archive/loot-instructions.md 2 |
| 2026-12-01 | Loot B: a balance may go below zero down to -30 for guild members; outside players (not on the guild roster) down to 0; everybody starts at 30 (`startingPoints` 30) | docs/dev/archive/loot-instructions.md 2 |
| 2026-12-01 | Loot C: 20 points for attending a raid night, also when no boss dies (`raidAward` 20) | docs/dev/archive/loot-instructions.md 2 |
| 2026-12-01 | Loot D: a ready-made reason "Standby", 10 points, awarded by an officer's click | docs/dev/archive/loot-instructions.md 2 |
| 2026-12-01 | Loot E, F, G as proposed: unclaimed bind-on-equip to the bank character, unclaimed bound items to the disenchanter (the master looter clicks); recipes to the bank character, officers hand them out; "main spec" = the role the raider fills in that raid | docs/dev/archive/loot-instructions.md 2 |
| 2026-12-01 | Raids: a sign-up is per character, not per player (a player may raid with an alt on other nights); seated only at level 60; valid while confirmed in 21 days and seen in 14; class rule for 10s only (default, not contradicted) | docs/dev/archive/organisation-instructions.md 2 |
| 2026-12-01 | Raids: hide Cores, Raiders and the Core Sign-up button; the Raids tab shows Organisation, Sessions, Audit and Raid Tools (**Sessions: replaced by 2026-12-09, hidden**); sign-ups may travel over the guild addon channel | docs/addon/ORG_AUDIT.md |
| 2026-12-04 | The raid sign-up data must outlive changes: records kept whole in the archive (companion and bot, `raid_signups`, `raid_plans`, `raid_stats`), unknown fields kept by older clients, own sign-ups mirrored account-wide | shared/schema.md 8 |
| 2026-12-04 | Before distributing 0.9.0: a tour of the important tabs at first start; the roster without the left panel (rank and class as columns); role icons in guild chat; search with words in any order and every setting; craft orders without the materials step and the trade bars, a note on who brings the materials; "Ask them" whispers for enchants; the compat report's "what to do" on its own line | STATUS.md |
| 2026-12-05 | Guest mode: players outside the guild who raid with us install the pack as guests; the hub shows them only the raid sign-up, their raids and their points, and does not take over the guild key (J opens the game's own window). Route: while grouped with a guild member who has the hub, the sign-up travels over the group channel and that member's hub passes it to the officers; the guest's hub remembers the officers it saw and later sends changes to them directly (hidden addon whisper). An officer accepts a new guest once; until then the guest is "guest, waiting" in Planning. Guests only fill seats the guild cannot fill (Raids 11). Guests are in the points system as outsiders (Loot B: floor 0) | admin, 2026-12-05 |
| 2026-12-05 | 0.9.2: the tour has no close button on a replay either (everyone goes through with Next); the Settings button "Show welcome again" and the search ("tour", "tutorial", "welcome") start the guided tour; "I would like to raid with" lists matching guild members as you type and shows the chosen one; hub whispers never write into the game's chat box (a /ginvite typed afterwards was blocked); everybody does the tour once more (Tour.VERSION 3) | admin's round of 2026-12-05 |
| 2026-12-05 | The tour becomes a guided tutorial the player has to go through: no close button (closing the hub only pauses it), a frame around each feature, the box jumps to the feature, the player clicks the things themselves where that works, texts of a few words. Order: widgets, search (settings, members, items, recipes), Classic Guild UI, Crafts, Settings, Raids last with "sign up" | addon/hub-extra/Tour.lua |
| 2026-12-08 | Guest mode defaults, taken by Claude until the admin says otherwise: our guild is the one named "Amazing" (players of other guilds are guests too); a guest may type any name as buddy; guests never lead and do not count for the guild's minimum; a guest's sign-up goes stale like a member's; one nobody accepts leaves the list after 14 days; points per character; no guest tour; GuildLedger stays idle in other guilds | docs/addon/GUEST_AUDIT.md |
| 2026-12-08 | Loot L3 (Claude's reading of Loot C): the raid-night points are paid unless an officer switches "Pay the raid-end awards" off; upstream paid them only once somebody had switched it on | addon/hub-extra/LootScreens.lua |
| 2026-12-08 | Item database, the plan's defaults A to G, taken by Claude until the admin says otherwise: Crafts shows the skill to learn a recipe; unseen items listed as "Source not seen yet"; the browser is Loot > Items; clients do not share drops in game (**replaced by 2026-12-08, question 7**); no price per item; officers see whether anybody knows a recipe; trainer levels are recorded silently | docs/dev/archive/database-instructions.md 3 |
| 2026-12-08 | Loot decision 7 confirmed: points belong to the player (account), not to each character; raiding starts Friday 2026-12-11 | docs/dev/archive/loot-instructions.md L5 |
| 2026-12-08 | L5, Claude's reading: an officer confirms each alt once (Loot > Points > Alts) before it shares points, because any member can claim any character as an alt and would then spend that player's points; the confirmed list travels with the points; merging counts the starting points once and keeps the cap of 90; separating an alt starts it at 0 | addon/hub-extra/LootAlts.lua |
| 2026-12-08 | Question 1: -30 is a hard limit: nobody wins an item that would take them below it (main spec from 0 points, off spec from -10; players outside the guild from 30 and 20) | addon/hub-extra/LootPack.lua |
| 2026-12-08 | Question 7: members' addons tell each other in game which boss drops what (reverses item database default D) | addon/hub-extra/DropShare.lua, shared/schema.md 5b |
| 2026-12-08 | Questions 2 to 6 and 8 confirmed: an officer confirms alts; raid-night points paid automatically; members of other guilds may be guests; guests never lead; an unaccepted guest leaves after 14 days; one price for every item | docs/dev/QUESTIONS.md |
| 2026-12-08 | Sign-up 2, F2 to F5, Claude's readings: class roles are off until `/setup signup class_roles:on`; without a guest role nobody loses the member role; `/unlink` also removes characters only named, and somebody left with none becomes a guest; a declined person stays a guest; "Not on the list" refuses names that are on the list; at most three waiting characters per person; the whole new sign-up is off until `/setup signup state:on` | docs/discord/SERVER.md 3 |
| 2026-12-08 | Too many sign-ups: first come, first served. Claude's reading: the raid's tanks, healers and lead come first, then whoever sat out last week (Raids 15), then the earliest sign-up; changing a sign-up keeps the place in line, withdrawing loses it; sign-ups from before count from their last save; "keep groups" keeps last week's members | addon/hub-extra/OrgSolver.lua firstCome |
| 2026-12-09 | Hub: the same name is the same player (points rows under a first name or another spelling are added to the whole name's); a Discord invitation in the bottom bar; short alt tags by default; a card when something about the raids needs attention; raid times in the player's own time too when it differs | addon/hub-extra/Names.lua, RaidNews.lua, ServerClock.lua |
| 2026-12-09 | Raids > Sessions and Loot > History > Equity hidden, recording goes on; raids are drafted without a raid lead too; the sign-up offers "reserve raid lead". Claude's reading: a reserve lead needs no approval and leads only when no approved lead is in the raid; raids with a lead are formed first | addon/hub-extra/OrgSolver.lua, OrgPanel.lua |
| 2026-12-09 | Draft: nights can be closed per week ("No raids on", on the officer's PC); the planner weighs an empty tank seat at 40 (a healer's 15) and wants five classes in a 10 (was six); both are officers' settings. 20s and 10s may share a night with other sizes | addon/hub-extra/OrgSolver.lua, OrgDraft.lua |
| 2026-12-09 | Draft shows who has no raid at all that week and who has no 10 or no 20 (to look for a group). Guests are listed too (marked), so the leftovers can form a group together. Claude's reading: a seat answered "no" counts as none; no change to how the planner chooses | addon/hub-extra/OrgPlan.lua (Plan.Coverage), OrgDraft.lua |
| 2026-12-09 | A data editor for the admin only (/amzfix, developer addon, never packed): craft orders, points, loot history, drops seen, raid sessions, raid stats, guild bank, and every field of the saved data. Claude's reading: changes go to the other players only where the hub has a way (points as entries every officer applies, session delete, order cancel, stats document, bank request state); the rest is this PC's copy. For that, officers may now cancel anyone's open craft order (the pack accepts it) | addon/AmazingHubDev/Fix.lua, FixUI.lua; tools/rebrand-hub.py |
| 2026-12-09 | A published raid shows only to those assigned to it: its calendar event (month view, next raid, dashboard) is hidden from everyone without a seat, and This week shows members only their own raids' rosters. Claude's reading: officers too see only their own raids' events (the whole plan stays in This week and Draft for them); a seat on any character of the account counts | addon/hub-extra/OrgPlan.lua (Plan.HideEvent), OrgWeek.lua; tools/rebrand-hub.py (CalendarPanel) |
| 2026-12-09 | Cleanup 1: the hub is our own code from now on. No more re-pins to newer GuildOS versions; a useful upstream fix is copied by hand. The MIT credit stays. (Takes effect in C2; until then the hub is still built by the script) | docs/dev/cleanup-instructions.md 2 |
| 2026-12-09 | Cleanup 2: the hub keeps 7 languages (enUS, deDE, frFR, esES, itIT, ptBR, ruRU); koKR, zhCN and zhTW are removed (C3) | docs/dev/cleanup-instructions.md 2 |
| 2026-12-09 | Cleanup 3: the cleanup runs in phases C0 to C6, one at a time | docs/dev/cleanup-instructions.md 7 |
| 2026-12-09 | Cleanup 4: the plan is the Claude Doc "Guild addon cleanup plan"; docs/dev/cleanup-instructions.md is its build order. It replaces three older rules: "never edit addon/AmazingHub by hand", "change a rule in tools/rebrand-hub.py and run it again", "no UI beyond slash commands" | docs/dev/cleanup-instructions.md |
| 2026-12-10 | Raids always in date order (night, then the bigger raid). The short alt tag on by default: switched on once more for everyone (chat defaults 3), and [M] / the main's name also from the officers' points alt list where members linked no alts | addon/hub-extra/OrgPlan.lua (Plan.SortRaids), PackTweaks.lua |
| 2026-12-10 | Officers are guild ranks 0 to 3 (were 0 and 1). Claude's reading: the hub's default becomes 3; saved data nobody set moves to 3 once; the guild master's client sends 3 to the guild once, so clients with another stamped value follow; officers can still change it in Settings | tools/rebrand-hub.py (Core.lua default), addon/hub-extra/PackTweaks.lua |
| 2026-12-10 | Cleanup, defaults taken by Claude until the admin says otherwise: nothing from C2 to C4 on CurseForge before the first raid evening (2026-12-11) is over, 0.10.0 is the first release with them; raid bugs come first, fixed on `main` and released from there; saved data of removed features stays untouched; questions A (keep the hidden loot models), B (delete GLMeterProbe in C3), C (do not split the large upstream files) | docs/dev/cleanup-instructions.md 2 |
| 2026-12-12 | Cleanup C2, the admin's answers to the plan: (1) comments in upstream hub files that named the retired build script or `addon/hub-extra` are repointed too, not only those of our 48 files (comments only, proven by comparing the code tokens); (2) `tools/build-catalog.py` is run once with a download from wago.tools to prove it rewrites the same data (it did; nothing kept); (3) luacheck 1.2.0 (the official `luacheck.exe`) is downloaded to a temporary folder and run once to list the warnings in our hub files (not installed on the PC). Claude's readings: the version test compares all four places of the pack's one number (hub and GuildLedger, as the release steps say "all the same"); "CLAUDE.md 5.x" comments in GuildLedger stay as they are (CLAUDE.md explains them) | docs/dev/cleanup-instructions.md C2; docs/dev/OPEN.md "Cleanup leftovers" |
| 2026-12-12 | Cleanup C3: each step (and each module group of step 3) is its own pull request, branched from `main` after the admin merged the previous one; never stacked on an unmerged branch | docs/dev/cleanup-instructions.md 5 |
| 2026-12-12 | Cleanup C3 step 3b, the admin's answers to the plan: (1) the founding is removed with the website's features, although it worked without the website (it was off by default and never tested); (2) the website link (`Inbox.lua`, `CompanionExport`, `CompanionImport`, `SiteLoot`, `UI/WebPanel.lua`) stays until C4b (Raids), because the Raid night Invite button is built from it: there the button moves into our own Org code first, then the five files go. **Part 2 replaced by 2026-12-14 (the website link stays)** | docs/dev/OPEN.md (Cleanup leftovers, C3 step 3b) |
| 2026-12-13 | Cleanup C3 step 3c (alliance), the admin's answers to the plan: go for the deletion as listed (the five alliance files, their references, the checks `alliance-link` and `retail-alliance-spec`); (1) the guild chat feed's grouping function (`AllianceChat.GroupLog` and `GROUP_WINDOW`, used by `UI/CommunityPanel.lua`) is copied word for word into `CommunityPanel.lua` with a check holding its four old self-test cases, then `AllianceChat.lua` goes with the rest; (2) the guarded `/amazing ally` command line stays (as `/amazing offer` and `attune` in 3a) and does nothing; its three help lines go, and `commands-in-ui` lists `ally` as chat-only. Claude's reading: the website's shared bans (`alliance-bans.lua`, BanList, the Management screen) are not this group and stay with the website link | docs/dev/OPEN.md (Cleanup leftovers, C3 step 3c) |
| 2026-12-13 | Cleanup C3 step 3d (recruiting network), the admin's go for the plan with Claude's five recommendations: (1) Trials keeps no host: it was unreachable inside the hidden Recruitment tab and stays unreachable (a sub-tab with no host is nowhere, `UI/FeatureRegistry.lua`); a new home is for C4; (2) `Modules/AmzHubGossip.lua` goes with this group, not with the presence mesh (only recruiting listened to its beacons and whispers); (3) the website export's always-empty `joinRequests` goes with `JoinRequests`; (4) a character with no guild who clicks the hub or types `/amazing lfg` reads "Not in a guild — addon inactive." instead of the guild finder; (5) the Now page's Recruitment card stays (off by default; it says the module is off) until C4. The guarded commands `/amazing recruit`, `autoinvite`, `scout`, `beacon`, `lfg` stay and do nothing, as `ally` in 3c; their help lines go | docs/dev/OPEN.md (Cleanup leftovers, C3 step 3d) |
| 2026-12-13 | Cleanup C3 step 3e (replaced by GuildLedger), the admin's go for Claude's recommendation: (1) `Modules/GuildChat.lua` stays: GuildLedger replaced only its logging of /g (off since the fork), while the Guild > Chat tab and the Now page's guild chat card read the server's history, switch channels and send through the rest of it, unguarded; it moves with the chat feed in C4, not deleted now; (2) the hub's own guild map goes (`Modules/GuildMap.lua`, `UI/GuildMap.lua`, the check `minimap-dots`): it sent and read nothing, and `/amazing map`, the minimap menu's Guild Map and Settings' Open world map already ran GuildLedger's replacement (`UI/LedgerPanel.lua`), which opens the world map; the CommSystem code `MP` stays reserved as a name | docs/dev/OPEN.md (Cleanup leftovers, C3 step 3e) |
| 2026-12-13 | Cleanup C3 step 3f (presence mesh), the admin's go for the plan with Claude's three recommendations: (1) the version compare the update notice ("Amazing Hub X is out") and Raids > Audit > Sync's outdated count took from `Modules/Mesh.lua` (`Mesh.CompareVersions`, the second unguarded) is copied word for word into `Modules/CommSystem.lua`, as the chat feed's grouping in 3c; then `Libs/LibAmzHubMesh.lua`, `Modules/AmzHubNet.lua`, `AmzHubNetWire.lua` and `Mesh.lua` go; (2) `Libs/AceComm-3.0.lua` and `Libs/CallbackHandler-1.0.lua` go with them (nothing else used them); (3) `/amazing probe channel` goes (it measured a channel for the recruiting beacon and the mesh; its check `probe-channel` was EXPECTED_FAIL). The mesh's prefixes (`AmzHubNet`, `AmzHubPing`, `AmzHubAlert`, `AmzHubTrace`, `AmzHubPeers`, `AmzHubRelay`, `AmzHubProbe`) are retired with it: no sender is left, a client of the last release that still says hello is heard by nobody or dropped by prefix (`addon/tests/hub_removed.lua`), and no prefix or format of a feature in use changes. The roster's Version column shows the guild sync's version (the hello's could be up to about 5 minutes fresher); the member detail's sibling-addon suffix and Audit > Sync's mesh line go | docs/dev/OPEN.md (Cleanup leftovers, C3 step 3f) |
| 2026-12-14 | Cleanup C3 step 4, the admin's go for Claude's default to question B: `addon/GLMeterProbe` is deleted although its test (M1 to M6) never ran. The damage meter question (what `C_DamageMeter` gives an addon) stays open and unmeasured; the probe can be restored from commit `b7545a2` | docs/dev/OPEN.md section 2 |
| 2026-12-14 | Cleanup C3 step 5 (docs), the admin's go for the plan, including push and pull request in the same go (no in-game checks: no file the game reads changes). `THIRD_PARTY.md` needs no change (3f already dropped AceComm-3.0 and CallbackHandler-1.0). Not in the plan, Claude's choice under the docs rule "finished work goes to DONE-2026" (the admin may object): the C3 entries leave `STATUS.md` for `docs/dev/archive/DONE-2026.md`. The two-client test of C3's closing round is still open | docs/addon/HUB_AUDIT.md "Removed in cleanup C3"; docs/dev/OPEN.md section 4 |
| 2026-12-14 | Cleanup C4a (moves only), the admin's go for the table `docs/dev/archive/C4-moves.md`: (1) five folders the plan did not name, for the original hub's features outside its list: `Features/Leadership`, `Guild`, `Journal`, `Groups`, `Web` (Web until C4b Raids decides); (2) a panel named like its module goes into the feature's `UI/` (`Leadership/UI/ModAlerts.lua`, `Loot/UI/LootCouncil.lua`, `Groups/UI/PugInspector.lua`), as no file may be renamed; (3) the file paths in code comments are repointed too, as in C2. Graphify is not installed: step 7 skipped. Claude's choices, told to the admin: `test_hub.py` keeps the hub-wide tests, GuildOS's check runner and the shared helpers (the guard goes to `test_hub_guard.py`, each feature to `test_hub_<feature>.py`); the feature READMEs stay out of the pack zip (`tools/package-collector.ps1`); `Inbox.lua` stays at the hub's top; translation files, the archive, DECISIONS and copied error stacks keep the old paths | docs/dev/archive/C4-moves.md; docs/dev/INGAME_TESTS.md CF1 to CF7 |
| 2026-12-14 | Cleanup C4b step 1 (Compat), the admin's go for the plan: the self-repair's wrapper of `UI:GetMainWindow` (the footer's "N off" and the first-open line) becomes a registration with a named hook of the window, `UI:OnMainWindow(fn)` in `UI/Window.lua` (run once per window right after it is made, in TOC order, each guarded); from now on a feature adds to the main window only through that hook, never by wrapping `UI:GetMainWindow`; the five other wrappers (Search, Style, Tour, Guest, the server clock) go with their own features' steps. A test that builds the real window (`addon/tests/hub_window.lua`) was written against the old code first. The features C4b's order does not name (Now, Ledger, Bank, Guild, Journal, Groups, Web, Leadership) wait for the admin's choice | docs/dev/OPEN.md Cleanup leftovers; docs/dev/INGAME_TESTS.md CK1 to CK7 |
| 2026-12-14 | Cleanup C4b step 2 (Style), the admin's go for the plan: the Classic look's wrappers of the widget builders (`UI/Helpers.lua`), `Style:Paint`, `AmazingHub:RepointColors` and the window's layout become a step at the end of each of those functions (`Style:After`, `Core/Style.lua`); the window's frame attaches through `UI:OnMainWindow`. "One entry file" (cleanup plan C4b item 3): the three Classic-look files stay three (frame, parts, wiring; merged they would be about 1,150 lines against the plan's 800-line rule) and `UI/Style/StyleWire.lua` is the one place where the look attaches to the hub. `StyleProbe` moves to `addon/AmazingHubDev` (nothing in the pack calls it); a player without the developer addon gets a line saying so, the saved key `styleProbe` stays. The two wrappers of `UI:CreateInput` (ClearBox's × and the look's magnifier, whose order shows) go together in the Search step | `Core/Style.lua`, `UI/Helpers.lua`, `UI/Style/`, `addon/AmazingHubDev/StyleProbe.lua` |
| 2026-12-14 | Cleanup C4b step 3 (Pack), the admin's go for the plan ("do as recommended"): Pack's 13 wrappers (PackTweaks: `AmazingHub:Print`, the `/amazing` command, `UI:CreateButton`, `UI:CreateCheckbox`, `AmazingHub:InitModules`, `ChatTweaks:Initialize`, `AltRoster:ShortTag`; Windows: `UI:StylePopup`, `UI:ToggleMain`; SettingsPlus: `AmazingHub:RefreshSettingsPanel`, the Form's `Section`, `Check` and `Layout`) become a call by name inside each of those functions, at the same point, each guarded by `if AmazingHub.<Name> then`; (1) Roster's two (`ChatTweaks:Initialize`, `AltRoster:ShortTag`) now, not in Roster's step; (2) the Settings change behind the scenes is accepted: the first page of a session is built once (it was built twice, the hidden first copy came from the wrapping). No load order change. A test keeps Pack from wrapping again. Found by the review and done the same way: WhisperBox replaced `AmazingHub:OpenWhisper` (`Core/Utils.lua`) outright; Utils' function now hands over to `PackOpenWhisper` first. | `addon/AmazingHub/Features/Pack/README.md`, `docs/dev/OPEN.md` Cleanup leftovers, `docs/dev/INGAME_TESTS.md` CP1 to CP13 |
| 2026-12-14 | Cleanup C4b steps 4 and 5 (Search and Tour), the admin's go ("do as recommended"): (1) the two steps are built on one branch and go in one pull request with one in-game round (CT1 to CT12), against the plan's "one feature per pull request" (both are small, and few bugs came up so far); (2) the visible fix of a quirk from 0.8.0 is included: in the Classic look a search field keeps room for the × on the right (22, was 6), so long text no longer runs under it. Otherwise their wrappers become calls by name inside the functions they followed, in the same order; the title-row search box is fitted before the Classic frame's step again (0.9.6's order; the same title row, `hub_window.lua` section 4); `/amazing tour [skip]` is still taken before the hub's own commands (LootPack's wish and softres words, still a wrapper until Loot's step, now come before it; no word is shared). The admin asked for "C4b and C4c"; no C4c exists, Claude read it as the next two C4b steps and said so in the plan | `docs/dev/OPEN.md` Cleanup leftovers; `docs/dev/INGAME_TESTS.md` CT1 to CT12 |
| 2026-12-14 | Cleanup C4b, the rest (Crafts, Loot, Raids, Roster with guest mode, Now), the admin's words: "lets do all steps of c4, everything worked till now so do them in one go, ignore the instructions that said step by step". Claude's reading and choices: (1) one branch (`cleanup/c4b-6-rest`), one pull request and one in-game round (CU1 to CU13), with one commit per feature so each can be reverted alone; (2) the raid features are included now, against the plan's "Raids last, when the raid weeks are over" ("all steps"); (3) every remaining wrapper or replacement by one of our files (the 97 functions a load-by-load inventory found: Loot 58, guest mode 24, Crafts 2, Now 2, Raids and Roster the rest; and the window's own `SetActiveTab`) became a call by name inside the function, at the same point and in the same order; a stack of wrappers on one function was folded all layers at once, inner to outer; `RaidFixes.lua` now exports `AmazingHub.RaidFixes`, NowWidgets' page function is `NowWidgets.Panel`; (4) the website link's removal (decision 2026-12-12: move the Invite stepper into Org, then delete the five files) is a behaviour removal, not a fold: it goes on a second branch stacked on this one, its own pull request, so the folds can be merged without it; `Features/Roster/Look.lua` (the barber's-chair look, which only feeds the website) goes with it, Claude's choice beyond the five files, its `look` field and saved key kept (**item 4 replaced by 2026-12-14: the website link stays**); (5) left for later, each named in `docs/dev/OPEN.md`: splitting the large files (C4b item 4), the second copy of the whole-hub test frames, the guest's `/amazing search` quirk, and the C3 leftovers that said "C4" (Trials' home, the Now page's Recruitment card, GuildChat's dead parts, the unused Compat functions, the third copy of the version compare) | `docs/dev/OPEN.md` Cleanup leftovers; `docs/dev/INGAME_TESTS.md` CU1 to CU13 |
| 2026-12-14 | The website link stays, the admin's words: "all tests passed, i would say keep the website link, what do you recommend?"; Claude recommended the same. It replaces part 2 of the decision of 2026-12-12 (the five files were to go after C4b Raids): the inventory showed that far more than the Raid night's Invite button stands on them (`/amazing roster` and `raid start`, the Now page's raid button, the login raid prompt, the pasted cores, Discipline's Discord warnings, the shared bans, the wishlist's site loot) and about 25 checks test them. `Inbox.lua`, `Features/Web/`, `Features/Roster/Look.lua` stay as they are; the Web tab stays hidden (PackTweaks, `OFF_UNTIL_TESTED`) | `docs/dev/OPEN.md` Cleanup leftovers (C4b, the rest) |
| 2026-12-14 | Cleanup C5 (the docs), the admin's go for the plan with Claude's four recommendations ("go do as recommended"): (1) check rounds with no result ever written down (phase 7, test round 2, the 0.4 pack round, the 0.5.4 Bridge round) are archived under "No result recorded"; (2) C3 step 3a's CG1 to CG7 likewise, covered by the C3 closing SMOKE_TEST of 2026-12-14; (3) the read block on `COMPAT_CORPUS.md` in `.claude/settings.json` moves with the file to `docs/dev/compat/`; (4) the rules for the whole hub go into `.claude/rules/hub.md`: the guard's whisper and channel functions and "never branch on `WOW_PROJECT_ID`". Claude's choices, told to the admin: the third rule of (4), raid days on the server's clock, went into the Raids README instead, because 18 other hub files use local time (`date()`) and it holds for the raid organisation only; C4's entry moved from `STATUS.md` to `archive/DONE-2026.md`, as C3's did; `COMPAT_SURFACE.md` regenerated (only its stale line numbers changed); `TEST_NOW.md` and `QUESTIONS.md` stay in `docs/dev/` (still open) | `docs/dev/checks/README.md`, `docs/dev/archive/checks-done-2026.md`, `docs/dev/OPEN.md` Cleanup leftovers (C5) |
| 2026-12-14 | Cleanup C6 (keep it clean), the admin's answers ("do as you recommend"): (1) the luacheck baseline counts warnings per file and per kind, not per line (warnings about globals also per name), so moving code breaks nothing and a new warning fails CI (a lower count asks for `--update`, so the baseline stays tight); today's warnings are allowed, the hub's upstream files, `Core/` and `AmazingHubDev` are linted too, luacheck 1.2.0 is pinned in CI; (2) Graphify is not installed and not used: `docs/dev/CODE_MAP.md` (C4a) does its job, no comparison run; (3) release 0.10.0 is its own step after C6 is merged: Claude prepares version, changelog and package, the admin runs the two-client test first, then bot, tag, CurseForge. C6 was built on `cleanup/c5-docs` while PR #20 was still open and is moved onto `main` before its pull request (rule of 2026-12-12) | docs/dev/archive/cleanup-instructions.md 7 C6 |
| 2026-12-15 | Raid and loot wishes after 0.10.0, the admin's answers to Claude's plan ("we build everything right now": all six on one branch, one pull request, one in-game round): (1) a proposed raid can be kept whole ("keep this raid"): its members stay as they are, the planner fills the other raids around them and officers still change the kept raid by hand; (2) players moved after publishing learn it from the Raid News card as today, no whisper; officers see who a new publish moves before they confirm; (3) when an item's rolling ends, every answer (main spec or off spec) and roll is published and stored with the loot history: clicking an item there shows them, for everybody; (4) the rarity setting stays; disenchanters and bank characters become one list each for the whole guild ("its just a list"), checked against the raid group when an item is given; (5) raid hours: the base raid is 3 hours (was 2) for everybody; at sign-up a player gives from which hour to which hour they can raid, one window for all days; after seating, each raid's 3-hour window is set where the most of its members can come, and officers see a note when the raid could run longer; hours never decide who is seated; (6) every Thursday the Raid News card asks every level 60 character of the guild whether their raid sign-up is still right (in game only, no chat, no Discord). Claude's reading where the answers left it open: officers edit the two lists, like the special items; with no disenchanter of the list in the raid nothing is given (the master looter is told), a bank item then goes to the first of the list; rolls are kept by the raid members who run the hub, from the award on, and "for everybody" means every raid member with the pack, who opens the history (players who were not in the raid have no record of them); "keep this raid" is per raid and ends with Publish | addon/AmazingHub/Features/Raids/, Features/Loot/, docs/dev/checks/raids.md, docs/dev/checks/loot.md |
