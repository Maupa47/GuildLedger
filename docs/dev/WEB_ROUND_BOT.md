# Website, bot round: instructions

For Claude Code, after the website (`web/`, pull request "The guild website") is deployed and the admin has looked at
it. The admin's decisions of 2026-12-24 (`DECISIONS.md`, concept decisions 2, 5, 8 to 11, 14, 17) are taken; where
this file says **ask**, the detail is not decided. Plan first, show the plan, wait for the go (CLAUDE.md working
style). One pull request per phase; the bot is deployed after each (`docs/collection/ADMIN.md`).

## What exists

- The website reads the archive read-only and owns `web.db` (`web/amazing_web/db.py`, `docs/dev/WEB_SPEC.md` 5).
  Both programs run as user `guildledger` on the same server; `web.db` is SQLite in WAL mode.
- The bot does not import `amazing_web` (separate venvs). The contract between them is **tables in `web.db`**. Before
  phase B1, write that contract into `shared/schema.md` as a new section ("Website tables the bot uses") and keep it
  the only place where the formats are described. The bot gets one new setting, `[web] db_path` and `base_url`, in
  its own `config.toml`; without it every website feature of the bot stays off.
- Website switches that wait for this round (`/admin`): `discord_mirror`, `discord_write`, `dm_notifications`,
  `raid_channels`. Each phase ends with the admin switching its switch on.

Tables the bot touches (all exist, all empty):

| Table | The bot | Format |
|---|---|---|
| `login_links` | inserts | `hash` = sha256 hex of a token from `secrets.token_urlsafe(24)`, `user_id` (Discord id), `name`, `created`, `expires` (unix seconds), `used` NULL, `by` NULL. The link is `<base_url>/auth/link/<token>`; the website checks `expires` and uses it once |
| `notifications` | reads, sets `dm` | rows with `dm = 0`: `user_id, at, kind, title, text, url` (`url` is a path on the site). `dm` = 1 sent, 2 could not be sent |
| `users` | reads | `notify` JSON: a kind set to `false` is not wanted; `"dm": false` = no Discord messages at all |
| `discord_presence` | replaces | `user_id, name, status ("online"/"idle"/"dnd"), activity, voice (channel name or NULL), at`. The website shows rows younger than 15 minutes |
| `discord_channels` | replaces | `id, name, kind ("text"/"announcement"/"raid"), sort, writable 0/1, min_level` (3 = verified member, 5 = officer). For a raid channel the website must show it only to that raid's members: **add a column** `raid` (the plan's raid id) and filter in `pages/community.py` `discord()` |
| `discord_messages` | inserts, trims | `id` (Discord message id), `channel_id, author_id, author, avatar, at, text, attachments` (JSON list of addresses). Keep the last 200 per channel |
| `outbox` | takes | rows with `taken = 0`: `kind = "discord_post"`, `key` = channel id, `payload` = `{"user_id", "name", "text"}`; set `taken = 1` after posting. Its only kind: the way into the game needs no queue (`shared/schema.md` 10) |
| `roles` | reads, may insert | `role = "guest"`, `note` = the guest's character: the website's own guest list (phase B5 makes the bot's `guests` table the one source) |

## Phases

**B1. Sign-in links and link reminders** (decisions 5 and 10)
- `/web` and an "Open the website" button in the sign-up's pinned post: an ephemeral answer with a one-time link
  (5 minutes). Refuse for users the website would show nothing to (no claim, no link, no guest).
- Link reminders: a private message once a day to members who passed the sign-up's check and have no linked
  character, with a fresh code and the line to copy (`/gl link CODE`, or `!link CODE` in guild chat). Decided: daily,
  without an end. **Ask**: a "stop reminding me" button (recommended: yes, it only stops the messages); what happens
  when private messages are blocked (recommended: one mention in the welcome channel, once).
- Needs the Server Members Intent (Developer Portal > Bot), already optional in `client.py`.

**B2. Notifications as Discord messages** (decision 17)
- **The raid part is built (2026-12-28)** outside the `notifications` table: `community/raidmessages.py` (one message per
  week and person, a reminder a day before, the buttons, `answers`). Leave the kind `answer` out here, or people hear twice.
- A loop every minute: unsent `notifications`, respect `users.notify`, send as a private message with a button to
  `<base_url><url>`, mark `dm`. Never more than one message per member per ten minutes: gather.
- The reminder one hour before a raid for seats without an answer is new here (the website only does the one a day
  before, `web/amazing_web/jobs.py`); give it the "I'll be there" / "Can't make it" buttons, which write the
  website's `answers` table (`week, raid, member, a, at`).

**B3. Discord on the website** (decision 8)
- Presence: needs the Presence Intent. Write `discord_presence` every two minutes for members with a link.
- Mirror: announcements, the guild chat channel and raid channels into `discord_channels` / `discord_messages`
  (message content intent is already on). Edits and deletes must follow. No private channel, ever: the channel list
  is a setting (`/setup web channels`), not "everything the bot can read".
- Writing: `outbox` `discord_post` goes out through a webhook of that channel under the member's name and picture,
  with "(from the website)". Mentions off (`NO_MENTIONS`), the guild's usual length limit, and a rate limit per member.

**B4. A channel, a voice room, a role and an event per raid** (decision 9)
- **Built 2026-12-28**, `community/raidweeks.py`, `raidrooms.py`, `raidrooms_ui.py`; differs from the plan below (admin, 2026-12-28):
  no Discord event, seats only (no backups), `/setup raidrooms` instead of the website's switch `raid_channels`. The website does
  not show the messages (phase B3), so they are gone with the channel.
- Source: the published week, the newer of the archive's `raid_plans` and `web.db` `plans` (`state = 'published'`),
  exactly as `web/amazing_web/archive.py` `Guild.plan` chooses.
- At publishing: text channel under a "Raids" category, a temporary role for seats and backups, the line-up post
  (the bot's raid post of 0.13.0 moves here), a Discord event. On a changed seat: role and a line in the channel.
  One hour before: the voice room. Two hours after the end: voice room gone. 48 hours later: text channel gone; its
  messages stay in `discord_messages` for the raid's members.
- Needs the permissions Manage Channels, Manage Roles and Manage Events for the bot's role, and its role above the
  temporary ones. "Public Bot" in the Developer Portal can be switched off.
- **Ask**: the category's name and whether guests get the raid's role (recommended: yes, that is their way in).

**B5. Guests** (decision 11)
- An officer's approval in Discord creates the link for a guest (no code in game). The bot's `guests` table becomes
  the one list; the website's manual guest list (`roles`, Officers > Raid guests) then only shows it.
- Guests without the addon: the Guest role and the one guest voice channel, nothing on the website.

**B6. The upload door** (decision 2; replaces "the server opens no port" of 2026-11-11 for the website's port only)
- `POST /api/upload` on the website with a personal key, taking the same upload file as `#gl-ingest`
  (`shared/schema.md` 4), stored in a spool folder the bot's ingest reads. The companion gets a mode `web`. Officers
  keep theirs; members may install the companion too, then their own sign-up, professions and orders arrive at their
  own logout. Size limits, a key per person (revocable in `/admin`), no listing of anything.
- Built 2026-12-25 with the addon round: `GET /api/drop` and the personal keys (`companion_keys`, `shared/schema.md` 10; for
  officers only). The upload uses the same key.

**B7. Small things**
- Gallery import from one Discord channel the admin names (decision 14): pictures posted there are fetched and stored
  like an upload (re-saved, `media` row with the poster's name).
- Bot answers and posts get a button to the matching page (raid, item, character).

## Rules that matter here

- Rule 8: the bot never logs a token, a sign-in link or `web.db` content; tests use synthetic data. The website's
  tests build a guild with `amazing_web/demo.py`: reuse it for the bot's new tests.
- A sign-in link is as good as a password for 5 minutes: ephemeral answers or private messages only, never a channel.
- The website stays usable when the bot is down, and the bot when the website is: every read of `web.db` is
  "table missing or file missing = feature off", as `DB.a()` does for the archive.
- New Discord checks go into `docs/dev/checks/discord.md` as numbered rounds; list them in the phase's summary.
