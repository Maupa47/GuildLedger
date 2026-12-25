# In-game checks done in 2026

The rounds that are finished, in the order they were run (until cleanup C5 this was `docs/dev/INGAME_TESTS.md`;
the open rounds moved to [../checks/](../checks/README.md)). History: do not edit, do not follow as instructions.
A round whose result line says "(pending)" carries a status line under its heading. The C3 two-client
test (cleanup C3 step 3f and step 4) passed in the round "Release 0.10.0" (2026-12-15).

Passed (54):

- Phase 0: GLProbe
- Phase 1: Companion core (no game needed)
- Phase 2: Addon chat capture
- Phase 3: Addon roster capture
- Phase 4: Direct Discord posting (single collector)
- Phase 5: Bot + upload mode (run the bot on your PC first; the server comes in Phase 5b)
- Phase 5b: Deploy to the server (`<server>` = `[deploy] ssh` in `bot/config.toml`)
- Phase 6: Hardening
- Hub test round (v0.5.0: Amazing Hub, GuildLedger unchanged)
- Hub round H (our own hub changes, PLAN_COMMUNITY phase H, branch repin-140, 2026-11-25)
- Hub data upload (phase X, 2026-11-26)
- Professions in Discord (D4, bot 0.7.0)
- Guild bank in Discord (D5, bot 0.7.0)
- UI redesign R0: the art probe (docs/dev/archive/ui-redesign-instructions.md, 2026-11-26)
- UI redesign R1: the window's chrome (2026-11-26)
- UI redesign, everything: one test session (2026-11-26)
- Other addons, K0 and K1 (2026-11-30): docs/dev/archive/compat-instructions.md
- Other addons K5 and K6: the lab and the in-game round (2026-11-30)
- Cleanup C3 step 3b: the website's features removed (2026-12-12)
- Cleanup C3 step 3c: the alliance with other guilds removed (2026-12-13)
- Cleanup C3 step 3d: the recruiting network removed (2026-12-13)
- Cleanup C3 step 3e: the hub's own guild map removed (2026-12-13)
- Cleanup C3 step 3f: the presence mesh removed (2026-12-13)
- Cleanup C3 step 4: the damage meter probe removed (2026-12-14)
- Cleanup C4a: the hub's files in folders by feature (2026-12-14)
- Cleanup C4b step 1, Compat: the self-repair's window step through a named hook (2026-12-14)
- Cleanup C4b step 2, Style: the Classic look's steps inside the functions they follow (2026-12-14)
- Cleanup C4b step 3, Pack: Pack's steps inside the functions they follow (2026-12-14)
- Cleanup C4b steps 4 and 5, Search and Tour: their steps inside the functions they follow (2026-12-14)
- Cleanup C4b rest: Crafts, Loot, Raids, Roster (with guest mode) and Now: their steps inside the functions they follow (2026-12-14)
- Release 0.10.0: the two-client test (2026-12-15)
- Hub round U3 (Amazing Hub on GuildOS 1.40.0, branch repin-140, 2026-11-24)
- 0.9.0 before distributing (2026-12-04)
- 0.9.2 fixes (2026-12-05)
- Hub V1: display faults fixed and colours for the sign-up's answers (2026-12-15)
- Hub round ND: the December notes (2026-12-15)
- Hub round RX: 0.13.0 beside 0.11.0, before the release (2026-12-15)
- Now page as widgets, and three small changes (next pack, 2026-11-26)
- Other addons K3 and K4: guards, black box, self-repair, error reports (2026-11-30)
- Raid organisation, phase O2: the raid sign-up (2026-12-01)
- Raid organisation, phase O1: the solver's speed in the game (2026-12-03)
- Raid organisation, phase O3: Planning, first half (2026-12-03)
- Raid organisation, phase O4: Propose, Publish, answers (2026-12-03)
- Raid organisation, phase O5: the raid night (2026-12-04)
- Raid evening: loot round and organisation round (L6 and O6, 2026-12-08)
- Raids OF: correct a sign-up, competitive or relaxed, the draft by hand (2026-12-16)
- Loot L1: one loot system for everyone (2026-12-04)
- Loot L2: what does not belong is hidden (2026-12-04)
- Loot L3: the loot screens (2026-12-08)
- Loot L5: points per player (0.9.4, 2026-12-08)
- Loot PS: points between officers (2026-12-16)
- Loot LR: the highest roll wins, everybody sees the rolls, calendar from Monday (2026-12-20)
- 0.9.3: guests (2026-12-08)
- 0.9.4: the item and recipe database (2026-12-08)

Replaced or dropped (3):

- Damage meter probe (GLMeterProbe, temporary)
- UI redesign R2: the component kit (2026-11-26)
- UI redesign R3 to R5: the look on every screen (2026-11-26)

## No result recorded

These rounds have no written result. They are archived as they are (admin's go, cleanup C5, 2026-12-14):
later rounds and daily use covered what they test.

- Phase 7: Relay (members fill collectors' gaps)
- Test round 2 (v0.3.0 relay, monitoring, CurseForge), 2026-11
- Pack test round (v0.4.0: relay, map, Discord link, activity)
- Bridge test round (v0.5.4: Ledger tab, Classic look, tabs, Settings, map dots)
- Cleanup C3 step 3a: the other game versions' modules removed (2026-12-12)

---

## Phase 0: GLProbe

### Setup

1. In PowerShell from the repo root: `.\tools\install.ps1`
   (links into `<WoW folder>\_forever_\Interface\AddOns`; pass `-AddOnsDir "<path>"` for another folder).
2. Start Forever, enable **GLProbe** in the AddOn list, log in with a character **in the guild**
   (ideally an officer). Stay out of combat and instances throughout.
3. **Do not open the guild/Communities window** (J / Ctrl+J) until step 6 says so. Item 4 depends on it.

### Steps

| # | Do | Expect / note down |
|---|---|---|
| 1 | Wait ~20 s after login, then `/glprobe` | Lines `1)` … `7)`, then `5) guild event log: N entries`. No Lua errors. If it says "no usable range yet" or "roster empty", wait 5 s and run `/glprobe` again. |
| 2 | `/glprobe depth` | `3) paging back…`, then within a few minutes `3) depth done (<reason>): P pages, M messages, oldest <date>`. Note the reason (`beginning`, `page cap`, `timeout…`). |
| 3 | Ask a guildmate (or a 2nd account) to write **3 lines** in `/g`. Still no guild window open. | — |
| 4 | `/glprobe live` | Copy the `4) unfocused:` line. Key values: `CLUB_MESSAGE_ADDED`, `CHAT_MSG_GUILD`, `range_grew`. |
| 5 | `/glprobe focus`, then have 3 more `/g` lines written, then `/glprobe live` | Copy both `4)` lines. Note whether any unread marker / blinking appeared on the guild micro button or chat after focusing. |
| 6 | Now open the guild window, Chat tab, and look at it. Close it. | Does the guild window show anything odd (unread count, jump)? |
| 7 | `/reload` | — |
| 8 | Open `WTF\Account\<ACCOUNT>\SavedVariables\GLProbe.lua` in a text editor. | Is message text readable plain text (umlauts/emoji correct, `|H…|h` links intact)? Are IDs like `"1731329999123456:0"` (not `1.7e+15`)? |

### Please paste back

- All `GLProbe:` chat lines (screenshot or copy from chat log).
- The whole `GLProbe.lua` SavedVariables file **with chat text and names replaced** by `X` if you
  do not want to share them (keep the structure, field names, `<secret>`/`<nil>` markers and IDs).
  At minimum: `build`, `chat.streams`, `chat.authorFieldCounts`, one `chat.messages` entry,
  `depth`, `live`, `roster.row1`, `formats`, `eventLog.first` (first 3), `eventLog.last` (last 3).
- For the event log: one `remove` and one `invite` entry, and who actually kicked/invited whom
  (from the guild window's log tab), so the `player1`/`player2` roles can be confirmed.
- Your answers on unread markers (step 5/6) and readability (step 8).

After Phase 0, just disable GLProbe in the AddOn list. `.\tools\install.ps1 -Remove` removes the junctions
if you want them gone.

**Do not commit** `GLProbe.lua` from SavedVariables: it contains real guild chat.

## Phase 1: Companion core (no game needed)

Nothing to test in game yet: the addon that writes `GuildLedger.lua` comes in Phase 2.

1. From the repo root, run the tests:
   ```powershell
   cd companion
   python -m pytest
   ```
   Expect: `51 passed`.
2. Optional, to see the CLI work on the synthetic fixture (writes into a scratch folder, not your WoW folder):
   ```powershell
   cd companion
   python -m guildledger --db $env:TEMP\gl-test\spool.db import tests\fixtures\basic.lua --no-export
   python -m guildledger --db $env:TEMP\gl-test\spool.db import tests\fixtures\basic.lua --no-export
   python -m guildledger --db $env:TEMP\gl-test\spool.db stats
   ```
   Expect: the first import says `chat +6 … events +5, members +3`, the second `chat +0 … events +0, members +0`;
   `stats` shows "Synthetic Guild" with 6 chat rows (5 with text, 1 without).
3. Optional: `pip install tzdata`. Without it Windows has no time-zone database and the companion uses the
   PC's local time instead of `Europe/Zurich` (same result if the PC is set to Swiss time).

## Phase 2: Addon chat capture

The `GuildLedger` folder is already linked into `<WoW folder>\_forever_\Interface\AddOns`
(`.\tools\install.ps1` does it again if needed). Use `/console scriptErrors 1` or BugSack to see Lua errors.

### Steps

| # | Do | Expect / note down |
|---|---|---|
| 1 | In the AddOn list: **disable GLProbe**, **enable GuildLedger**. Log in on the guild character. | No Lua error. |
| 2 | Wait ~30 s, then `/gl status` | `guild <name> (club …), streams g`; `chat spooled N: 0 with text, N without`; `last sync: <time> page cap 50 (+N)` or `beginning of stream`. N up to ~5000 (the first run pages back through the server history). `errors: 0`. |
| 3 | Write 2–3 lines in `/g` yourself; note the exact in-game times. Let guildmates chat for a few minutes. Wait 10 s, `/gl status` | `this session: +X live` where X ≈ number of `/g` lines since login; `pending 0/0` after a few seconds. |
| 4 | `/gl officer on`, write one line in `/o`, wait 10 s, `/gl status` | `streams g,o`; live count +1. (Only if you can see officer chat.) |
| 5 | `/reload` (or `/gl flush`) | — |
| 6 | Log out for ~10 minutes while the guild keeps chatting, then log back in, wait 30 s, `/gl status` | `last sync … caught up (+M)` where M ≈ lines written while you were away. These rows have no text (expected). |
| 7 | Optional: run a dungeon boss fight while people chat in `/g`, then `/gl status` after the fight | `needs sync` goes back to `false` shortly after combat; lines from the fight are counted as "without text". No errors. |
| 8 | `/reload` once more, then tell Claude Code you're done. | — |

Claude Code then reads `<WoW folder>\_forever_\WTF\Account\<ACCOUNT>\SavedVariables\GuildLedger.lua`,
checks authors/times against what you noted in step 3, and imports it into a scratch spool with the companion.

### Developer tests (no game)

`addon/tests/` runs the real addon files under LuaJIT against a stub client (`wowstub.lua`):
```powershell
pip install lupa        # dev only; not needed by collectors
python -m pytest addon/tests companion/tests
```

### Phase 2b — messages from Discord (after the Phase 2 run)

1. `/reload` with `/gl debug on`.
2. Have someone write a line in the guild's linked Discord channel (or write one yourself from Discord) while you are online. Also write one line yourself in `/g`.
3. Wait ~10 s. Expected grey debug lines: `club g message without GUID: author {discordInfo,…}, discord yes`, and, if the game shows the Discord line in chat, `chat g from Discord: name …, guid …, discordInfo {…}`.
4. `/gl status`: `this session: +2 live` if the Discord line paired, otherwise `+1 live, +1 meta`. No errors.
5. `/reload`, then report. The Discord row in the file should have the sender's Discord name as `a` and `fd = true`.

## Phase 3: Addon roster capture

`/reload` loads the new `Roster.lua` (the files are junctioned). Keep `/gl debug on`.

### Steps

1. **First snapshot.** `/reload`, wait ~30 s, `/gl status`. Expected:
   `roster: 550 members stored, last snapshot HH:MM:SS (first, 550 members, +0 joined, -0 left)` and
   `event log HH:MM: 100 entries, +N new` (N = joins/leaves/kicks/rank changes in the last ~9 h: real history).
   If it says `not loaded (…)`, wait a minute and run `/gl status` again.
2. **Live (precise).** If you have an alt and invite rights: invite it and have it accept, then `/gquit` with it
   (or kick it). Each should print a grey `roster sys join: Name` / `roster sys leave: Name` /
   `roster sys kick: Name by You`. No alt? Just keep playing; real joins/leaves in a guild this size show the same lines.
3. **Kick roles (open Phase 0 question).** If you kicked someone: open the guild's event log in the guild window
   and check that it reads "You kicked Name". The saved file then tells me whether `remove` lists actor first.
4. **Offline (diff + log).** Log out for 1–2 hours, log back in, wait ~30 s, `/gl status`. Expected: the
   snapshot line shows `+X joined, -Y left` matching what happened while you were away, and the event log
   adds about the same entries again with actor names (for kicks).
5. **No duplicates.** `/reload`, wait 30 s, `/gl status`: `roster this session: +0 sys, +0 diff, +0 log`.
6. `/reload` once more and tell me you're done. I read the file and import it into a scratch spool.

### Developer tests (no game)

`python -m pytest addon/tests companion/tests` (needs `lupa`): `test_addon_roster.py` covers first
snapshot, live sys events, the login quiet period, offline diff+log, reload / hour-bucket drift, a roster
still loading, mass removal guard, lockdown, numbered (German) format strings, player links, missing API,
and the companion merge (diff < log < sys, leave/kick family, time window in the export).

## Phase 4: Direct Discord posting (single collector)

### Setup (once)

1. In Discord, create two **private, officer-only** channels (e.g. `#guild-chat-log`, `#guild-roster-log`).
   For each: *Edit Channel → Integrations → Webhooks → New Webhook → Copy Webhook URL*.
2. In `companion/`, copy `config.example.toml` to `config.toml` (git-ignored) and fill in `sv_path`,
   `collector`, and the two URLs under `[direct]`. Never paste the URLs anywhere else.
3. Optional: `pip install tzdata` so `timezone = "Europe/Zurich"` is used exactly (otherwise the PC's local time).

### Steps

1. Preview, sends nothing: `cd companion` then `python -m guildledger --config config.toml post --dry-run`.
   Expected: `(dry run, nothing sent) posted 0 chat row(s) … N older row(s) marked as posted without posting (first run)`.
   (With `--post-backlog` the preview shows everything already spooled.)
2. Start it: `python -m guildledger --config config.toml watch`. Expected log:
   `Discord: posted 0 chat row(s)… N older row(s) marked as posted…` (first run skips the backlog). Leave it running.
3. In game write a few `/g` lines, including `@everyone test` and an item link (shift-click an item), then `/reload`.
   Within a few seconds: the lines appear in the chat channel, once, in order, with `HH:MM`. `@everyone` pings
   nobody, the item shows as `[Item Name]`.
4. Roster: a live join/leave/kick/promote appears in the roster channel as a card (green join, red leave/kick,
   blue promote) after the next `/reload`. Roster-comparison and guild-log cards wait 10 minutes and are grey.
5. Stop `watch` (Ctrl+C), start it again, `/reload` in game without writing anything: nothing is posted twice.
6. Report: screenshots of both channels, and the `watch` console output (it never prints the webhook URLs).

## Phase 5: Bot + upload mode (run the bot on your PC first; the server comes in Phase 5b)

### A. Discord setup (once)

1. **Bot application.** https://discord.com/developers/applications → *New Application* (e.g. "GuildLedger").
   - *Bot* tab: *Reset Token* → copy it (shown once; keep it only in the bot's config file).
     Under *Privileged Gateway Intents* turn on **Message Content Intent**, save.
   - *Installation* (or *OAuth2 → URL Generator*): scope `bot`; permissions **View Channels, Read Message
     History, Add Reactions, Send Messages**. Open the generated link and add the bot to your server.
2. **`#gl-ingest`**: private channel. In its permissions add the bot (the four permissions above).
   Only admins and the bot should see it.
3. **One webhook per collector** in `#gl-ingest` (*Edit Channel → Integrations → Webhooks*), named after the
   officer. Its **ID** is the long number right after `/api/webhooks/` in the URL.
   For this test make two: `Maupa` and `Test2`, plus a third `Stranger` that you will NOT list in the bot config.
4. **Channel ID**: *User Settings → Advanced → Developer Mode* on; right-click `#gl-ingest` → *Copy Channel ID*.

### B. Bot on your PC (test)

1. `pip install "discord.py>=2.4,<3"`
2. Copy `bot/config.example.toml` to `bot/config.toml` (git-ignored) and fill in: token, ingest_channel_id,
   `[collectors]` with the IDs of `Maupa` and `Test2`, the two log-channel webhooks under `[post]`,
   `hold_chat_seconds = 60` (test only; 600 later), and `db_path = "archive.db"`.
3. `cd bot` then `python -m guildledger_bot --config config.toml check` → `config ok …`.
4. `python -m guildledger_bot --config config.toml run` → `connected as GuildLedger#…`. Leave it running.

### C. Companion in upload mode

1. Stop the companion's `watch` (Ctrl+C). In `companion/config.toml` set `mode = "upload"` and
   `ingest_webhook` = the **Maupa** webhook URL. Start `watch` again.
2. First upload sends the whole spool (~6 000 rows, a few files). Each upload message in `#gl-ingest` gets ✅.
   Nothing older than the bot's first start is posted (direct mode posted it already).
3. In game write a few `/g` lines, `/reload`. Expected: a new upload with ✅; about 1 minute later the lines
   appear in the chat log channel, once.

### D. Second collector, unknown webhook, restarts

1. Second collector (simulated): copy `companion/config.toml` to `companion/test2/config.toml`; set
   `collector = "Test2"`, `ingest_webhook` = the **Test2** URL. Run in a second window:
   `python -m guildledger --config test2/config.toml watch` (own spool in `test2/`; reads the same game file).
   Expected: Test2's uploads get ✅, but **nothing new** appears in the log channels (same rows = merged).
2. Unknown webhook: stop Test2's `watch`, set its `ingest_webhook` to the **Stranger** URL, start it again,
   then write a `/g` line and `/reload`. Expected: two uploads appear; Maupa's gets ✅, the Stranger one gets
   no reaction and changes nothing (the line is posted once, from Maupa's upload).
3. Bot restart: Ctrl+C the bot, write a few `/g` lines and `/reload` (upload lands while the bot is down),
   start the bot. Expected: it processes the missed upload (✅), posts those lines once; nothing older twice.
4. Report: screenshots of `#gl-ingest` and both log channels, and the bot's console output.
   Then delete `companion/test2/` and the Test2/Stranger webhooks.

## Phase 5b: Deploy to the server (`<server>` = `[deploy] ssh` in `bot/config.toml`)

Everything runs from PowerShell on your PC; `tools/deploy.ps1` packs the code (no secrets, databases or
logs), copies it over SSH and runs `bot/deploy/setup.sh` on the server.

1. Bot on the PC must be stopped (uploads wait in `#gl-ingest` meanwhile; nothing is lost).
2. `ssh <server> "echo ok"` → `ok` (key login works).
3. `cd <your GuildLedger folder>` then `.\tools\deploy.ps1 -DryRun` (lists files, sends nothing),
   then `.\tools\deploy.ps1 -FirstTime`. Expected at the end: `config ok …`, `active (running)`,
   `connected as Chatlogger#…`, the uploads made while the PC bot was off processed (✅), listening ports
   only `0.0.0.0:22` / `[::]:22` (and `127.0.0.53` / `127.0.0.54` from systemd-resolved, local only).
4. Write a `/g` line in game, `/reload`: ✅ in `#gl-ingest`, line in the log channel after ~10 minutes
   (server hold is 600 s).
5. Reboot test: `ssh <server> "sudo reboot"`, wait 1 minute, then
   `ssh <server> "systemctl is-active guildledger-bot; systemctl list-timers guildledger-backup.timer --no-pager"`
   → `active` and the next backup time.
6. Backup + restore check: `ssh <server> "sudo systemctl start guildledger-backup && sudo -u guildledger /opt/guildledger/venv/bin/python -m guildledger_bot --config /etc/guildledger/config.toml verify-backup"`
   → `backup … restores into a working database: {'chat': …, 'events': …, 'uploads': …}`.
7. Ports from outside (on the PC): `Test-NetConnection <server address> -Port 22` → `TcpTestSucceeded : True`;
   `-Port 80` and `-Port 443` → `False`.
8. Logs any time: `ssh <server> "journalctl -u guildledger-bot -n 50 --no-pager"`.
   Update after code changes: `.\tools\deploy.ps1` (without -FirstTime: config and data stay).

## Phase 6: Hardening

1. **Timing.** After a normal session (login, some chat, a few minutes), `/gl status` shows a line
   `timing ms last/max: history step …, roster snapshot …, event log read …`. Expected: every max well under
   50 ms (a frame at 60 fps is 16 ms; a noticeable hitch is > 100 ms). Screenshot it.
2. **Boss fight / chat lockdown.** In an instance during an encounter (or any time `/gl status` says
   `lockdown on`):
   - write a `/g` line during the fight → no Lua error (BugSack / error popup), `/gl status` works;
   - after the fight, within ~10 s: `last sync: … caught up (+N)`; the line from the fight is spooled
     without text (expected: the game hides chat from addons during lockdown);
   - after `/reload` it reaches Discord as `… message(s) … text not captured`.
3. **Collector package.** `powershell -ExecutionPolicy Bypass -File .\tools\package-collector.ps1`
   → `dist\GuildLedger-collector-0.1.0.zip`. Optional: give it to one officer with their own webhook
   (README "Adding an officer") and check their uploads get ✅.
4. **Starter.** Close your companion window; double-click `companion\start-companion.cmd` → window
   `GuildLedger companion` with `watching …`.

## Phase 7: Relay (members fill collectors' gaps) — v0.2.0, schema 2

**Status (cleanup C5, 2026-12-14):** no result recorded; test round 2, the pack round and the Bridge round ran over the relay later.

Update order: server first (`deploy.ps1`), then every collector's addon **and** companion together (an old
companion refuses a schema-2 file), then members.

1. **Your addon stays a collector.** `/reload` → `/gl status` shows `collector on` (old installs are migrated).
2. **A member.** One guild member installs `GuildLedger-member-0.2.1.zip`. On their side `/gl status` shows
   `relay: role member; holding N line(s)`.
3. **The gap test.** You log out; the member stays online while the guild chats ~10 minutes; you log in and
   wait ~2 minutes (history sync, then the ask), then `/gl status` → `filled N line(s) from members`.
   Member side: `holding` goes down (confirmed lines are dropped).
4. `/reload`: those lines reach Discord with their text (lines already posted as "text not captured" come
   again as a late entry).
5. With `/gl debug on`: grey `relay: asking for text gaps …` (you) and `relay: … needs … ranges; I have …`
   (member).

## Test round 2 (v0.3.0 relay, monitoring, CurseForge), 2026-11

**Status (cleanup C5, 2026-12-14):** no result recorded; later rounds covered relay and monitoring, and they run every day since.

Setup (once):
1. Discord: private channel `#gl-ops` + webhook; paste the URL into `bot/config.toml` under `[ops]` → `webhook`.
2. `powershell -ExecutionPolicy Bypass -File .\tools\deploy.ps1 -UpdateConfig` (new bot code + config).
   Expected: `active (running)`. Within a minute nothing is posted to #gl-ops (the report comes at 06:00).
   Check the report by hand: README "Monitoring" command → a report for yesterday.
3. Push to GitHub → repository *Actions* tab → the "tests" run is green.
4. Your PC: `/reload` (addon 0.3.0); restart the companion; optional `companion\autostart-on.cmd`.
   Double-clicking `start-companion.cmd` a second time → "already running".
5. Members: the CurseForge release (or `dist\GuildLedger-0.3.0.zip`); other collectors: `dist\GuildLedger-collector-0.3.0.zip`
   (addon + companion together).

Tests:
| # | What | Expected |
|---|---|---|
| A | both online 1 min, `/gl status` on both | section *Sharing with other players*: `Last send: OK.`, `Received from others:` above 0, `GuildLedger versions seen` lists the other |
| B | gap test: you offline 10 min, member chats in /g, you back, wait 2 min | `Lines filled in by members since login:` above 0; member: `Lines given to collectors` above 0; after `/reload` those lines in Discord with text |
| C | two members online during B | each line arrives once (no doubles in Discord) |
| D | boss fight: `/g` during an encounter | during: `Boss-fight chat lock: ON`; no Lua error; after: `Last history check: … up to date` |
| E | no companion running for > 6 h | warning in #gl-ops; "arriving again" after the next upload |
| F | next morning | report in #gl-ops with the share of lines with text |
| H | `/gl who` with a few members online | after ~35 s: you, the collectors and members with version and counts |
| I | a member logs in, plays 10 min, no command typed | nothing from GuildLedger in their chat |
| G | `/gl debug on`, one login | `diag` gets "history message without author name: author {…}" lines (open question: the "?" lines) |

## Pack test round (v0.4.0: relay, map, Discord link, activity) — run when ready

**Status (cleanup C5, 2026-12-14):** no result recorded (`archive/PACK_PLAN.md`: "no in-game test yet"); later rounds covered it.

Setup: server first (`deploy.ps1 -UpdateConfig` after the README "Discord link" steps), then collectors (collector zip,
addon + companion together), then testers (`dist\Amazing-Forever-Guild-Pack-0.4.0.zip` or CurseForge Beta).
Old addons (0.2/0.3) keep working next to 0.4.0; old companions refuse schema 3 until updated.

| # | What | Expected |
|---|---|---|
| R1–R3 | relay tests A–C of test round 2 | as there |
| M1 | A does nothing (sharing is on by default); B opens the world map on A's zone | within 15 s a dot in A's class colour, tooltip with name/level/zone |
| M2 | B zooms out to the continent | the dot moves to the right place on the continent map |
| M3 | B closes the map | `/gl status` on A: "Position messages sent" stops growing within 45 s |
| M4 | A enters a dungeon | A's dot disappears after ~2 min; nothing sent inside |
| M5 | B uses the map in combat, clicks quest and flight-point pins | no Lua/taint error (BugSack) |
| L1 | Discord `/link` → code → in game `/gl link CODE` (a collector online) | in game: "a collector received your link code"; after the collector's next `/reload`: a DM "Is this you?" |
| L2 | press Confirm | `/chars` lists the character; `/whois <name>` shows you |
| L3 | log in on an alt, collector `/reload` | DM offering the alt; Confirm → `/chars` lists both |
| L4 | someone else types your code on their character | you get a DM for *their* character; "Not me" → nothing linked, later tries blocked |
| L5 | `/unlink` | `/chars` empty |
| D1 | officer: `/roles verified role:@guild-member`, `/roles rank` for two ranks, `/roles show` | the mapping is listed; after L2 the linked member has guild-member + the rank role |
| A1 | `/seen <name>`, `/joined <name>`, `/activity`, officer `/inactive days:30` | sensible times (online = approximate) |
| S1 | everyone: no GuildLedger text in chat without a command | silent |

## Hub test round (v0.5.0: Amazing Hub, GuildLedger unchanged) — run with the pack test round

Install: the repo-linked admin runs `powershell -ExecutionPolicy Bypass -File .\tools\install.ps1` once (it links
`AmazingHub` next to `GuildLedger`); testers unzip `dist\Amazing-Forever-Guild-Pack-0.5.0.zip` into `AddOns` (two
folders). Character screen → AddOns: both listed, none "out of date". BugSack on for everyone.

| # | What | Expected |
|---|---|---|
| H1 | log in, wait 30 s | no Lua error; at most one chat line "v0.5.0 by Chehul loaded. Type /amazing to open." |
| H2 | `/amazing` | the hub window opens; write down which tabs it shows (Alliance, Web, Recruitment should be hidden or say they are off) |
| H3 | `/amazinghub` | same window (second alias) |
| H4 | tester with a profession: open the Recipes / Professions tab on **another** tester's PC, both online ≥ 2 min | the first tester's profession, skill and recipes are listed |
| H5 | `/amazing craft <an item one tester can make>` | names that tester |
| H6 | a member without the pack | appears with profession names only (no skill, no recipes) |
| H7 | everyone, 15 min of play | no hub line in /say, /yell, trade or any public channel; no channel joined (chat settings → channels list unchanged) |
| H8 | `/gl status` and `/gl who` | GuildLedger works as before (relay, map dots) |
| H9 | a second account with the real GuildOS installed | its `/guildos` shows **not** our guild data; ours does not show its data |
| H10 | `/amazing errors` | empty (or paste what it lists) |

Result 2026-11-14: the admin ran the hub round and reported "it works, tested all features".

## Bridge test round (v0.5.4: Ledger tab, Classic look, tabs, Settings, map dots) — run when ready

**Status (cleanup C5, 2026-12-14):** no result recorded (`archive/PACK_PLAN.md`: "Not tested in game"); later rounds covered it.

Setup: the admin PC is repo-linked, so just `/reload` (no new folders this time). Testers: the new
`dist\Amazing-Forever-Guild-Pack-0.5.4.zip` (both folders replaced).

| # | What | Expected |
|---|---|---|
| B1 | `/amazing`, click the **Ledger** tab | "GUILDLEDGER 0.5.4", the DISCORD LINK box and a STATUS block with the same lines as `/gl status` |
| B2 | stay on the tab for 15 s while guild chat happens | the status numbers update by themselves (every 5 s) |
| B3 | untick "Show my position…", then type `/gl status` | no chat line when clicking; `/gl status` says "Your position: not shared"; tick again → "shared" |
| B4 | untick "Show guild members on my world map", open the world map near a sharing member | no dots; tick again → dots return |
| B5 | button "Open world map" and `/amazing map` | both open the normal world map (with GuildLedger's guild dots), no hub overlay |
| B6 | hub Settings tab | no "Show guildmates in your zone on the minimap" switch any more |
| B7 | disable GuildLedger in the AddOns list, log in, open the Ledger tab | "GuildLedger is not running" with instructions; no Lua error; hub otherwise works |
| B8 | re-enable GuildLedger, disable Amazing Hub | GuildLedger works as before (`/gl status`, relay, map) |
| B9 | update notice: only testable once a newer version (0.5.5+) exists; until then the Ledger tab must show **no** "Update available" line | no notice |
| B10 | Ledger tab → DISCORD LINK: type `nope`, press Enter | red "that is not a link code…"; no chat line |
| B11 | Discord `/link` → type the code in the box → Link | green "link code sent…"; box empties; after a collector's `/reload` the confirm DM arrives (as L1) |
| B12 | look at the tab bar, the minimap menu and Settings | no Achievements, Alliance, Recruitment or Web; Journal still there |
| B13 | Settings → About → Links; the login line | "made by Maupa"; nowhere in game GuildOS, Guild OS or Chehul |
| B14 | after `/reload`, `/amazing` | Classic look: bronze game frames, game tabs and buttons, the game's font |
| B15 | Settings → "Interface style": Modern → Apply → Reload | flat dark look with its own fonts; `/amazing style classic` + reload brings Classic back |
| B16 | `/amazing`: look at the tab row | no Raids, Loot or Trials tab |
| B17 | Settings → MODULES: tick **Raids** (officers: also Loot, Trials) | the tab appears at once; a line beside each says "Off by default" |
| B18 | `/reload`, `/amazing` | the ticked tabs are still there; untick them again to hide |
| B19 | Settings → General | every section heading starts with "+" and is closed; click one: it opens ("-"), the rest moves down; `/reload`: it is still open |
| B20 | Settings → General → **+ WORLD MAP** | the two map switches, Marker Round/Square with a preview dot, Size slider, Dark outline, one coloured button per class in the guild |
| B21 | Square, size 18, outline off; *Open world map* (a guild member must share, see the pack round) | dots are squares, larger, no rim; Round + outline on: round dots with a dark rim |
| B22 | click a class, pick red, OK; right-click it | the class's dots turn red (button marked `*`); right-click: back to the game's colour. *Cancel* in the picker restores the old colour |
| B23 | Ledger tab | no map switches any more; the intro line points to Settings, World map |
| B25 | `/reload` (0.5.3) | no "[Amazing Hub] … loaded" line or other pack line in chat |
| B26 | `/amazing help`; click a module checkbox in Settings | the help and the "enabled/disabled" line still appear |
| B27 | Settings → General → **+ CHAT MESSAGES** → tick "Show chat messages…", `/reload` | the login line appears again; `/gl status` → Settings shows "Chat messages: on" |
| B28 | (needs a second player sharing) Settings → World map → Show members **In my zone**; the other player in another zone, open the world map of Azeroth | their dot disappears; **Anywhere** brings it back |
| B29 | untick **Continent maps**, open your continent's map | no dots there; the zone map still shows them |
| B30 | tick **Names next to the dots** | each dot has the player's name beside it, normal text size also when zoomed in |
| B31 | the *other* player: Who sees me → **Only my zone's map**; you open the continent map, then their zone's map | not shown on the continent map; shown on their zone's map within ~15 s |
| B32 | Settings → General → **+ CHAT MESSAGES** | a second switch "Developer mode: show what GuildLedger sends and receives", off; tick it (= `/gl dev on`) |
| B33 | collector, developer mode on, after some time offline while guild chat happened: log in | light-blue lines: "Guild chat: N message(s) found in the server history…", ~30 s later "Asking the players online for the text of N missing line(s) (… to …)" |
| B34 | same, with a member online who saw that chat | "Received the text of N missing line(s): N from <member>." then "Complete: …" or "Still without text: N line(s) (… to …)" with what happens next |
| B35 | the member (developer mode on) | "<collector> asked for missing chat; sending N line(s)…", then "Sent N missing chat line(s) to <collector>." |
| B36 | collector: `/gl status` → Sharing with other players | "Missing text: …" (none, or a count with times) and "Lines filled in by other players since login: N - N from <member>" |
| B37 | developer mode off (default), `/reload` | none of the light-blue lines appear |
| B38 | log out and in (not `/reload`) | ~8 s after login: pink "Maupa's sprite wishes you a wonderful journey…", then "The guild message of the day is: …" (if one is set); `/reload` shows neither |
| B39 | Settings → General → CHAT MESSAGES: untick "Greeting and the guild's message of the day…", log out and in | no greeting; `/gl status` → Settings shows "Login greeting: off" |
| B40 | share your position, open the world map with another sharer around | no dot on yourself; Settings → World map → tick "Show my own dot" → a dot under your arrow (tooltip "you") |
| B41 | officer: Settings → **Loot** | LOOT SYSTEM is open; pick "DKP / Points" → a **DKP** tab appears |
| B42 | DKP tab: click CURRENT, again, then MEMBER | largest first with a down arrow, then smallest first (up arrow), then by name |
| B43 | Professions tab, pick a profession, both views: click each heading twice | sorts by that column, then the other way; the choice is still there after `/reload` |
| B44 | two players with this pack, both with Settings → General → Chat → "Annotate guild chat" on. Player A (an alt linked to a main) types `Floy` in "What others see in the brackets for my lines", presses Enter, writes in /g | player B sees `[level] (Floy)` instead of `(alt of …)`; with "Short tag" on: `[Floy]`. A ticks "Show no tag at all" → B sees only `[level]`; A empties the box and unticks → `(alt of …)` again. Changes reach B within a few seconds |
| B45 | open the hub, look at the bottom bar, click "Game guild window" | the button is there even in a narrow window; the game's guild window opens |
| B46 | Roster: look at "Last seen" for an offline member who does not use the pack | a time (e.g. "3 days ago") instead of "-". If it still shows "-", tell me: the game's last-login value is missing on Forever |
| B47 | officer: Leadership → Ranks | arrows only on members below your rank; none on yourself, your rank or higher; no down arrow on the lowest rank. Leadership has no Engagement tab |
| B48 | Settings → General → UI scale: click 80 %, 120 %, 100 % | the window changes size once per click, the chosen value is gold, nothing jumps |
| B24 | unzip `dist\Amazing-Forever-Guild-Pack-0.5.4.zip` with 7-Zip or *Extract All* to a test folder | exactly two folders, `GuildLedger` and `AmazingHub`, each with its `.toc` directly inside |

## Damage meter probe (GLMeterProbe, temporary) — 2026-11-17

Question: what does the game's own damage meter (`C_DamageMeter`) give an addon? Are player names and amounts
readable after a fight (or secret)? Does `ENCOUNTER_END` give the boss? The answer decides whether a guild damage
meter for Discord can be built (feature request 2026-11-17).

Setup: the folder `GLMeterProbe` is linked into AddOns (`.\tools\install.ps1`). It sends nothing and prints only
one line after each fight. Remove it after the test (`.\tools\install.ps1 -Remove` removes all links, or delete
the `GLMeterProbe` link in the AddOns folder).

| # | What | Expected / paste |
|---|---|---|
| M1 | log in, AddOns list: enable **GLMeterProbe**; type `/glmeter` | "meter available: true …; functions: N" (paste the line) |
| M2 | open the game's own damage meter once (if Forever has one in the UI / Edit Mode) and make sure it is switched on | — |
| M3 | solo: fight any mob or a target dummy until out of combat | a line "after fight: 1 source(s), names readable 1, amounts readable 1 - <you> <number>" |
| M4 | in a **group** (dungeon or raid, others need no addon), fight trash | "after fight: N source(s), names readable …, amounts readable …" — the key question: are the other players' names and numbers readable? |
| M5 | kill a dungeon or raid **boss** | an extra line "boss end: …" |
| M6 | `/reload` (writes the file) and tell Claude | Claude reads `GLMeterProbe.lua` from your SavedVariables folder itself |

Result: not run. The probe was deleted in cleanup C3 step 4 (2026-12-14, admin's go); the last commit that holds it
is `b7545a2`: `git checkout b7545a2 -- addon/GLMeterProbe` brings it back. The question stays open (OPEN.md section 2).

## Hub round H (our own hub changes, PLAN_COMMUNITY phase H, branch repin-140, 2026-11-25) — run when ready

Needs: `/reload` (the folders are linked). With the developer addon ticked, as you play. Paste what differs.

| # | Do | Expect |
|---|---|---|
| H29 | open the hub, then a member's card, the wishlist, a craft order; click the hub's main window | each new window opens in front; a click on one brings it to the front (H1) | yes it opens in front
| H30 | title bar: type `li` in the search box | a list under it: Members, Recipes, Items, Bank, Settings, Tabs, at most 8 lines each; nothing for one letter (H2) | yes it works, make the search field 50% bigger and replace search with search everything
| H31 | click a member / a recipe / an item / a setting / a tab in that list | the member's card; Crafts opened on the recipe; the Bank tab (if the bank holds it) or the wishlist; the Settings page, its section open, the switch blinking; that tab | works
| H32 | in the list: Up/Down, Enter, Esc; Shift + click an item line | the mark moves (if not, tell me: Up/Down is not proven on Forever), Enter opens the marked line, Esc closes; Shift + click puts the item link into chat | works, would also be nice if i could shift click the recipe so i can link it to people
| H33 | `/amazing search linen` | the hub opens with `linen` in the box and the list open | doesnt work
| H34 | any search field (members, recipes, bank): type something | an "×" at its right end; a click empties the field (H3) | yes there is an x
| H35 | Members: click a rank and a class on the left, type a name | the search field shows "×"; one click: whole list again, no rank, no class, no text | yes this x shows up but its really small and people wont see it, combine the reset of ranks and classes on the left side and the sort that is applied to columns and add a reset button between analytics and the search bar
| H36 | Settings → Interface → "Member list" → "Online members first, whatever column is sorted" | on: online first in every sort; off: mixed (Last seen always online first) (H4) | works
| H37 | fold the hub to the bar (minimise), close it, `/amazing` | it opens full size (H5) | works
| H38 | in a fresh WTF copy or a new guild: guild chat with annotation | on by default: level and alt tag, no class icon; after you change them and `/reload` your choice stays (H6) |works
| H39 | Shift + click a material in an opened recipe, a wishlist line, a loot line | the item link goes into the open chat box, once (H7) | works
| H40 | relog twice on a character with an alt in the guild; "Not now" once; relog | the question comes at most once per login, and never again after "Not now" or "Link" (H8) | works
| H41 | Crafts → open a recipe whose materials the guild bank holds | "· bank N" after the material's name; the "MATERIALS × N" buttons multiply the need (H9) | works
| H42 | Members → column Joined (officer) | a member who joined before your hub saw them shows GuildLedger's earlier date with "~" (H10) | works

Result (2026-11-26): all work except H33. U3c: the order Whisper still does not reach the crafter (open, see
below). Changes after the round:
- H30: the box is 50 % wider and says "Search everything".
- H32: Shift + click on a recipe (Crafts list and the search list) links the recipe itself (`Compat.SpellLink`:
  `C_Spell.GetSpellLink`), else the item it makes.
- H33: `/amazing search text` did nothing because upstream only searched `/amazing find text`; both work now.
- H35: a **Reset** button between Analytics and the search box, there only while a rank, class, search or column
  sort differs from the default; one click restores all. The search fields' "×" only empties the field now.

### Hub round H-b (`/reload`)

| # | Do | Expect |
|---|---|---|
| H43 | title bar | a wider box "Search everything" |
| H44 | Shift + click a recipe in Crafts, and a recipe line in the search list, with the chat box open | the recipe's link, e.g. "[Tailoring: Linen Cloak]" |
| H45 | `/amazing search linen` | the hub opens with `linen` in the box and the list open |
| H46 | Members: pick a rank, a class, type a name, sort by Class | "Reset" appears between Analytics and the search box; one click: whole list by level, Reset gone |
| H47 | the order whisper: exactly which button, on which order (yours or someone else's, open or accepted), what the chat box shows after the click, and what happens on Enter | (describe) |

Result (2026-11-26, from the admin's notes): H44 linked the recipe, but the item is wanted; Reset should always be
there; H47 meant: an order to one crafter should whisper them. Changed, to check in the next round:

| # | Do | Expect |
|---|---|---|
| H48 | Crafts list: Shift + click a recipe that makes an item; then an enchant | the item's link; the enchant's recipe link. Same in the title bar's search list | works
| H49 | open a Blacksmithing recipe learned from plans | under the crafters: "Recipe: [Blacksmithing: …]" and "Learned from: [Plans: …]"; hover shows the tooltip, Shift + click links each; a trainer recipe shows only "Recipe" | works
| H50 | Members toolbar | "Reset" always between Analytics and the search box; with nothing to reset a click changes nothing | works
| H51 | Crafts → an item → "Ask" one crafter (To <name> only) → Send order | the order is in the list, and the crafter gets "[Amazing Hub] I sent you a craft order: [item] … Open Amazing Hub > Crafts > Orders to accept it." | works
| H52 | the same with "Send to anyone" | the order is in the list, nobody gets a whisper | works

Result (2026-11-26): all work.

## Hub data upload (phase X, 2026-11-26) — after the next deployment

Order: deploy the bot first (`.\tools\deploy.ps1`), then run the companion from the repo or the next release.

| # | Do | Expect |
|---|---|---|
| X1 | in game `/reload` with the hub, then watch the companion window | a line "imported AmazingHub.lua: hub: professions N, bank tabs N, money 1, ledger +N, alt links N" | works 
| X2 | wait for the upload | no ❌ in `#gl-ingest`; the upload message gets ✅ | works
| X3 | `/reload` again without changes | no new "hub:" line with numbers above 0, no new upload for it | works

Result (2026-11-26): all work.

## Professions in Discord (D4, bot 0.7.0) — after deploying the bot and a collector running the 0.7.0 companion

| # | Do | Expect |
|---|---|---|
| P1 | make a forum #professions (members cannot post), `/setup professions forum:#professions` | "Professions: #professions …"; `/setup show` lists it | works
| P2 | wait up to 10 minutes (a big guild: a few rounds) | a help post and one post per profession: crafters with skill and "seen …", then "Recipes known in the guild" | works
| P3 | a member learns a recipe, `/reload`, the companion uploads; wait 10 minutes | that profession's post is edited in place (no new post), the recipe line names them | works
| P4 | `/craft` and type `linen` | suggestions; "known in the guild" ones first | works
| P5 | pick one | recipe, profession, skill, what it makes, materials, crafters with last seen; only you see the answer | works

Result (2026-11-26): all work.

## Guild bank in Discord (D5, bot 0.7.0) — after deploying the bot and a collector running the 0.7.0 companion

| # | Do | Expect |
|---|---|---|
| G1 | channels #guild-bank (members read only) and #bank-ledger (officers only); `/setup bank channel:#guild-bank ledger_channel:#bank-ledger` | the answer names both, no warning; `/setup show` lists them | works
| G2 | a member with Amazing Hub opens the guild bank in game, `/reload`; the companion uploads; wait 5 minutes | #guild-bank: a gold message and one message per tab with item names and counts, "Read … by …" | works
| G3 | someone deposits or takes something, opens the bank again, `/reload`; wait 5 minutes | the tab's message is edited (no new message); #bank-ledger gets the new line(s), e.g. "**Name** deposited 20x Linen Cloth (Mats)" | works
| G4 | `/bank` and type `lin` | suggestions with counts; pick one: how many in which tab, read when | works
| G5 | `/setup bank` with a ledger channel everyone can see | the answer warns that the ledger should be officers only | works

Result (2026-11-26): all work.

## UI redesign R0: the art probe (docs/dev/archive/ui-redesign-instructions.md, 2026-11-26) — run when ready

Nothing looks different yet. This round only shows which pieces of the game's art exist on the client and what
they look like, so the redesign is built on art that is really there.

| # | Do | Expect / send |
|---|---|---|
| R0-1 | type `/amazing style probe` | chat: "Style probe: N of M pieces of art found."; a window "Style probe" with headings (Window frame, Window background, Parchment, Inset, Header bars, Rows and selection, Cards and tiles, Dividers, Tabs, Buttons, Inputs, Bars) |
| R0-2 | screenshot the window, scroll down one window height, screenshot again, until the end (about 5 or 6 pictures, PNG, normal UI scale) | send the pictures |
| R0-3 | the last block "Stretched to 260 x 90 with sliced corners" | in the picture: are the corners of each piece crisp, or smeared? |
| R0-4 | `/reload`, then tell Claude | Claude reads the sizes and the missing names from the saved file itself |
| R0-5 | for the leather look (guide 5.0): type `/fstack`, hold SHIFT, point at the Spellbook's frame edge, at one of its tabs, and at a header bar ("General") in the Character window | the green "Atlas:" names you see, typed or as a screenshot |

Result (2026-11-26, eight screenshots from the admin): every piece exists on the client except `Spellbook-Page-1`
and `Spellbook-Page-2`. At their own size the frame's corners are 95 px with the title band and both bronze lines
in them: stock proportion is scale 1, not the hub's 0.25. `UI-Character-Info-Title` is a leather bar with ornate
caps and stretches cleanly; `common-insideframe`, the list buttons, the outfit cards, `common-framedivider`,
`QuestLog-frame-devider`, `common-stat-bar-BG` and the tertiary buttons carry their own slices;
`groupfinder-button-cover` and `Profession-overview-Card` stretch cleanly with margins of a third. The client's
parchment is light (`QuestBG-Parchment`, `spellbook-Page-Left/Right-C60`). R0-5: `/fstack` showed the Spellbook's
frame (`PlayerSpellsFrame.NineSlice.TopEdge`) but no leather atlas; the admin accepts generated leather.

## UI redesign R1: the window's chrome (2026-11-26) — run when ready

Install: close the CurseForge app, `.\tools\install.ps1 -Copy`, then `/reload`. Classic style (the default).
For every row a screenshot helps more than words; for R1-1 open the game's Character window beside the hub.

| # | Do | Expect / send |
|---|---|---|
| R1-1 | `/amazing`, with the Character window (C) open beside it; one screenshot of both | the hub's frame looks like the Character window's: the same bronze line thickness, a dark title band with "Amazing Hub" centred in it in gold, cut corners. No second line inside the frame | yes
| R1-2 | top-left corner | the guild's emblem in a round bronze ring, as a stock window's portrait. It must not cover the first tab or the guild's name | it doesnt but the logo is not centered
| R1-3 | top-right corner | red close and minimise buttons, the same size as the Character window's close button, sitting in the title band |yes
| R1-4 | the row under the title band | guild name · N online, the search box, Sync: all readable, nothing under the ring or the buttons |yes
| R1-5 | the background | dark paper with a faint texture (look twice), not one flat colour; no visible repeat, no seam | looks good like that
| R1-6 | bottom-right of the content | the guild's emblem, faint; Settings → Interface → Window look → "Guild emblem behind the content" off: gone at once | yes
| R1-7 | the bottom strip | leather with a row of stitches along its top; the links and the version readable on it | remove those stiches, they dont look great and can be added later if needed
| R1-8 | drag the window by the title band; resize it with the corner grip | it moves and resizes; the frame follows without gaps | the resize triangle is a bit small and not obvious enough
| R1-9 | the minimise button, then again | folds to the thin bar it had before (flat, "AmazingHub" at the left), and unfolds with the frame back | yes
| R1-10 | every tab once | content starts inside the frame on all sides; nothing is cut by the frame |nothing cut, all looks good
| R1-11 | `/amazing style modern`, look, then `/amazing style classic` and `/reload` | Modern is exactly as before | works
| R1-12 | BugSack | no errors | no errors

Result (2026-11-26, one screenshot beside the Character window): frame, title band, buttons, toolbar row,
watermark and folding are right. Changed after the admin's notes, to check in round R1-b: the emblem was not
centred in the ring (now placed as the game's own guild window places it, with the tabard's background and
border); the stitches are gone; the resize grip is larger and gold. R1-5, R1-10, R1-11, R1-12 not answered.

### Round R1-b (`.\tools\install.ps1 -Copy`, `/reload`)

| # | Do | Expect / send |
|---|---|---|
| R1-13 | top-left ring (a close screenshot) | the tabard's coloured disc with the emblem centred in the ring, as in the game's guild window (J) | topf left corner logo is centered now
| R1-14 | bottom strip | leather, no stitches | yes its removed
| R1-15 | bottom-right corner | a gold resize triangle, clearly bigger than before; dragging it resizes | that looks good
| R1-16 | the background, looking closely (R1-5) | is the paper texture visible at all? Too faint, right, or too strong? | yes looks good like that
| R1-17 | every tab once (R1-10); `/amazing style modern` and back (R1-11); BugSack (R1-12) | nothing cut by the frame; Modern as before; no errors | yes it works

Result (2026-11-26, the admin's notes): R1-5 and R1-10 to R1-17 all good: the emblem is centred, the stitches
are gone, the grip is clear, the paper "looks good like that", nothing is cut, Modern is as before, no errors.
R1 is done. (Round W-b, W13 to W17, has no notes yet.)

## UI redesign R2: the component kit (2026-11-26) — run when ready

**Status (cleanup C5, 2026-12-14):** replaced, not run: "UI redesign, everything" (A1 to A22, below) replaced R2 and R3 to R5, and all passed.

Install: close the CurseForge app, `.\tools\install.ps1 -Copy`, `/reload`. No screen of the hub changes in this
round: the components are only shown on one page, to be judged before they go onto the Roster (R3).

| # | Do | Expect / send |
|---|---|---|
| R2-1 | type `/amazing style kit`; open the Character window (C) beside it; one screenshot of both | a page "Style kit" on the hub's paper with every part below |
| R2-2 | Well, with table rows | a darker box in a thin bronze frame with ornate corners; five rows: every second one with a faint band, one with a soft hover band, one with the gold selection band; no lines between rows |
| R2-3 | Cards | three dark cards with a thin line and soft corners: plain, lighter (hover), gold (selected). Is the selected one too loud for a card that is only "chosen"? |
| R2-4 | Number chips | three small cards: a white number, a gold caption under it |
| R2-5 | Section header bar | leather bars with ornate ends and centred white text, as "General" in the Character window; the wide one not smeared |
| R2-6 | Dividers | a bronze line fading at its ends, a thin plain line, a short vertical bronze divider |
| R2-7 | Buttons | red primary; grey secondary with gold text; the same lighter (hover), sunk (pressed), dim with grey text (disabled); red text (danger); a link; a small "+". Hover and click the first grey one: it reacts |
| R2-8 | Segmented toggle | three joined grey buttons, "In the guild" pressed with white text and a gold line; a click moves the choice |
| R2-9 | Search field | rounded field with a magnifier and a grey "Search members"; typing hides the hint and shows a round clear button; the button empties it |
| R2-10 | Status bars | three bars in a dark track: green, amber, red, each with centred white text |
| R2-11 | Item slots, leather strip, paper depths | four bronze slot frames; a leather strip; three paper swatches: page, well (clearly darker), card (a little lighter) |
| R2-12 | anything that looks heavier or cheaper than the Character window beside it | say which part |
| R2-13 | BugSack | no errors |

Result: (pending)

## UI redesign R3 to R5: the look on every screen (2026-11-26) — run when ready

**Status (cleanup C5, 2026-12-14):** replaced, not run: "UI redesign, everything" (A1 to A22, below) replaced R2 and R3 to R5, and all passed.

The admin asked for the whole redesign in one go, with the detailed look afterwards. Install: close the
CurseForge app, `.\tools\install.ps1 -Copy`, `/reload`. For each tab one screenshot is the quickest answer.

| # | Do | Expect / send |
|---|---|---|
| R3-1 | every tab once, BugSack open | no errors; nothing unreadable, nothing missing that was there before |
| R3-2 | blocks (the Now widgets, cards in other tabs) | dark canvas cards with a thin bronze line and corners cut at 45 degrees, nothing square behind the corners; the Now widgets get a lighter line when the mouse is over them |
| R3-3 | insets (table bodies, lists, sidebars) | the same, darker, no ornaments |
| R3-4 | buttons everywhere | dark canvas buttons with cut corners and gold text, lighter and white under the mouse, sunk when pressed, dim when off; nothing stretched, no black square behind; the one red button per screen is unchanged; links are still links |
| R3-5 | filters and toggles (Roster: Online only, rank and class filters; Crafts and Bank filters; Settings choices) | the chosen one is pressed, white, with a gold line under it; none has a fill colour of its own |
| R3-6 | section titles (Settings pages, sidebars) | a plain leather bar with cut corners behind each title, no ornate ends, no line above it; a folded Settings section still opens on a click |
| R3-7 | number chips (Guild pulse, Roster, Bank) | small cards, the caption in gold, no gold line on top |
| R3-8 | Roster rows | every second row has a faint band, the row under the mouse a soft band, the selected member a gold band; no lines between rows, no gold edge at the left |
| R3-9 | sub-tabs (Bank, Guild, Loot) | no grey band behind them |
| R3-10 | search fields and other fields with a hint | the hint is grey; a search field has a magnifier at its left |
| R3-13 | tables other than the Roster (Crafts, Bank ledger, Loot, Leadership) | the same two row tones and the same warm tone under the mouse on every one |
| R3-11 | `/amazing style modern`, every tab, then back to classic and `/reload` | Modern exactly as before |
| R3-12 | what still looks old | name the tab and the part |

First look (2026-11-26, three close screenshots from the admin): the game's grey button and leather bar art smeared
when stretched, the bars' ornate ends looked "low poly", and a black square stood behind cut corners. Changed:
cards, insets, buttons and header bars are now our own plain canvas pieces with corners cut at 45 degrees and
clear outside the cut, drawn with a tiled middle (`tools/make-hub-art.py`, `piece-*.tga`); a surface's square
backdrop is cleared while it wears a piece. No ornaments.

Result: (pending)

## UI redesign, everything: one test session (2026-11-26) — run when ready

The admin wants one big session, not rounds. This list replaces R2 and R3 above: it holds everything built for the
redesign that has not been seen in game. Install: close the CurseForge app, `.\tools\install.ps1 -Copy`,
`/reload`. Write what is off next to the row; a screenshot per tab is the quickest.

Fixed after the second look (three close screenshots): the "stitched" bottom line of buttons (a bevel that was
light on half of the bottom edge, repeated along the button), dark square corners behind cut corners (clear pixels
were black and bled into the line), a number tile covering its neighbour's border, corners that read as round
(the cuts are larger now: 5 px on buttons and bars, 8 px on cards and insets).

| # | Where | Expect |
|---|---|---|
| A1 | every tab once, BugSack open | no errors; nothing missing that was there before | works
| A2 | buttons, everywhere | dark canvas, corners cut at 45 degrees, one even bronze line all round (the bottom as the top), nothing dark behind the corners; gold text, white under the mouse; sunk when pressed; dim when off | works
| A3 | dropdowns (Loot: "The guild", "Reason") | the same button, the arrow at the right | yes
| A4 | filters and toggles (Raids: All / 20+ man; Roster: Online only; Crafts; Bank; Settings choices) | the chosen one sunk, white text, a gold line under it |yes
| A5 | cards (Now widgets, cards in other tabs) | dark canvas, a thin line, cut corners; a lighter line under the mouse where a card can be clicked |yes
| A6 | insets (table bodies, lists, sidebars) | darker, a thin line, cut corners, no ornaments |yes
| A7 | section titles (Raids: "Raid Attendance"; Settings) | a plain leather bar with cut corners behind the title |yes
| A8 | number tiles (Guild pulse, Bank) | each a small card with all four borders; the caption in gold |yes
| A9 | Roster, top | the six numbers in one thin strip: number at the left, caption beside it. Anything cut or overlapping? | no
| A10 | Roster rows | a faint band on every second row, a soft band under the mouse, a gold band on the selected member |yes
| A11 | other tables (Crafts, Bank ledger, Loot, Leadership, Raids) | the same two row tones, the same warm tone under the mouse, the same gold wash on a selected row |yes
| A12 | sub-tabs (Bank, Guild, Loot, Raids) | a little lower than the window's tabs, no grey band behind them |yes
| A13 | long lists | arrow caps at the top and bottom of the scroll bar; a click scrolls a step; no caps where nothing scrolls |yes
| A14 | progress bars (Crafts skill, attunements, readiness) | the game's bar texture as the fill, tinted as before |yes
| A15 | Bank → Tabs: the grid | each cell in the game's slot frame |yes
| A16 | search fields (Roster, title bar, others that say "Search") | a magnifier at the left, the hint in grey |yes
| A17 | the window's edge | the paper darkens softly toward the frame on all four sides | yes
| A18 | the window's tabs, as an officer | Leadership and Ledger at the right end, after a small gap; Settings before them |yes
| A19 | Now → Activity, after several rank changes in a row | one line "N rank changes" in place of N lines; a click opens the log |yes
| A20 | Crafts → Orders: a running order | the four-step bar with one word under it, the current step's | yes
| A21 | `/amazing style kit` | the kit page shows the same pieces as the screens |yes
| A22 | `/amazing style modern`, every tab, then `/amazing style classic` and `/reload` | Modern exactly as before the redesign: no cut corners, no strip, the old tab order |yes

Result (2026-11-30): A1 to A22 all pass. The redesign is done; adjustments only as they come up.

## Other addons, K0 and K1 (2026-11-30): docs/dev/archive/compat-instructions.md

No game needed for K1: the checks are tests (`addon/tests/test_compat.py`). K0 needs one thing from the admin.

| # | Do | Expect / send |
|---|---|---|
| K0-1 | On the CurseForge website (not the app), open the addon *Guild Ledger* by ravenfall, tab Files, download the newest file as a zip, and save it (unopened) in the repo folder `vendor-ref\addons-zips\` (create the folder if it is missing). Do not install it | Tell Claude. It then runs `.\tools\snapshot-addons.ps1`, which unpacks the zip next to the snapshot, and reads its folder, saved-data and message names (F1) |
| K0-2 | Later, for addons you do not want installed but members may use: the same, one zip each | The scan includes them |

Result (2026-11-30): K0-1 dropped (decision D1: nobody uses the other *Guild Ledger*). The admin installed about 400
addons (736 folders, 9 GB); the snapshot holds them all.

## Other addons K5 and K6: the lab and the in-game round (2026-11-30)

The lab (developer addon, `addon/AmazingHubDev/Lab.lua`) switches your addons to one set at a time, clicks through
the hub by itself, and saves what broke. Afterwards Claude Code reads the files with `tools/compat-collect.py`.
It only changes the addon list of the character you are logged in with, and `/amazing lab restore` puts it back.

Before the round (once):

1. In PowerShell, in the repo folder: `powershell -ExecutionPolicy Bypass -File .\tools\install.ps1 -Copy`
   (copies GuildLedger, AmazingHub and AmazingHubDev).
2. Make sure BugSack and !BugGrabber are installed (they stay on in every set).
3. Start the game, log in **out of combat in a city** (bank, guild bank and mailbox close by help with step 5).
4. Type `/amazing debug` (so BugSack shows every error) and `/amazing lab sets` (lists the sets; grey = not installed).

Each set (about 2-4 minutes):

1. `/amazing lab run S0` (the first time), afterwards `/amazing lab next`. The game reloads by itself.
2. After the reload, wait about a minute and don't click. Chat says "smoke run starts", then "smoke run done" and
   lists the manual steps for this set.
3. Do the listed manual steps. If something looks wrong that produced no error, remember it.
4. `/amazing lab done`, or `/amazing lab done bad` if you saw something wrong yourself.
5. Repeat with `/amazing lab next` until it says "that was the last set".

When a set comes out bad and it has many addons: `/amazing lab bisect`. It halves the set over a few reloads
(the same steps each time) until one or two addons are left and names them.

At the end:

1. `/amazing lab restore`: your own addon list and hub style come back, the game reloads.
2. Log out once (so every file is saved), then tell Claude Code "the round is done". It runs
   `python tools/compat-collect.py` and writes `docs/dev/compat-runs/`.

You can stop any time and continue another day: `/amazing lab status` says where you are, `/amazing lab next`
goes on. The S9 sets need a controller or the game's gamepad mode switched on before `/amazing lab run S9a`.

| # | Do | Expect |
|---|---|---|
| K5-1 | `/amazing lab run S0` | chat "S0 (baseline...): N addons on, reloading"; after the reload only the pack, the developer addon, BugSack and !BugGrabber are on (game's AddOns button) |
| K5-2 | wait | "smoke run starts", the hub opens and goes through every tab and sub-tab, Settings pages, search, the member menu and card, the world map, `/gl status`, the self test, closes; then "smoke run done" with the manual steps |
| K5-3 | `/amazing lab done` | "S0 closed: good (0 records)" |
| K5-4 | `/amazing lab restore` | every addon that was on before is on again, the others off; the hub has its old style |
| K5-5 | log out, then Claude Code runs `python tools/compat-collect.py` | a file `docs/dev/compat-runs/<date>-S0.md` |
| K5-6 | with EllesmereUI: `/eui` > Blizzard Skins+ > Blizzard Window Skins > Guild & Communities off, `/reload`, press the guild key | the hub opens again on the guild key; `/amazing compat` no longer lists the guild key as stepped back |

Result (2026-12-01, the admin): S0 and every UI suite (S1a-S1j: EllesmereUI, ClassicUI Forever, ForeverUI, NDui,
DaylightUI, FlareUI, GW2 UI, SpartanUI, LUI, frame movers and DarkMode) **good**: 56 smoke steps each, no error, no
blocked action, no step-back (reports in docs/dev/compat-runs/, `python tools/compat-collect.py`). The admin judged
S2-S10 not needed before 0.8.0: the corpus scan covers them, and errors in the field are now recorded and reported.

## Cleanup C3 step 3a: the other game versions' modules removed (2026-12-12)

**Status (cleanup C5, 2026-12-14):** no result recorded; the C3 closing round (SMOKE_TEST, 2026-12-14) passed on the build that holds it.

On the build from branch `cleanup/c3-3a-game-versions` (install it with `tools/install.ps1`), one officer character.
Removed: Mythic+, retail's loot council, TBC attunements, retail data. None of them was used on Forever.

| # | Do | Expect |
|---|---|---|
| CG1 | Log in, wait 30 seconds | no Lua error window; the hub's minimap button is there |
| CG2 | `/amazing`, Roster tab, click a member | the roster and the member's sheet open as before; no keystone column, no attunement section (there were none before) |
| CG3 | `/amazing`, Loot tab, sub-tab **Rule** | the rule as before; no **Loot Council** button |
| CG4 | type `/amazing offer` | one line: "Not available on this client." (as before) |
| CG5 | type `/amazing attune` | one line: "Not available on this client." (as before) |
| CG6 | out of combat, type `/amazing probe` | lines starting "Probe: build 1.60.1 …", "Missing: …", then "Saved in AmazingHubDB.probe. Type /reload to write it to disk."; no error |
| CG7 | `/amazing compat` | no new entry compared with the last login on the current version |

Result: (pending)

## Cleanup C3 step 3b: the website's features removed (2026-12-12)

**Status (cleanup C5, 2026-12-14):** passed (CW1 to CW11, 2026-12-12; `archive/DONE-2026.md`, merged in PR #7).

On the build from branch `cleanup/c3-3b-web-companion` (install it with `tools/install.ps1`), one officer character.
Removed: the guild founding (off by default, never tested), the officers' "set up your guild" reminder and guild
achievements (both needed the GuildOS website). The website link itself stays until cleanup C4b, because the Raid
night Invite button is built from it: CW5 and CW6 check that button.

| # | Do | Expect |
|---|---|---|
| CW1 | Log in, wait 30 seconds | no Lua error window; the hub's minimap button is there |
| CW2 | `/amazing`, **Guild** tab | it opens on **Calendar**; no **Achievements** sub-tab (there was none before either) |
| CW3 | `/amazing`, **Settings**, **Modules**, the list "In the background" | no **Founding** checkbox; the other boxes as before |
| CW4 | (officer) type `/amazing digest` | the window "Since your last login" opens; no line "Set up Amazing Hub for your guild: … steps done" |
| CW5 | Raids > Organisation > **Raid night** | as O5-1: each published raid with its button "Start raid" / "Invite (n)" |
| CW6 | not in a group, click that button | as O5-2: the seated members who are online get an invite; chat says "Invited n, already here m." |
| CW7 | `/amazing errors` | nothing new since login |
| CW8 | `/amazing compat` | no new entry compared with the last login on the current version |
| CW9 | (if possible) a second character on CurseForge 0.9.6: `/amazing`, Settings, Modules, tick **Founding**, `/reload`; stay online together for 2 minutes; then on the new build `/amazing errors` | nothing new (the old client's founding messages are ignored) |
| CW10 | `/amazing`, **Now** tab | the cards as before; no "SET UP AMAZING HUB FOR YOUR GUILD" card (there was none before either); no error |
| CW11 | `/amazing`, Roster tab: hover a member's row, then click it | the tooltip and the member's sheet as before, no founder badge (nobody had one); no error |

Result: (pending)

## Cleanup C3 step 3c: the alliance with other guilds removed (2026-12-13)

On the build from branch `cleanup/c3-3c-alliance` (install it with `tools/install.ps1`), one officer character.
Removed: the alliance (pacts with other guilds, its hidden channel, its board and its tab; hidden and off in the pack,
and no guild of ours was ever in one). The guild chat feed groups its lines with a function that came from the
alliance chat: CA3 and CA4 check it.

| # | Do | Expect |
|---|---|---|
| CA1 | **Before updating**, on the current CurseForge version: `/amazing`, **Guild** tab, **Calendar**, click **New event** | no "Share with the alliance" box (this character's guild is in no alliance) |
| CA2 | Log in on the new build, wait 30 seconds | no Lua error window; the hub's minimap button is there |
| CA3 | write two lines in guild chat (`/g`) within a minute, then let somebody else write one; then open `/amazing`, **Guild** tab, **Chat** (close and reopen it if it was open: it reads the server's guild chat history when drawn) | your two lines sit under your name in one card; the other person's line starts a new card; as before. This is the only run of the copied grouping: no automatic test draws the real feed |
| CA4 | `/amazing`, **Now** tab, the **Guild chat** card | the same lines, grouped the same way; no error |
| CA5 | (officer) type `/amazing help`; then type `/amazing ally` | the list as before, without the three `/amazing ally …` lines; `/amazing ally` does nothing and shows no error |
| CA6 | have somebody whisper you, and watch a line in the General channel | both show in chat as before |
| CA7 | type `/amazing craft ` and shift-click an item a guild member can make, then Enter | "Crafters for … in guild: …" as before |
| CA8 | out of combat, type `/amazing probe` | lines starting "Probe: build 1.60.1 …", "Missing: …", then "Saved in AmazingHubDB.probe. …"; no error (the probe now checks 63 events) |
| CA9 | `/amazing errors`; then `/amazing compat` | nothing new since login; no new entry compared with the last login on the current version |
| CA10 | (if possible) a second character on CurseForge 0.9.6, online together for 2 minutes: change a raid sign-up on one, look on the other; then `/amazing errors` on the new build | the sign-up shows on both; roster and loot points as before; nothing new in errors |

Result: all passed (admin, 2026-12-13; CA1 on the installed 3b build, before the deletion; CA8 on the new build: "Missing: 43 of 294 APIs, 1 of 63 events", CRAFT_SHOW as before)

## Cleanup C3 step 3d: the recruiting network removed (2026-12-13)

On the build from branch `cleanup/c3-3d-recruiting` (install it with `tools/install.ps1 -Copy`), one officer character.
Removed: the recruiting network (recruitment posts and welcome, auto-invite, the /who scanner, the realm-wide beacon and
guild finder, join requests, the realm-wide crafter search, and the gossip that sent a hidden beacon to the guild every
3 minutes); its tab was hidden and off in the pack. Kept: Find a Crafter and craft orders, trial members, the Joined column.

| # | Do | Expect |
|---|---|---|
| CR1 | Log in on the new build, wait 30 seconds | no Lua error window; the hub's minimap button is there |
| CR2 | Hover the minimap button; then right-click it | the tooltip and the menu as before; no error |
| CR3 | (officer) type `/amazing help`; then type `/amazing recruit`, `/amazing scout` and `/amazing autoinvite` | the list as before, without the `/amazing autoinvite` and `/amazing scout` lines; the three commands do nothing and show no error |
| CR4 | type `/amazing craft ` and shift-click an item a guild member can make, then Enter; then the same with an item nobody in the guild makes | "Crafters for … in guild: …" as before; for the second: "[item]: Nobody in the guild crafts this" (no "asking the realm") |
| CR5 | `/amazing`, **Crafts** tab, the **Find a Crafter** button, search an item a guild member makes | the guild's crafters listed; the line under them says "N crafter(s) found" and never "querying the realm"; the craft-order button works as before |
| CR6 | `/amazing`, **Raids** tab, **Audit**, **Sync** | the sync list and the two buttons "Print to chat" and "Zero the counters" as before; no "Recruitment" section and no "Probe channel" button |
| CR7 | `/amazing`, **Now** tab | the cards as before; no error |
| CR8 | `/amazing`, **Settings** > **Modules** | no Recruitment checkbox (it was hidden before too); the Trials checkbox is there as before |
| CR13 | `/amazing`, **Roster** tab; right-click a member who is not a trial; then type a name in the invite field and click **Invite** | the list as before; the menu has "Mark as Trial" (officer); the invite goes out as before |
| CR14 | (officer) `/amazing`, **Leadership** tab; click each sub-tab in turn | each opens as before, no error; there is no Engagement sub-tab (there was none before either) |
| CR9 | out of combat, type `/amazing probe` | lines starting "Probe: build 1.60.1 …", "Missing: …", then "Saved in AmazingHubDB.probe. …"; no error (the probe now checks 62 events) |
| CR10 | `/amazing errors`; then `/amazing compat` | nothing new since login; no new entry compared with the last login on the current version |
| CR11 | (if possible) a second character on CurseForge 0.9.6 in the guild, online together for at least 5 minutes (its gossip sends every 3 minutes, and it sends its recruitment numbers when the new build asks for a sync at login); change a raid sign-up on one, look on the other; then `/amazing errors` on the new build | the sign-up shows on both; roster and loot points as before; nothing new in errors |
| CR12 | (optional, any character with no guild, for example a new level 1) click the minimap button | one chat line "Not in a guild — addon inactive."; nothing opens, no error |

Result: all passed (admin, 2026-12-13, on the 3d build installed with `install.ps1 -Copy`)

## Cleanup C3 step 3e: the hub's own guild map removed (2026-12-13)

On the build from branch `cleanup/c3-3e-guildledger` (install it with `tools/install.ps1 -Copy`, then restart the game),
one character in the guild with GuildLedger enabled. Removed: the hub's own guild map (its list window, its pins and the
zone dots under the minimap); it was switched off in the pack, because GuildLedger draws the guild on the world map.
Kept: the map command and buttons (they open the world map), the Guild > Chat tab and the Now page's chat card.

| # | Do | Expect |
|---|---|---|
| CM1 | Before starting the game: in Windows Explorer open `D:\World of Warcraft\_forever_\Interface\AddOns\AmazingHub\UI` (after `.\tools\install.ps1 -Copy`) | there is no file `GuildMap.lua` (the 3d build had one; if it is there, the new build is not installed) |
| CM2 | Log in on the new build, wait 30 seconds | no Lua error window; the hub's minimap button is there; no dots under the minimap (there were none before either) |
| CM3 | out of combat, type `/amazing probe` | lines starting "Probe: build 1.60.1 …", "Missing: …", then "Saved in AmazingHubDB.probe. …"; no error (still 62 events) |
| CM4 | type `/amazing map`; close the map; type `/amazing guildmap` | each time the world map opens, with GuildLedger's guild members on it as before; no hub list window, no error |
| CM5 | right-click the hub's minimap button, click **Guild Map** | the world map opens, as in CM4 |
| CM6 | `/amazing`, **Settings**, **Interface** page: look under "In the game"; then scroll to the **World map** section at the bottom and click **Open world map** | "Show minimap button" is there as before, with no "Show guildmates in your zone on the minimap" box below it (there was none before either); the world map opens |
| CM7 | `/amazing`, **Guild** tab, **Chat** sub-tab; type a short line in the box and press Enter | the guild's chat history shows as before; your line goes to guild chat and shows in the tab |
| CM8 | `/amazing`, **Now** page: look at the **Guild chat** card | it shows the latest guild chat lines as before |
| CM9 | `/amazing errors`; then `/amazing compat` | nothing new since login; no new entry compared with the last login on the current version |

Result: all passed (admin, 2026-12-13, on the 3e build installed with `install.ps1 -Copy`). CM9: `/amazing errors` showed only the two known kinds, "Addon message on GUILD was not sent (result 9)" ×8 and "ADDON_ACTION_FORBIDDEN: AmazingHub tried UNKNOWN()" ×5, in a raid; both are open in OPEN.md section 2 and were there before this step.

## Cleanup C3 step 3f: the presence mesh removed (2026-12-13)

On the build from branch `cleanup/c3-3f-presence-mesh` (install it with `tools/install.ps1 -Copy`, then restart the game),
one character in the guild. Removed: the hidden "hello, I run Amazing Hub" every hub sent the guild and its group every
three minutes (the presence mesh), its two helper libraries, and `/amazing probe channel`. Kept: the update notice and
Raids > Audit > Sync's outdated count (they now use their own copy of the version check), the roster's Version column.

| # | Do | Expect |
|---|---|---|
| CN1 | Before starting the game: in Windows Explorer open `D:\World of Warcraft\_forever_\Interface\AddOns\AmazingHub\Libs` (after `.\tools\install.ps1 -Copy`) | four files: `ChatThrottleLib.lua`, `LibDeflate.lua`, `LibSerialize.lua`, `LibStub.lua`; no `LibAmzHubMesh.lua`, `AceComm-3.0.lua` or `CallbackHandler-1.0.lua` (if they are there, the new build is not installed) |
| CN2 | Log in on the new build, wait 30 seconds | no Lua error window; the hub's minimap button is there |
| CN3 | out of combat, type `/amazing probe` | lines starting "Probe: build 1.60.1 …", then "Missing: … of 61 events." (it said 62 before), then "Saved in AmazingHubDB.probe. …"; no error |
| CN4 | `/amazing`, **Raids** tab, **Audit** sub-tab, **Sync** | the line "N/M have Amazing Hub \| K outdated" at the top and the member list below it, as before; no grey "Maupa mesh: …" line under it (an empty strip stays there); no error. This is the screen that would break if the version check had not been copied |
| CN5 | on the same screen click **Sync now**, wait 3 seconds | the list refreshes; no error |
| CN6 | `/amazing`, **Roster**: look at the **Version** column; then click a guildmate's name to open the member detail | the column shows guildmates' hub versions as before (an outdated one in red); the detail's top line shows level, race, class and rank as before |
| CN7 | type `/amazing probe channel` | "Unknown command. Type /amazing help for the list." and the roster opens; nothing joins a channel (no "Joined channel" line) |
| CN8 | type `/amazing help` | the probe lines list `/amazing probe` and `/amazing probe chat`; no `/amazing probe channel` |
| CN9 | `/amazing errors`; then `/amazing compat` | nothing new since login; no new entry compared with the last login on the current version |

If possible, also: one character on the current CurseForge version (0.9.6) and one on the new build online in the guild
at the same time for five minutes. Neither shows a Lua error; each one's roster shows the other's version; the 0.9.6
character's Raids > Audit > Sync still counts the new one. After the next raid evening, compare `/amazing errors` with
CM9's ("result 9" ×8, "tried UNKNOWN()" ×5): the mesh sent on GUILD every three minutes and watched the mouse-over, so
a change in either count is worth telling Claude.

Result: CN1 to CN9 all passed (admin, 2026-12-14, on the 3f build installed with `install.ps1 -Copy`). The optional two-client test and the raid comparison with CM9 were not reported; they stay open until the next raid.

## Cleanup C3 step 4: the damage meter probe removed (2026-12-14)

On the build from branch `cleanup/c3-4-meter-probe`. Removed: the folder `GLMeterProbe` (a temporary test addon that was
never run; it was never in the CurseForge pack). Nothing in the hub or GuildLedger changed.

| # | Do | Expect |
|---|---|---|
| CP1 | Close the game. In Windows Explorer open `D:\World of Warcraft\_forever_\Interface\AddOns` and delete the folder `GLMeterProbe` (`tools/install.ps1` only copies folders the repository still has, so it never removes this one). Optional: in `D:\World of Warcraft\_forever_\WTF\Account\<your account>\SavedVariables` delete `GLMeterProbe.lua` and `GLMeterProbe.lua.bak` if they are there | the folder is gone |
| CP2 | In PowerShell in the repository folder run `.\tools\install.ps1 -Copy`, start the game; on the character screen click **AddOns** | the list has no GLMeterProbe; AmazingHub, AmazingHubDev and GuildLedger are there |
| CP3 | Log in, type `/glmeter` | the game's own unknown-command answer; no "GLMeterProbe:" line |
| CP4 | out of combat type `/amazing probe`; then `/amazing`, click through the tabs; then `/amazing errors` | "Missing: … of 61 events." as in CN3; every tab opens; nothing new in errors since login |

Result: CP1 to CP4 all passed (admin, 2026-12-14); the whole SMOKE_TEST round passed on the same build (C3's closing
round). The two-client test (current CurseForge version and new build online together) was not reported; it stays open.

## Cleanup C4a: the hub's files in folders by feature (2026-12-14)

**Status (cleanup C5, 2026-12-14):** passed (CF1 to CF7, 2026-12-14; commit f76cf8a, merged in PR #14).

On the build from branch `cleanup/c4a-moves`. 159 files of `AmazingHub` moved into `Features/<Name>/`, `Core/`,
`UI/` and `UI/Style/` (table: `docs/dev/archive/C4-moves.md`); the load order is the same, so nothing in the game
should look or behave differently. One code change: the error log reads the failing file's name from a path with more
folders now (`Features/Compat/CompatGuard.lua`, `FeatureOf`); CF7 checks that the game shows such paths in full
(stock Lua 5.1 cuts a file path to its last 52 characters; the longest hub path is 50 with `AmazingHub/`).

| # | Do | Expect |
|---|---|---|
| CF1 | Close the game. In PowerShell in the repository folder run `.\tools\install.ps1 -Copy`. In Windows Explorer open `D:\World of Warcraft\_forever_\Interface\AddOns\AmazingHub` | folders `Core`, `Data`, `Features`, `Libs`, `Locales`, `Media`, `UI`; **no** `Modules` folder (the copy mirrors the repository) |
| CF2 | Start the game; on the character screen click **AddOns** | AmazingHub, AmazingHubDev and GuildLedger are listed and ticked, as before |
| CF3 | Log in, type `/console scriptErrors 1`, then `/reload` | no Lua error |
| CF4 | Out of combat type `/amazing probe` | "Missing: … of 61 events." as in CP4 |
| CF5 | Run the whole `docs/dev/SMOKE_TEST.md` round | every step as written there |
| CF6 | Type `/amazing errors` | nothing new since login |
| CF7 | Type `/amazing compat test pathcheck` (needs AmazingHubDev, ticked in CF2), then `/amazing errors` | "Recorded a test error in pathcheck."; in the list a kind "pathcheck" with "compat test: a made-up error in pathcheck" and below it a line with `Interface/AddOns/AmazingHub/Features/Compat/CompatGuard.lua` written in full. If that path starts with `...` instead, tell Claude (this client cuts long paths). The test entry stays in the list, like the old `chattag` one; `pathcheck` is no feature, so nothing is switched off |

## Cleanup C4b step 1, Compat: the self-repair's window step through a named hook (2026-12-14)

On the build from branch `cleanup/c4b-1-compat`. One change in code: the self-repair (`Features/Compat/CompatLadder.lua`)
no longer wraps the function that makes the hub's window; the window (`UI/Window.lua`) now runs a list of steps once it
is made (`UI:OnMainWindow`), and the self-repair is the first on it. What it does is the same: the footer says how many
features are switched off, and the first time you open the hub afterwards one chat line says which. Nothing should look
or behave differently. CK3 to CK5 need the developer addon (AmazingHubDev). If `/amazing compat` already lists the guild
key as stepped back (EllesmereUI's guild skin, K-4), every "1 off" below reads "2 off" and the chat line names both.

| # | Do | Expect |
|---|---|---|
| CK1 | Close the game. In PowerShell in the repository folder run `.\tools\install.ps1 -Copy`. Start the game; on the character screen click **AddOns**: AmazingHub, AmazingHubDev and GuildLedger ticked. Log in, type `/console scriptErrors 1`, then `/reload` | no Lua error |
| CK2 | Type `/amazing compat` | the window "Other addons: report ..." with "Stepped back: nothing" (or only the guild key, see above). Close it |
| CK3 | `/reload`. **Do not open the hub.** Type `/amazing compat test chattag` three times within one minute | three lines "[Amazing Hub] Recorded a test error in chattag."; no other chat line |
| CK4 | Type `/amazing` | the hub opens; bottom right in its footer "v0.9.6  ·  1 off (/amazing compat)"; in chat one line "[Amazing Hub] Switched off because of other addons: Tag in front of guild chat lines. /amazing compat shows why." |
| CK5 | Close the hub with the X and open it again with `/amazing` | no second chat line; the footer still says "1 off" |
| CK6 | In the hub click **Settings** > **Data** > **Other addons** > **Try every feature again** | the footer says only "v0.9.6"; `/amazing compat` says "Stepped back: nothing" (the test errors stay in its list, as after K-2). With EllesmereUI's guild skin on (see above), `/amazing compat` checks again and lists the guild key once more, and the footer goes back to "1 off": that is right. Look at the window: the search box at the top, the server time left of the version in the footer and the window's frame are there as before; `/amazing errors` shows nothing new since login apart from the three chattag tests |
| CK7 | Run the whole `docs/dev/SMOKE_TEST.md` round | every step as written there |

Result: all passed (admin, 2026-12-14, on the `cleanup/c4b-1-compat` build installed with `install.ps1 -Copy`). The `/amazing compat` report sent with it said "Stepped back: nothing" and listed only the two known kinds, "Addon message on GUILD was not sent (result 9)" ×12 (last 14:26) and "ADDON_ACTION_FORBIDDEN: AmazingHub tried UNKNOWN()" ×8 (last 13:50); both are open in OPEN.md section 2 and this step touches neither addon messages nor protected actions. It showed no chattag test errors, so it was taken before CK3 or after **Clear the records**.

## Cleanup C4b step 2, Style: the Classic look's steps inside the functions they follow (2026-12-14)

On the build from branch `cleanup/c4b-2-style`. In code: the Classic look (metal frame, parchment, dark buttons with
gold text) no longer patches the hub's widget builders, its paint, its colours and its window from outside; each of
those now ends with the look's own step (`UI/Style/StyleWire.lua`, the look's one entry file). The art probe
(`/amazing style probe`) moved into the developer addon. Nothing should look different.
**Before installing the new build**, on the build you have now and in the Classic look, take four screenshots (Print
Screen; they go to the game's `Screenshots` folder): S1 the hub's **Roster**, S2 **Settings**, S3 **Guild bank**,
S4 the Roster with "a" typed in its search field. Then, still on that build, look at what moves, so you can compare
later: move the mouse over a button and press it; on **Roster** click the **Show Offline** / **Online Only** button
twice; open **Guild** and **Leadership** and look at their sub-tabs; click the small **–** button left of the **×** in
the title bar (the window folds to a one-line bar), then the **+** on the bar (it opens again).

| # | Do | Expect |
|---|---|---|
| CS1 | Close the game. In PowerShell in the repository folder run `.\tools\install.ps1 -Copy`. Start the game; on the character screen click **AddOns**: AmazingHub, AmazingHubDev and GuildLedger ticked. Log in, type `/console scriptErrors 1`, then `/reload` | no Lua error |
| CS2 | Type `/amazing`. Open **Roster**, **Settings**, **Guild bank**, then the Roster with "a" typed in its search field; take the same four screenshots | each looks like S1 to S4: the metal frame, parchment page, leather footer, gold resize grip; dark buttons with gold text; a leather bar behind each section title; number chips as small cards with gold captions; the search field with a magnifier at its left and the × at its right |
| CS3 | Move the mouse over a normal button, press and hold it, let go away from it; look at a greyed-out button and at a red one (on **Guild bank**, **Organize at the bank**, where your rank sees it) | the same as on the old build: hover gives white text, held gives the pressed look, a greyed-out button has the disabled look; the red button keeps the game's red art and lights up on hover |
| CS4 | On **Roster** click the **Show Offline** / **Online Only** button, then click it again | the same as on the old build: while it reads "Online Only" it looks pressed, with a thin gold line under its text; while it reads "Show Offline" it is at rest, no gold line; the list follows the button |
| CS5 | Open **Guild**, then **Leadership**, and look at their sub-tabs; on **Roster** scroll the member list and move the mouse over rows | the same as on the old build: sub-tabs a little smaller than the window's tabs, no band behind them; the scroll bar has small arrow caps at both ends; rows in faint alternating bands, a warm band under the mouse, the selected one gold |
| CS6 | Click the small **–** button left of the **×** in the title bar; then click the **+** on the folded bar | the same as on the old build: folded, a flat one-line bar with the word "AmazingHub", a short summary and small **+** and **×** buttons, no gold grip; opened again, the metal frame, no word in the title row, the search field and the sync button where they were, the gold grip back at the bottom right |
| CS7 | **Settings** > **Interface** > **Window look**: untick, then tick **Guild emblem behind the content (watermark)** (shown only when the guild has a tabard) | the faint emblem at the bottom right disappears, then comes back |
| CS8 | Type `/amazing style modern`, click **Reload**; look at the window. Then `/amazing style classic`, click **Reload** | Modern: the flat dark look (no metal frame, no gold-text buttons); then Classic again as in CS2 |
| CS9 | Type `/amazing style probe`, close its window; type `/amazing style kit`, close it. Then log out to the character screen, click **AddOns**, untick **AmazingHubDev**, enter the world, type `/amazing style probe` and `/amazing style kit`. Afterwards tick AmazingHubDev again | with the developer addon: the line "Style probe: N of M pieces of art found." and its window; the kit page. Without it: "[Amazing Hub] The style probe is part of the developer addon, which is not installed." and the same line for the kit |
| CS10 | Type `/amazing errors`; then run the whole `docs/dev/SMOKE_TEST.md` round | nothing new since login apart from the two known kinds (OPEN.md section 2); every smoke step as written there |

Result: CS1 to CS10 all passed (admin, 2026-12-14, on the `cleanup/c4b-2-style` build installed with `install.ps1 -Copy`), compared with the screenshots S1 to S4 and the moving parts tried on the build before.

## Cleanup C4b step 3, Pack: Pack's steps inside the functions they follow (2026-12-14)

On the build from branch `cleanup/c4b-3-pack`. In code: the pack's own part of the hub (quiet chat, windows in front,
the Settings sections, the guild chat tags, officers as ranks 0 to 3, the whisper box) no longer patches other parts
of the hub from outside; each of those parts now calls the pack's step by name, at the same moment as before. Nothing
should look or behave differently. One thing changed behind the scenes: the first Settings page you open in a session
used to be built twice (the first copy hidden and thrown away); now it is built once.

| # | Do | Expect |
|---|---|---|
| CP1 | Close the game. In PowerShell in the repository folder run `.\tools\install.ps1 -Copy`. Start the game, log in, type `/console scriptErrors 1`, then `/reload` | no Lua error |
| CP2 | `/amazing`, **Settings** > **Chat and alerts**: make sure **Show chat messages from the Amazing Forever Guild Pack** is unticked (open the heading **Chat messages** if it starts with "+"). Type `/reload` and wait one minute without touching anything | no line starting with "[Amazing Hub]" appears in chat by itself |
| CP3 | Type `/amazing help` | the list of commands appears in chat (a typed command always answers) |
| CP4 | On an officer: **Settings** > **Modules**: tick **Trials**, then untick it again | in chat "[Amazing Hub] Trials enabled.", then "[Amazing Hub] Trials disabled." (a click always answers) |
| CP5 | **Settings** > **Chat and alerts**: click the heading **Chat messages** until it starts with "-"; click it once more, then once more again. Type `/reload`, `/amazing`, **Settings** > **Chat and alerts** | each heading starts with "+" (folded) or "-" (open); each click flips it: "-" shows the switch **Show chat messages from the Amazing Forever Guild Pack**, "+" hides it; after the reload **Chat messages** is still open ("-") |
| CP6 | **Settings** > **Interface**, then **Profile** | Interface has the headings **Now page widgets**, **Window look**, **Member list** and **World map**; Profile has **Collector (officers)** (with GuildLedger installed); each opens and closes with a click |
| CP7 | Fold **Chat messages** again ("+"). Type `/reload`, `/amazing`, and before opening Settings, type `show chat messages` in the search box at the top; click the entry under SETTINGS. Then click into the search box, empty it, type `show chat messages` again and click the entry once more | first click: Settings opens on **Chat and alerts** with **Chat messages** open and its switch shown (no blink: the page was not built yet this session, as before). Second click: the same, and the switch blinks a few times |
| CP8 | Open the hub, then a member's card (Roster: click a member), the wishlist, a craft order; click the hub's main window | each new window opens in front; a click on one brings it to the front (as H29) |
| CP9 | Fold the hub to the bar (the small **–** left of the **×**), close it, type `/amazing` | it opens full size, in front (as H37) |
| CP10 | Crafts: open an enchant, click **Ask them** next to a crafter who is a guild member; close the box with **Cancel** (or Escape) | the small hub box "Whisper to <name>" with "Can you craft [enchant]?" in it; the game's chat box does **not** open (as P10-1) |
| CP11 | Watch guild chat for a line from a member who has alts (or from someone on Loot > Points > **Alts**) | the line carries the short tag as before: "[M]" on a main, "[main's name]" on an alt |
| CP12 | **Settings** > **Guild rules**: look at the officer ranks | as an officer: one checkbox per rank, the guild master's rank and the three below it ticked (ranks 0 to 3); as a member: the line "Officers" names those four ranks |
| CP13 | Type `/amazing errors`; then run the whole `docs/dev/SMOKE_TEST.md` round | nothing new since login apart from the two known kinds (OPEN.md section 2); every smoke step as written there |

Result: CP1 to CP13 all passed (admin, 2026-12-14, on the `cleanup/c4b-3-pack` build installed with `install.ps1 -Copy`).

## Cleanup C4b steps 4 and 5, Search and Tour: their steps inside the functions they follow (2026-12-14)

On the build from branch `cleanup/c4b-4-search-tour`. In code: the search (the box in the title bar, the "×" in
search fields, `/amazing search`) and the guided tour (after the first-run wizard, on the first open, `/amazing tour`)
no longer patch other parts of the hub from outside; each of those parts now calls their step by name. Nothing should
behave differently, with one visible fix (admin's go): in the Classic look, long text in a search field stops before
the "×" instead of running under it. The checks are in the Classic look unless they say otherwise.
**Before installing the new build**, on the build you have now, in the Classic look: type `/amazing` and take a
screenshot of the window's title row (Print Screen; it goes to the game's `Screenshots` folder): T1. In code, one
thing moved: the title-row search box is now fitted before the Classic frame is drawn (as in 0.9.6); T1 shows whether
anything in the row moved with it.

| # | Do | Expect |
|---|---|---|
| CT1 | Close the game. In PowerShell in the repository folder run `.\tools\install.ps1 -Copy`. Start the game, log in, type `/console scriptErrors 1`, then `/reload` | no Lua error |
| CT2 | Type `/amazing`. Compare the title row with screenshot T1. Click the small **–** left of the **×** (the window folds to a bar), then the **+** on the bar; drag the gold grip at the bottom right to make the window a little wider. Then click into the box "Search everything", type `ma`; then click the small "×" at the box's right end | the title row as on T1: the search box, the sync button and the title in the same places; still so after folding, opening and widening (the box and the sync button move with the right edge as before). The box has a small magnifier at its left; after `ma` a list of results opens under it, grouped (Members, …); the "×" shows while there is text; a click on it empties the box and the list closes |
| CT3 | Open **Roster**; in its search field type a long text, for example `abcdefghijklmnopqrstuvwxyzabcdefghij` | **new:** the text stops before the "×" and scrolls; it does not run under the "×" (on the old build it did). The magnifier at the left as before |
| CT4 | Open **Guild bank**, then **Crafts** > **Recipes**; type a letter in each one's search field, then click its "×" | each field has the magnifier and, while it holds text, the "×"; a click on the "×" empties it and the list shows everything again |
| CT5 | Close the hub. Type `/amazing search thunder` | the hub opens with `thunder` in the title-bar box and the result list under it |
| CT6 | Type `/amazing search` (no word after it) | the separate search window opens (a box of its own with "Type at least 2 characters."), as on the old build; close it |
| CT7 | Type `/amazing style modern`, click **Reload**; type `/amazing`, type `ma` in the title-bar box, then click its "×". Then `/amazing style classic`, click **Reload** | Modern: the box in the title bar without a magnifier, the result list, the "×" works as in CT2; then Classic again |
| CT8 | Type `/amazing tour`. Click **Next** once. Type `/amazing tour skip`. Then type `/amazing TOUR` and `/amazing tour skip` again | the tour starts from its first step ("Amazing Hub", 1 / …), Next moves on; `skip` ends it at once (the box and the gold frame go); in capitals it starts again from the first step; skip ends it |
| CT9 | **Settings** > **Profile**: click **Start the guided tour** (heading **Getting started**); then `/amazing tour skip` | the tour starts from the first step; skip ends it |
| CT10 | The tour on the first open. Close the game. **First a backup:** open `D:\World of Warcraft\_forever_\WTF\Account\` and the folder with your account's name, then `SavedVariables`; copy `AmazingHub.lua` to the Desktop (right-click > Copy, then on the Desktop right-click > Paste). Then open `AmazingHub.lua` in `SavedVariables` with Notepad (right-click > Open with > Notepad). Press Ctrl+F, search `packTour`, delete that whole line (it reads `["packTour"] = 3,`), save, close Notepad. Start the game, log in, type `/amazing` | after a moment the tour starts by itself on the Now page (as P9-1). Type `/amazing tour skip` to end it. If anything is wrong after an edit (the hub forgot your settings, or an error names `AmazingHub.lua`): close the game and copy the Desktop copy back into `SavedVariables`, replacing the file |
| CT11 | The tour after the first-run wizard. Close the game. In the same `AmazingHub.lua` (as in CT10) delete the line with `packTour` again, and every line that reads `["onboarded"] = true,` (Ctrl+F `onboarded`; there is one per guild the account has seen). Delete only those lines, nothing around them. Save. Start the game, log in, wait about 10 seconds | the hub's welcome wizard appears by itself. Click **Next** to the last step, keep the style you have, click **Finish**: right after the wizard closes the tour starts. Type `/amazing tour skip` to end it |
| CT12 | Type `/amazing errors`; then run the whole `docs/dev/SMOKE_TEST.md` round | nothing new since login apart from the two known kinds (OPEN.md section 2); every smoke step as written there |

Not covered in game: guest mode hides the title-bar box and switches the tour off for a character of another guild
(unchanged; `addon/tests/hub_guest.lua`).

Result: CT1 to CT12 all passed (admin, 2026-12-14, on the `cleanup/c4b-4-search-tour` build installed with `install.ps1 -Copy`), the title row compared with screenshot T1.

## Cleanup C4b rest: Crafts, Loot, Raids, Roster (with guest mode) and Now: their steps inside the functions they follow (2026-12-14)

On the build from branch `cleanup/c4b-6-rest`. In code: the craft orders, the loot pack, the raid organisation and its
fixes, the roster's names, join dates and chat tags, guest mode, the Now page and the server clock no longer patch other
parts of the hub from outside; each of those parts now calls their step by name, at the same point. Nothing should
behave differently. Done in one go at the admin's request, the raid features included (the plan said "after the raid
weeks"): CU11 and CU12 need a raid evening, so this pull request waits for one.

| # | Do | Expect |
|---|---|---|
| CU1 | Close the game. In PowerShell in the repository folder run `.\tools\install.ps1 -Copy`. Start the game, log in, type `/console scriptErrors 1`, then `/reload` | no Lua error |
| CU2 | Type `/amazing` | the hub opens on the Now page with your widgets in the same order as before; at the bottom, beside the version, the server time (it changes with the minute) |
| CU3 | Open **Roster**, click a member who joined a while ago | their card shows the join date as before; guildmates' names in the list as before (a surname in full) |
| CU4 | Write a line in guild chat (`/g hello`) and watch a guildmate's line | the chat tags in front of the lines as on the old build (if you use them) |
| CU5 | **Raids** > **Organisation** > **My sign-up**: look at the line under the form, then click **Save** without changing anything | the line reads as before ("Saved. Received by …" or "Saved. Not received by an officer yet …"); after Save it says Saved again; no error |
| CU6 | **Raids** > **Calendar** | the coming raid nights listed as before, a published week's raids among them |
| CU7 | **Loot** > **Rules**; then type `/amazing wishlist` | "You have N points" and the rules in plain words (as L3-1); the command answers "Not part of this guild's loot rules." |
| CU8 | **Crafts**: open a recipe that needs a material the guild bank holds. If a crafter is online: pick **To <name> only** and **Send order** | each material carries "· bank N" after its name as before; the crafter gets one whisper about the order |
| CU9 | Guest mode. On the character selection screen create a new character on the same realm (any race and class; it starts without a guild), or use one outside the guild. Log in on it, press **J**, then type `/amazing` | J opens the game's own window; the hub opens on Raids > Organisation with only the tabs Raids and Loot; no search field in the title row; no welcome wizard, no tour, no Lua error. Log out and back in on your guild character: hub, J, tabs and search field as before |
| CU10 | **Loot** > **Points**; then log in on one of your alts (or, if you have none in the guild, skip the second half) and open **Loot** > **Points** again | your balance and the list of standings as before; your alt shows the same balance as your main (one balance for all your characters) |
| CU11 | Raid evening, as master looter (officer): open a roll, let a raider answer, **End now**, **Award**; then a bind-on-equip item to a player with a surname and open a trade with them (L3-6, RE-8a) | the line above Award: "X pays N points: …"; the award charges exactly that; the item sits in your side of the trade by itself |
| CU12 | Raid evening: **Raids** > **Organisation** > **Raid night**, the **Invite** button | it invites the planned players, as before |
| CU13 | Type `/amazing errors`; then run the whole `docs/dev/SMOKE_TEST.md` round | nothing new since login apart from the two known kinds (OPEN.md section 2); every smoke step as written there |

Not covered in game: a guest of another guild who is an officer there (tests only, `addon/tests/hub_guest_hooks.lua`
section 3), and a guest's answer to a published plan (P11-10 covers it with a second player).

Result: CU1 to CU13 all passed (admin, 2026-12-14: "all tests passed", on the `cleanup/c4b-6-rest` build).

## Release 0.10.0: the two-client test (2026-12-15)

The first release with the cleanup (C0 to C6). `docs/dev/OPEN.md` section 4 asks for this test before it goes out.
Two characters in the guild, online at the same time: **A** on the new build (branch `release/0.10.0`: close the
game, `.\tools\install.ps1 -Copy`, start the game) and **B** on 0.9.6 from CurseForge (a second PC, or a guild
member who has not updated). At least one of them is an officer. Stop at the first check that differs and do not
release (RV2 excepted: note what you see).

| # | Do | Expected |
|---|---|---|
| RV1 | A: type `/amazing compat`, read the first line, close the window | "Amazing Hub 0.10.0, GuildLedger 0.10.0, client 1.60.1..." |
| RV2 | B: Settings > General > Chat messages: tick it (the hub is silent in chat otherwise). Leave both online for 6 minutes (every hub sends its data to the guild every 5 minutes), read B's chat | A line like "Amazing Hub 0.10.0 is out, you have 0.9.6. Update it on CurseForge." A gets no such line. Not a stop: if no line comes, write it down. Untick Chat messages again afterwards |
| RV3 | Both: open the hub's roster (`/amazing`) | Each sees the other online, with the right class and level |
| RV4 | B: Raids > Organisation > My sign-up, change one thing (a night or a role), Save. The officer (A or B): Raids > Organisation > Planning or Draft | The change shows within a minute. Then the same the other way round (A changes, the officer looks) |
| RV5 | The officer: Loot > Points. Who: the other character; Reason: "Other (type it)"; Points: 1; text: test. Click **Award**. Then the same with **Charge** | Below the row: "<name>: +1 points (test)", then "-1". The other character's Loot > Points shows the +1 within a minute, then the old balance again. This writes two real lines in the points history (and in Discord's loot log, if posting is on). It checks one direction only (officer to the other build) |
| RV6 | Both: `/amazing errors` (and BugSack if installed) | No new error since login; the known "result 9" and "tried UNKNOWN()" lines (OPEN.md section 2) do not count |

Result: RV1 to RV6 all passed (admin, 2026-12-15: "all tests passed", on the `release/0.10.0` build; RV1:
"Amazing Hub 0.10.0, GuildLedger 0.10.0, client 1.60.1.71427").

## Loot L7: rolls in the loot history, disenchanter and bank lists for the guild (2026-12-15)

An officer (master looter) and at least one raider, both with the new pack:
`powershell -ExecutionPolicy Bypass -File .\tools\install.ps1 -Copy`, restart the game, `/console scriptErrors 1` or
BugSack. A raid group with master loot.

| # | Do | Expect |
|---|---|---|
| L7-1 | officer: Loot > Rules, SETTINGS FOR OFFICERS | "The next two are saved on this PC only" (proves the new build); no "Disenchanter:" or "Bank character:" field any more; two new parts DISENCHANTERS and BANK CHARACTERS, each with a name box and **Add**; "List items from:" is still there |
| L7-2 | officer: type a guild member's name under DISENCHANTERS (pick it from the list), **Add**; add a second one; add a bank character | the names are listed with **Remove** |
| L7-3 | another officer: Loot > Rules | the same names, without doing anything (they travel with the points) |
| L7-4 | master looter: an item nobody answers for → **Disenchant** | the item goes to the first disenchanter **who is in the raid**; with the first one not in the group, the second one gets it |
| L7-4b | master looter: remove from the raid (or take off the list) every disenchanter, then an item nobody answers for → **Disenchant** | nothing is given; chat says "Nobody on the guild's disenchanter list is in the raid: nothing was given." |
| L7-5 | master looter: an item nobody answers → **To the guild bank** | goes to the bank character on the list who is in the raid, else to the first (queued for trade) |
| L7-6 | announce an item; two or three raiders answer main or off spec; award it | as before: the winner gets it, points as before |
| L7-7 | a raider (not the master looter): Loot > History, click that item | a small window: the item, "N answered. Given to <winner>.", a line "The winner: main spec first, then the most points, then the roll.", then "<name>, main spec, 87 (won)", "…, off spec, …" (main spec answers first); a player who answered and then passed is not listed |
| L7-8 | the master looter: the same click | the same list, in the order the winner was picked |
| L7-9 | **Item card** in that window; and click an older item (from before this pack) | the item card opens as before |
| L7-10 | the same as before: a raider on pack 0.10.0 | can answer and gets the item as before |
| L7-11 | BugSack during all of the above | no new Lua error |

Result: all passed (admin, 2026-12-15: "otherwise all features work", on the 0.11.0 build installed with
install.ps1 -Copy). L7-10 (a raider on 0.10.0) needs a second PC and was not reported separately.

## Raids RW: raid hours, keep a raid, who a change moves, the Thursday question (2026-12-15)

Two accounts: A (a member, level 60) and B (an officer; for RW-12 the guild master). Install on both:
`powershell -ExecutionPolicy Bypass -File .\tools\install.ps1 -Copy`, restart the game, `/console scriptErrors 1` or
BugSack. A week with sign-ups (at least one 10 fills) and, for RW-5 to RW-9, no plan published for next week yet.

| # | Do | Expect |
|---|---|---|
| RW-1 | A: Raids > Organisation > My sign-up | under "My week" a new line "I can raid from [the guild's time]"; below it "Server time. Without hours you are planned for the guild's time, 20:00 to 23:00 server time." (proves the new build: 3 hours, not 2) |
| RW-2 | A: "I can raid from" → 18:00 | a "to" box appears with 21:00 |
| RW-3 | A: "to" → 19:00 | a gold line "A raid lasts 3 hours: with less than that you rarely fit one." |
| RW-4 | A: "to" → 23:00, **Save**; `/reload`; open My sign-up again | still 18:00 to 23:00 |
| RW-5 | B: Raids > Organisation > Planning > Draft, Next week, **Propose** | each raid card shows a line "HH:00 to HH:00 server time, N of M can come"; with nobody's hours given it says 20:00 to 23:00 |
| RW-6 | B: on one raid card tick **keep this raid as it is**; in that raid open one seat's menu → **Take out** | the raid has one seat less; "pin night" is ticked too |
| RW-7 | B: **Propose again (pins stay)** | the kept raid is exactly as before (the same people, the seat you took out still empty, nobody added); the other raids are made again and none of the kept raid's people is in another raid that night |
| RW-8 | B: untick **keep this raid as it is**, **Propose again** | that raid is filled up again like the others |
| RW-9 | B: **Publish**, confirm | the dialog has no "Moved" lines (first publish); published |
| RW-10 | B: **Change the published plan**; move one raider to another group (seat menu → Move to group N) or swap two; **Publish** | the dialog lists "Moved (1): <name>: Wed 10 group 1 (damage) -> Wed 10 group 2 (damage)" (or the swap's two) and "They see it on their Raid News card." |
| RW-11 | A (if A was moved): within 30 seconds, or after the next login | the Raid News card: "Your seat changed: …" or "You have a seat: …" / "You no longer have this seat: …" |
| RW-12 | the guild master (officer) online with the new pack, wait about 10 minutes, then B: Planning > Settings | "Raids last (hours)" says 3 (it was 2); A's Raids > This week says "Raids run 3 hours, from 20:00 …". If it still says 2: has an officer ever pressed Save there? If not, press **Save** once |
| RW-13 | A: Raids > This week, a seat in a raid whose window moved (for example all members gave 18:00 to 23:00) | the raid's line shows its own time (e.g. "18:00 to 21:00 server time"); the calendar event of that raid starts at that hour |
| RW-14 | B on a raid card where everyone's hours go past the raid | a green line "Could run N hours longer: all of them can stay." |
| RW-15 | A on a Thursday (or later in the raid week), level 60, logged in 30 seconds | the Raid News card: "Weekly check: is your raid sign-up still right? Press Still right, or Open to change it." with a **Still right** button |
| RW-16 | A: **Still right**; `/reload` | the card is gone and does not come back this raid week; My sign-up's status line shows a fresh time |
| RW-17 | a level 60 character without a sign-up, Thursday or later | the card: "Weekly check: you are not signed up for raids. Press Open to sign up."; Open lands on My sign-up |
| RW-18 | a character below 60, and a guest | no weekly card |
| RW-19 | the same as before: a member on pack 0.10.0 in the guild | still sees the published plan in This week (at the guild's time) and can answer; their sign-up is relayed as before |
| RW-20 | BugSack during all of the above | no new Lua error |

Result: all features work (admin, 2026-12-15, on the 0.11.0 build installed with install.ps1 -Copy). Seen beside it:
Planning's sign-up list ran each "Status" text into the next rows, unreadable (screenshot). The admin also asked for
the guild's time to show as 20:00 to 23:00 and a warning instead of a refusal for a tank or healer with one role:
fixed, re-checks in RW2. The rows with a 0.10.0 client (RW-19) need a second PC and were not reported separately.

## Raids RW2: the guild's hours in the sign-up, one role with a warning, a readable sign-up list (2026-12-15)

`powershell -ExecutionPolicy Bypass -File .\tools\install.ps1 -Copy`, restart the game, BugSack on.

| # | Do | Expect |
|---|---|---|
| RW2-1 | A: Raids > Organisation > My sign-up, "I can raid from" | the first choice reads "20:00 to 23:00" (no longer "the guild's time"); with it chosen the line below says "Server time. The guild raids 20:00 to 23:00; pick your own hours only if they differ." |
| RW2-2 | A: roles: click only **Tank** (or only **Healer**) | a gold line "Only one role: you get a raid seat less often. A second role raises your chances."; **Save** works and the sign-up is received by an officer |
| RW2-3 | A: click **Damage** as well | the gold line goes back to the plain hint "… Tanks and healers: a second role gives you more seats." |
| RW2-4 | B: Raids > Organisation > Planning, the list of sign-ups | the **Approve lead** / **Accept guest** buttons stand before the Status column; each status is one line ("signed up 04.12; seated 1, came 0, yes 1, no 0 (late 0), no-show 1"), ending in "…" if the window is too narrow; nothing runs into the next row |
| RW2-4b | B: make the window wider (drag its corner) | more of a long status shows, still on one line |
| RW2-4c | A and B: My sign-up ("The guild raids …"), Raids > This week ("Raids run 3 hours …", each raid's time), the Now page's raid widget, Planning > Settings "Raids last (hours)" | everywhere 3 hours, 20:00 to 23:00; nowhere 22:00 |
| RW2-4d | B: Planning > Settings, "Raids last (hours)" 2, **Save** | it shows 3 again (a raid is at least 3 hours) |
| RW2-5 | BugSack during all of the above | no new Lua error |

Result: all passed (admin, 2026-12-15: "tests passed", on the 0.11.0 build installed with install.ps1 -Copy,
after the one-line status and the 3-hour fix: RW2-4 to RW2-4d as written).

## Hub round U3 (Amazing Hub on GuildOS 1.40.0, branch repin-140, 2026-11-24) — run when ready

Needs: the branch checked out, `.\tools\install.ps1` run once more (it links the new folder `AmazingHubDev`), a
`/reload`. Back up `WTF\Account\<ACCOUNT>\SavedVariables\AmazingHub.lua` first (copy it somewhere): the hub's
saved data moves to a new key (H8) and the old hub cannot read it back. Paste what differs.

**With the developer addon** (your own install; the character screen's AddOns list shows "Amazing Hub (developer
features)" ticked):

| # | Do | Expect |
|---|---|---|
| H1 | log in, `/amazing` | the window opens, no Lua error (BugSack); the About text says "Amazing Forever Guild Pack" |
works
| H2 | Settings → each sub-tab (Profile, Interface, Chat, Modules, Rules, Data) | every heading has + or −; the first section of a page is open, the others closed; a click opens or closes it |
works
| H3 | Settings → Chat → "Chat messages"; Interface → "World map"; Profile → "Collector (officers)" | our three sections at the end of those pages, switches work as in 0.6 |
works
| H4 | Settings → Chat → Guild chat | under "Short tag": "What others see in the brackets for my lines" with a Save button, and "Show no tag at all" |
text gets shortenend to "brackets for my li..." also "Floy. Empty: the us...", i understands [M] on main, [Main] on an alt says main or the mains name? if it says the main put in the brackets "your maincharacters name" , also who does it work now with saving alts?
| H5 | Settings → Interface → UI scale | five buttons 80%–120%, the current one gold; a click rescales at once |
works, do a bigger range like 60 70 ... 130 140%
| H6 | Groups tab → create a group | "Also post in guild chat" and "Invite whoever asks" are there, both **unticked** |
i did it, i coulkd do both once, looking for group and looking for members, once i was able to post it through the ui in guildchat, bute the other times nothing happend, after /reload looking for group works, but looking for members i cant get to work, trtied different actions, group configs, post to guild on and off , its get posted on the active tab but not published in guildchat
| H7 | Leadership tab | sub-tabs "Bulk actions", "Without AmazingHub", "Chat alerts", "Alert rules" are there |
tested bulk actions, can set filter and all, i see preview but when i actuall click next nothing happens, like actual command doesnt get written in chat maybe same issue as h6, reminder whisper to get the addon also didnt work
| H8 | Bank tab (officer, at the bank) | the Cleanup sub-tab and the Cleanup button in the bank bar |
seems work, i was able to post a request
| H9 | a member's detail → Warn | the "Only record it, without a whisper" box is there |
also whisper didnt go out
| H10 | Ranks sub-tab | arrows only on members below your rank |
yes
tested professions tab, orders get posted but whispers again dont go out
| H11 | Loot window → Accounts (DKP standings) i see the tabs but couldnt test it, Professions → Recipes and Crafters | clicking a heading sorts, again flips, with an arrow | yeah sorting works, but if u do a sort by lvl exampl it should mix the offline and online players, not list first all onlines by level and then all offlines by level
| H12 | Wishlist window | "Import from Discord" in the title bar | couldnt test it but was there
| H13 | the data you had before 21/11 and since (Raids, wishlists, notes) | both are there; in the SavedVariables file the old key `"<guild>-"` still exists and `_packRealmMerged` names it |

**Without the developer addon** (untick "Amazing Hub (developer features)" in the AddOns list, log in; this is
what CurseForge players get):

| # | Do | Expect |
|---|---|---|
| H14 | Groups tab → create a group | neither "Also post in guild chat" nor "Invite whoever asks"; nothing is said in /g | ah answers it from before
| H15 | Leadership tab | no "Bulk actions", "Without AmazingHub", "Chat alerts", "Alert rules"; `/amazing bulk` says "Not available" | answered later
| H16 | Bank tab | no Cleanup sub-tab, no Cleanup button at the bank | works
| H17 | Warn a member | no "Only record it" box; the text label says it is kept with the warning; the member gets **no** whisper |
| H18 | a second player with the old 0.6 pack online at the same time | no Lua errors on either side; roster and professions sync both ways |

ah okay that answer some things in regards to issues i emntioned

Tick the developer addon again afterwards.

Result (2026-11-24): H1–H3, H5, H7 (list and preview), H8, H10–H12 work; H13–H18 not run yet. Fixed after the round:
- **No whisper ever went out** (H7 reminder, H9 warn, profession orders): our guild-members-only check did not
  know Forever's whisper form "First-Surname". It now compares names without case, spaces and hyphens against
  the roster (`Compat.InOurGuild`, test `test_whispers_reach_guild_members_by_their_whisper_name_only`).
- **H7 Next did nothing visible**: on Forever the game refuses /gpromote from an addon, so the hub prints the line
  to type, and our quiet-chat setting hid it (the secure Next button was not a counted click). Every mouse click
  now counts (`GLOBAL_MOUSE_DOWN`, PackTweaks).
- **H6 only the first post reached /g**: upstream's limit of one hub line in guild chat per 5 minutes (LFG and
  group share it), kept on purpose. The repeat every 10 minutes is dropped by Forever (needs a click); the button
  "Post in chat" on your own group shows the minutes left ("in 3m").
- H4: the field is "My own tag" with the explanation as a note under it; the short tag reads "[M] on a main,
  the main's name on an alt". H5: nine buttons 60 %–140 %. H11: the roster mixes online and offline members
  except when sorted by Last seen.

### Hub round U3b (after the fixes; `/reload` is enough, the folders are linked)

| # | Do | Expect |
|---|---|---|
| H19 | warn a guild member who is online, without "Only record it" | they get the whisper | works
| H20 | Leadership → Without AmazingHub → remind one member | they get the whisper | works
| H21 | Professions → an order to an online crafter | they get the whisper | no whisper got send
| H22 | Bulk actions → set up a promote → Next | chat says "Type /gpromote … in chat"; typing it works; Next shows the one after | yeah but thats useless, i also know the command for kicking, it just says what i need to type, how come it can whisper but not automatically type this?
| H23 | Settings → Chat → Guild chat | "My own tag" with Save, the note under it is whole; Interface → UI scale 60 %–140 % | yeah works, but instead of lines write textlines otherwise its confusing what is ment
| H24 | Members list, sort by Level, then by Last seen | Level mixes online and offline; Last seen puts online first | yes works perfect
| H25 | H13–H18 above | as written |

Result (2026-11-25): H19, H20, H23, H24 work. H13, H17, H18 still open. Fixed after the round:
- H21: an order reaches the crafter through the hub (guild addon message), never by whisper (my expectation in
  H21 was wrong). But the Whisper buttons (Orders, the craft finder, Recipes "Can you craft …?") opened
  `/w First Surname`, which whispers "First" with "Surname" as the text. They now use the whisper form
  "First-Surname" (`AmazingHub:OpenWhisper`).
- H22: works as the game allows. Promote, demote and remove are protected actions: WoW lets only Blizzard's own
  code run them, and blocks an addon even from a click (Forever 1.60.1, measured 2026-11-04 for guild invites:
  the call, a secure macro button and a line left in the chat box were all refused). A whisper is not
  protected, so the hub may send it. Nothing to fix.
- H23: the tag texts say "guild chat messages" instead of "lines".

### Hub round U3c (`/reload`)

| # | Do | Expect |
|---|---|---|
| H26 | Professions → Orders → Whisper on an order of a member with a surname; Recipes → "Can you craft"; the craft finder's whisper | the chat box opens on `/w First-Surname …`; Enter sends it to the right person |
| H27 | Settings → Chat → Guild chat | the note and "No tag at all in front of my guild chat messages" read clearly |
| H28 | H13, H17, H18 | as written |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one). H18's old 0.6 pack is long gone; the two-version check of today is RX.

## 0.9.0 before distributing (2026-12-04)

| # | Do | Expect |
|---|---|---|
| P9-1 | an account that never saw the tour: open the hub | after a moment the Now page, a pulsing gold frame around the window, a small box in its middle: "Amazing Hub", 1 / 14, **no close button**; **Next** is grey for about a second and a half |
| P9-1a | Next, Next | the gold frame goes around the widgets, then around the "Adjust widgets" card; the rest of the window is dimmed; the box jumps each time (right of the window, then under the card) |
| P9-1b | Next: "Search" | the search box is framed, green line "Type two letters.", no Next; type two letters: the step moves on by itself, the result list is framed; Next empties the box |
| P9-1c | Next | "Classic Guild UI": the footer link is framed, the box above it |
| P9-1d | "Click the Crafts tab." | the Crafts tab is framed and nothing happens until you click it; then Crafts is framed. The same for **Settings** and **Raids** |
| P9-1e | after the Raids tab | "This week" is shown and framed; Next; "Click My sign-up." frames that button; click it: "Sign up!" with **Done** (on a character below level 58: "Opens at level 58. ...") |
| P9-1f | **Done** | the tour is gone, you are on Raids > Organisation > My sign-up; it does not come back; `/amazing tour` shows it again, now **with** a close button |
| P9-1g | on any step: close the hub (ESC), open it again; enter combat | the box and the frame disappear with the hub and in combat; back on the same step afterwards; nothing is marked as seen |
| P9-1h | on a "Click the ... tab." step: wait 20 seconds; or make the window so narrow that the tab moves into the » menu | a Next appears that opens the tab itself |
| P9-1i | on a step that shows a tab: click another tab | within a second you are back on the step's tab |
| P9-1j | `/amazing tour skip` | the tour ends and counts as seen (for officers who help somebody) |
| P9-1k | look at the gold frame and the dimming in both styles (Classic, Modern), at UI scale 0.8 and 1.2, with the window at the right screen edge | the frame sits on the feature, the dimming covers the window and nothing else, the box stays on the screen |
| P9-2 | Roster | no left panel; Rank and Class columns (an account that chose its own columns keeps them) |
| P9-3 | someone with roles set (or a raid sign-up) writes in guild chat | no icons at first (off by default); Settings > Chat > "Role icons" on: icons in front of the line; off again removes them |
| P9-4 | search "bank guild", "officer", "priest", "raid sign", a word from a setting you never opened | Guild bank; members of that rank / class; the place "Raid sign-up"; the setting (click: Settings opens on its page) |
| P9-5 | Crafts: an enchant, **Ask them** on a crafter | the chat box opens: "/w <name> Can you craft <enchant>?" |
| P9-6 | send a craft order, the crafter accepts | the order says "Materials: <you / name> brings them" or "Materials: the crafter's own"; the crafter has **Done** and Whisper; no trade bar on the trade window, no mail bar |
| P9-7 | `/amazing compat` with EllesmereUI's guild skin on | a gold "What to do:" block above the report; in the report a line "WHAT TO DO: type /eui, open …" |
| P9-8 | save a raid sign-up, `/amazing reset`, log in again | the sign-up is still there |
| P9-9 | a collector `/reload`s; after the bot's next round | the archive holds the sign-ups (admin: `sqlite3` on the server, `SELECT member, at FROM raid_signups`) |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one). P9-9 (the archive on the server) is not an addon check and stays open (docs/dev/OPEN.md section 3).

## 0.9.2 fixes (2026-12-05)

Install the new pack (or `tools\install.ps1`), `/reload`.

| # | Do | Expected |
|---|---|---|
| P10-1 | Crafts: open an enchant, click **Ask them** next to a crafter who is a guild member | A small hub box "Whisper to <name>" with "Can you craft [enchant]?" in it; the game's chat box does **not** open |
| P10-2 | Press Enter in that box | The whisper appears in chat as sent by you; the box closes |
| P10-3 | Right after P10-2, type `/ginvite <a name not in the guild>` in the normal chat box (an officer who may invite) | The invite goes out; **no** "blocked" message, no offer to disable an addon |
| P10-4 | Roster: right-click a member, Whisper (and the Whisper on a craft order) | The same hub box; Escape closes it without sending |
| P10-5 | Raids > Organisation > My sign-up, "I would like to raid with": type two letters of a member's name | A list of matching members (class colour, level, offline marked) under the box |
| P10-6 | Click a name in that list | The name is in the box; beside it the member in class colour with level; Save works |
| P10-7 | Type a name that is not in the guild | Beside the box, in orange: "Not a guild member: pick a name from the list." |
| P10-8 | `/amazing tour`, go through all steps | Every box shows its whole text (Crafts "... Order from them.", Settings "... The search finds settings too." in full, nothing cut off with "..."); no × on the box, also on this replay. A player who finished the 0.9.1 tour gets it again once after updating |
| P10-9 | Settings > Profile > Getting started | The button says "Start the guided tour" and starts it; the old welcome window does not open |
| P10-10 | Type `tutorial` (and `welcome`) in the hub's search | A line "Guided tour (welcome tutorial)"; clicking it starts the tour |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one).

## Hub V1: display faults fixed and colours for the sign-up's answers (2026-12-15)

Set-up: `.\tools\install.ps1 -Copy`, restart the game, `/console scriptErrors 1` or BugSack. VC1 proves the new build.

**Classic look** (Settings > Interface > style Classic)

| # | Do | Expect |
|---|---|---|
| VC1 | `/amazing` > Raids > Organisation > My sign-up, click a day four times | the line at the button's foot goes green (Want), yellow (Can), orange (Backup only), red (No); soft at both ends, no plain yellow bar |
| VC2 | the same page, "Single dates": click a later date four times | the same four colours with W, C, B, N; the fifth state (like the weekday) has no line |
| VC3 | drag the window narrow (until just before the tabs fold away) | Saturday, all seven date columns, the three raids and "I can lead a raid" stay inside; day buttons may say "Backup" |
| VC4 | Loot > Rules: drag the window wider and narrower | the page follows while you drag; the brown bars end before the scroll bar |
| VC5 | look at the scroll bar's arrows on Loot > Rules, Raids > Raid Tools, Raids > Audit, Leadership | both arrows whole, nothing cut on the right |
| VC6 | brown bars on Loot > Rules, Raids > My sign-up, Groups | angled corners on both sides, the first bar whole at its top, the text under it not touched |
| VC7 | Roster: the number boxes at the top; also Groups and Bank | a clear thin line all around each box |
| VC8 | search fields and number fields, the window's four corners | no black corners |
| VC9 | the minus button folds the window, plus unfolds it | folded: a plain dark bar, readable; unfolded: as before, no black corners |
| VC10 | Settings > Interface > UI scale, click another size | the chosen size is dark with the gold line, the others are not |

**Modern look** (Settings > Interface > Modern)

| # | Do | Expect |
|---|---|---|
| VM1 | choose the other style | the question "Reload the interface now ..." stands in its own lighter box with a border |
| VM2 | press Reload, open the window at once | footer links side by side; Settings sub-tabs not touching, also after leaving the game and logging in again |
| VM3 | Raids > My sign-up | the same four colours; the lines above "Raids I want" and "My week" do not touch the tick box or the drop-down |
| VM4 | open a few other popups (a member, a raid in the calendar > edit, Loot > import) | each lighter than the window behind it |

| # | Do | Expect |
|---|---|---|
| VX1 | Guild > Calendar, an event of the game's own: Going, Tentative, Absent (also on the Now tab's next raid) | your answer has a green, yellow or red line |
| VX2 | save the sign-up, `/reload`, open it again | the days are as saved |
| VX3 | BugSack | no new Lua error |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one).

## Hub round ND: the December notes (2026-12-15)

Set-up: `.\tools\install.ps1 -Copy`, restart the game, `/console scriptErrors 1` or BugSack. "Officer" = rank 0 to 3.
ND-8 to ND-13 need a raid group; ND-12 needs a second player.

| # | Do | Expect |
|---|---|---|
| ND-1 | Play a few minutes (somebody crafts, joins or loots something), log out to the character screen, log in again at once | the window "since your last login" does not open, or shows only what happened while you were out; nothing from before your logout |
| ND-2 | Look at guild chat after the first login with this version | every alt's line has the short tag of its main again, yours too, also if you had switched it off before |
| ND-3 | Settings > Chat > My own tag: type a few letters of your main's name in their order (a main called Floyd Mainchar could take `Flom`), Save | it is taken; your next guild line shows it to others with this version |
| ND-4 | Type letters that are not in that order (for Floyd Mainchar `molF`), Save | a sentence says why it is not taken; the old tag stays |
| ND-5 | Switch your tag off, `/reload` | it stays off (the reset happens only once) |
| ND-6 | Raids > Organisation > My sign-up: fill one, two, then all three boxes of "I would like to raid with", Save, `/reload` | all three are as saved; a name twice is kept once; an empty box in the middle closes up |
| ND-7 | The same page, the hours: open "from" | the list starts at 10:00 and ends at 09:00; choosing 02:00 shows the line "02:00 is after midnight: for Friday that is the night from Friday to Saturday." |
| ND-8 | Officer: Raids > Organisation > Raid night with a published raid | two buttons, Raid and Loot. Raid: when, lead, who tanks, heals and deals damage, who is missing |
| ND-9 | Officer: press Loot there | your master looter line, five buttons (Loot table, Points, Loot rules, Loot history, All drops), the points of your group, what dropped tonight |
| ND-10 | Press each of the five buttons | each opens its place; no Lua error |
| ND-11 | In a raid: loot a boss, then Loot > History > All drops | every green, blue and epic item is there once, with the boss and the time; no grey or white one |
| ND-12 | In the same raid: another player gets an item while you stand near, then far away | All drops names the player who got it; write down whether it worked near and far, and whether the surname is there |
| ND-13 | Choose a raid night in the drop-down there | only that night's items |
| ND-14 | Officer, with DBM or BigWigs running: Leadership > Addons and look | your own line names the addon and its version; members on older packs say "not known"; the line "Look: ... Classic, ... Modern" counts each player once |
| ND-15 | Switch DBM and BigWigs off, `/reload`, the same page; then Raid night | your line says "no raid addon"; in a raid you are seated in, your name stands after "No raid addon" |
| ND-16 | Settings > Interface > Modern, Reload. Then Settings > Interface > Your colours: click Base colour, move the wheel, press Okay; the same with Accent colour; press Reload | the small preview changes while you move; after the reload the whole window has the colours and all text is readable. "Back to the original colours" and Reload: as before. Cancel in the wheel: nothing changes |
| ND-17 | Officer of rank 2 or 3: Guild > Calendar | the button "New Event" is there; an event made with it shows for another member too. If the button is missing: Settings > Guild rules > "Who is an officer in Amazing Hub", write down which ranks are ticked; an officer who still sees the ticks ticks the rank there once and the whole guild gets it |
| ND-18 | Officer: publish a week, then change one raid's start hour and publish again | a player in that raid gets the Raid News card with the new time |
| ND-19 | A signed-up player without a seat, after the week is published | the card says once that the week is published and they have no seat |
| ND-20 | BugSack / `/amazing debug` | no new Lua error |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one). Not written down, still open in docs/dev/OPEN.md section 12: ND-12 (near and far, the surname) and ND-14 (the raid addons' folder names).

## Hub round RX: 0.13.0 beside 0.11.0, before the release (2026-12-15)

Two characters in the guild, online at the same time: **A** on the new build (close the game, `.\tools\install.ps1 -Copy`,
start it) and **B** on 0.11.0 from CurseForge (a second PC, or a member who has not updated). At least one is an officer.
Stop at the first check that differs and do not release.

| # | Do | Expect |
|---|---|---|
| RX1 | A: `/amazing compat`, read the first line | "Amazing Hub 0.13.0, GuildLedger 0.13.0, client 1.60.1..." |
| RX2 | Both: `/amazing`, Roster | each sees the other online, with the right class and level |
| RX3 | B: Raids > Organisation > My sign-up, change a night, Save; the officer looks in Planning. Then A changes a night and adds a second name to raid with | both changes show within a minute; B's hub shows no error |
| RX4 | The officer: Loot > Points: Award 1 point to the other character (Reason "Other (type it)", text: test), then Charge 1 | the other character sees +1 within a minute, then the old balance |
| RX5 | A (officer): Leadership > Addons and look | B's line says "not known (pack 0.11.0)" |
| RX7 | A (officer): Loot > Points > Account settings: change "Off spec pays", save; then set it back | B's points are all as before; B's Loot > Rules shows the number; no error on B |
| RX8 | only if B is an officer: B changes "Off spec pays", saves | A's points are all as before. A may keep the old number (known: the officer must update); set it back on A |
| RX9 | A (officer): Raids > Organisation > Planning, **Edit** beside B, change a day, Save | A sees the change; B's own My sign-up still shows the old one (known) and no error |
| RX6 | Last, both: `/amazing errors` | no new error; the known "result 9" and "tried UNKNOWN()" lines (OPEN.md section 2) do not count |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one). Needs a 0.11.0 client beside 0.13.0; covered only by the admin's general answer, not reported as its own run.

## Now page as widgets, and three small changes (next pack, 2026-11-26) — run when ready

Install the build first: close the CurseForge app, then in PowerShell in the repo folder
`.\tools\install.ps1 -Copy` (it copies the addon folders into AddOns and replaces what is there), then `/reload`.

| # | Do | Expect |
|---|---|---|
| W1 | `/amazing`, tab Now | no column at the left any more: one grid of boxes, three in a row. By default: Next raid, Needs me, Activity, Next event, Your readiness (or the raids countdown), Guild pulse, Craft orders, Guild bank, Your loot, Guild chat | yes
| W2 | the Next raid widget | name, date and "N going", the big countdown ticking every second; the ">" in its corner opens the calendar |yes
| W3 | Needs me and Activity | the same lines as before; a click on a line opens its screen |yes
| W4 | Craft orders | "N waiting for you" (gold) or "Nothing waits for you"; under it orders for you ("from <name>") and your own ("to <name>") with their state; a click opens Crafts |yes
| W5 | Guild bank | the gold, "N of M slots used", requests waiting if any, "Read … ago by …"; never read: "Not read yet: open the guild bank in game once." |yes
| W6 | Settings → Interface → Now page | "Widgets in a row" 1 to 4, "Widget height" Small / Medium / Large, one switch per widget | set the indexes for search for the widgets, so if some searches for widgets it also leads to the settings, also make a widget that says adjust widgets on now page and if u click it takes u to the settings page, also add in the settings a feature so the order which the widgets are displayed can be change, 
| W7 | set 2 in a row, Large, switch Guild chat off; go back to Now | changed at once, no /reload; after /reload still so | works
| W8 | make the window narrow | fewer widgets in a row, never squeezed; the page scrolls | works
| W9 | an officer posts a bulletin notice | a Bulletin widget appears while the notice runs, and goes when it ends | works
| W10 | Roster: the search field | says "Search members" | works
| W11 | bottom bar of the hub | no "the guild website"; "Classic Guild UI" opens the game's guild window |works
| W12 | BugSack after all of this | no errors |

Result (2026-11-26): W1 to W11 work. Asked for at W6 and built, to check in round W-b below: the search finds
the widget settings, a widget that leads to them, and the order of the widgets can be changed. W12 not answered.

### Round W-b (`.\tools\install.ps1 -Copy`, `/reload`)

| # | Do | Expect |
|---|---|---|
| W13 | type `widget` in the title bar's search, before ever opening Settings | under SETTINGS: "Widgets on the Now page: which, order, size"; a click opens Settings → Interface with "Now page widgets" unfolded |
| W14 | Now page, last widget "ADJUST WIDGETS" | a line of text and a button "Adjust widgets"; the button and the ">" open the same settings |
| W15 | Settings → Interface → Now page widgets | a numbered list of the widgets in their order, each with a tick, "Up" and "Down"; the first has no Up, the last no Down |
| W16 | press Down on "1. Next raid", go to Now | Next raid is second; after `/reload` still |
| W17 | "Back to the usual order" | the list and the page are in the first order again |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one).

## Other addons K3 and K4: guards, black box, self-repair, error reports (2026-11-30) — with the lab round

Install as usual (`.\tools\install.ps1 -Copy`, `/reload`). Turn on the developer addon for K-2 and K-3.

| # | Do | Expect |
|---|---|---|
| K-1 | `/amazing compat` (or Settings > Data > Other addons > Report for Discord) | a window with a copy box: versions, the loaded addons with versions, "Stepped back: nothing", errors recorded | yes
| K-2 | `/amazing compat test chattag` three times within a minute (developer addon), then open the hub | no chat line at the moment it happens; the footer says "1 off"; one line on opening the hub; `/amazing compat` says "Tag in front of guild chat lines ... failed 3 times"; guild chat lines have no tag | yes
| K-3 | Settings > Data > Other addons > Try every feature again | the tag is back; the footer has no "off" |yes
| K-4 | with EllesmereUI (its Blizzard skins) or ClassicUI Forever loaded: press the guild key | Blizzard's (or their) guild window opens and stays; no error; `/amazing compat` names the reason; the hub opens by `/amazing`, its key binding, the minimap button and the addon compartment (the list under the minimap's addon button) | it works Amazing Hub 0.7.0, GuildLedger 0.7.0, client 1.60.1.71139, enUS
Addons loaded (31, set 05e9abdb): !BugGrabber v12.1.1, AmazingHub 0.7.0, AmazingHubDev 1, AtlasBIStooltips 1.0.1, AtlasLootClassic Forever 1.60.1, AtlasLootClassic_Data Forever 1.60.1, AtlasLootClassic_DungeonsAndRaids Forever 1.60.1, BugSack v12.1.9, CraftersJournal 0.73.0, Details #Details.20261124.15450.172, DungeonNav 1.9.1, EllesmereUI 9.9.6, EllesmereUIActionBars 9.9.6, EllesmereUIAuraBuffReminders 9.9.6, EllesmereUIBags 9.9.6, EllesmereUIBlizzardSkin 9.9.6, EllesmereUIChat 9.9.6, EllesmereUICooldownManager 9.9.6, EllesmereUIDamageMeters 9.9.6, EllesmereUIDataBars 9.9.6, EllesmereUIForeverEssentials 9.9.6, EllesmereUIMinimap 9.9.6, EllesmereUINameplates 9.9.6, EllesmereUIQoL 9.9.6, EllesmereUIQuestTracker 9.9.6, EllesmereUIQuickdraw 9.9.6, EllesmereUIRaidFrames 9.9.6, EllesmereUIResourceBars 9.9.6, EllesmereUIUnitFrames 9.9.6, ForeverDungeonJournal 2.1.9, GuildLedger 0.7.0
Stepped back: Guild key opens Amazing Hub (now: off), because EllesmereUI restyles Blizzard's guild window: it is left alone instead of being swapped
Errors recorded: 1 kinds
[ffba9e30] chattag ×3, 0.7.0, last 2026-11-30 23:10
  compat test: a made-up error in chattag
    [Interface/AddOns/AmazingHub/UI/CompatGuard.lua]:289: in function 'Command'
    [Interface/AddOns/AmazingHub/Core/Commands.lua]:403: in function <Interface/AddOns/AmazingHub/Core/Commands.lua:213>
    [tail call]: ?
    [Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua]:271: in function 'ParseText'
GuildLedger: 0 error(s) this session; heard from members: 0
| K-5 | with a panel addon that shows LibDataBroker launchers (e.g. an info bar) | an "Amazing Hub" entry that opens the hub | what do you mean with that?
| K-6 | as a member with an error (K-2 on a second account), wait 5 minutes; on the collector `/gl status` | "Addon error reports: ... heard 1 from members, kept 1 for the Discord report"; after the companion's upload the next daily `#gl-ops` report lists the signature with "1 member" | ill test that later with others
| K-7 | with `/amazing debug` on, K-2 again | BugSack (or the game's error window) shows the error as well | 5x LUA_WARNING: AtlasLootClassic_Data/AtlasLootClassic_Data_Forever.toc:35 Error loading AtlasLootClassic_Data/source-tbc.lua
from bugsack

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one). K-6's Discord half (the daily `#gl-ops` report) needs monitoring, which is off: open (docs/dev/OPEN.md section 3).

## Raid organisation, phase O2: the raid sign-up (2026-12-01) — after installing the new pack

Two accounts: A (a member, level 58 or higher) and B (an officer). A third character below level 58 for check O2-6.
Install: `powershell -ExecutionPolicy Bypass -File .\tools\install.ps1`, then `/reload` on every account.

| # | Do | Expect |
|---|---|---|
| O2-1 | A: open the hub (`/amazing`) | the **Raids** tab is there without ticking anything; it opens on **Organisation**; the sub-tabs are Organisation, Sessions, Audit, Raid Tools; no Raiders, no Cores, no "Core Sign-up" button |yes
| O2-2 | A: Raids > Organisation | "My raid sign-up", "For <your character>. Each of your characters has its own sign-up." The week buttons start with **Wed**; the single dates show the next six weeks from this Wednesday, past days greyed |yes
| O2-3 | A: click **Tank** only, tick a raid, **Save** | "Tanks and healers name a second role too." and nothing saved |yes
| O2-4 | A: Tank, then Damage ("1 · Tank", "2 · Damage"); tick Barrow Deeps; nights 2; click Wed to Want, Sat to Can; click one date two weeks ahead (it shows "W"); type a guild member's name in "I would like to raid with" in lower case; **Save** | "Saved. Not received by an officer yet …" (or "Received by …" if B is online); the name field shows the name as the roster writes it. With fewer than three good nights the gold hint about three nights shows |yes
| O2-5 | B online (officer). Wait up to five minutes, A keeps the tab open | A's status line changes to "Saved. Received by <B's name>, HH:MM server time." |
| O2-6 | a character below 58: Raids > Organisation | only "Sign-up opens at level 58. You are level N." |
| O2-7 | A: `/reload`, open the tab again | everything as saved; the status line unchanged |
| O2-8 | A: **Withdraw** | "Withdrawn. Officers will not plan you until you save again." |
| O2-9 | A on another character of the same account | "Not signed up yet." (each character has its own) |
| O2-10 | A: Settings → Modules: untick Raids, `/reload` | the Raids tab is gone and stays gone after another `/reload` |
| O2-11 | BugSack / `/amazing debug` during all of the above | no Lua errors |
| O2-12 | an officer types `/amazing selftest` once | the line `raidtracker.weekly_reset` passes (the hub's reset day matches this client; ORG_AUDIT item 8) |

What B cannot see yet: the list of sign-ups (Planning comes in O3). Whether B received it shows on A's status line.

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one).

## Raid organisation, phase O1: the solver's speed in the game (2026-12-03) — developer addon only

The solver has no screen yet (Planning comes in O3/O4). This check needs the AmazingHubDev addon (installed by
`tools/install.ps1`, never in the CurseForge pack).

| # | Do | Expect |
|---|---|---|
| O1-1 | `/reload`, then `/amzorg` | "solving a made-up guild of 60 with 30 tries, one per frame ...", then one line: "60 raiders, 31 solves over 31 frames: N ms a solve, longest frame M ms (under 50 ms). R raids, S seats, value V." | longest fram 12.1ms
| O1-2 | `/amzorg 150` | the same for 150 raiders; the longest frame still "under 50 ms" | 112.6 but why do you think its too slow, i guess its fine no?
| O1-3 | while O1-2 runs, move the character and the camera | the game does not stutter noticeably |

Write N, M (both runs) into the result line.

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one). The numbers N and M of the runs after the fix were not written down (the first run: longest frame 12.1 ms at 60, 112.6 ms at 150).

## Raid organisation, phase O3: Planning, first half (2026-12-03)

Accounts: B and D are officers, A a member with a sign-up (O2). Install the pack again and `/reload` everywhere.
Also repeat O1-2 (`/amzorg 150`): the longest frame should now be well under 50 ms (a solve is split over frames).

| # | Do | Expect |
|---|---|---|
| O3-1 | A (member): Raids > Organisation | the buttons "My sign-up" only; no "Planning" |
| O3-2 | B (officer): Raids > Organisation > **Planning** | "Next week, from Wed DD.MM" selected, "This week, from …" beside it; "The pool" with five lines and one gold line naming the bottleneck (for example "1 approved lead: enough for one raid.") |
| O3-3 | B: compare "Nights against roles" with A's sign-up | A counts on their want and can nights, in each role they named; a backup-only night counts under Backup only |
| O3-4 | B: the list "Sign-ups" | A's row: name, class, roles in order, raids, nights, the week as letters (W, C, B, N), status "offers to lead" if A ticked it; the filter narrows by name |
| O3-5 | B: **Approve lead** on A's row | the button turns to "Remove lead", the pool counts one approved lead; D (other officer, online) sees the same after opening Planning |
| O3-6 | B: Settings, change "Tries per proposal" to 20, **Save settings** | "Saved and sent to the guild."; "Settings version 1, by B"; D sees 20 after reopening Planning |
| O3-7 | B: set "10: tanks at least" to 3, Save | "Not saved: check "tanks 10"." and nothing changes |
| O3-8 | D logs out, B changes a setting, D logs in and waits up to 3 minutes, opens Planning | D shows B's new value (caught up through the digest and want) |
| O3-9 | BugSack during all of the above | no Lua errors |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one).

## Raid organisation, phase O4: Propose, Publish, answers (2026-12-03) — needed by Monday 2026-12-07

Accounts: B (officer), A and C (members with sign-ups for the 10 on the same night). For a real proposal the pool
needs an approved lead, a tank and a healer free that night (approve a lead in Planning first). Install the pack
again and `/reload` everywhere.

| # | Do | Expect |
|---|---|---|
| O4-1 | B: Raids > Organisation | four buttons: My sign-up, This week, Planning, Draft. A and C see My sign-up and This week |
| O4-2 | B: **Draft**, "Next week" selected, **Fresh**, **Propose** | "Solving … n of 31" for a moment, then "Draft (only you see it): R raids, S seats, P rule problems." and one card per raid: name and group, night menu, "pin night", Drop, lead, one line per seat ("T  Name (W)"), open seats, "Add ...", problems in red; below "Without a raid" with each reason |
| O4-3 | B: click a seat line → **Take out** | the seat is gone, the raider appears under "Without a raid: taken out by an officer"; if that breaks a rule, a red line names it |
| O4-4 | B: **Add ...** → pick someone | they are seated; then click their line → **Pin here**: "[pinned]"; **Propose again (pins kept)**: they are still there |
| O4-5 | B: change a raid's night in its menu | the night changes, "pin night" is ticked; raiders not free that night are named in red |
| O4-6 | B: **Publish** → confirm | "Published. Members see it in This week and in the calendar."; Guild > Calendar shows "<raid> · group N" at 20:00 server time with a note listing lead, tanks, healers, damage and open seats |
| O4-7 | A (seated): This week | "Next week, from Wed …", the raid card with date, "20:00 to 22:00 server time", lead, "Your role: …", buttons I'll be there / Can't make it; the whole plan below |
| O4-8 | A: **I'll be there** | the button is marked; in the calendar event A's answer is "yes" |
| O4-9 | C (if not seated): This week | "Backup for <raid> on <day>." or "No Barrow Deeps for you this week: <reason>." |
| O4-10 | A: **Can't make it** | B (officer) sees under This week "Open in <raid> on <day>: 1 …" and "A can't make it", with **Put in ...** listing free raiders of that role; pick C |
| O4-11 | C after `/reload`: This week; Now page | C holds the seat; the Now page widget "My raids" shows it with "answer?" |
| O4-12 | a member with pack 0.8.0 (if there is one) | sees the raid in Guild > Calendar with the note text; no errors |

Also: BugSack during all of the above (no Lua errors).

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one).

## Raid organisation, phase O5: the raid night (2026-12-04)

Needs a published week (O4) with you (officer) seated in a raid, and one or two seated members online.

| # | Do | Expect |
|---|---|---|
| O5-1 | Raids > Organisation > **Raid night** | each published raid of this and next week from yesterday on: name, date ("· tonight" on the day), lead, time; a button "Start raid" / "Invite (n)"; "Missing, online: …" and "Missing, offline: …"; **Close the night** |
| O5-2 | not in a group: click the button | the seated members who are online get an invite (one click per step: invite, "Convert to raid", "Invite the rest", "Arrange groups"); chat says "Invited n, already here m." |
| O5-3 | a member who is in your group but neither leader nor assistant: the same view | (only officers see the view; for an officer who is not leader or assistant) the button says "Only the group's leader or an assistant can invite." and nothing happens |
| O5-4 | after the members joined | "Everyone seated is in your group." |
| O5-5 | **Close the night** | "Closed <raid>: who was in your group counts as came."; Planning's list shows per raider "seated 1, came 1, yes …"; a second officer sees the same after reopening |
| O5-6 | Planning > Settings: tick "A second night for an unfinished 10", Save; Raid night: **Add a second night ...** | nights listed best first ("Thu: 8 of 10 free"); picking one publishes "<raid> · group 1, second night" with its own calendar event |
| O5-7 | BugSack | no Lua errors |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one).

## Raid evening: loot round and organisation round (L6 and O6, 2026-12-08)

One list for the first raid, in the order of the evening; the steps are in docs/addon/RAID_GUIDE.md. It stands for
L1-7, L1-8, L3-6 to L3-9, L5-7, O4, O5, B0-6, B4-1, B5-6 and D1 to D5.

**Alone, before (about 10 minutes):**

| # | Do | Expect |
|---|---|---|
| RE-1 | Settings > Diagnostics > Test functions: the loot popup, the loot table, the roll window | each opens; the popup's buttons say "MS · 30" and "OS · 20"; no Lua error |
| RE-2 | Loot > Rules | your points, the rules in plain words, the shared-points line; at the bottom the officers' settings |
| RE-3 | Loot > Points > Account settings | per boss 10, per raid 20, start 30, cap 90, per item 30; both switches at the bottom ticked |
| RE-4 | Planning, the week from Wed 09.12 | the sign-ups in numbers; at least one approved lead; "Draft proposes and publishes the raids." |
| RE-5 | Draft, the same week: Propose, look, Publish | one card per raid, then "Published ..."; the raid is in Guild > Calendar on its night |

**With one other player in a party, if possible before Friday:**

| # | Do | Expect |
|---|---|---|
| RE-6 | set Master Looter in the party (you); kill something that drops an uncommon bind-on-equip item or better; or Alt + click a tradeable item in your bag | the loot table opens; Open Roll shows the other player the popup without them having set anything |
| RE-7 | the other player answers MS; End now; Award | the line above Award names the price; the points go down by 30; write down whether the item went over by itself or by trade |
| RE-8 | Undo last award | the 30 points are back; trade the item back |
| RE-8a | award another bind-on-equip item to a player with a surname, then open a trade with them | the item is in your side of the trade window by itself; both accept; "Trade complete" if hub messages are on. If it is not put in: put it in by hand, and note it |
| RE-8b | in a fight, point at your own buffs, at spells on the action bar and at the enemy | no Lua error |
| RE-8c | Loot > Points: Charge a test member until they have -1 (write down how much). Open Roll; they answer MS, then OS | MS: chat says "not in this roll (-1 points; needs 0)". OS: they are in the table. Cancel the roll and Award the points back |
| RE-8d | kill a dungeon or raid boss and loot something green or better; a second member with the new pack is online elsewhere | within about a minute the item is in that member's Loot > Items under the boss (only if nobody told it before) |
| RE-8e | Raids > Organisation > Planning: the list of sign-ups; then Propose with more sign-ups than seats | each row says "signed up dd.mm"; of those with the same role, the later sign-ups are without a seat (unless they sat out last week) |

**The raid:**

| # | When | Do | Expect |
|---|---|---|---|
| RE-9 | start | Raid night: Start raid, click by click | everybody seated is invited; the names are right, also those with a surname; write down where it stops |
| RE-10 | first boss | nothing | each raider +10 within a minute in Loot > Points; if not: Award Raid, and note it |
| RE-11 | first boss | `/amzdb` (developer addon) | the boss's name and number, and "from Creature-..." after looting |
| RE-12 | first item | Open Roll; two raiders answer MS, one OS | the MS raider with more points is on top |
| RE-13 | some item | two MS raiders with the same points | the higher roll is on top |
| RE-14 | some item | an OS winner | pays 20 |
| RE-15 | some item | nobody asks | To the guild bank, or Disenchant; nothing happens before your click |
| RE-16 | a raider at 85 or more | a boss dies | they stop at 90; the history says "cap reached" |
| RE-17 | a raider on a confirmed alt | earns and wins | the main's row moves |
| RE-18 | any | ask one plain member what they see | the popup, their points, no officer buttons |
| RE-19 | end | Close the night, then leave the instance | "counts as came"; a short while later each raider +20 "Raid attended", once |
| RE-20 | after | a collector `/reload`s; ~15 minutes later look in Discord | `/dkp` matches the game; `/loot` names the bosses; `/catalog status` shows sources; the loot channel (if set up) has each item once and one summary |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one). RE-20 (Discord) is not an addon check and stays open (docs/dev/OPEN.md section 3). Not written down: RE-7 (by itself or by trade), RE-9 (where the stepper stops).

## Raids OF: correct a sign-up, competitive or relaxed, the draft by hand (2026-12-16)

Two players with the new build: **A** (a member, level 58 or higher) and **B** (an officer). On both PCs close the game,
`.\tools\install.ps1 -Copy`, start it, `/console scriptErrors 1`. B does not press Publish in this round, except in OF-13.

| # | Do | Expect |
|---|---|---|
| OF-1 | A: `/amazing`, Raids > Organisation > My sign-up. Under "How I like to raid" tick **Competitive**, press **Save** | saved; after closing and opening the hub the box is still ticked |
| OF-2 | B: Raids > Organisation > Planning, scroll to the list of sign-ups | A's status begins with "competitive"; the numbers above count A under "Like it competitive" |
| OF-3 | B: press **Edit** beside A, change one day and one role, press Save | you are back at the list; A's status ends with "changed by <B>" |
| OF-4 | A: look at My sign-up within a minute | the changed day and role are there, and "Officer <B> changed your sign-up on 16.12. ..." |
| OF-5 | B: press **Remove** beside A, confirm | A is gone from the list of valid sign-ups; if A has a seat in a published plan, the note names that raid |
| OF-6 | A: look at My sign-up, then press **Save** | first "Officer <B> removed your sign-up ..."; after Save B sees A again, without "changed by" |
| OF-7 | A logs out. B: Edit A's sign-up, Save. A logs in and waits three minutes | A's My sign-up shows B's change |
| OF-8 | B: Draft, a week without a plan, **Propose** | under each raid with such players "Like to raid: N competitive, N relaxed"; a seat reads like "T  Ana +D (W)" when the player named two roles |
| OF-9 | B: click a seat, pick a name under **Replace with:** | that player has the seat, the old one is out; nothing else moved |
| OF-10 | B: click the seat of a player with two roles, pick **Play as ...** | the player stays in the raid, in the other role |
| OF-11 | B: open **+ tank**, **+ healer**, **+ damage** under a raid with free players | a player who named two of these roles is in both lists |
| OF-12 | B: in **Add a raid ...** pick "Second night of ...", a night in the list beside it, leave "with the same players" ticked, press **Add** | a new raid on that night with the players who can come; a line says how many cannot. Add somebody with "+ damage": who sits in group 1 is marked "already in group 1" |
| OF-13 | B: Add a raid again, "Another 10 (...)", a night, Add; fill one seat; press **Propose again**. Only if the plan is real: Publish | the added raids are still there with their players |
| OF-14 | a member on 0.11.0, if there is one: B edits their sign-up | B sees the change; the member's own window still shows the old sign-up (known) and no error |
| OF-15 | same as before: A presses I'll be there in This week; B opens Raid night | both work as before |
| OF-16 | both: `/amazing errors`, BugSack | nothing new |

Result: the admin tested the build on 2026-12-16 with the short round of five checks ("okay tested and it works"): OF-1 to OF-5, OF-9 and OF-12 in short form. The other rows were not reported one by one.

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one).

## Loot L1: one loot system for everyone (2026-12-04)

Install the pack again and `/reload`. The Loot window still shows the hub's editors and lists; they are hidden
in L2. What counts here is what the rule *does*.

| # | Do | Expect |
|---|---|---|
| L1-1 | any account that never touched the Loot switches: open the hub | the **Loot** tab is there; Settings > Modules: Loot Master is ticked (also on an install where it was off before, once) |
| L1-2 | Loot > Rule | the model in force is points with a fixed price (DKP), whatever was chosen before |
| L1-3 | Settings > Diagnostics > Test functions: the raider's popup | the answer buttons read "MS · 30" and "OS · 20"; the popup shows "Points: N." |
| L1-4 | Loot > Accounts (officer) | cost per item 30, cap 90, points per boss 10 (automatic), per raid 20, starting points 30; a reason "Standby" worth 10 |
| L1-5 | a member (not officer) loots a corpse as master looter, or Alt + clicks an item in the bag | no loot table opens, no roll starts |
| L1-6 | an officer does the same | the loot table opens / the roll starts as before |
| L1-7 | in a raid with a second officer: roll one item, two raiders answer main spec with different points | the one with more points wins; the winner pays 30 (off spec: 20) |
| L1-8 | a raider at -30 points answers main spec | "not in this roll"; at -29 they may ask |
| L1-9 | BugSack | no Lua errors |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one).

## Loot L2: what does not belong is hidden (2026-12-04)

| # | Do | Expect |
|---|---|---|
| L2-1 | open the Loot tab, as a member and as an officer | sub-tabs **Rules**, **Points**, **History**; no Lists |
| L2-2 | officer: Rules | no "RULE OF" selector, no model list, no answers editor; settings: roll duration, minimum attendance, loot threshold, disenchanter, bank character; no switches for auto-announce, wishlist auto-council, attendance tiebreaker, penalize received items; "How players will read it" stays |
| L2-3 | officer: Points | no CORE selector, no Apply Decay; Account settings: no Mode, weekly decay, decay rounding, cost to enter, back to whoever loses; points per boss / raid / on time / late / stayed / left early, starting points, cap, cost per item, reasons stay |
| L2-4 | type `/amazing wish`, `/amazing open wishlist` | one line: "Not part of this guild's loot rules."; nothing opens |
| L2-5 | hover an item that had wishlist entries; search an item in the hub's search box | no wishlist lines on the tooltip; the search result opens the guild bank when it holds the item, else nothing |
| L2-6 | Settings > Diagnostics > Test Loot Frame / Test Roll Popup | no ATT% column (no minimum set), no PRIO/WISH rows; the popup has no "Not on your lists" chip |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one).

## Loot L3: the loot screens (2026-12-08)

| # | Do | Expect |
|---|---|---|
| L3-1 | any member: Loot > Rules | "You have N points", then the rules in plain words (30 / 20 points, up to 90, more than -30); no settings |
| L3-2 | officer: Loot > Rules, scroll down | SETTINGS FOR OFFICERS and SPECIAL ITEMS; texts not cut off or overlapping |
| L3-3 | click into the item field, shift-click an item in the bag, Add: bank; then Remove | the item's name is listed, then gone |
| L3-4 | officer: Loot > Points > Account settings | new: Off spec pays 67, Members below zero 30, Outsiders below zero 0; "Pay the raid-end awards" ticked |
| L3-5 | change Off spec pays to 50, save; Loot > Rules; set it back to 67 | the page reads "Off spec: 15 points", then 20 again |
| L3-6 | raid, master looter (officer): open a roll, one raider answers, End now | the line above Award: "X pays 30 points: 80 now, 50 after." Award charges exactly that |
| L3-7 | roll nobody answers, End now | "Nobody asked ..."; button To the guild bank in place of Award; nothing is sent before a click |
| L3-8 | open a roll for an item on the special list | no roll; it goes to the named character |
| L3-9 | end of a raid night led by an officer | everybody in the raid got 20 "Raid attended", once |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one).

## Loot L5: points per player (0.9.4, 2026-12-08)

L5-1 to L5-5 alone as an officer with an alt in the guild; L5-6 to L5-8 with others.

| # | Do | Expect |
|---|---|---|
| L5-1 | log in once on the alt and once on the main with the pack; `/amazing myalts` on the main, Link | the alt is linked (nothing is offered if it is linked already) |
| L5-2 | Loot > Points | a button "Alts (N new)" |
| L5-3 | click it; Confirm beside your alt | "... uses the points of <main>"; the button's number goes down |
| L5-4 | Who: your alt, reason Other, 5 points, Award; then Charge 5 | both change the main's row; the history says "(<alt>)"; the alt has no row of its own |
| L5-5 | hover the main's row; Loot > Rules on the alt | "+1" and the alt's name; the main's points, "Shared with <main>" |
| L5-6 | another officer (0.9.4): Loot > Points | the same list and points, without doing anything |
| L5-7 | in a raid on the alt: a boss dies; win an item | the main's points +10, then minus the price; the loot table showed the main's balance |
| L5-8 | after a collector's `/reload`, bot deployed: `/dkp character:<alt>` | "<alt> shares the points of <main> ..." |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one). L5-8 (`/dkp` in Discord) is not an addon check and stays open (docs/dev/OPEN.md section 3).

## Loot PS: points between officers (2026-12-16)

Two **officers**, A and B, both with the new build (close the game, `.\tools\install.ps1 -Copy`, start it,
`/console scriptErrors 1`), and any guild member **C** whose points you may change by 1. Write down C's points on both PCs first.

| # | Do | Expect |
|---|---|---|
| PS-1 | A and B online. A: Loot > Points, Who: C, reason Other, 1 point, **Award** | B's list shows C with +1 within a minute |
| PS-2 | B logs out. A: Award C 1 point more. B logs in, waits three minutes, opens Loot > Points | B's list shows the same points for C as A's, without anybody pressing Sync |
| PS-3 | B logs out. A: Award C 1 point. B (A still online) logs in and at once opens Account settings, changes "Off spec pays", saves; wait three minutes | A's list still has C's new points; both PCs show the same points and B's new number |
| PS-4 | B: set the number back, save | A shows the old number again; no points changed |
| PS-5 | A: press **Sync** in Loot > Points | B's list stays the same (both had everything) |
| PS-6 | A: Charge C 3 points ("test") | C is back at the number written down, on both PCs |
| PS-7 | same as before: in a raid a boss dies, led by an officer | each raider +10 once, on both officers' PCs |
| PS-8 | an officer on 0.11.0, if there is one, opens Loot > Points | no error; their list takes over new awards. Do not let them change settings or press Sync: update them first |
| PS-9 | both: `/amazing errors`, BugSack | nothing new |

Result: the admin tested the build on 2026-12-16 with the short round of five checks ("okay tested and it works"): PS-2. The other rows were not reported one by one.

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one).

## Loot LR: the highest roll wins, everybody sees the rolls, calendar from Monday (2026-12-20)

In a raid with master loot: a **loot master** (officer) and at least two raiders **R1** and **R2**, all with the new
build (close the game, `.\tools\install.ps1 -Copy`, start it, `/console scriptErrors 1`). Best with a trash item of
green or better, or any boss item. Write down R1's and R2's points (Loot > Rules, "You have ... points").

| # | Do | Expect |
|---|---|---|
| LR-1 | Loot master: open the boss's loot, start a roll on one item | R1 and R2 each get the roll window; under the buttons a heading "EVERYBODY'S ANSWERS" with "No answers yet." |
| LR-2 | R1 clicks **MS** | R1's window stays open, its three buttons turn grey; R1's line appears in green, e.g. "1. R1, main spec, 57" |
| LR-3 | R2 clicks **MS** | within a second both windows show both lines, the higher roll on top; the window grows by a line |
| LR-4 | Wait until the clock reaches 0:00 | the windows stay open with the list and the clock at 0:00 |
| LR-5 | Read the raid chat's "[WINNER]" line | the winner is the one with the higher roll, even if the other one has more points |
| LR-5b | Loot master: give the item to the winner | R1's and R2's windows close by themselves |
| LR-6 | Another item: R1 clicks **OS**, R2 **MS** | R2's line is on top (main spec first) even if R1 rolled higher; R2 wins |
| LR-7 | A third item: nobody clicks anything | the window closes by itself at the end of the time, as before |
| LR-8 | After the award, R1: `/amazing`, **Loot > Items**, find the item (search box), click it | its card shows "WON BY" with the winner and the date, "(2 answered)" |
| LR-9 | Click that line | a window lists who answered what and their rolls, the winner marked "(won)" |
| LR-10 | A guild member with 20 to 29 points asks for **MS** | they are in the roll; the raid chat does **not** say "not in this roll (… needs 30)". If it still does, copy that line here |
| LR-11 | `/amazing`, **Guild > Calendar** | the first column is **Mon**, the last **Sun**; 1 December 2026 is in the Tuesday column |
| LR-12 | everybody: `/amazing errors`, BugSack | nothing new |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one).

## 0.9.3: guests (2026-12-08)

Alone, on a character that is not in the guild (P11-4 on one that is):

| # | Do | Expect |
|---|---|---|
| P11-1 | Log in without a guild, press **J** | the game's own window; no hub, wizard, tour or Lua error |
| P11-2 | `/amazing` | opens on Raids > Organisation; only the tabs Raids and Loot; no search field |
| P11-3 | Below level 58: My sign-up, Save. At 58 or higher: fill in, Save | below: "Sign-up opens at level 58". Above: "Saved. It reaches the guild while you are in a group with a member ..." |
| P11-4 | Log in on your guild character | hub, J, tabs, search and your sign-up exactly as before |

With a guest (level 58+, outside the guild, pack 0.9.3) and an officer (0.9.3):

| # | Do | Expect |
|---|---|---|
| P11-5 | Guest saves a sign-up, then joins the officer's party; wait a minute | guest's My sign-up: "Received by <officer>. Waiting ..." and the points |
| P11-6 | Officer: Raids > Organisation > Planning | the guest first in the list, "guest, waiting", button Accept guest |
| P11-7 | Officer presses Accept guest | officer: "guest"; guest within a minute: "Accepted: ..." |
| P11-8 | Guest leaves the party, changes the sign-up, Save; wait two minutes | officer's list shows the change (hidden whisper); no line in either chat |
| P11-9 | Officer: Draft, Propose, in a week with open seats | the guest sits in an open seat, marked [guest] |
| P11-10 | Officer publishes; guest opens This week | only the guest's own raid, no "The whole plan"; I'll be there reaches the officer |
| P11-11 | Same as P11-5 with a plain member (not an officer) in the party, an officer online elsewhere | received as well |
| P11-12 | Raid night with the guest: invite stepper, then a loot roll | the guest is invited; can roll, points count |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one).

## 0.9.4: the item and recipe database (2026-12-08)

`/amzdb` needs the developer addon AmazingHubDev; it prints to your own chat only.

| # | Do | Expect |
|---|---|---|
| B0-1 | `/amzdb` in a city | "place: ...", no Lua error |
| B0-2 | open a profession trainer, `/amzdb` | a number of trainer lines, three of them with a skill number (the spell may say "none") |
| B0-3 | the same at a trainer of a profession you do not have | paste what it prints |
| B0-4 | inside a dungeon, after a boss dies, `/amzdb` | "last boss fight": number, name, success 1, creatures |
| B0-5 | open that boss's loot, `/amzdb` | "last loot": the item and "from Creature-..."; paste it if SECRET or missing |
| B0-6 | B0-4 and B0-5 in a raid | the same |
| B1-1 | Crafts, any profession you have | column LEARN: a number up to 300 or "Trainer", in the recipe's colour for your skill; no "315-330" |
| B1-2 | three recipes of your profession: compare the colour with the game's own window | the same colour (paste names and your skill if not) |
| B1-3 | open a recipe of the highest level | "Learn ..." and the difficulty in words; no number above 300 |
| B1-4 | a recipe saying "Trainer": open that trainer once, look again in Crafts, `/reload`, look again | a number in place of "Trainer", also after the `/reload` |
| B4-1 | after a dungeon boss's loot (uncommon or better), `/amzdb` | "kept so far": the drops went up |
| B5-1 | type an item in the search field, click it | the item card: what it is, where it drops, crafters, bank, winners |
| B5-2 | Loot > Items; type; pick a slot; click a row; Shift + click a row | the list narrows; the card opens; the item is linked in chat |
| B5-3 | left click in the bank list and in Loot > History; right click on an item in the loot table | the card |
| B5-4 | after B4-1: Loot > Items, then the item's tooltip | under that dungeon and boss; the tooltip line "Amazing: ..." |
| B5-5 | Settings > General: untick "Item tooltips say where the item drops" | the tooltip line is gone |
| B5-6 | officer, loot table with a recipe in it | "Nobody in the guild knows this." or "Known by N members." |
| B3-1 | after a raid, a collector's `/reload`, bot deployed: `/catalog status` | build 1.60.1.71309, sources above 0 |
| B3-2 | 20 awards of the first raid in Discord | the boss is right (trash items may be wrong when nobody with the companion looted) |
| B6-1 | Discord: `/item query:` and type an item | suggestions; what it is, where it drops, crafters, bank |
| B6-2 | `/craft` for a high recipe | "learn ..." or "trainer"; no "skill 1" |

Result: all passed (admin, 2026-12-24: "ive tested the addon over the last few days and everything worked"; the rows were not reported one by one). B3-1, B3-2, B6-1 and B6-2 are Discord checks and stay open (docs/dev/OPEN.md section 3); B0-3's print was not pasted.

## Website W2: the changes after the first test (2026-12-25) — run after `git pull` and `.\tools\deploy-web.ps1`

Needs: the pull request merged; a member's help or a second Discord account for W25; an Android phone for W27; the
game open beside the browser for W31. Press Ctrl+F5 once on the first page, so the browser takes the new styles.

| # | Do | Expect |
|---|---|---|
| W20 | PowerShell in the repository: `git pull`, then `.\tools\deploy-web.ps1` (no `-FirstTime`) | green lines, "the website answers"; the site opens and you are still signed in |
| W21 | **Crafts** | no error page; one card per profession with its name (Alchemy, Tailoring, …), below it characters with their skill; "?" where the game told only that the character has the profession |
| W22 | **Roster**: look at the table | the Professions column shows the professions' names with the skill ("Alchemy 300"); no round badges with letters; the class is a word ("Hunter"); no word is cut in the middle, only a name of two parts may stand on two lines |
| W23 | Roster: click the title **Level**, click it again, then **Last seen** | the table sorts by that column; the second click turns the order; a small arrow marks the column |
| W24 | Roster > **Columns**: untick Raids, tick Joined, move Rank to the top with its arrow, **Save**; then open Roster on your phone | the table has exactly those columns in that order, on the phone too (the first two columns there); Columns > **Back to the usual ones** brings the old table back |
| W25 | **Chat** in the side menu, as you; then a member without officer rank opens Chat | you: the guild chat, no "g" behind names, a line written from an alt shows the main in brackets behind the name, a channel picker with "Officer". The member: the guild chat, no channel picker, no officer line, also not through the search |
| W26 | press Ctrl+K, type the first letters of a member's name, do not move the mouse | the name stands in its class colour at once |
| W27 | Android phone, Brave: Calendar > **Add to my phone's calendar** > **Add to Google Calendar (Android)**; if nothing opens: **Download as a file** | Google Calendar asks whether to add the calendar "Amazing"; or the downloaded file opens in the phone's calendar with your raids |
| W28 | Home > **Arrange**: untick Points, tick Guild chat, move it to the top, set it to Full, **Save my Home** | Home shows the guild chat on top over the full width and no Points; other members' Home is unchanged; Arrange > **Back to the usual arrangement** undoes it |
| W29 | PC, browser window maximised on the wide screen | the whole site is one block in the middle; the crest and "Amazing" start at the block's left edge, search, bell and your picture end at its right edge; the side menu sits directly left of the page |
| W30 | drag the window slowly narrower, down to phone width | first the side menu shrinks to icons; then, before the page gets squeezed, the menu becomes the bar at the bottom in the middle; never a sideways scroll bar on the page |
| W31 | Classic look, with the guild window open in game beside it: Home, Roster, Raids, Loot, a character | parchment page, leather title bars, corners cut like the addon's boxes, yellow text on buttons, a red main button, black input fields; **one font** everywhere, numbers included. Tell Claude what still looks unlike the game |
| W32 | Look and settings > **Modern**, Save; open Home and Roster; switch back if you like | Modern looks as before the change (flat, your colours), in the new centred layout |
| W33 | on the phone: Home, Roster, Chat, Calendar, in Classic | readable without sideways scrolling; the bottom bar changes pages; "More" opens the whole menu with Chat in it |

Result: all passed (admin, 2026-12-25 02:39, on the live site after `.\tools\deploy-web.ps1`; every row answered
"yes", W27 "works"). Two rows came with a wish: W24 "on mobile if more than 3 columns are selected i cant swipe left
right to see other columns", W25 "messages should start with the newest one". Beside the rows: the emblem, the
profile picture off-centre, the character's picture "really small" and boxes of two kinds (round W3); search fields
that preview their results, Crafts ordered by recipes, main professions only in the roster (round W4).

## Website W5: from the website into the game (2026-12-25) — with the game; before 0.14.0 goes to CurseForge

Needs: the pull request merged; your own companion running from the repository (`companion\start-companion.cmd`); the game;
for W62 to W64 a second player, best one still on pack 0.13.0. Turn on errors first: `/console scriptErrors 1` or BugSack.

| # | Do | Expect |
|---|---|---|
| W54 | PowerShell in the repository: `git pull`, `.\tools\deploy-web.ps1`, then `.\tools\install.ps1 -Copy`; restart the game completely | green lines; the site opens; the game loads without an error |
| W55 | Website > **Officers** > **Companion** > **Get my key file**; put `website.toml` into the repository's `companion` folder; close the companion's window and start it again | the window says "connected to the website" within a minute; the Companion page says "last used" a moment ago |
| W56 | Website > **Admin** > Switches: tick **Send website sign-ups into the game** and **Send website raid plans into the game**, Save | the Companion page shows numbers instead of "switched off" |
| W57 | stay logged in to the game; on the website change your sign-up (another weekday) and Save; wait until the companion's window says "from the website: 1 sign-up(s) …" (up to 5 minutes); in the game type `/reload`, wait 2 minutes, open `/amazing` > **Raids** > **My sign-up** | the new weekday is there, and below "Changed on the website on …". Nothing appeared in chat. **If the old one still shows:** log out completely, log in, wait 2 minutes, look again, and tell which of the two worked |
| W58 | in the game change the sign-up again and Save; `/reload`; wait 2 minutes | your in-game change stays; the line about the website is gone |
| W59 | website > **Raids** > **Roster builder**, a coming week: propose or change it, **Publish**; wait for the companion's line; `/reload`; wait 2 minutes; `/amazing` > **Raids** > this week | the same raids, days and players as on the website |
| W60 | the hub's **Calendar** after W59 | one entry for each raid, none twice; publish a change on the website and repeat: the entries change, no new ones |
| W61 | website > **Raids**: answer "Can't make it" for your seat; companion's line, `/reload`, 2 minutes | the raid in the hub shows your answer |
| W62 | a member without a companion (pack 0.14.0) changes their sign-up on the website; you do W57's `/reload` while they are online | their own hub shows it with "Changed on the website"; your Planning list says "from the website" |
| W63 | a member still on pack 0.13.0 does the same | you see their new sign-up in Planning; their own hub still shows the old one and has no error |
| W64 | two officers with a key: publish a week on the website, both `/reload` at about the same time | one calendar entry for each raid |
| W65 | after a normal logout, wait for the companion's upload and 5 minutes; website > Officers > **Companion** | the entries that went into the game are no longer waiting |
| W66 | PowerShell in the repository: `git status` | `Inbox.lua` is not listed, `website.toml` is not listed |
| W67 | Companion page > **Take my key back**; wait 5 minutes | the companion's window says the website does not accept the key. Then get a new file for daily use |
| W68 | BugSack | no new Lua error |

Result: all passed (admin, 2026-12-25, in his general answer "all tests passed", an hour after the round was given; read as this
round, row by row nothing was said). So `/reload` reads a changed `Inbox.lua` (W57).

## Website W3: emblem, pictures, one shape (2026-12-25) — run after `git pull` and `.\tools\deploy-web.ps1`

Needs: the pull request merged; Ctrl+F5 once on the first page.

| # | Do | Expect |
|---|---|---|
| W34 | PowerShell in the repository: `git pull`, then `.\tools\deploy-web.ps1` | green lines; the site opens, you are still signed in |
| W35 | look at the emblem top left, on the public page (private window) and on the browser's tab | the flag alone: black cloth with two tails, gold border, white tree. No circle, no white around it |
| W36 | look at your picture top right | it sits in the middle of its box, the box has angled corners, nothing is cut off at one side |
| W37 | Roster > your character | your character stands large between the two gear columns, about as tall as the columns; head and feet are not cut off. If it is cut or still small: say which, and roughly by how much |
| W38 | Classic: Home, Raids, Roster, Loot, Bank, Calendar, a character, Look and settings; open the menu under your picture, the search (Ctrl+K) and Roster > Columns | every button, tag, field, countdown box, item, seat, menu and pop-up has angled corners; no round and no plain square box is left. Name any you still find |
| W39 | Look and settings > Modern, Save; Home and Roster | Modern is as before, with rounded boxes. Say so if Modern should get angled corners too |
| W40 | on the phone, Classic: Home, a character, Raids | the same shapes; the character's picture stands above the gear, not cut off |

Result: all passed (admin, 2026-12-25, on the live site after `.\tools\deploy-web.ps1`: "alright perfect it works
and looks clean", then "i think i did all tests, everything passed"; the rows were not reported one by one).

## Website W4: phone roster, newest first, search previews (2026-12-25) — run after `git pull` and `.\tools\deploy-web.ps1`

Needs: the pull request merged; Ctrl+F5 once on the first page; a phone; for W48 a member without officer rank (or a
second Discord account).

| # | Do | Expect |
|---|---|---|
| W41 | PowerShell in the repository: `git pull`, then `.\tools\deploy-web.ps1` | green lines; the site opens, you are still signed in |
| W42 | PC: Roster > **Columns**, tick five or more, **Save**; then open Roster on the phone and swipe the table to the left | every chosen column is there; the table moves sideways under the finger, the character's name stays in place at the left; the page itself does not move sideways |
| W43 | **Chat** | the newest line is the first one, today's day on top, older days below; **Older** is at the bottom and continues with older lines |
| W44 | Home with the Guild chat widget (Home > **Arrange** to add it) | the widget starts with the newest line too |
| W45 | **Crafts**: click the search field, type `po` (do not press Enter) | a list opens under the field: recipes with their profession and "N crafters", what somebody in the guild can make first; a click opens that recipe with its crafters; typing a profession's name ("alch") offers the profession |
| W46 | **Bank**: type the first letters of something that is in the bank | the items in the bank that match, with how many; a click shows where it lies |
| W47 | Loot > **Items**: type `sw` | items with slot and item level in their quality colour; a click opens the item |
| W48 | **Chat**: type a word, as you; then a member without officer rank types a word from officer chat | the latest lines with that word, who wrote them and when; a click opens the chat at that line. The member gets no line from officer chat |
| W49 | in one of these lists: arrow down, arrow down, Enter; then type again and press Esc; then type and press Enter without choosing | the arrows mark a row and Enter opens it; Esc closes the list; Enter alone searches as before |
| W50 | **Crafts**, the profession cards | in every card the member with the most recipes (the number in the box at the right) stands first, then downwards |
| W51 | **Roster**, column Professions; then open a character who cooks or fishes | the column shows main professions only (no Cooking, First Aid, Fishing); the character's own page still lists all of them |
| W52 | Ctrl+K search and the roster's "Filter by name" | the same as before |
| W53 | Look and settings > Modern: Crafts search, Roster on the phone | the same behaviour in Modern, with rounded boxes |

Result: all passed (admin, 2026-12-25, on the live site after `.\tools\deploy-web.ps1`: "alright perfect it works
and looks clean", then "i think i did all tests, everything passed"; the rows were not reported one by one).

## Website W6: from the game onto the website (2026-12-25) — with the game and the hub as an officer

The order in W69 matters: the bot must know the new rows before the companion sends them. An old bot throws them away, and the
companion sends a row again only after it changed in the game.

| # | Do | Expect |
|---|---|---|
| W69 | close the companion's window. PowerShell in the repository: `git pull`, then `.\tools\deploy.ps1` (the bot), then `.\tools\deploy-web.ps1` (the website), then start the companion again (`companion\start-companion.cmd`) | green lines from both; the companion's window starts without an error |
| W70 | in the game, `/amazing`: make a calendar event (Guild > Calendar) and answer it, place a craft order (Crafts > Orders), ask the bank for an item (Bank > Requests), set a need (Bank > Needs), make a poll and vote (Guild > Polls), post a notice (Guild > Bulletin). Then `/reload` and wait 5 minutes | the companion's window shows a line "hub: … guild lists 6" or a higher number |
| W71 | website > **Calendar**: click the event | it stands on its day at the right time; its box says "in the game" and shows your name in green |
| W72 | website > Calendar, a week with published raids | each raid once, not a second time as an event |
| W73 | website > **Crafts** > orders | below the website's own orders: "Asked in the game" with your order, who can craft it, no buttons |
| W74 | website > **Bank** | "Requests from the game" with your request, "What the bank needs" with "… of …"; the first number is what the bank holds |
| W75 | website > **Polls** | "Asked in the game": the question with counts; your answer is marked; no names |
| W76 | website > **Home** | the notice under "From the officers", marked "from the game's bulletin" |
| W77 | in the game: delete the event, cancel the order, close the poll, remove the notice; `/reload`, wait 5 minutes, look at the website again | event, order and notice are gone, the poll says "Closed" |
| W78 | in the game: place an order for **one** crafter; `/reload`, 5 minutes; a third member opens the website's orders | the third member does not see it; you and that crafter do |
| W79 | Admin > See the site as… > guest: Calendar and Home | the event and the notice from the game are not there |

Result: all passed (admin, 2026-12-25, in his general answer "i think i did all tests, everything passed,", after this round
was asked for; row by row nothing was said).
