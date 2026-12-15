# In-game checks done in 2026

The rounds that are finished, in the order they were run (until cleanup C5 this was `docs/dev/INGAME_TESTS.md`;
the open rounds moved to [../checks/](../checks/README.md)). History: do not edit, do not follow as instructions.
A round whose result line says "(pending)" carries a status line under its heading. The C3 two-client
test (cleanup C3 step 3f and step 4) passed in the round "Release 0.10.0" (2026-12-15).

Passed (31):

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
