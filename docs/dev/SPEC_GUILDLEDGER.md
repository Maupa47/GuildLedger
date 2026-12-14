# GuildLedger specification (chat and roster collection, companion, bot)

As of 2026-11-11 (revision 3 of the original `CLAUDE.md`, with later notes); where the code or `docs/dev/DECISIONS.md`
differs, they win. The full original is `docs/dev/archive/SPEC-2026-11.md`.

Section numbers are those of the original file, so a code comment "CLAUDE.md 5.7" means section 5.7 here.
"CLAUDE.md 10.x" or "rule x" in old comments means section 10 of the archived original; its rules are now in
`CLAUDE.md` (hard rules). Sections 1, 4, 8, 10, 12 and 13 of the original are not carried over (goal and
non-goals of v1, repository layout, build order, old rules, survey of other addons, sources).

## 2. Platform facts (verified — do not contradict)

**Client**
- Forever is the retail (Midnight) client with game type `camelot`. Interface `16001`. Product folder during beta: `_classic_beta_`. Classic-only globals are gone; Midnight's Secret Values system applies in full.
- Addons have no network and no file I/O. Data leaves the game only through `SavedVariables`, written to disk on `/reload`, logout or exit. An external companion must read that file.
- Forever names can have a **surname** ("Firstname Surname"; the game spells it with a hyphen where a space is not allowed). Never split a name on `-` or a space to find a realm. Treat the full name string as opaque and prefer GUIDs as keys where available.

**Guild chat (C_Club) — confirmed in Blizzard's `ClubDocumentation.lua` for 1.60.1 and measured in game by GuildOS (2026-10-07)**
- The guild is a club: `C_Club.GetGuildClubId()`. `C_Club.GetStreams(clubId)` lists streams; `Enum.ClubStreamType`: `General=0, Guild=1, Officer=2, Discord=3, Other=4`. `streamType` is never secret. Officer is listed only to those who may read it.
- The **server keeps guild chat**. After login the Guild stream already held ~100 earlier messages; `C_Club.RequestMoreMessagesBefore(clubId, streamId, messageId?, count?)` fetches older ones, answered by `CLUB_MESSAGE_HISTORY_RECEIVED(clubId, streamId, downloadedRange, contiguousRange)`. How far back the server goes is still unmeasured.
- Read with `C_Club.GetMessageRanges(clubId, streamId)` → array of `{ oldestMessageId, newestMessageId }` (use the **last** range; ignore it if newest < oldest), then `C_Club.GetMessagesBefore(clubId, streamId, newestId, count)` or `C_Club.GetMessagesInRange(clubId, streamId, oldest, newest)`. Also `C_Club.GetMessageInfo`, `C_Club.IsBeginningOfStream`.
- `ClubMessageInfo = { messageId = { epoch, position }, content, author, destroyer?, destroyed, edited }`. `epoch` is **microseconds** since the UNIX epoch; there is no separate timestamp field. `epoch:position` is a stable, server-assigned ID, identical for every client.
- **`content` is a protected kstring (`kstringClubMessage`)**: addon code reads `"|Kw123|k"`, never the words; no API decodes it (Phase 0, 2026-11-11). C_Club therefore gives ID, exact time, author and GUID of every message (incl. history before login), but **no text**.
- `author` is a `ClubMemberInfo`. Phase 0 (2026-11-11) saw `guid` populated on every message, plus `name` (full name with surname, no realm), `classID`, `guildRank`, `memberId` and more. Use `guid` when present; still nil-check it. `author.discordInfo` (nilable) has `fromDiscord`, `globalName`, `lastOnlineName`.
- **Text comes only from the live `CHAT_MSG_GUILD` / `CHAT_MSG_OFFICER` event** (`text` is `cstring`, plain outside lockdown). Each live line pairs 1:1 with a `CLUB_MESSAGE_ADDED` for the same stream and author GUID; the two arrive 0–0.6 s apart in **either order**. `FocusStream` is not needed: `CLUB_MESSAGE_ADDED` fires without it.
- Events: `INITIAL_CLUBS_LOADED()`, `CLUB_STREAMS_LOADED(clubId)`, `CLUB_MESSAGE_ADDED(clubId, streamId, messageId)`, `CLUB_MESSAGE_UPDATED(clubId, streamId, messageId)`, `CLUB_STREAM_ADDED/REMOVED`, `CLUB_MEMBER_ADDED/REMOVED/UPDATED(clubId, memberId)`.
- `C_Club.FocusStream(clubId, streamId)` / `UnfocusStream` are what the Communities window calls when it shows a stream; they are not lockdown-restricted.
- Live event `CHAT_MSG_GUILD(text, playerName, …)`: `guid` is argument 12, `discordInfo` argument 18. `CHAT_MSG_OFFICER` and `CHAT_MSG_SYSTEM` share the layout.

**Secret Values / chat lockdown**
- `CHAT_MSG_GUILD`, `CHAT_MSG_OFFICER`, `CHAT_MSG_SYSTEM` payloads and every `C_Club` list/range/message function are `SecretInChatMessagingLockdown`. During a lockdown they return secrets.
- Test with the global `issecretvalue(v)` (exists; `canaccessvalue` also exists). Lockdown state: `C_ChatInfo.InChatMessagingLockdown()`. State change event: `ADDON_RESTRICTION_STATE_CHANGED(type, state)`.
- Addon code may pass a secret along but matching, comparing, concatenating, indexing with, or doing arithmetic on one **raises an error**. Always check first and return.

**Roster**
- `C_GuildInfo.GuildRoster()` requests a refresh; `GUILD_ROSTER_UPDATE` follows. Read with the globals `GetNumGuildMembers()` and `GetGuildRosterInfo(i)` (both in use on Forever). GUID is **return value 17**; name 1, rankName 2, rankIndex 3, level 4, classFile 11.
- `GetNumGuildMembers()` counts the whole guild regardless of "Show Offline Members". A roster is only trustworthy when the count is > 0 and **every** row returns a name; otherwise it is still loading.
- The **guild event log exists on Forever**: Blizzard's own `Blizzard_Communities/GuildInfo.lua` calls `QueryGuildEventLog()`, waits for `GUILD_EVENT_LOG_UPDATE`, then `GetNumGuildEvents()` and `type, player1, player2, rank, year, month, day, hour = GetGuildEventInfo(i)` with types `invite, join, promote, demote, remove, quit`. The time values are elapsed time (hour precision).
- System message format globals exist: `ERR_GUILD_JOIN_S`, `ERR_GUILD_LEAVE_S`, `ERR_GUILD_REMOVE_SS` (target, actor), `ERR_GUILD_PROMOTE_SSS`, `ERR_GUILD_DEMOTE_SSS` (actor, target, rank). Some locales (German) use numbered placeholders `%1$s` in a different order.

**Blizzard's native Discord link** (Forever since 2026-11-04) mirrors guild chat ⇄ one Discord channel, but in-game messages from members who have not linked their own Discord account are not shown in Discord, and joins/leaves are not reported. It is a complement, not a log. `C_GuildInfo.IsDiscordStreamSeparate()` tells whether Discord chat has its own stream (type 3).

## 3. Architecture

```
Collector PCs (any officer)                         Always-on machine (one)
┌──────────────────────────────┐                   ┌─────────────────────────────┐
│ WoW + GuildLedger addon      │                   │ GuildLedger bot             │
│   chat:   C_Club streams     │                   │  - reads uploads from       │
│   roster: system msgs + diff │                   │    #gl-ingest               │
│           + guild event log  │                   │  - merges/dedups into       │
│   -> SavedVariables file     │                   │    SQLite (the archive)     │
│        (on /reload, logout)  │                   │  - posts each row once to   │
│ Companion (Python)           │   Discord         │    #guild-chat-log and      │
│   parses file, keeps local   │ ───────────────►  │    #guild-roster-log        │
│   spool, uploads new rows    │  webhook upload   │  - v2: slash commands       │
└──────────────────────────────┘  (file attachment)└─────────────────────────────┘
```

- Discord is the transport between collectors and the bot. The bot only makes outbound connections, so it needs **no open port, domain or TLS setup**; it can run on a Raspberry Pi, NAS (Docker), home server or small VPS.
- Why merging is easy: chat rows carry the server's own ID, identical on every collector. Roster events get an ID from kind + target + a 5-second time bucket, so two collectors who saw the same join produce the same ID.
- **Single-collector mode** stays supported: the companion posts straight to two webhooks (`mode = "direct"`), no bot. Build this first; it is also the test path.
- Latency is bound to the collector's next `/reload` or logout. `/gl flush` triggers a reload. More collectors = shorter gaps and exact join/leave times more often.

## 5. Addon specification

### 5.1 TOC

The TOC is `addon/GuildLedger/GuildLedger.toc` (`## Interface: 16001`, `## SavedVariables: GuildLedgerDB`);
its file list and version are the current ones. No libraries. Plain frames and an event table.

### 5.2 SavedVariables schema (`GuildLedgerDB`, account-wide; keep keys short)

The layout as of schema 2. Today's schema number and every key: `shared/schema.md` (it wins).

```lua
GuildLedgerDB = {
  schema = 2,                -- 1 -> 2 (2026-11-13): chat key rb, opts.collector; nothing else changed
  meta = { addon = "<version>", writer = "<character name>", saved = 1731330000 },
  guilds = {
    ["<clubId>"] = {
      name = "Guild Name",
      chat = {            -- oldest first, ring-buffered
        { id = "1731329999123456:0",  -- "<epoch µs>:<position>", STRING
          t = 1731329999,             -- unix seconds UTC = floor(epoch / 1e6)
          s = "g",                    -- g=guild, o=officer, d=discord stream, x=other
          a = "First Last",           -- author name exactly as the client gives it
          g = "Player-…",             -- author GUID (nil-check anyway)
          m = "message text",         -- control chars replaced by a space; NIL when text unknown
          fd = false,                 -- came from Discord
          ed = false, del = false,
          rb = "Member Name",         -- schema 2: text relayed by this member (5.7); nil = own capture
          src = "live" },             -- "live" = club ID + live text | "meta" = club ID, no text
                                      -- | "event" = live text, no club ID (see 5.3)
      },
      cursor = { g = "1731329999123456:0" },   -- newest stored ID per stream
      roster = { ["Player-…GUID"] = { n="First Last", r=3, rn="Member", l=27, c="MAGE", fs=1731000000, ls=1731329000 } },
      rosterAt = 1731329000,       -- time of last trusted full snapshot
      ev = {              -- roster events, oldest first, ring-buffered
        { id = "join|First Last||346265999",   -- kind|target|actor|floor(t/5)
          t = 1731329999, p = true,            -- p = precise timestamp
          k = "join", n = "First Last", g = "Player-…", by = nil, d = nil, src = "sys" },   -- diff/log rows add w = earliest possible time (shared/schema.md)
      },
    },
  },
}
```

- Event kinds `k`: `join`, `leave`, `kick`, `promote`, `demote`. Sources: `sys` (live system message, precise), `diff` (roster comparison, `p=false`), `log` (guild event log, hour precision, `p=false`).
- `diff`/`log` IDs: `kind|target|actor|<src>:<floor(t/3600)>` (they are approximate; the bot merges them, see 7.3).
- Ring buffer: max 20 000 chat rows and 5 000 events per guild. The addon is a spool, not the archive.
- Microsecond epochs fit a double but may serialize in scientific notation: always build the ID with `string.format("%.0f:%.0f", epoch, position)`.

### 5.3 Chat capture (`Chat.lua`) — C_Club for IDs and times, live events for text

Revised after Phase 0: C_Club content is an unreadable kstring (section 2). Rows are built in two ways:

- **Live pairing (normal case, `src="live"`).** On `CHAT_MSG_GUILD` / `CHAT_MSG_OFFICER` (return if any payload value is secret): queue `{ stream, guid (arg 12), name (arg 2), text, fd = discordInfo.fromDiscord, at = GetTime() }`. On `CLUB_MESSAGE_ADDED` for the guild club and a selected stream: `C_Club.GetMessageInfo` → queue `{ stream, guid, name, id, epoch }`. Pair the oldest unmatched entries with the same stream and author GUID (fall back to name if a GUID is missing) whose `at` differ by ≤ 3 s; pairing works in either arrival order. Paired → one row with the club `id`, `t = floor(epoch/1e6)` and the text.
- After 5 s unpaired: a club entry → `src="meta"` row (no `m`); a chat entry → `src="event"` row (ID per fallback below, `t = GetServerTime()`).
- **History (`src="meta"`).** `SyncStream` below still runs at login and after a lockdown, but only adds rows the spool does not have yet, without text. These record that a message existed (who, when) while nobody was collecting.

The steps below describe `SyncStream` (history) and the event wiring; read "store rows" as "store `meta` rows for IDs not already in the spool".

1. Wait for clubs: on `INITIAL_CLUBS_LOADED` / `CLUB_STREAMS_LOADED` for the guild club (plus a 5 s retry timer after `PLAYER_ENTERING_WORLD`, max 12 tries). `clubId = C_Club.GetGuildClubId()`; if nil, stay idle.
2. Streams: `C_Club.GetStreams(clubId)`, select by `streamType` (1 guild; 2 officer only if `/gl officer on`; 3 discord; 4 other only if enabled). Never rely on list order. Skip any entry whose fields are secret.
3. Sync a stream (function `SyncStream`):
   - If `C_ChatInfo.InChatMessagingLockdown()` → set `needSync`, return.
   - `r = last of C_Club.GetMessageRanges`; if none → `C_Club.RequestMoreMessagesBefore(clubId, sid, nil)` and return (the history event re-enters).
   - Read `C_Club.GetMessagesBefore(clubId, sid, r.newestMessageId, 200)`; for each message check `issecretvalue` on `destroyed`, `messageId.epoch`, `content`, `author.name` first; store rows newer than the cursor (compare epoch, then position). Keep `destroyed` rows with `del = true` and empty text if content is unreadable.
   - If the oldest message read is still newer than the cursor and `not C_Club.IsBeginningOfStream(clubId, sid, r.oldestMessageId)` → `C_Club.RequestMoreMessagesBefore(clubId, sid, r.oldestMessageId, 200)` and continue on `CLUB_MESSAGE_HISTORY_RECEIVED`. Stop after 50 pages per login (configurable) or when the cursor is reached. First ever run: go back as far as the server allows up to the page cap.
4. Live: pairing as described above. `CLUB_MESSAGE_UPDATED` → re-read that message, set `ed` / `del`. Do not call `FocusStream` (Phase 0: not needed).
5. Lockdown end (`ADDON_RESTRICTION_STATE_CHANGED`, or a 5 s poll while `needSync`) → `SyncStream` for all streams. Lines written during a lockdown end up as `meta` rows: their text is lost.

Fallback path (`src = "event"`): a live line that found no club partner within 5 s. `t = GetServerTime()`, `id = "ev|" .. t .. "|" .. author .. "|" .. <8-hex hash of text>`. The bot merges an `event` row into a `meta` or `live` row with the same author (GUID, else name) within ±3 s.

Store text as the client gives it (hyperlinks and colour codes intact), only replacing control characters with a space. No parsing in Lua.

### 5.4 Roster capture (`Roster.lua`) — three layers

1. **Live system messages (exact time).** `CHAT_MSG_SYSTEM`; return if `issecretvalue(msg)`. Ignore everything in the first 8 s after login. Convert the client's own format globals to patterns at load: escape magic characters, support both `%s` and numbered `%1$s` placeholders and map captures back by number. Kinds: join, leave, kick (target, actor), promote/demote (actor, target, rank). `t = GetServerTime()`, `p = true`, ID per 5.2. After a join/leave, request a roster refresh.
2. **Roster comparison (covers offline time).** Request `C_GuildInfo.GuildRoster()` at login and at most once a minute; on `GUILD_ROSTER_UPDATE` debounce 1 s, then read all rows. Trust the snapshot only if count > 0 and every row has a name and GUID (not secret, not nil); additionally refuse it if more than 20 % of the stored roster would be gone. Compare by GUID: new → `join`, missing → `leave` (`src="diff"`, `t` = now; the true time lies between `rosterAt` and now). Skip a `diff` event when a `sys` event of the same kind for that name exists in the last 10 minutes. First snapshot ever creates no events.
3. **Guild event log (actor and approximate time for offline changes).** After each trusted snapshot that produced `diff` events, and once per login: `QueryGuildEventLog()` → on `GUILD_EVENT_LOG_UPDATE` read all entries, convert elapsed y/m/d/h to an approximate timestamp, map `join`→join, `quit`→leave, `remove`→kick (player1 = actor, player2 = target, confirmed in Phase 3: the log's `remove` for a kick by X lists X as player1), store with `src="log"`. Feature-detect all three functions. Phase 0: the log holds only 100 entries, index 1 = oldest; in a 550-member guild that is ~9 hours.

Cost: one pass over up to ~1000 rows per snapshot; no per-row string building beyond the name.

### 5.5 Slash commands

`/gl status` (guild, rows spooled, unsaved rows, last sync, lockdown, feature flags), `/gl sync`, `/gl flush` (`ReloadUI()`), `/gl collector on|off` (also a switch in the hub's Settings → Collector, `GuildLedgerAPI.SetCollector`; the role is saved per WoW account, so it covers alts), `/gl officer on|off`, `/gl messages on|off`, `/gl dev on|off`, `/gl debug on|off`. Prefix output with `|cff33ff99GuildLedger|r:`.
`/gl status` is written for every player (2026-11-13): the first line has the prefix, then a gold heading per
section (Guild chat, Member list, Sharing with other players, Saving, Settings) and one plain-language fact per
indented line, no abbreviations or codes; timing only with debug on.

### 5.6 Lua rules

- Lua 5.1. One file-local namespace (`local ADDON, ns = ...`). Globals only `GuildLedgerDB`, `SLASH_*` and the read-mostly bridge `GuildLedgerAPI` (`API.lua`, PACK_PLAN 8).
- Every Blizzard API call lives in `Compat.lua` behind an existence check; missing API disables the feature and shows in `/gl status`. No Lua errors on login, ever.
- `Compat.IsSecret(...)`: true if any argument is secret; false when `issecretvalue` does not exist.
- Wrap event handlers in `xpcall`; rate-limit error prints.
- Never send chat messages. Addon messages: only through `Comms.lua` (one paced queue with priorities), only on
  the `GUILD` channel with the prefix `GuildLedger`, only the kinds listed with a budget in `shared/schema.md` 5
  (relay H W N T G, map V P, link L Y A), held during lockdown (decisions 2026-11-13).
- **Silent by default** (2026-11-13): nothing in chat unless the player types a `/gl` command; errors are
  counted for `/gl status` and printed only with `/gl debug on`. Later unasked lines go through `ns.Notice`
  (shown only with `/gl messages on`, opts.messages; 2026-11-15). Amazing Hub gates its own chat lines the same
  way (addon/AmazingHub/Features/Pack/PackTweaks.lua, setting chatMessages). Reports of what is sent and received (relay rounds,
  history found) go through `ns.Info`, shown only in developer mode (`/gl dev on`, opts.dev, or debug; 2026-11-17).
  Exception wanted by the admin (2026-11-18): the login greeting with the guild's message of the day
  (`Welcome.lua`, on by default, `/gl welcome off`).

### 5.7 Relay (`Relay.lua`): members fill collectors' text gaps (added 2026-11-13, schema 2)

One addon, two roles. **Member** (default for new installs): live chat capture only (rows with club ID and
text), no history sync, no roster; keeps at most 2 000 lines and 3 days. **Collector** (`/gl collector on`,
whoever runs the companion; existing schema-1 installs are migrated to collector): everything in 5.3/5.4,
plus asking members for its gaps. Role changes apply after `/reload`.

Verified API (ChatInfoDocumentation.lua, forever branch): `C_ChatInfo.RegisterAddonMessagePrefix(prefix)`,
`C_ChatInfo.SendAddonMessage(prefix, message, "GUILD")` → `Enum.SendAddonMessageResult` (0 Success,
3 AddonMessageThrottle, 8 ChannelThrottle, 11 AddOnMessageLockdown), `C_ChatInfo.AreOutgoingAddonChatMessagesRestricted()`,
event `CHAT_MSG_ADDON(prefix, text, channel, sender, …)` (not secret). Prefix ≤ 16 chars, message ≤ 255 bytes,
`SecretArguments = NotAllowed`.

Messages (fields separated by TAB; stored text never contains control characters):
- `H` version role(c|m) held given filled — hello, 20 s after login and every 15 min (since 0.3.0; older
  versions send only `held`). Only a member's first hello after login makes a collector ask for gaps.
- `N` stream ranges — collector: "who has text for these times?" `ranges` = `t1-t2,t3-t4,…` (unix s) built from
  its own text-less rows of the last 27 h (rows a few minutes apart form one range). Sent ~30 s after its history
  sync, when a member says hello (at most every 2 min), every 15 min while gaps remain, and ~65 s after a round
  that filled lines while gaps remain (members send at most 150 per round; 2026-11-17).
- `T` id k/n chunk — member: one line, split into n chunks of ≤ 200 bytes (UTF-8 safe). Chunk 1 starts with
  `stream TAB t TAB author TAB guid TAB fd TAB`, then the text.
- `G` id,id,… — collector: "have it"; every member deletes those lines.
- `W` — `/gl who`: everyone online answers with `H` after a random 1–30 s (at most once per 5 min);
  the asker lists everyone heard in the last 30 min (role, version, lines kept / given / filled).

Members answer a `N` after a random 2–8 s, at most 150 lines per `N`, and skip a line another member already
sent (they hear every `T`); while another member is answering they wait and send only what is still missing.
`N` messages from one asker within 10 s are one round; a new round from the same asker within 60 s is ignored.
A collector keeps at most 200 unfinished multi-part lines (40 per sender). Outgoing messages are paced to 1 per second, held during lockdown or a throttle,
queue capped at 300. A collector accepts a line only for a text-less row it already has with the same stream
and author GUID (else name); the row gets the text, `src = "live"` and `rb = <sender>` (relayed by). It never
replaces existing text. Rows the collector does not have are ignored (members expire them).

## 6. Companion (Python ≥ 3.11, stdlib only; runs on each collector PC)

- **Config** `config.toml`: `sv_path` (full path to `…\WTF\Account\<ACCOUNT>\SavedVariables\GuildLedger.lua`), `timezone = "Europe/Zurich"`, `mode = "direct" | "upload"`, `collector = "<name>"`; `[direct] chat_webhook, roster_webhook`; `[upload] ingest_webhook`. Webhook URLs are secrets: git-ignored, never logged.
- **Watch loop:** poll mtime/size every 2 s; read when changed and stable for 1 s; on parse error retry once, then wait for the next change. Never write to the SavedVariables file.
- **Parser** `svparse.py`: recursive descent for what WoW emits — top-level `Name = value`, tables with `["key"] =`, `[n] =`, positional entries, trailing `-- [n]` comments, strings with Lua escapes (`\"`, `\\`, `\n`, `\ddd`), numbers incl. exponent, `true/false/nil`. UTF-8 with `errors="replace"`. Test with quotes, backslashes, `|H` links, emoji, `]]`.
- **Local SQLite** (`spool.db`): same tables as the bot (7.2) plus `uploaded INT`. Insert-if-absent by ID.
- **mode = "direct":** post new rows to the two webhooks using the formatting rules in 7.4. First run marks existing rows as posted unless `--post-backlog`.
- **mode = "upload":** write new rows as gzip-compressed JSON Lines (`{"type":"chat"|"event","guild":…,"collector":…, …row}`), max 500 KB per file, and POST each as a file attachment to `ingest_webhook` with `content` = `gl1 <collector> <rowcount> <sha256>`. Mark rows uploaded on HTTP 2xx. Honour 429 `retry_after`.
- **Export:** `logs/<guild>/chat-YYYY-MM-DD.log` (`[YYYY-MM-DD HH:MM:SS] [G] Name: text`), `roster-YYYY.log`.
- **CLI:** `python -m guildledger watch | import <file> | export [--since] | stats | update | package`.
- **Easy setup (0.6.0, decided by the admin 2026-11-19).** An officer never edits settings:
  - `sv_path` is optional. Without it `detect.py` finds every `GuildLedger.lua` of WoW: Forever on the PC
    (registry, usual install folders, optional `wow_dir`; folders `_forever_` / `_classic_beta_` only) and the
    watch loop reads all of them, so alts on a second WoW account are covered; it looks again every minute.
  - `config.toml` comes ready-made in the personal package the bot builds (7.1). It holds the only secret
    (the upload link) and the name; `state.json` holds what the PC found out. Neither is in any update.
  - First start in upload mode: one empty upload (`gl1 <name> 0 <sha>`) proves the link works.
  - `update.py`: at start, an unzipped officer folder (not a git checkout, not a pip install) fetches
    `GuildLedger-companion.zip` + `companion-version.txt` (version and sha256) from the newest GitHub release,
    checks the checksum, accepts only `guildledger/*.py` and top-level `.cmd/.md/.toml/.txt` files, never
    `config.toml`, and restarts. `[update] auto = false` switches it off. `.github/workflows/release.yml`
    publishes the two files when a `v*` tag is pushed.
  - `start-companion.cmd` installs Python through `winget` when missing and asks once about autostart.
- Must also run on Linux; no Windows-only APIs.

## 7. Bot (Python ≥ 3.11, `discord.py`; one instance on an always-on machine)

### 7.1 Setup
- One Discord application/bot in the guild's server with the **Message Content** privileged intent enabled (needed to see webhook attachments). Permissions in `#gl-ingest`: View Channel, Read Message History, Add Reactions, Send Messages (for the ❌ reason). The bot posts to the two log channels through their **webhooks** (same formatting code as direct mode, `guildledger.direct.Poster`), so it needs no permission there.
- `#gl-ingest` is private (bot + admins). **One webhook per collector**, so a single collector can be revoked. Allowed webhook IDs → collector names come from the bot's database (`collectors.py`) and from `[collectors]` in the config (may be empty); uploads from any other author are ignored.
- **Collectors are added in Discord (0.6.0):** `/collector invite @officer [name]` (Manage Server) posts a button only that officer can use. Pressing it makes the bot create their webhook in `#gl-ingest` (needs Manage Webhooks there), register it, and answer ephemerally with a zip built by `guildledger.package`: the companion plus a finished `config.toml`. The webhook URL is never stored or logged (re-read from Discord for a second download). The first accepted upload is announced in the invitation's channel. `/collector remove` deletes the webhook; `/collector list` shows state.

### 7.2 Storage (SQLite, WAL; this is the archive)
- `chat(guild, id, stream, ts_utc, author, guid, text, from_discord, edited, deleted, src, first_collector, posted, PRIMARY KEY(guild, stream, id))`
- `events(guild, id, ts_utc, precise, kind, name, guid, actor, detail, src, first_collector, superseded_by, posted, PRIMARY KEY(guild, id))`
- `members(guild, guid, name, first_seen, last_seen, in_guild, PRIMARY KEY(guild, guid))`
- `uploads(message_id PRIMARY KEY, collector, rows, sha256, received_at)` — an upload is processed once.

### 7.3 Merge rules
- **Chat:** insert-if-absent on `(guild, stream, id)`. A later copy may set `edited` / `deleted`, and may fill `text` (and `src` → `live`) on a row whose text is still NULL; it never changes existing text. An `event` row is merged into a `meta`/`live` row with the same author (GUID, else name) within ±3 s: it gives its text to a `meta` row, and is dropped otherwise. Hold `meta` rows 10 minutes before posting so a text-bearing copy from another collector can arrive; then post them as "(text not captured)".
- **Events (`sys`):** same ID → same event. Also treat IDs in the adjacent 5 s bucket with identical kind/target/actor as the same.
- **Events (`diff`, `log`):** if a `sys` event of the same kind and target exists within ±12 h (or inside the diff's window), mark the weaker one `superseded_by` and never post it. A `log` row supersedes a `diff` row for the same kind and target (better time, has actor). Hold `diff` rows 10 minutes before posting so a better row can arrive.
- Rows that arrive late (older than the newest already posted) are posted in a block headed "late entries" with their original times; never reorder or delete posted messages.

### 7.4 Posting
- Chat: batch lines into messages ≤ 1900 chars, `` `HH:MM` **Name**: text `` in local time, a date line when the day changes, a small marker for lines from Discord and for the officer stream.
- Roster: one embed per event — green join, red leave/kick, grey for approximate; show time (or time window), actor, source.
- Always `allowed_mentions = none`. Escape Discord markdown, neutralise `@everyone`/`@here`, turn WoW hyperlinks into `[Name]`, strip `|c…|r` and `|T…|t`.
- Set `posted` only after Discord confirms. Post in `ts_utc` order per channel. React ✅ on the processed upload message, ❌ plus a short reason on a rejected one.
- Deliverables: `Dockerfile`, systemd unit, `config.example.toml`, a `backfill` command that re-reads `#gl-ingest` history after downtime.

### 7.5 Deployment (decided and set up 2026-11-11: a small VPS)

The host. Its address and login are not in the repository: `[deploy] ssh` in the admin's git-ignored
`bot/config.toml` (read by `tools/deploy.ps1`); the docs write `<server>`.

| | |
|---|---|
| Provider | small VPS in Switzerland |
| Size | 1 vCPU, 2 GB RAM, 20 GB NVMe; upgradable in place (~20 min downtime, then extend the volume) |
| OS | Ubuntu 26.04 LTS 64-bit, timezone Europe/Zurich |
| Address | a domain pointing at the VPS (only used for SSH) |
| Login | `ssh <server>`, key auth only (admin's key) |
| Firewall | provider firewall: inbound TCP 22 and ICMP only. On the host, ufw: deny incoming, allow outgoing, allow OpenSSH. |
| Already done (`server-baseline.sh`, idempotent) | apt upgrade; python3, python3-venv, sqlite3, git, unattended-upgrades, ufw, fail2ban installed; unattended security upgrades on; `/etc/ssh/sshd_config.d/10-hardening.conf` (PasswordAuthentication no, KbdInteractiveAuthentication no, PermitRootLogin no); fail2ban sshd jail (5 tries, 1 h ban); rebooted and verified |

- The bot must stay under ~150 MB RAM.
- The bot opens **no listening port**; no reverse proxy or TLS on this host. The domain is only for SSH.
- Provide `/bot/deploy/`:
  - `setup.sh` (idempotent): create system user `guildledger` (no login shell), install the venv under `/opt/guildledger`, data in `/var/lib/guildledger` (mode 700), config in `/etc/guildledger/config.toml` (mode 600, owner `guildledger`), install and enable the service and the backup timer. SSH hardening, ufw and unattended-upgrades are already done by the baseline; `setup.sh` may re-assert them idempotently but must not loosen them.
  - `guildledger-bot.service`: `Restart=always`, `RestartSec=10`, `User=guildledger`, `NoNewPrivileges=yes`, `ProtectSystem=strict`, `ReadWritePaths=/var/lib/guildledger`, `PrivateTmp=yes`.
  - `backup.sh` + systemd timer (daily): `sqlite3 guildledger.db ".backup …"`, gzip, keep 14 days locally; optional upload of the newest backup as an attachment to a private `#gl-backup` channel so the archive survives loss of the server.
  - `update.sh`: `git pull`, reinstall into the venv, restart the service.
- Docker is optional; systemd + venv is the default path. Keep the `Dockerfile` working but do not require it.
- The bot token lives only in `/etc/guildledger/config.toml` on the server. Never in the repo, never on collector PCs.
- On start, the bot runs `backfill` automatically for uploads newer than its last processed one, so server downtime loses nothing.

## 9. Reference material (read, do not copy blindly)

Clone into `/vendor-ref/` (git-ignored) and consult before writing any WoW API call:

- **Blizzard UI source, Forever branch** — authoritative: `git clone --depth 1 --branch forever --filter=blob:none --sparse https://github.com/Gethe/wow-ui-source.git` then `git sparse-checkout set Interface/AddOns/Blizzard_APIDocumentationGenerated Interface/AddOns/Blizzard_Communities`. `ClubDocumentation.lua`, `ChatInfoDocumentation.lua`, `GuildInfoDocumentation.lua`, `DiscordDocumentation.lua` list every documented function, event, argument and `Secret*` flag. `Blizzard_Communities` shows how Blizzard's own guild window uses them.
- **GuildOS** (MIT) `https://github.com/danielcosta42/GuildOS` — `Core/Compat.lua` (search `GuildChatHistory`, `GuildChatStreams`, `IsSecret`, `InChatLockdown`), `Features/Guild/GuildChat.lua`, `Features/Roster/RosterLog.lua` (system-message parsing, 5 s event IDs), `Core/Utils.lua` (`MatchFormat`, `WholeRoster`), `docs/forever/README.md` (measured Forever behaviour), `tools/secret-values.lua` (how to unit-test secret handling under plain Lua).
- **DOINK** (MIT) `https://github.com/ryan-flan/DOINK` — `companion/` is a working SavedVariables-watcher that posts to a webhook.
- In game: `/api C_Club` and `/api C_GuildInfo` print the client's own documentation.

If code is reused from an MIT repo, keep its copyright notice in a `THIRD_PARTY.md`.

## 11. Known limits / open decisions

- **Where the bot runs: decided and set up** — a small VPS (section 7.5). `mode = "direct"` remains for testing and as a fallback while the bot is not yet deployed.
- **Chat text exists only for lines written while at least one collector is online and not in a lockdown** (Phase 0: club history text is an unreadable kstring). Other lines are archived as "who wrote when" without text. More collectors online = fewer gaps.
- Server-side history depth: ~27 h / ~5 000 messages (Phase 2); older requests are silently ignored. This bounds the `meta` coverage, not the text.
- Messages bridged from Discord have no character name or GUID in the club; the author comes from `author.discordInfo` (`fd = true`).
- A character that joins and leaves entirely while no collector is online is visible only through the guild event log (last entries only).
- `diff` events have no exact time; shown as a window.
- Collectors are trusted: someone holding an ingest webhook can upload invented rows. One webhook per collector keeps this revocable and attributable.
- Privacy: this stores and republishes members' messages. Announce it in the guild info, keep the log channels officer-only, decide a retention period.
