# GuildLedger row formats and ID rules

Shared contract between the addon (SavedVariables), the companion (`companion/companion.py`: uploads) and the bot (archive).
Schema version **3** (since 2026-11-13; 2 → 3 adds `guilds[..].links` and the account key `link`;
before that: 1 → 2 adds the chat key `rb`, the archive column `relayed_by` and
`opts.collector`; schema-1 files and uploads stay readable). Any change needs a `schema` bump and a migration
in all three (CLAUDE.md 10.6).

## 1. SavedVariables (`GuildLedgerDB`)

See CLAUDE.md 5.2 for the full Lua layout. Per guild (`guilds["<clubId>"]`):

### Chat row

| Key | Type | Meaning |
|---|---|---|
| `id` | string | `"<epoch µs>:<position>"` (club ID, both `%.0f`) or `"ev|<t>|<author>|<hash8>"` for `src="event"` |
| `t` | int | unix seconds UTC (`floor(epoch / 1e6)`, or `GetServerTime()` for `event`) |
| `s` | string | stream: `g` guild, `o` officer, `d` discord, `x` other |
| `a` | string | author name as the client gives it (may contain a space: "First Last") |
| `g` | string? | author GUID |
| `m` | string? | text, control characters replaced by a space. **nil = text not captured** |
| `fd` | bool | came from Discord |
| `ed`, `del` | bool | edited / deleted |
| `src` | string | `live` (club ID + live text), `meta` (club ID, no text), `event` (live text, no club ID) |
| `rb` | string? | schema 2: the text was relayed in game by this member (CLAUDE.md 5.7); nil = captured by the collector itself |

### Roster event row

| Key | Type | Meaning |
|---|---|---|
| `id` | string | `sys`: `kind|target|actor|floor(t/5)`; `diff`/`log`: `kind|target|actor|<src>:floor(t/3600)` |
| `t` | int | unix seconds UTC. `sys`: when seen. `diff`/`log`: the **latest** possible time |
| `w` | int? | `diff`/`log` only: the **earliest** possible time (`diff`: previous trusted snapshot, nil when unknown; `log`: `t` − 1 h, or − 1 day when the log gave days) |
| `p` | bool | precise timestamp |
| `k` | string | `join`, `leave`, `kick`, `promote`, `demote` |
| `n` | string | target name |
| `g` | string? | target GUID |
| `by` | string? | actor name |
| `d` | string? | detail (new rank for promote/demote) |
| `src` | string | `sys`, `diff`, `log` |

`log` rows: `join`←`join`, `leave`←`quit`, `kick`←`remove`, `promote`/`demote` as named; for kick/promote/demote
`by` = player1, `n` = player2 (Phase 0: `invite` has player1 = inviter). Because elapsed hours shift as time
passes, the same log entry read later may land in the neighbouring hour bucket: a `log` row with the same
kind, name and actor within ±2 h of a stored one is the same event.

`w` was added in Phase 3, before any event row had been written by any version, so `schema` stays 1.

### Addon-only keys (ignored by companion and bot)

`opts.collector` (schema 2: true = collector role, false/nil = member); `cursor[<s>]` newest club ID up to which a history sync completed; `floor` unix s of the oldest row kept
after a ring-buffer trim (history sync never re-adds older rows); `opts` (`officer`, `other`, `debug`, `pageCap`).
`first[<GUID>]` (0.7.0, G4) unix s of the earliest guild chat line this client saw from that member (Discord-bridged
lines do not count; kept through ring-buffer trims); `firstGone[<GUID>]` when that member was first missing from a
trusted member list; both entries are dropped 90 days after the member left. Read by `GuildLedgerAPI.GetJoined`.

### Roster entry (`roster["<GUID>"]`)

`n` name, `r` rank index, `rn` rank name, `l` level, `c` class file, `fs` first seen, `ls` last seen (unix s).

## 2. SQLite (the bot's archive)

```sql
chat(guild, id, stream, ts_utc, author, guid, text, from_discord, edited, deleted, src,
     first_collector, posted, uploaded, relayed_by,   -- uploaded: no longer used; relayed_by: schema 2
     PRIMARY KEY (guild, stream, id))
events(guild, id, ts_utc, precise, kind, name, guid, actor, detail, src,
       first_collector, superseded_by, posted, uploaded,
       PRIMARY KEY (guild, id))
members(guild, guid, name, first_seen, last_seen, in_guild, PRIMARY KEY (guild, guid))
guilds(guild PRIMARY KEY, name)
```

`guild` is the club ID as a string. `text` NULL = not captured. Booleans are 0/1.

## 3. Merge rules (chat)

1. Same `(guild, stream, id)` → same message. A later copy may set `edited`/`deleted` to 1 and may fill
   `text` where it is NULL (then `src` becomes `live`, `relayed_by` comes with it). Existing text is never
   changed. If the text-less row was already posted, it is posted again with its text as a late entry.
2. An `event` row (text, no club ID) whose author (GUID, else name) has a `meta`/`live` row in the same
   stream within ±3 s is not stored as its own row: it fills the text of a `meta` row, or is dropped
   when the row already has text.
3. A `meta` row arriving after such an `event` row takes over its text; the `event` row is removed if it
   was not yet posted or uploaded.

## 3b. Merge rules (events)

1. Same `id` → same event. A `sys` row within ±10 s of a `sys` row with the same kind, name and actor is the same.
2. A `log` row within ±2 h of a `log` row with the same kind, name and actor is the same.
3. `diff` rows of the same kind and member (GUID, else name) from different collectors whose windows `[w, t]`
   overlap are the same change: one row is kept, narrowed to the intersection of both windows.
4. `leave` and `kick` are one family ("gone"). A `diff`/`log` row is superseded by a `sys` row of the same
   family and name within ±12 h; a `diff` row also by such a `log` row. Superseded rows are never posted.

## 4. Upload file (companion → bot)

gzip-compressed JSON Lines, ≤ 500 KB per file. First line per guild: `{"type": "guild", "guild": "<clubId>",
"name": "<guild name>"}`; then one object per row:
`{"type": "chat"|"event", "guild": "<clubId>", "collector": "<name>", ...row keys as in section 1}`
(events also carry `w` when known). Which keys leave the PC is the list `SENT_FROM_GUILDLEDGER` in `companion.py`: a new
key must be added there too. Key `pd: true` (only companions before the one-file companion, in their direct mode): the
collector already posted the row itself; the bot archives it as posted. Message `content`: `gl1 <collector> <rowcount> <sha256 of the gz file>`;
`rowcount` counts chat and event rows (and a roster record as one row), not the guild line.
Roster record (pack step R, 2026-11-13): `{"type": "roster", "guild": …, "at": <rosterAt>, "members": [{g, n, r, rn,
l, c, fs, ls}, …]}` — the collector's whole trusted roster, sent once per new snapshot. The receiver updates every
listed member (first_seen only down, last_seen only up); only the newest snapshot (by `at`) sets `in_guild`, so a
late upload of an older list never marks anyone as gone. Members table gains `rank_name, rank_index, level, class`
(additive migration in companion and bot). **Deploy the bot before collectors get a companion that sends roster
records:** older bots reject the unknown record type. The bot takes the collector name from its own
webhook-ID list, never from the file. The companion remembers a fingerprint of every row it has sent;
a row whose content changes is uploaded again; the bot merges it by the rules above.

**Test upload (0.6.0):** at its first start with a new upload link the companion sends one empty file
(gzip of nothing, `gl1 <collector> 0 <sha256>`). It carries no rows; a bot of any version accepts it. The bot
uses the first accepted upload of a webhook made by `/collector invite` to report "… is connected".

## 5. Addon messages and budgets (guild channel, prefix `GuildLedger`)

All kinds go through `Comms.lua`: one queue per client, **at most 1 message per second per client** (all
kinds together), priorities HIGH > NORMAL > BULK, at most 300 waiting (the oldest of the lowest priority is
dropped), held during a boss-fight lock or a throttle. Every message ≤ 255 bytes. Budgets below assume
**1 000 members, all online** (worst case); a typical evening has 100–200 online.

| Kind | Sender | When | Priority | Worst case, whole guild |
|---|---|---|---|---|
| `H` hello | everyone | 20 s after login, then every 15 min; once per answered `W` | NORMAL | 1 000 / 900 s ≈ 1.1 msg/s (67/min) |
| `W` who | whoever types `/gl who` | at most once per 60 s per asker | NORMAL | 1 per asker; answers: each player at most one `H` per 5 min, spread over 30 s → ≤ 1 000 `H` in 30 s (≈ 33/s) once per 5 min |
| `N` need | collectors | ~30 s after their history sync, on a member's first hello (≥ 2 min apart), every 15 min while gaps remain, 65 s after a round that filled lines while gaps remain (stops after a round that filled none); ≤ 3 messages per round | NORMAL | with 5 collectors: ≤ 15 per 2 min |
| `T` line | members (and collectors) holding asked lines | after a `N`, 2–8 s delay, ≤ 150 lines per round, 1–3 messages per line; others back off while one answers | BULK | ≤ 450 per round, paced 1/s by the answering client |
| `G` got | collectors | every 5 s while lines arrived, ≤ 6 ids per message | NORMAL | ≤ 1 per 6 relayed lines |
| `V` map watch | players with the world map open (pins on) | on opening/changing the map, then every 30 s while open | HIGH | 1 per 30 s per viewer; 200 viewers ≈ 7/s |
| `L` link request | a member who typed `/gl link CODE` | at once, then every 3 min until a collector answers `Y`, at most 30 min | HIGH | ≤ 10 per linking member |
| `K` kept link request (0.15.0, admin 2026-12-25): `K code tag t name`, `t` = when the code was typed | the member who typed it, and members who heard its `L` while no collector was online | after a collector's hello (`H`, role `c`, version 0.15.0 or newer): the member at once, ≤ 1 per minute; the others after a random 3–33 s, not when somebody sent the same code in the last 10 min or a `Y` came; at most 7 days | member HIGH, others NORMAL | ≈ 1 per waiting code per 10 min for the whole guild, each client ≤ 1/s; 160 waiting codes ≈ 160 messages once |
| `I` who has a guild key (0.16.0, admin 2026-12-29): `I t`, `t` = when my newest was made, 0 = none | a member whose newest weekly guild key is older than 7 days | 30–90 s after login, not when somebody asked in the last 30 s; without any key again every 15 min; at once when they type `/gl link` without one, then ≤ 1 per 3 min for 30 min | NORMAL; for `/gl link` HIGH | usually ≤ 1 per 30 s in the whole guild; nobody has a key at all: 1 000 / 900 s ≈ 1.1 msg/s at most, less because one question counts for everybody asking within 30 s |
| `J` guild key: `J id secret t` | whoever has a newer one | 1–9 s after an `I`, not when the same key was sent in the last 60 s; a new key once from the collector who made it, 100 s after the login or `/reload` that saved it | NORMAL | 1–2 per question; everybody online keeps it |
| `Y` link received | collectors | answer to `L` or `K`, ≤ 1 per code per minute | HIGH | ≤ 1 per `L` or `K` |
| `A` alt | characters of an account that requested a link | once per session, 45 s after login | HIGH | ≤ 1 per login of a linked account |
| `E` error report (0.8.0) | any player whose GuildLedger or Amazing Hub caught an error (Beacon.lua) | a random 60–300 s after the error; at most 3 per session; never during a boss-fight lock; not at all once 5 other members reported the same signature that day (every client hears every report) | BULK | an error every member hits at once: ≤ 1 000 × 1 over 4 minutes (≈ 4/s), stopping as soon as each client has heard 5; typical: a few per evening |
| `P` map position | players with sharing on (on by default since decision 6) | only while a `V` for their zone or a parent map was heard in the last 45 s; only after moving 15 units or every 30 s; at most 1 per 3 s with up to 10 sharers heard on that map in the last 30 s, 1 per 5 s with up to 30, 1 per 10 s with more (0.7.0; older clients: 1 per 10 s) | HIGH | 10 sharers: 3.3/s; 30 sharers at 5 s: 6/s; 50 at 10 s: 5/s; nobody looking: 0 |

Receivers: every online GuildLedger client receives every message; handling one is a table lookup (no
disk, no chat output). New kinds (map, link) must add their row here before code (docs/dev/archive/PACK_PLAN.md rule 9).

## 5b. Amazing Hub sync, domain `org` (raid organisation, docs/dev/archive/organisation-instructions.md 8)

These go through the **hub's** channel (prefix `AMAZINGHUB`, `SyncService:Publish`: LibSerialize, LibDeflate,
230-byte chunks 0.1 s apart through ChatThrottleLib), not through `Comms.lua`. Sizes measured in
docs/dev/archive/ORG_AUDIT.md item 4. Over GUILD (WoW: Forever has no officer addon channel): every member's hub
receives the bytes, only officers store a `relay`; since 0.13.0 a member's client also takes an officer's change of its
own sign-up from it (`x`, section 8). Every row is sent since O5. `cfg` and
`leads` are accepted only from officers (SyncService's officer check and Org.lua's own).

| Kind | Sender | When | Priority | Worst case, whole guild |
|---|---|---|---|---|
| `org` field in the member data `BC` (no new kind; O2) | each character with a sign-up | with its member broadcast: every 300 s, on a save, when answering a request (≥ 120 s apart) | BULK | +1 chunk per broadcast (≈ 75 B on the wire; ≈ 120 B with three names to raid with, 0.13.0; `m` + 5 B, `x` + the officer's name, only on a sign-up an officer changed; `p` and `a1`-`a5` + ≈ 20 B per further character, only for players with several; `d2`, `d3` + ≤ 130 B, only with more than 20 single dates); 110 raiders ≤ 22 extra/min; 1 000 signed up ≤ 200/min |
| `setup` field in the member data `BC` (no new kind; 0.13.0, admin 2026-12-15): `{ l = "c"\|"m" (Classic or Modern look), a = { dbm = version, bw = version } }`; `a` empty = neither DBM nor BigWigs runs, `a` or `setup` missing = not known; a version ≤ 24 printable characters; nothing about any other addon | every client | with its member broadcast, as `org` | BULK | ≈ 30 B, no chunk of its own; older clients keep it unread |
| `seen` receipt (O2) | officers | at most once a minute per officer, only when sign-ups new to it were stored; ≤ 20 keys per message | BULK | 1–2 messages per officer per minute; 5 officers ≤ 10/min; usually 0 |
| `relay` sign-ups (O2) | officers | after answering a request for data (`CommSystem:_Answer`, ≥ 120 s apart), at most every 10 min per officer; only sign-ups stored in the last 3 days, ≤ 60 per message | BULK | 60 sign-ups ≈ 2 KB ≈ 9 chunks; 5 officers ≤ 5 relays per 10 min |
| `digest` (O3) | officers | with their answer to a request for data (`_Answer`, ≥ 120 s apart per officer), with the relay | BULK | 1 message (revisions of `cfg` and `leads`, count and checksum of sign-ups); 5 officers ≤ 2.5/min. Since 0.13.0 (admin, 2026-12-16) also 6 s after the officer's own press on Sync, ≤ 1 per 30 s per officer |
| `want` (O3) | a client missing what a digest names (`su` = sign-ups: officers only) | 1–5 s after the digest, not when it heard the same `want` or the answer meanwhile; the same thing ≤ 1 per 5 min per client | BULK | ~20/min at most (bounded by logins); usually one per digest that names something new |
| `cfg`, `leads` (O3) | officers | on change; as the answer to a `want`: 1–5 s later, by one officer (the others stand down when they hear it), the same thing ≤ 1 per minute per officer | NORMAL | 1–2 messages each |
| `relay` with `all` (O3) | officers | the answer to a `want su`: every sign-up held, ≤ 60 per message, ≤ 1 per minute per officer | BULK | 110 sign-ups ≈ 2 messages of ≈ 9 chunks |
| `relay` of one sign-up (no new kind; 0.13.0, admin 2026-12-16): an officer changed it or took the member off (`x` = the officer) | officers | at once, per click on Save or Remove in Planning; again 2–10 s after the member's own older sign-up is heard (they were offline), not when another officer sent it meanwhile, ≤ 3 per member and session, 15 min apart | NORMAL; again: BULK | 1 chunk each (≈ 80–120 B). The member's client (0.13.0) adopts it only from an officer, only when it is newer and dated ≤ 10 min ahead; a client up to 0.11.0 does not adopt it and keeps showing the old one, officers of any version store it |
| `plan` (O4) | officers and raid leads (officer rank) | on Publish and every change (Put in); as the answer to a `want p<week>`: 1–5 s later by one officer, ≤ 1 per minute per week; carries the answers held | NORMAL | 7–11 chunks per send (7 raids, 110 seats) plus ~1 chunk of answers |
| `answer` (O4) | a member holding a seat | one per click (I'll be there / Can't make it), and one more with the optional reason after a "no" (`y`, one letter, 2026-12-26; also in the answers a `plan` carries; older clients ignore it); also the calendar's own `rsvp` for that event | NORMAL | 110 seats answering in 10 min ≈ 11/min (+ the same in `rsvp`) |
| calendar `event` update (domain `event`, existing; O4) | officers | the plan's events again at their stored revision, with the answer to a request for data, ≤ 1 per 10 min per officer | BULK | 7 events × 1–3 chunks per 10 min per officer |
| `pts` in the `digest` (no new kind; 0.13.0, admin 2026-12-16): `{ r = revision of the loot settings, n = rows, s = everything earned and spent, h = checksum }` | officers | in every digest | BULK | ≈ 25 B. Who has less asks (`want` `pts`, as any want), an officer who has more answers unasked; the same difference at most 4 times a session per client, 5 min apart |
| points `rows` (domain `points`; 0.13.0, admin 2026-12-16): `{ r = revision, s = { [key] = { current, earned, spent, class } }, t = the sum when these are all rows }` | officers | the answer to a `want pts`, after the `snapshot` at its stored revision: 1–5 s later, by one officer (the others stand down when they hear as much), ≤ 1 per minute; one row when an alt is separated | BULK | 60 rows per message, ≈ 2 KB ≈ 9 chunks; 110 raiders 2 messages. Nothing when all have the same. Merged per player: the row with the higher `earned + spent` wins, nothing is ever replaced by less. Clients up to 0.11.0 ignore it |
| `relay` and `plan` from the website (no new kind; 0.14.0, admin 2026-12-25; section 10): what an officer's `Inbox.lua` held and was new to them | officers with a connected companion | once, 45 to 90 s after login or `/reload`, and only what no other officer passed on by then; a full drop box: ≤ 60 sign-ups per message, 30 s apart; one `plan` per changed week, with its answers | relay: BULK; plan: NORMAL | as `relay` with `all` and `plan`: 110 sign-ups 2 messages of ≈ 9 chunks, a week 7–11 chunks; usually nothing |
| `night` (admin 2026-12-26; not released yet): `{ v = one raid's record }`, section 8 "Raid nights" | officers | after a raid, by the one officer whose client pays the raid's end; when an officer corrects a raider; as the answer to a `want n<week>` (1–5 s later, by one officer, ≤ 1 per minute per week) | NORMAL; as an answer: BULK | one raid: 40 rows ≈ 4 KB before compression, ≤ 10 chunks; a week ≈ 7 raids. In the `digest` one checksum per week (`n`, 9 weeks, ≈ 100 B); a week is asked for ≤ 4 times per session and client. Clients that do not know it ignore it |
| `loot` (admin 2026-12-28; not released yet): the raid loot leaders, a document as `leads`; `v = { [key] = { f = from, t = until } }`, ≤ 20 names, ended ones 14 days longer. Revision in the `digest` (`loot`) | officers | when an officer names one or takes one back; as the answer to a `want loot`, as `leads` | NORMAL | 1 message; a few a week. Older clients ignore it |
| `lootgot` (same): `{ n = short name in lower case, o = op of the first entry }`: an officer's hub has these points entries of a loot leader | officers | 1–5 s after a `delta` of a loot leader, by the first officer (the others stand down) | BULK | ≈ 60 B per `delta`: ≤ 40 a raid |
| `lv` in the `digest` (admin 2026-12-31): 2 = this hub also takes the entries of the rank below the officers and of a raid's lead. A hub without it (0.16.0) takes only those of members named in `loot`; the others keep theirs for a hub with it | officers | in every digest | BULK | 4 B |
| `lootaward` (admin 2026-12-31): `{ l = { { op, i = item ID, l = link, n = item name, q = quality, p = player, t = time, r = raid, g = instance ID } } }`, taken back: `{ op, t, u = true }`; what a loot leader handed out, for officers who were not in the raid. `op` = `A<time, hex>-<item ID>-<giver's short name>` | loot leaders (no officers) | 60 s after an award, gathered; again when an officer's `digest` with `lv` is heard, ≤ once in 10 minutes, until a `lootgot` names the message's first `op` | BULK | ≤ 20 awards a message, ≈ 200 B each before compression; a raid ≈ 10 to 40 awards. Only officers' clients keep it, clients that do not know it ignore it |
| `share` (admin 2027-01-02): which rank may pass on what of a raid without an officer, a document as `leads`; `v = { loot, who, boss, drop, ans = lowest rank index 0-9 }`, a missing one = the rank below the officers; `loot` never below that rank. Revision in the `digest` (`share`) | officers | on change; as the answer to a `want share` | NORMAL | 1 message, ≈ 60 B |
| `rp` in the `digest` (same): 1 = this hub takes reports | officers | in every digest | BULK | 4 B |
| `report` (same): `{ id = "<instance>-<start>", i = instance ID, n = name, z = size, st, en, m = { [key] = { first, last } }, b = { { encounter ID, name, start, end, 1 killed or 0 } }, d = { { t, e, b, it, q, l, w, c } } }`, times in `m` and `b` are seconds after `st`, `d` as `raidDrops` (section 8); ≤ 60 players, 60 bosses, 120 drops. What its sender may not pass on is left out, and taken out again by the receiver. Kept only by officers' hubs | whoever `share` lets, the lead of a published raid and a named raid loot leader for their raid; no officers | 20 s after a guild raid was saved, the raid's leader first, each next one 45 s later and only while fewer than 2 reported; again 5-60 s after an officer's `digest` with `rp`, ≤ once in 10 minutes and 5 times a session, until a `reportgot` for it or for 2 others of that raid; waits at most 14 days | BULK | a 40 raid ≈ 8 KB before compression, estimated 15-25 chunks; ≤ 2 a raid |
| `reportans` (same): `{ l = { { w = week, i = raid, k = member, a, t, y } } }`, seat answers heard while no officer was online, ≤ 60 | as `report`, kind `ans` | 5-60 s after an officer's `digest` with `rp`; not what somebody else just passed on | BULK | usually under 10 answers, 1-2 chunks |
| `reportgot` (same): `{ n = short name in lower case, o = the report's id, i, t = its start }`, for answers `o` = `a<time><member>` and no `i`, `t` | officers | 1-5 s after a `report` or `reportans`, by the first officer | BULK | ≈ 60 B each |
| `old` (same): `{ l = { { id, st, n, c } } }`, raids older than the record (section 8 "Raid nights"). In the `digest`: `old = { n, h }`, ≈ 20 B | officers | the answer to a `want old`, by one officer; the same difference is asked for ≤ 2 times a session | BULK | 20 raids a message ≈ 6 KB before compression; a year ≈ 300 raids ≈ 15 messages, only for an officer who lacks some |
| `stats` (O5) | officers and raid leads | on Close the night (≤ one per raid night), and as the answer to a `want stats` (one officer, ≤ 1 per minute) | NORMAL | ~4 chunks for 110 raiders |

**Points `delta` of a raid loot leader** (admin, 2026-12-28 and 2026-12-31; not released yet; Features/Loot/LootLead.lua): the same message, from a member an
officer named (`loot` above), whose guild rank is the one just below the officers', or who leads a published raid (2 hours before its start to 12
hours after it); the last two every client works out itself. A client takes it only for entries made in that member's time, of kind `raid` (0 to 100 points), `spend` (to -200)
and `undo` (to 200), ≤ 60 a message; everything else of the domain stays the officers'. The sender keeps the entries (`org.lootPending`, ≤ 1000)
until a `lootgot` names them, and sends them again, joined, when a `digest` with `loot` is heard, ≤ once in 10 minutes. Same budget as an officer's
awards: one message a boss and an item. Older clients refuse it and get the points from an officer's `rows`.

**Domain `drop`** (0.9.4, Features/Crafts/DropShare.lua; admin 2026-12-08): which boss drops what, GUILD only, BULK. Data
`{ d = { { i, n, k, e, b, x, t, it = { item IDs } } } }` (letters as in `packSeen.drops`), at most 40 items a message.
`seen`: 5-45 s after a boss's loot was opened, only items neither in the pack nor heard, so usually one client per
corpse and none once the drop is known. `list`: about once an hour for the whole guild (3600-4500 s after the last one
heard), up to 40 items not in the pack. At most 20 messages an hour per client; never in a lockdown or a boss fight;
guests neither send nor keep. Receivers check every field and take at most 200 items an hour from one sender.

**Domain `wish`** (admin 2026-12-26, changed 2026-12-31; Features/Wishes/Wishes.lua): the raiders' wishlists, GUILD only, BULK. A
wishlist is `{ k = "Name-Realm", at = time of the last change, w = { item IDs } }`, the reserved ones first,
at most 60 wishes (a client until 0.16.0 cuts after 30). A negative ID was a wish for the off spec until 0.16.0: read as a normal one, not written
any more. An empty one stays, so that an older one does not come back. Newest `at` wins (not more than 600 s ahead); of the same `at` the longer one.
Since the soft reserves (admin 2026-12-29; Features/Wishes/Reserves.lua) a list may carry `r = { item, time, item, time, ... }`: the
items of `w` its player reserved and since when, at most two a raid instance count. A list without `r` (an older client, the
website) says nothing about reserves: the receiver keeps the ones it holds for the items still in `w` and marks them `o = 1`
(worked out, not said by the player), and takes an `r` said by the player at the same `at`.
`m = 1` (2026-12-31): a member passed the list on. The player's own `mine` replaces such a list whatever its `at`; of the same `at` one without
`m` wins; a player's own client does not take one that lacks an item it reserved itself, and says `mine` once more.

| `act` | Who | When | Size |
|---|---|---|---|
| `mine` `{ at, w, r }` | every member, the own character only (the sender is the character) | 5 s after the last click; once 60-240 s after login, not again within 30 min | ≤ 60 numbers + 2 per reserve ≈ 500 B, 1-3 chunks |
| `ask` `{ n, h, hr, c }` (how many lists I hold, their checksum, the reserves' checksum, how many wishes; `hr` and `c` are compared only when they are there) | every member | 20-60 s after login, then every 600-1200 s (until 0.16.0 once) | ≈ 25 B |
| `lists` `{ l = { { k, at, w, r, o, m, s, sr } } }` (`s`, `sr` on the first row: the checksums of the whole book) | officers; since 2026-12-31 members too (a client until 0.16.0 takes them from officers only) | after an `ask` whose sums differ: an officer after 2-10 s, a member after 25-60 s; only lists nobody passed on in the last 120 s, `s` and `sr` only when it is the whole book; at most one answer per 300 s (member: 900 s); after lists from the website | ≤ 40 lists a message (≈ 4 KB before compression), 30 s apart |

Nothing in a lockdown or a boss fight; guests neither send nor keep this domain (theirs: `AmzHubGuest`, `a = "w"` below). A client that does not know the domain ignores it. Saved:
`wishBook = { lists = { [key] = { at, w, r, o, m } }, sent = { [own key] = time } }`; the old hub's `wishlists` and `guildWishlists`
stay untouched and unread.

Points `snapshot` since 0.13.0 (admin, 2026-12-16): a changed loot setting sends it **without** `standings` (a client up
to 0.11.0 then keeps its own; with them it replaces its whole list). With them only from the Points page's Sync button and
in EPGP mode; a client since 0.13.0 merges them player by player. `core = ""` counts its revision under `points`.

Loot L3: the officers' special items are `packItems` (`{ { id, to = "bank"|"de" } }`, at most 40) in the guild pool's
config, sent with the existing points snapshot (no new message). Since 0.11.0 (admin, 2026-12-15) also `packDE` and `packBank`: the
guild's disenchanters and bank characters, lists of names (at most 10 each, 2-48 characters, no `|`); an item for one
goes to the first on the list who is in the raid group, else the first. The old per-PC `lootMaster.disenchanter` and
`bank` stay and count only while the list is empty.

**Prefix `AmazingHubLM`, `RES|<roll id>|<name>,<name>...`** (admin, 2026-12-29; not released yet): who reserved the item about to be
announced, RAID, from the master looter between `ASK` and `ANNOUNCE`, only for an item somebody in the raid reserved: one message (≤ 240 B,
about 15 names), more names in another. Read only from the master looter whose `ASK` it follows; an older client ignores it, and no window
shows it yet. A player named there answers by a roll (`/roll 1-100`, or `ANS` with any bid) also where bids decide; the master looter echoes `ROLL`.
**`JOIN|<roll id>|<seconds>`**, RAID, about 20 B, once per item: the first of them rolled. The time starts again with so many seconds, only they
can still get the item (anybody else's answer gets `NO` with `reserved`), and the windows say who reserved it. Older clients ignore it.

**Prefix `AmazingHubLM`, `OVER|<roll id>`** (admin, 2026-12-28; not released yet): the master looter cancelled a roll, the raiders'
roll windows for it close. RAID, one message of about 13 bytes per click on Cancel; taken only from the master looter
who announced that roll; older clients ignore it. Since then a typed `/roll` that counts is also echoed as the existing `ROLL`
(one per player and answer, about 40 bytes, NORMAL, as for a button's roll).

**Prefix `AmazingHubLM`, bids and rolls by click** (admin, 2026-12-28; not released yet): no new message. Bids use the old hub's `ANS`
(with the bid), `BID`, `ACK` and `NO`; at most `ANSWER_BUDGET` answers per raider and item are read. In a bid rule the number that ends
an answer's label in `ASK` ("MS · 60") is that answer's least bid; the header's number is the lowest of them (all an older client
shows). `NO` may say `points` (how many it takes) and, with `balance`, the most one may bid; older clients say "Not in this roll."
A bid that counts leaves at least 10 seconds: the master looter's timer and every raider's clock do that by themselves on `BID`. The same
bid twice (admin, 2027-01-02): at the end the master looter's addon draws a roll for each who shares it and sends the existing `ROLL`, one per player; an older client
shows it in place of the bid. An older master looter's addon still refuses the second one with `low`. A
roll button makes the game's `/roll`; `ANS` follows only when no `ROLL` came back within 2 seconds.
Guild pool config, sent with the existing points snapshot: `packBids` (1 the highest bid from 2027-01-06 00:00 CET on, 0 the highest roll; missing =
1), `packReserves` (1 soft reserves from the same day on, 0 none; missing = 1), `packBidMin` (the least main spec bid; missing = 60), `packStartOut` (what players outside the guild start with where bids decide;
missing = 60). `itemCost` (30) stays the price where the highest roll wins, so a client on 0.15.0, which knows none of these, charges 30 and 20.
`packV = 2` was written by a test version only (it had raised `itemCost` to 60): a reader puts 60 back to 30 and drops it.

Loot history entries (`lootHistory`, this client's own) may carry `rolls` since 0.11.0: `{ { n = name, k = answer key, r =
roll, b = bid (since 2026-12-28; one of the two) } }`, at most 40, on the newest 200 entries (like `why`). Built from the `ROLL` echoes every raider's hub already
hears (prefix `AmazingHubLM`, no new message); the companion's `loot` rows do not read it.

`guest` (a member's hub passes a guest's sign-up and answers on; the only guest kind members may send): 2-6 s after
hearing it in the group, not when another member did; the same state at most once a minute, at most 10 per 5 min per
member; BULK, 1-2 chunks. `guestok` (an officer will answer, the others stand down): one per answer. `guests` (the
accepted guests): like `leads`.

**Guests, own prefix `AmzHubGuest`** (Features/Roster/Guest.lua): parts `serial:i:n:body` of at most 220 bytes of body, at most
10 parts, LibSerialize + LibDeflate. `a = "s"` guest -> PARTY/RAID or WHISPER to a remembered officer: `r` sign-up with
`gc` class and `gl` level, `n` answers, `q` names the state; only with a sign-up, on change or when the last answer is
30 min old; group at most every 5 min for the same state, whispers one a minute to at most 5 officers, then 15 min
pause. `a = "o"` officer -> WHISPER: `at` of the sign-up, `q`, `acc` accepted, `pts`, `cfg`, `wk` the guest's own raids;
2-10 s after the `guest`, on Accept and after Publish (at most 20 guests). Hidden whispers go through WhisperQueue.
`a = "p"` officer -> PARTY/RAID: `p = { [name] = points }` of the guests in the group (at most 40), sent by the group's
leader or the loot master if an officer, when a balance changed (2 s after an entry, else the 15 s check) and for all
every 5 min. The only kind a guest takes from the group; it keeps its own number, for display only.
`a = "w"` guest -> PARTY/RAID (admin, 2026-12-31; Features/Wishes/GuestWishes.lua): the guest's own wishlist, `c` class, `at`, `w`, `r` as in
domain `wish`; 1-4 parts, BULK, never in a lockdown or a boss fight: 5 s after the last click, on joining a group, and at most
every 5 min when more players are in the group than last time. No answer. Every member's hub in the group keeps it (only the sender's own, only for somebody who is not on
the roster); it is not passed on, a client until 0.16.1 ignores it. Saved apart from the guild's lists: `wishBook.guests = { [key] = { at, w, r, c, t = heard,
h = last heard with a reserve } }`, at most 100, 14 days; not in the checksums, not uploaded. The guest keeps the list in `packGuest.wishBook`.

## 6. Discord link (schema 3, docs/dev/archive/PACK_PLAN.md section 10)

SavedVariables: collectors keep `guilds["<clubId>"].links` (ring buffer, 500): `{ id, t, k = "link"|"alt"|"key", code?, tag,
n = sender as the game gives it, g = GUID from the collector's roster if known }`; every account keeps `link =
{ tag, pending = { code, at, acked, n }, requested }`. Upload type `link` (same keys). Companion and bot table
`link_rows(guild, id, ts_utc, kind, code, tag, name, guid, first_collector, uploaded, processed)`.
Bot tables: `link_codes(code, discord_user_id, created_at, used_at)`, `links(guild, guid, name, discord_user_id, tag,
linked_at, via_collector)`, `link_blocks(discord_user_id, guild, guid)`, `link_confirms(id, discord_user_id, guild,
guid, name, tag, code, via_collector, created_at, status open|confirmed|rejected|expired, notified 0|1|2)`,
`link_user_state(discord_user_id, out_since)`. Only a confirmation by the Discord user creates a `links` row; "Not me"
adds a block.

**Requests while no collector is online (0.15.0, admin 2026-12-25).** Members keep what they hear in
`guilds["<clubId>"].linkKeep`: `{ code, tag, t, n }`, at most 200, 7 days, removed by a collector's `Y`; the member
who typed the code keeps it in `link.pending` (`n` = the character it was typed on). A `K` brings it to a collector
later. The collector's row then carries `t` = the time the code was typed, which the bot compares with the code's
lifetime, and `by` = who passed it on (absent when it was the member; the companion ignores `by`). The game vouches
for the sender of an `L`, not for the name inside a `K`: a `K` from somebody else counts only for a character in the
collector's member list below officer rank (rank index above 3). A collector also records its own `L`.
Since 0.16.0 the row of a passed-on request has the id `kept|…` instead of `link|…`.

**The matching key (0.16.0, admin 2026-12-29).** `/gl link CODE` answers with a key; entered in Discord it links the
character at once. A collector's addon makes a **weekly guild key** (`guilds["<clubId>"].linkKeys`: `{ id, s = secret,
t = made at, fresh? }`, at most 4, 28 days; `fresh` = not on the disk yet, not handed out). It goes to members with `J`,
never with the download, and to the bot as a `links` row `{ id = "key|<id>", t, k = "key", code = secret, tag = id, n }`
(upload type `link`; every collector that holds it sends it). Matching key = the first 8 bytes of SHA-256(`gl1|secret|
CODE|character name`, a hyphen in the name as a space), each byte modulo 32 as a letter of the code alphabet, shown as
`ABCD-EFGH`. The bot tries its guild members (`community/instant.py`; `link_tries(code, tries)`: 3 wrong keys close a
code for keys). Such a link has `links.via_collector = 'instant'`. It never replaces a link, never links ranks 0 to 3 or
an unknown rank. The request itself travels as before: from the character's own game (`link|…` or guild chat) it turns
the link into an ordinary one, or, with another user's code, that user's **Confirm** takes the character over. **Deploy
the bot before the companion**: an older bot skips `key` rows and they are not sent again.
`!link CODE` in guild chat goes the way of every chat line (section 5, `N`/`T`): the bot reads the last 3 days, each
line once (`link_chat_seen(guild, id, ts_utc)`), so text that arrives after the line still counts.

## 6b. The linking week (2026-12-25)

Bot table in the archive: `open_week(user_id, holds, sent, blocked, stopped, taken)` (`stopped`: unused), one row per person with the old
member role and no linked character. The website reads only `holds = 1` (such a person sees what a verified member sees
and changes nothing) and the bot setting `state` key `setup.week.ends` (unix seconds, shown in the banner). No table or
no row = nobody. Only the bot writes them; `/setup week end` sets every `holds` to 0. `links` is untouched: a person
who only looks never has a row there.

## 6c. Who is on the Discord server (2026-12-25)

Bot table in the archive: `server_members(user_id, since)`, one row per person (no bots) while they are on the server;
`since` = when the bot first saw them. Refreshed every five minutes from Discord's full member list, and at once when somebody
joins or leaves. For the website's sign-in. No table or no row at all = the bot does not know yet, not "nobody".

## 7. Loot outside the game (Amazing Hub's data, 2026-11-18)

Source: Amazing Hub's own SavedVariables file `AmazingHub.lua` (global `AmazingHubDB`, written by the game together
with `GuildLedger.lua`). The companion reads it from the same folder (off: `send_hub_data = false`). GuildLedger's own rows and `schema` are unchanged; nothing in the addon changes.

**Where the hub keeps it** (`AmazingHubDB["<Guild>-<Realm>"]`; keys starting with `_` and `_noguild-…` are skipped;
a realmless `"<Guild>-"` key (pack 0.6) is dropped when a `"<Guild>-<Realm>"` key of the same guild exists, because
`PackMigrate.lua` copied it there and it is stale (`companion.py` `rows_from_amazing_hub`); the guild is matched to GuildLedger's club by name, or the only guild in that file):

| Hub data | Fields read |
|---|---|
| `points` (guild pool) and `cores[<core>].points` (a raid core's own pool) | `mode` (dkp/epgp/council); `standings[<key>] = {name, class, current, earned, spent}`; `log[i] = {ts, key, name, delta, reason, author, kind}` (newest first, ≤ 500; the hub's own `op` IDs are not kept in the log) |
| `lootHistory[i]` (master-loot awards, newest first, ≤ 500) | `itemLink, itemName, quality, player, playerKey, timestamp, raid` (item ID from the link); `aw` = the `op` of a loot leader's award (section 5b, `lootaward`; the companion does not read it) |
| `guildWishlists[<lower name>]` (every member's synced list) | `name, class, wishlist[i] = {itemId, itemLink, order, isOffspec}` |
| `raidTracker.sessions[<startTime>]` | `instanceID, name, size, startTime, endTime, isGuildRaid, encounters[i] = {id, name, startTime, endTime, success}, players[<key>] = true` |

**Upload rows** (same file format as section 4, own files `…-loot.jsonl.gz`, counted in `rowcount`):

| `type` | Keys | ID / merge rule |
|---|---|---|
| `points` | `id, pool ("" = guild, else core name), t, member, name, delta, kind, reason, by` | `id = pool\|t\|member\|delta\|kind\|author\|sha1(reason)[:8]` (identical on every officer's client: the hub syncs the entries); insert-if-absent |
| `standing` | `pool, member, name, class, cur, earned, spent, mode, seen, alts: [name…]` (since 0.9.4: the player's other characters on this balance, from `points.config.packAlts = {[alt] = owner}`; a row without the key leaves it as it is) | key `(pool, member)`; a row with a newer `seen` (mtime of the collector's AmazingHub.lua) replaces it |
| `loot` | `id, t, member, name, item, item_name, link, q, raid` | `id = member\|item\|floor(t/300)`; also the same member+item within ±300 s is the same award (each officer's client stamps it on arrival) |
| `wishlist` | `member, name, class, items: [{item, name, ord, off}], seen` | key `member`; newer `seen` replaces the whole list |
| `raid` | `id, inst, name, start, end, size, guild_raid, bosses: [{id, name, ok, t}], players: [key…]` | `id = inst\|start`; a raid with the same instance and name starting within ±2 h is the same night: bosses and players are united, `end` grows |

`member` is the character name in lower case (whole name, never split). The companion re-uploads a standing or
wishlist only when its values changed, a raid when it grew. Since 0.5.4 the bot ignores row types it does not know
(counted, not rejected); **older bots reject a loot file** (only that file: loot travels in files of its own), so
deploy the bot first.

**Tables** (created by `bot/guildledger_bot/archive/loot.py` `ensure`): `points(guild, id, ts_utc, pool, member, name,
delta, kind, reason, author, first_collector, uploaded, posted)`, `standings(guild, pool, member, name, class,
current, earned, spent, mode, seen_at, uploaded, alts JSON)`, `loot(guild, id, ts_utc, member, name, item_id, item_name,
item_link, quality, raid, first_collector, uploaded, posted)`, `wishlists(guild, member, name, class, items JSON,
seen_at, uploaded)`, `raids(guild, id, instance_id, name, start_ts, end_ts, size, guild_raid, bosses JSON, players
JSON, first_collector, uploaded, posted)`; bot only in use: `wishes(guild, member, name, item_id, item_name, offspec,
added_by, added_at)` — wishes entered in Discord.

**Discord → game wishlist string** (`/wish export`): `GLW1:<character>:<itemID>[o],<itemID>[o],…` (`o` = off spec;
oldest first). Amazing Hub imports this line since 0.5.4 (`WishImport.lua`; the window is hidden since 0.9.0). The
bot registers `/wish` and `/wishlist` only with `[loot] wishlists = true`.

## 8. Hub data outside the game: professions, guild bank, alt links (PLAN_COMMUNITY phase X, 2026-11-26)

Same source and switch as section 7 (`AmazingHub.lua`, `send_hub_data`); the same guild keys and guild match.
Code: `companion.py` part 6 (reads), `bot/guildledger_bot/archive/hubdata.py` (merges). The rows are counted in `rowcount`; a
bot ignores a kind it does not know. Deploy the bot first anyway.

**Where the hub keeps it** (`AmazingHubDB["<Guild>-<Realm>"]`):

| Hub data | Fields read |
|---|---|
| `professions[<member key>]` | `src` ("addon": the member's hub sent it; "native": only the game's roster), `ts`, `profs[<skill line id>] = {rank, max, spec, recipes = {spell id…}, extra = {…}}` (a native line is `{}`) |
| `guildBank.tabs[i]` | `name, icon, ts, by, slots[<slot>] = {id, c, l?}` |
| `guildBank` money | `moneyNow, moneyTs, moneyBy` |
| `guildBank.ledger[i]` | `k` (tab, 0 = money), `t, ty` (d/w/m; money d/w/r/b/s), `n` (who), `id, c` (item, count), `g` (copper), `t2` (move: other tab) |
| `altSync.links[<alt key>]` | `main, author, ts, removed?, legacy?` |

A member key is `"<Name>-<Realm>"` (Forever names never hold a hyphen); `member` below is the name before the first
hyphen in lower case, `name` that name as written.

**Upload rows:**

| `type` | Keys | ID / merge rule |
|---|---|---|
| `prof` | `member, name, prof (skill line id), skill, max, spec, recipes [ids], extra [ids], src, seen` | key `(member, prof)`; a newer `seen` (the hub's `ts`) replaces; same `seen`: an `addon` row beats a `native` one |
| `bank_tab` | `tab, name, t, by, slots [[slot, item, count]…]` | key `tab`; a newer `t` replaces |
| `bank_money` | `t, copper, by` | one per guild; the newest `t` wins |
| `bank_log` | `id, k, t, ty, n, item, c, g, t2` | `id = sha1("k\|t\|ty\|n\|item\|c\|g\|t2")[:16]`, the n-th equal line in the ledger `…#n` (two equal deposits in one hour are two lines); insert-if-absent (the hub syncs its ledger, so every client holds the same lines in the same order) |
| `altlink` | `alt, main, author, t, removed, legacy` | key `alt`; a newer `t` replaces (`removed`: unlinked) |
| `signup` (0.9.0) | `member, name, at, off, rec` (the hub's sign-up record whole, `org.signups[key].rec`) | key `member`; a newer `at` replaces |
| `raidplan` (0.9.0) | `week, rev, at, by, plan, answers` (`org.plans[week].v` and `org.answers[week]`, whole) | key `week`; a higher `(rev, at)` replaces the plan; of the answers each raider's newest `t` per raid stays, whichever upload brought it (since 2027-01-01) |
| `raidstats` (0.9.0) | `rev, at, by, stats` (`org.statsDoc.v` whole) | one per guild; a higher `(rev, at)` replaces |
| `trainer` (0.9.4) | `spell, skill, seen` (`packSeen.trainer[spell]`, `packSeen.trainerAt`): the profession skill at which a trainer teaches a recipe | key `spell`; a newer `seen` with another skill replaces |
| `drop` (0.9.4) | `id, t, inst, iname, kind ("raid"/"dungeon"), enc, ename, npc, item, name, quality, exact` (`packSeen.drops[i]`, one row per item) | `id = "inst\|enc or npc\|item\|floor(t/300)"`; insert-if-absent, the neighbouring five minutes count as the same |

**Guild lists** (0.14.0, admin 2026-12-25; only from the game to the website). One table, `hub_docs(guild, kind, id, rev, at,
gone, rec JSON, uploaded)`; every row has `id, rev, at, gone, rec`; `rec` holds only the fields named here. The hub's saved
data does not change. `rev` is the hub's own revision (`sync.rev[<domain>][<key>]`). A bot before 0.14.0 counts and ignores them.

| `type` | From | `rec` | Merge rule |
|---|---|---|---|
| `calevent` | `calendar.events[id]`; `calendar.deleted[id]` (`gone`) | `title, when, size, note, kind, author, createdAt, canceled, rsvps {key: name, status, role, ts}` | higher `rev` (domain `event`) replaces; of the answers each member's newest `ts` stays; `gone` is final |
| `craftorder` | `craftOrders[id]` | `who, item, n, mode, tip, note, to, st, cr, ts, at` | newer `at`; same second: the later state |
| `bankreq` | `guildBank.requests[id]` | `who, item, n, note, st, by, ts, at` | as `craftorder` |
| `bankneeds` | `guildBank.needs`, whole, id `needs` | `needs {item: n, note, by, ts}` | higher `rev` (`gbankneed`, `needs`) |
| `poll` | `polls.list[id]` | `question, options, author, ts, closed, votes {key: option from 1}` | higher `rev` (domain `poll`) replaces the question; votes of all collectors together; of two different votes of one member the one from the file saved last counts (row key `seen`, from companion 0.16); `closed` is final |
| `bulletin` | `bulletin.messages`, whole, id `board` | `messages [id, text, author, ts, exp]` | higher `rev` (`bulletin`, `board`) |

| `wish` (2026-12-26) | `wishBook.lists[key]`, id = member | `w [item IDs, negative = off spec until 0.16.0]`, `r [item, time, ...]` (2026-12-29: soft reserves, only when the hub has any said) | newer `at` replaces; same `at`: the longer `w` |

What the website shows of them: `docs/dev/WEB_SPEC.md`. Who voted for what is never shown.

**`packSeen`** (0.9.4, docs/dev/archive/database-instructions.md), in the hub's guild data: `trainer[<recipe spell>] = skill`,
`trainerAt`, and `drops`, a ring of 300 `{ t, i (instance ID), n (its name), k ("raid"/"dungeon"), e (encounter ID, 0
none), b (boss name), c (creature ID, 0 none), x (1: the corpse is that boss's, or a creature's that is no boss; 0:
estimated from the last kill), items = { { id, quality, name }… } }`. Written by `TrainerSeen.lua` and `DropSeen.lua`.
`heard["<inst>:<enc>:<item>"]` (DropShare.lua, at most 2 000) is what other members told; it is not uploaded. Tables: `trainer_seen(guild, spell, skill, seen_at, uploaded)`, `drops(guild, id, ts_utc,
instance_id, instance, kind, encounter_id, encounter, npc, item_id, item_name, quality, exact, first_collector,
uploaded)`, and in the bot `item_sources` (worked out from `loot`, `raids` and `drops`;
`bot/guildledger_bot/collection/sources.py`).

**`raidDrops`** (0.13.0, admin 2026-12-15; `Features/Loot/RaidDrops.lua`), in the hub's guild data, on this PC (not uploaded; sent
only in a `report`, section 5b, whose rows an officer's hub adds with `by` = the reporter): every item of green quality or better that dropped in a raid, a ring of 1 500, newest last: `{ t (server time), i
(instance ID), n (its name), e (encounter ID, 0 none), b (boss), it (item ID), q (quality; missing until the client knows the
item), l (the item's name as seen), w (who got it; missing: nobody seen yet), c (count above 1) }`.

**`shared/catalog/seen.json`** (`/catalog export`, merged by `tools/build-catalog.py --seen`): `version` 1, `trainer
{spell: skill}`, `instances {id: {name, kind}}`, `encounters {id: {name, instance}}`, `sources [{item, instance,
encounter (0 = none), count, first, last, exact}]`, `items [{id, name, quality}]` (seen, but not in the game files).

**`shared/catalog/listed.json`** (by hand; admin, 2026-12-26): which boss drops what by public loot lists: `version` 1, `lists
{name: address}`, `drops [{instance, encounter (0 = trash), items [{id, name, by [list names]}]}]`. In
`Data/ItemSources.lua` such a source has 0 times seen; `items.json` marks an item known only from it `listed`.

**Tables** (`archive/hubdata.py` `ensure`): `hub_profs(guild, member, prof, name, skill, max, spec,
recipes JSON, extra JSON, src, seen_at, uploaded)`, `bank_tabs(guild, tab, name, read_at, read_by, slots JSON,
uploaded)`, `bank_money(guild, read_at, copper, read_by, uploaded)`, `bank_log(guild, id, ts_utc, stream, kind, who,
item_id, count, copper, tab2, first_collector, uploaded, posted)`, `alt_links(guild, alt, main, author, ts, removed,
legacy, uploaded)`, `raid_signups(guild, member, name, at, off, rec JSON, uploaded)`, `raid_plans(guild, week, rev,
at, by, plan JSON, answers JSON, uploaded)`, `raid_stats(guild, rev, at, by, stats JSON, uploaded)`. Discord use: phase
D4 (professions) and D5 (bank); the ledger goes to an officers' channel only. The raid records are kept whole (JSON as
the hub wrote them), so a later pack can read them back whatever it adds (admin, 2026-12-04).

**Plan format** (`org.plans[week].v`, `plan` kind and `raidplan` row): `week`, `mode`, `raids` (`id`, `size`, `gid`, `night`,
`lead`, `seats` = `{ k, r }`, `second`, `of`), `reasons`, `ev`. Since 0.11.0 (admin, 2026-12-15) a raid may carry `st` (its own
start hour 0-23 server time, where most of its members can come; without it `cfg.slotHour`; since 0.13.0 a raid's day runs
from 10:00 to 09:59, so 00 to 09 are the night after `night`, before that only 00 to 05) and `xt` (1-3: hours it could
run longer with all of them, for officers). An older client drops both when it reads the plan, so a plan republished by
an officer on an older pack loses them (its calendar events go back to the guild's time); the bytes stay within the
`plan` row's budget (two small numbers per raid). The draft's own marks (`pin`, `lock`, `fix`, `pins`) never travel.
Since 2027-01-01 `st` may also be an hour an officer set by hand: the same field, whole hours, every reader follows it.
Since 0.13.0 (admin, 2026-12-16) a raid may carry `hand` (true: a group an officer added by hand, whose players may hold a
seat in that size already); without it an older client shows the raid as any other. A second night made in the draft is the same
`second`/`of` raid as before (`id` = first night's id + "-2").
**Raid nights** (`org.nights[<raid id>]`, `night` message, `raidnight` row; admin, 2026-12-26; `Features/Raids/OrgRecord.lua`), officers'
clients only, 12 weeks: `{ id, w (week), size, at (the plan this night comes from), st, en (planned start and end, UTC), b, e (the group was
seen from / to; missing: nobody recorded the raid), gone (the plan that dropped the raid), rp (`{ [name] = time }`: members who reported it from the raid, 2027-01-02; not in the checksum, the bot and older hubs drop it), old (true: rebuilt from before the record existed), r = { [member key] =
{ p (first published with a seat), q, o (newest plan with / without the seat), h = { [time] = "y"/"n" } (every answer, ≤ 12), c (came), f, l
(seen first / last), on (online when the raid began), x = { s = "excused"/"came"/"noshow"/"declined"/"auto", at, by } (an officer's word; "auto" takes it back), y = { s = "u"/"s"/"o", at } (the reason given for a "no": something came up, the sign-up was wrong, another) } } }`. Facts only;
what they mean is worked out when read (`Record.Result`). Two records of a raid are joined field by field: earliest `p f b`, latest `q o l e gone`,
answers together, the later `x` and `y`. Row `raidnight`: `id, week, rec`, the same merge in `hubdata.merge_night`; table
`raid_nights(guild, id, week, start, rec JSON, uploaded)`. A bot that does not know the row counts and ignores it.
After 12 weeks a night becomes `org.oldNights[<raid id>] = { st, n = "key,key" (no-shows), c = "key,key" (came) }`, kept for good (admin, 2026-12-28; `OrgOld.lua`).
**Officers' settings** (`cfg`): `w_reliable` (after 0.15.0; 0 to 50, 8 by default; 0 = off): how much declines and no-shows take off in Propose; an older client drops it. `w_style` (0.13.0; -50 to 50, 6 by default; 0 = off): how strongly Propose puts players of the
same style together. An older client drops it; without it the default counts.
`remindDays` (after 0.15.0, admin 2026-12-26; 0 to 30, 2 by default; 0 = off): days after a sign-up was last confirmed until the player's hub
asks again. It sends nothing by itself; "still right" is an own Save (one member broadcast, one receipt), so with 2 days up to 110
raiders cost at most about 55 extra saves a day, inside the budgets of `org` and `seen` (section 5b).

**Sign-up format** (`org.signups[key].rec`, docs/dev/archive/organisation-instructions.md 8 A): `v` (1), `at`, `ok`, `r`
(roles "THD" in order), `l`, `e` (true: reserve lead), `s` (raids 1/2/4 added), `n`, `w` (7 states from the reset day), `d` (single dates, at most 20), `d2`, `d3`, `b`, `off`,
`f` (first signed up, unix seconds; kept through changes, new after a withdrawal; without it `at` counts). `h` (0.11.0,
admin 2026-12-15: the hours a player can raid, "FFTT" server time, from FF to TT o'clock, TT at or before FF = the next
day, one window for all days; odd values are dropped, the sign-up stays; older clients keep it as a future field).
`b2`, `b3` (0.13.0, admin 2026-12-15): the second and third guild member the player would like to raid with, as `b` (names,
2-48 characters; an odd one is dropped, the sign-up stays). An older client keeps and passes them on, but its Propose counts
`b` alone.
`m` (0.13.0, admin 2026-12-16): how the player likes to raid, "C" competitive, "R" relaxed, "CR" both; missing or both = no
preference. `x` (0.13.0): the name of the officer who changed the sign-up, or with `off` took the player off it; the player's
next own Save drops it. Odd values of both are dropped, the sign-up stays. Older clients keep and pass both on as future fields.
`d2`, `d3` (after 0.16.1, admin 2027-01-02: 60 single dates instead of 20): the nearest 20 dates are in `d`, the later ones here as text: the first
day's key, then one letter a day (`W C B N`, `-` = a day without an answer of its own), at most 52 days each: `"20270210W--N"`. Only set with more than 20
dates. A client up to 0.16.1 refuses a sign-up with more than 20 dates in `d`; this way it takes it, counts the nearest 20 and passes the two on as future
fields. An odd one is dropped, the sign-up stays. Written by `Org.SplitDates` and the website's `raidweek.split_dates`, one test for both.
`web` (0.14.0, admin 2026-12-25; true): saved on the guild website. The member's hub takes such a record from an officer's relay
as it takes one with `x`; the next own Save drops it. A client up to 0.13.0 keeps and passes it on, but its own member's hub
does not take the sign-up over: it goes on showing the older one.
`p` (after 0.15.0, admin 2026-12-26; 0 to 3): how much the player wants to raid on this character, 1 first choice, 2 also good, 3 only if
needed, 0 not raiding; missing = 1. `a1` to `a5`: the player's other characters, `"<p><roles> <name>"` ("2T Alto", "0 Alto"; ≤ 60 characters, the
sign-up of an older client has none). The characters the alt links join are one player and read together (`Alts.Merge`): the newest record gives
the shared fields (`at ok s n w d d2 d3 h b b2 b3 m l e x web`), the earliest `f` counts, and for each character the newest word on it gives `r` and `p`, its
own record before a sibling's at the same moment. A name that is no linked character of the sender is ignored. Odd values are dropped, the
sign-up stays. Older clients keep all six and pass them on as future fields, and plan each character by its own record.
The website reads and writes them the same way (`web/amazing_web/alts.py`); a save there writes one record per character.
`w_prio1`, `w_prio2`, `w_prio3` in `cfg` (6, 3, 0): what a seat for such a character adds; only the difference to `w_prio1` counts.
Compatibility rules (Org.lua): a reader takes any `v` ≥ 1 by these fields; plain fields it does not know (up to 8,
numbers, booleans, text ≤ 60) are kept and passed on, so an older client never drops what a newer one added. A new
meaning for an existing field needs a new field name instead. The account's own sign-ups are also kept in
`AmazingHubDB.orgMine[<guild db key>]` and restored after a reset of the guild's data.

## 9. Addon error reports (0.8.0, 2026-11-30; docs/dev/archive/compat-instructions.md 9.2 and 12)

Message `E` (section 5): `E TAB sig TAB feature TAB version TAB addonSet TAB others`. `sig` = 8 hex, the same on every
client for the same error (a hash of the message with numbers and quoted text taken out, plus the first stack line
of our own code); `feature` ≤ 24 characters `[A-Za-z0-9_.-]` (a hub file name such as `Minimap`, or `GL.<where>` for
GuildLedger); `version` the pack version; `addonSet` 8 hex, a hash of the sender's loaded addon list; `others` up
to 3 addon folder names (≤ 32 characters each, comma separated) found in the error's stack. **Never** message text,
character names or chat.

Collectors keep what they hear in `guilds["<clubId>"].beacons` (ring buffer, 500): `{ id = sig|w|day, t, sig, f, v,
s, x (others, comma separated), w }`, where `w` = 8 hex hash of the sender's name (members are counted, not named).
Every client also keeps its own errors in `GuildLedgerDB.errs` (50 kinds: sig, where, msg with double-quoted text
blanked, stack, n, first, last, ver, build, foreign) and Amazing Hub in `AmazingHubDB.compat.errors` (100 kinds, same
idea) and `AmazingHubDB.compat.strikes` (self-repair, CompatLadder.lua). Neither is uploaded.

Bot: table `beacons(guild, id, ts_utc, sig, feature, version, addon_set, others, sender, first_collector,
uploaded, PRIMARY KEY(guild, id))`, insert if absent (`bot/guildledger_bot/archive/beacons.py`). Upload row type `beacon`
(keys t sig f v s x w) in the same files as hub rows. The bot's daily `#gl-ops` report lists the day's signatures by
the number of members, with the other addons most of them had ("`0a1b2c3d` Minimap: **14** members, 13 of them with
FarmHud").

## 10. The website's way into the game: `GET /api/drop` and `Inbox.lua` (0.14.0, admin 2026-12-25)

Website (`web/amazing_web/drop.py`) -> companion of an officer (`companion.py` part 8) -> the hub's `Inbox.lua` ->
that officer's hub (`Features/Raids/OrgInbox.lua`) -> the guild (section 5b). One connected officer serves the whole guild.

**The key.** `web.db` `companion_keys(user_id, name, hash, created, used)`: one per officer, made on the website (Officers >
Companion), stored as a sha256 only. The website hands it out as the file `website.toml` (`url`, `key`); the companion moves it into its `config.toml`. A secret,
never logged, never committed. `Authorization: Bearer <key>`; 401 = unknown key, 403 = no officer (any more), 429 = too many
wrong keys. After 401 or 403 the companion empties `Inbox.lua`.

The `config.toml` in the bot's officer package has a key too: the bot table `website_keys(user_id, name, hash, created)` in the archive,
same rules, new with every package. Of a person's two keys the later `created` works; taken back on the website = a row in
`companion_keys` with the hash `taken back <user id>`, later than both. `/collector remove` deletes the bot's.

**The answer** (JSON; the companion writes the same as plain Lua data into the one global `AmazingHubInbox`):

| Key | Content |
|---|---|
| `v` | 1. A reader takes no other version |
| `at` | when the website answered; a new `at` alone does not rewrite the file |
| `guild` | the guild's name: a character of another guild takes nothing |
| `signups` | list of `{ k = "Name-Realm", r = the sign-up record of section 8, with web = true }` |
| `plans` | list of `{ rev, at, by, v = the plan of section 8 }`; the sizes in `reasons` are text ("20"), the hub makes them numbers; `v.ev` only when the game made calendar events for these raids before |
| `answers` | list of `{ w = week, id = raid, k = "Name-Realm", a = "yes"/"no", t }` |
| `wishes` (2026-12-26; an older website has none, an older companion or hub ignores it) | list of `{ k = "Name-Realm", at, w }`, the wishlist of section 5b |

**What waits.** Worked out at each call, nothing is queued: website sign-ups newer (`at`) than the archive's (`raid_signups`)
and at most 30 days old; published weeks (this one and the next eight) newer (`at`) than the archive's (`raid_plans`); seat answers
newer than the archive's. So an entry disappears once a collector's upload shows that the game has it, and any number of
companions may ask. Only characters in the guild; a member's own sign-up needs a linked character, one an officer entered (`x`)
does not. A week whose revision the game already passed gets the next higher one, and keeps it. The website's switches
`signup_to_game` and `plan_to_game` (weeks and answers) empty their lists.

**Merging in the hub.** Sign-ups: `Org.Store` (newer `at`). Weeks: `Plan.FromWebsite` (`Org.DocNewer`, and not when the one held
was published later). Calendar events it makes are named `p<raid id>.<rev>`, so two officers who did not hear each other make
the same event. A member's client takes only this account's own sign-ups and passes nothing on but its member data.

Wishlists (2026-12-26): a list changed on the website is newer (`at`) than the archive's (`hub_docs`, kind `wish`) and waits until
the game has it; switch `wishes_to_game`, off at first. In the hub: `Wishes.FromWebsite`, then `lists` to the guild.

**The bot writes answers too** (admin, 2026-12-28; `bot/guildledger_bot/community/raidweeks.py`). The buttons "I'll be there" /
"Can't make it" in Discord put a row into the website's `web.db` `answers(week, raid, member, a, at)`, exactly as the website does:
`member` = the name before the hyphen in lower case, `a` = `yes`/`no`, `at` in unix seconds, one second later than the game's answer
when that lies up to 5 minutes ahead; key `(week, raid, member)`. The bot also reads `plans`, `answers`, `users.notify` (`"dm": false`) and
`settings` (`sw_plan_to_game`), and expects `web.db` beside its own database. It writes nothing else there.

Not sent: craft orders, polls and events (admin, 2026-12-25).

## 11. Members' companions: `POST /api/upload` (admin 2026-12-31)

Member's companion (no `upload_link`, only a website key) -> website (`web/amazing_web/pages/companion.py`) -> `web.db`
`member_uploads(id, user_id, at, data)` -> the bot's posting round (`bot/guildledger_bot/collection/members.py`), which deletes the row after
taking it. The body is the file of section 4 (gzip, JSON lines), without the message; `Authorization: Bearer <key>` as in section 10.
Answers: 200, 400 no gzip, 401 unknown key, 403 not on our Discord, no linked character in the guild or the switch `member_upload` is off,
413 above 1 MB, 429 too many (120 an hour, 40 not yet taken).

**Who is believed about what.** The Discord account comes from the key, its characters from `links` + `members.in_guild`; never from the file.

| Kind | What the bot does |
|---|---|
| `signup`, `wish`, `prof` of an own character | checked field by field, then merged as in section 8 (the newer one wins). A sign-up with `x` is an officer's and dropped. A time more than 10 minutes ahead is not taken |
| `chat` (stream `g`, with text, at most 14 days old, no `!link`), `bank_tab`, `bank_money`, `bank_log`, `drop` | into `unconfirmed`, never into the officers' tables |
| everything else, and every `gone` | dropped |

`unconfirmed(guild, kind, id, user_id, name, t, received_at, rec JSON)`: at most 5000 rows a person, 30 days. After every upload `settle` removes
what the officers' tables have (same id) or know newer (bank tab, money). A chat line that an officer's game saw without its text
gets it (`relayed_by` = the member) if the author matches and all members say the same. Only the website shows `unconfirmed`, marked; Discord and the game never get it.
An officer's own live text replaces one that was passed on (`archive/store.py`, `_chat`).

`from_members(guild, kind, member, at)`: a sign-up or wishlist the archive has from the member's own companion only. `/api/drop` goes on handing
it to officers' companions until an officer's upload has that `at` or a later one.

**`GET /api/drop` for a member's key:** `signups` and `wishes` of their own characters, no `plans`, no `answers`. For everybody there is `characters`
(names of the key owner's characters in the guild): a member's companion sends `signup`, `wish` and `prof` rows of these only. It is not written into `Inbox.lua`.
