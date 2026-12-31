# The guild website: specification and build plan

Decided by the admin on 2026-12-24 (concept "Guild website concept", all 22 decisions as recommended; the rows are in
`DECISIONS.md`). This file says what the website is, how it is built and what waits for the bot, companion and addon
rounds. Code: `web/`. Guides: `docs/web/`.

## 1. What it is

A members' website at `https://amazing-forever.com` that shows what the addon and the bot already collect, and lets
members do the things that need no game client: sign up for raids, look up crafters, read guides, share pictures.
It runs on the bot's server as a second service and **only reads** the bot's archive. Everything the website itself
stores lies in its own database.

## 2. Shape

| Part | Choice | Why |
|---|---|---|
| Server | Python 3.11+, Starlette, Jinja2 templates, uvicorn | same language as bot and companion; no build step on deploy |
| Browser | plain CSS and small JavaScript modules, no framework, no bundler | nothing to compile; works without JavaScript for reading |
| Archive | the bot's SQLite file, opened read-only (`mode=ro`) | the website can never damage the archive |
| Own data | `web.db` (SQLite, WAL) beside the archive | sign-ins, drafts, guides, gallery, settings |
| Settings | `/etc/guildledger/web.toml` (never the bot's `config.toml`) | rule 8 |
| Service | systemd `guildledger-web`, user `guildledger`, `127.0.0.1:8137`; Caddy passes the domain on | no new open port |
| Code on the server | `/opt/guildledger/web-src` and its own venv `/opt/guildledger/web-venv` | the bot's deploy replaces `/opt/guildledger/src` and must not take the website with it |
| Files | uploads in `/var/lib/guildledger/web-files/` | pictures with real names never enter the repository |
| Backup | `guildledger-web-backup.timer`, daily, `web.db` only | the gallery's pictures are not in it |

The concept named SvelteKit for the browser side. The build uses server-rendered pages instead: one language, no Node
on the server, a deploy is "copy and restart". The look and the features do not change.

## 3. Access levels

**The door (2026-12-25, the admin: "only people that are already on the server should be able to get to the actual interface of the page").** Three states before any level counts:

| State | Sees |
|---|---|
| not signed in | the welcome page with "Sign in with Discord" (`/`, `/signin`) and `/privacy`. No invite, no form, no guild data, no picture. Every other address redirects to the sign-in |
| signed in, not on our Discord server (`Ctx.outside`) | `/` with the invite (switch `invite_outside`) and `/join` (switch `applications`); level 0 everywhere else, whatever the bot's tables say |
| signed in and on the server | the website by level; without a character yet (level 0): the page "One step left" |

"On the server" is `core.on_server`: the bot's table `server_members` (`shared/schema.md` 6c) decides when it has rows. While it is missing or empty the answer is "the bot knows this account" (level 1 or more, or the linking week) and no row in `signup_left`. A Discord id in `admins` is always in. It is asked on every request, so leaving the server closes the website at the next click. Without a sign-in only these answer: `/`, `/signin`, `/privacy`, `/auth/…` (Discord and the one-time link), `/calendar/<key>.ics`, `/api/drop` (a companion's key), `/api/pulse`, `/static`, `/robots.txt` (which allows the first page only). An application carries the Discord account (`applications.user_id`, `web.db` schema 4): one open application per account, two a day, three an hour per address.

The linking week (2026-12-25): a person the bot lists in `open_week` has level 3 (verified) to look at, with a banner,
and `Ctx.looking` set: every POST except signing out, their own look and settings, columns, Home and notifications is
refused in `page()`. `/loot/wishlist` and `/raids/signup` need a character and say so.

| Level | Who | How the site knows |
|---|---|---|
| 0 Public | nobody on the website proper: see the door | not signed in, or not on the Discord server, or no character named |
| 1 Guest | approved raid guest | bot table `guests`, or granted on the site by an officer |
| 2 Member | Discord member who named a character, not yet linked in game | bot table `claims` |
| 3 Verified | linked character that is in the guild | bot tables `links` + `members.in_guild` |
| 4 Raid lead | verified and named as raid lead | `web.db` `roles` (later also the hub's leads) |
| 5 Officer | a linked character of guild rank 0 to `officer_max_rank` (3) | `members.rank_index` |
| 6 Admin | Discord ids in `web.toml` `admins` | settings file |

Sign-in: "Sign in with Discord" (OAuth2, scope `identify`) or a one-time link (`/auth/link/<token>`, 15 minutes, one
use; made by `python -m amazing_web link <discord id>` now and by the bot in the bot round). A session lasts 30 days
and is renewed while used. Cookies: `HttpOnly`, `Secure`, `SameSite=Lax`. Every form carries a CSRF token.

## 4. Pages

Before the door: `/` (the welcome page), `/privacy`. For a signed-in account outside the server: `/` (picture, crest, counts without names, how to join, the invite) and `/join` (application form).

Signed in (level in brackets):
- `/home` (1) widgets, each member's own choice, order and width (`/home/arrange`; `pages/home.py` `WIDGETS`): next raid and my seat, what waits for me, sign-up, points, readiness, bulletin, activity, guild chat, next event, my raids, craft orders, my loot, guild pulse, guild bank. A widget keeps its page's level and switch.
- `/roster` (3): a click on a column's title sorts; "Columns" = which columns and their order, each member's own (`pages/roster.py` `COLUMNS`: class, level, rank, professions, raids, last seen, points, main and alts, joined; Discord link for officers). `/c/<name>` (3; guests see their own): characters, picture and gear from Blizzard, professions, points, loot, raids, alts, badges.
- `/chat` (3) the in-game chat archive: the guild channel for every verified member, every other stream (officer, Discord, other) for officers only; a line from an alt names the main (decision 2026-12-25).
- `/raids` (1) this week and the next: published plan, my seat and answer; `/raids/signup` (1) the sign-up; `/raids/history`, `/raids/<id>` (3); `/raids/picture` (5) the week as a picture for Discord (2026-12-28); `/raids/builder` (4) roster builder with the planner and live weights.
- `/loot` (1 own balance, 3 all) standings; `/loot/history` (3); `/loot/wishlist` (3; `?for=` a character, the lists of others behind the switch `wishlist_all`, off = officers only; filters `raid`, `boss`, `slot`, `wear`, `same`, `q`, rules in `wear.py`); `/items`, `/item/<id>` (1) item database with sources, crafters, bank stock, winners.
- `/crafts` (3) who crafts what; `/crafts/orders` (3) craft orders.
- `/bank` (3) tabs and gold; `/bank/log` (5).
- `/calendar` (1) raids and events; the calendar feed (`/calendar/<key>.ics`) as a subscription (`webcal://`), as an "Add to Google Calendar" link and as a file to download, because not every phone browser hands `webcal://` to a calendar app.
- `/feed` (3) guild feed. `/guides`, `/guides/<slug>` (1) guides; editing (4).
- `/gallery` (3) pictures and video links. `/hall` (3) hall of fame and badges. `/polls` (3). `/review/<year>` (3).
- `/discord` (3) who is online, announcements, mirrored channels (filled by the bot round).
- Search: the magnifier or Ctrl+K (1; `/api/search`). A page's own search field (Crafts, Bank, Items, Chat) previews its results while one types (`/api/suggest?in=<page>&q=`, script `suggest()` in `app.js`, field `data-suggest`): each kind keeps its page's level, the chat its channels (members: the guild channel only); Enter without a chosen row is the page's normal search.
- Orders that hold (2026-12-25): the chat and Home's chat widget start with the newest line ("Older" at the bottom); a profession's card on Crafts starts with the member who knows the most recipes; the roster's Professions column lists main professions only (the character's page lists all); on a phone the roster keeps every chosen column and scrolls sideways with the name column fixed. `/me` (1) look, language, notifications, privacy, sessions. `/notifications` (1).
- `/officer` (5) cockpit: applications, guests, sign-up coverage, link state, inactive members, collectors, addon errors, notes.
- `/admin` (6) switches, landing picture and texts, roles, one-time links, Blizzard check, audit log.

## 5. Data the website owns (`web.db`)

`users` (Discord id, name, avatar, look, colours, privacy, birthday, notification choices, calendar key, and `prefs`:
the member's own roster columns and Home widgets as JSON, schema 2; `db.py` `_migrate` adds the column to an older file), `sessions`
(only the token's hash), `login_links` (hash, one use), `oauth_states`, `roles` (raid lead, website guest),
`settings` (switches, texts, the landing picture), `audit`, `signups` (website sign-ups, the hub's `rec` format),
`plans` (a draft and a published week, the hub's plan format), `answers`, `events` and `event_rsvp` (calendar),
`orders` (craft orders), `bank_requests`, `wishlists` (one per character: `member, user_id, at, w`; the old `wishes` is only read once, to fill it), `guides`, `guide_history`, `media` and
`media_likes` (gallery), `polls`, `poll_votes`, `notices`, `notifications` (the bell), `applications`, `notes`
(officer notes), `awards`, `blizzard_cache`, and for the bot round `discord_presence`, `discord_channels`,
`discord_messages` and `outbox` (changes waiting for Discord); `companion_keys` for the way into the game.

Formats that also exist in the game (`signups.rec`, `plans.plan`) are stored as the hub writes them and as the bot
archives them (`shared/schema.md` 8, "Sign-up format" and the `plan` row), so the later rounds can pass them on
without translation.

## 6. Who owns what, and what waits

The game stays the source for roster, bank, loot, points and attendance. The website is the source for guides,
gallery, polls, calendar events, craft orders and applications. Sign-ups and raid plans exist on both sides: the
newer one counts (`at`, then `rev`).

The website sends sign-ups, published weeks and seat answers into the game through an officer's companion; nothing
goes to Discord before the bot round. Each of these
sits behind a switch in `/admin` and says so on the page:

| Switch | Off (now) | Needs |
|---|---|---|
| `signup_to_game` | a website sign-up shows on the website and in the builder only | built 2026-12-25: an officer's companion with a key (`/officer/companion`, `/api/drop`; `shared/schema.md` 10) |
| `member_upload` | members get no companion, `/api/upload` refuses | built 2026-12-31: `shared/schema.md` 11 |
| `plan_to_game` | a website-published week shows on the website only | same |
| `discord_mirror` | the Discord page shows a notice | bot fills `discord_presence`, `discord_messages` (bot round) |
| `discord_write` | no write box | bot posts through a webhook (bot round) |
| `dm_notifications` | notifications stay in the site's bell | bot sends the DMs (bot round) |
| `raid_channels` | none | bot makes channels, roles, events (bot round) |
| `blizzard` | pictures and gear hidden | the key in `web.toml`; first contact on the server |
| `auctions` | page hidden | checked Blizzard auction data |
| `gallery_upload`, `polls`, `orders`, `applications` | on | nothing |
| `invite_outside` | on: a signed-in account outside the server sees the invite | nothing |

**From the game, shown only** (2026-12-25; `gamelists.py`, the archive's `hub_docs`, `shared/schema.md` 8 "Guild lists"), for verified
members and up: calendar events (without those of the published raids), open craft orders and one's own, bank needs, polls as
counts, running notices on Home; bank requests for officers and whoever asked.

## 7. Blizzard

`blizzard.py` asks `oauth.battle.net` for a token and reads, with namespace `profile-forever-eu`: the character
(`/profile/wow/character/<name>[-<surname>]`), `/equipment`, `/character-media`; and the guild roster. Answers are
kept in `blizzard_cache` (6 hours; a failed call is kept 30 minutes). Nothing about these answers was measured from
the build machine (its network cannot reach Blizzard): parsing is tolerant, and `/admin/blizzard` shows the raw
answer of a test call so the first contact on the server can be checked and the parser corrected.

## 8. Looks

Two looks, as in the hub: **Classic** (leather, parchment, gold; default) and **Modern** (flat, dark). Colours are CSS
variables on `<html data-look>`. Modern takes a base and an accent colour of the member's choice, worked out as the
hub does (`UI/Style/ModernColours.lua` `Tint.Tokens`, mirrored in `looks.py`, tested on the same cases).

Classic follows the hub's window (`static/css/classic.css`, every rule scoped to `data-look="classic"`): the hub's own
parchment and leather, its cut-corner pieces as `border-image` for cards, wells, buttons and section bars
(`static/img/classic/*.png`, copied from `addon/AmazingHub/Media/*.tga` by `tools/web-art.py`; a test fails when a
copy is stale), yellow text on buttons, black sunk fields. Blizzard's font and frame art are not ours to hand out
(decision 2026-12-25): one free look-alike font, Philosopher (OFL), for all Classic text, and the metal line, the red
main button and the tabs drawn in CSS. Modern: IBM Plex Sans and Mono (the hub's).

One shape in Classic (decision 2026-12-25): corners cut at 45 degrees. Boxes that are not one of the hub's pieces
are listed once in `classic.css` ("one shape"): the corners are clipped and the line along each cut is a small
gradient in the colour `--edge`, which is also the border's colour; a state changes `--edge`, `--k` (the cut's size)
or `--fill`, never the border or the background picture. A new kind of box joins that list. A test fails on any
rounded corner in `classic.css`. The emblem (`static/img/crest.svg`) is the flag alone, drawn by us; the app icons
are rendered from it. A character's picture from Blizzard is a wide sheet with the figure small in its middle: the
page shows it enlarged in a window between the gear columns (`parts.css` `.render`, `--doll-zoom`).

Layout (`static/css/base.css` "frame"): every page sits in one block of at most `--frame` (1500px), centred; the top
bar's content and the side menu belong to the block, not to the window. From 1180px the full side menu, from 900px
icons only, below 900px the bottom bar of the phone view (a centred strip above 560px); the phone's own rules
(hidden columns, round search button) start below 760px. Table cells never break inside a word.

## 9. Rules kept

- Rule 8: tests and the demo use synthetic data (`amazing_web.demo`). Pictures with names live on the server only.
- The website never reads `bot/config.toml` or `companion/config.toml`.
- Nothing here changes a saved key, a schema number or a message format (rule 6). The later rounds do, with decisions.
- The in-game chat archive: the guild channel for verified members, every other stream for officers only (decision 2026-12-25).
- No copied guide text: guides are our own words, videos are embedded from their host, other sites are link cards.

## 10. Later rounds (instruction files)

- `docs/dev/WEB_ROUND_BOT.md`: sign-in links and link reminders from the bot, notifications as Discord messages,
  Discord presence and channels on the website, a channel, voice room, role and event per raid, the guest route,
  (the upload door for members' companions: built 2026-12-31, `shared/schema.md` 11).
- `docs/dev/WEB_ROUND_ADDON.md`: the drop box in our own format, what the hub takes from it (website sign-ups,
  plans, wishes), new upload rows (calendar, craft orders, bank requests, polls, notices), the in-game checks.

## 11. Tests

`python -m pytest web/tests -q`: Starlette's test client on a synthetic guild (`amazing_web/demo.py`, built with the
bot's and the companion's own table definitions). Every page is requested at every access level; forms are posted;
the planner must be the repository's (`tools/roster-sim/solver.py`), and Modern's colours are compared with the
numbers the hub's `ModernColours.lua` gives (run under Lua). CI runs them with the other four test folders.
In-game and on-server checks: `docs/dev/checks/web.md`.

## 12. In the concept, not in this build

Named in the concept and left out here, each for a later round or a decision of its own:

| Left out | Why |
|---|---|
| Push notifications to the phone | the bell and (bot round) Discord messages cover it; push needs keys and a subscription store |
| 3D character model | the concept's own "later experiment" (decision 12) |
| Auction prices | Blizzard's auction data for Forever is unmeasured; the switch exists, the page does not |
| Roster, rank and level read from Blizzard | the archive already has them from the game; Blizzard is used for picture and gear only |
| Gallery import from a Discord channel | bot round |
| Availability heat map, raid briefing with "read" ticks, "what I still need", class corner | not built; the sign-up coverage in Officers and the wishlist cover the daily need |
| Officers award or charge points on the website | decision 4: show only, until the route into the game has proven itself |
| The reminder one hour before a raid | one reminder, a day before, in the bell; the one-hour one belongs to the Discord messages |
| The hub's seven languages | English only; texts are not yet in a translation table |
