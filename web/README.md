# The guild website

`https://amazing-forever.com`: what the addon and the bot collect, for members in a browser, plus the things that need
no game client (raid sign-up, roster builder, craft orders, guides, gallery, polls). Specification and what waits for
later rounds: [docs/dev/WEB_SPEC.md](../docs/dev/WEB_SPEC.md). Guides: [docs/web/](../docs/web/).

It is a second service on the bot's server. It **only reads** the bot's archive and keeps its own data in `web.db`.
Nothing of the guild shows without the Discord sign-in, and only people on our Discord server get the website
(the door, `docs/dev/WEB_SPEC.md` 3; `tests/test_door.py`).
Its settings are `/etc/guildledger/web.toml`; it never opens the bot's or the companion's `config.toml`.

## Try it without the game, Discord or the server

```
pip install -e web "discord.py>=2.4,<3"                 # once, in the repository's folder
python -m amazing_web demo .demo-site                   # a made-up guild; http://127.0.0.1:8137
```

The sign-in page then offers test sign-ins (admin, officer, raid lead, member, guest, stranger). Everything in the
demo is invented (`amazing_web/demo.py`): no real name, chat line or picture (CLAUDE.md rule 8). The demo borrows the
table definitions of the repository's `bot/` and `companion/` folders beside `web/` (it finds them by itself in a
checkout; the bot's code needs `discord.py`, hence the install line). Stop it with Ctrl+C; run the line again for a
fresh guild. The tests also need `pytest` and `lupa`.

## Tests

`python -m pytest web/tests -q` (about 15 seconds). They build the same made-up guild, request every page at every
access level, post the forms, and compare the planner and Modern's colours with the repository's own (the colour test
runs the hub's Lua file).

## Layout

| Path | What |
|---|---|
| `amazing_web/app.py`, `core.py` | the application, access levels, the `@page` decorator (level, switch, form token) |
| `amazing_web/auth.py` | Sign in with Discord, one-time links, sessions |
| `amazing_web/archive.py` | everything read from the bot's archive (read-only), merged with the website's own rows |
| `amazing_web/db.py` | the website's tables (`web.db`) |
| `amazing_web/pages/` | one file per area: public, home (the widgets), roster, raids, loot, guild (crafts, bank, calendar, feed, chat), community, me, officer, admin |
| `amazing_web/alts.py` | one raid sign-up for all characters of a player (the hub's `OrgAlts.lua`) |
| `amazing_web/planner.py`, `solver.py` | the roster builder's proposals; `solver.py` is a copy of `tools/roster-sim/solver.py` (a test holds them equal) |
| `amazing_web/looks.py` | Classic and Modern; Modern's own colours as `UI/Style/ModernColours.lua` works them out |
| `amazing_web/blizzard.py` | character picture and gear (off until checked on the server) |
| `amazing_web/jobs.py` | reminders and tidying, every ten minutes |
| `amazing_web/templates/`, `static/` | pages, styles, small scripts; no build step. `static/css/base.css` (frame, pieces), `parts.css` (pages), `classic.css` (the Classic look only); `static/img/classic/` = the hub's own art, copied by `python tools/web-art.py` (run it again after `tools/make-hub-art.py`) |
| `deploy/` | systemd units, `setup-web.sh`, the Caddy helper, `web.example.toml` |
| `tests/` | pytest |

## Commands

`python -m amazing_web [--config web.toml] serve | check | backup --dir <folder> | link <discord id> [name] | seed | demo <folder>`

## Deploy

From the admin's PC: `.\tools\deploy-web.ps1 -FirstTime` once, `.\tools\deploy-web.ps1` for every update. What it
does and what to do when something fails: [docs/web/ADMIN.md](../docs/web/ADMIN.md).
