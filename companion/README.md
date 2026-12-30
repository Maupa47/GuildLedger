# The guild companion

A small program for our guild, voluntary for everybody. Addons cannot use the internet, they can only save files on your PC. The companion reads
the files of our two addons while you play, sends what is new to our guild's Discord bot, and brings raid sign-ups from
the guild website into the game.

| File | What it is |
|---|---|
| `start-companion.cmd` | double-click it to start |
| `config.toml` | your settings. **Private: never share this file** |
| `companion.py` | the whole program, readable with Notepad |
| `README.md` | this text |

The program makes a folder `data` for what it has to remember. There is no chat in it.

**Officers and members get different versions.** This text describes the officers' version, which sends everything below.
**A member's version sends guild chat and nothing else:** see "For members" at the end of the privacy part.

## Privacy: what is read, what is sent, and where it goes

**It reads two files** that WoW saves on every `/reload` and logout: `GuildLedger.lua` and `AmazingHub.lua`.

**It sends guild data to our guild's Discord**, into a channel that only the bot reads:

| From | What |
|---|---|
| GuildLedger | guild chat: who wrote what and when |
| | officer chat, **only if you switched it on** with `/gl officer on` (ask the admin first) |
| | who joined, left, was kicked, promoted or demoted, and by whom |
| | the member list: name, rank, level, class, first and last seen |
| | the codes that link a character with a Discord account |
| | errors of our addons, without names |
| Amazing Hub | loot points, who got which item, wishlists |
| | raids: sign-ups, seats, answers with their reasons, who came |
| | calendar events and answers, polls and votes, the bulletin board |
| | professions and recipes, craft orders |
| | the guild bank: contents, gold, who put in or took out what, requests |
| | which characters belong to the same player |
| | what bosses dropped, and skill levels at trainers |

To send **nothing from Amazing Hub**, write `send_hub_data = false` into `config.toml`.

**For members:** you have the members' version if `send_hub_data` is `false` in your `config.toml` and `website_key` is empty.
Nothing from Amazing Hub is sent and the website is not asked. Without the officers' setting in the game, GuildLedger saves
only guild chat on your PC: who wrote what and when. So this is all there is to send, although the program's window names
more. Whatever else arrived, our bot would throw it away. You need only steps 1 and 2 below: leave **Collector (officers)** off.

**It talks to three places and to nowhere else:**

| Where | What it gets | Why |
|---|---|---|
| our guild's Discord | the guild data above, and your name from `config.toml` | the guild's archive |
| our guild website | only your personal key | to ask for sign-ups and raid weeks |
| GitHub | nothing | to download new versions |

As with every website you open, all three can see your internet address.

**It never reads or sends** whispers, party or raid chat, passwords or other files. It does not look at your screen, your
keyboard or the running game, and it does nothing in the game for you.

**It changes on your PC** only its own folder, the addon file `Inbox.lua` (what comes from the website) and, if you want
it, the shortcut that starts it with Windows. If your PC has no Python, it installs that too.

**Check it yourself:** in `companion.py`, part 1 lists everything that is sent, and part 2 is the only place that can
reach the internet.

## Set it up (once, about five minutes)

1. **Discord:** in the channel **companion-setup**, press **Get my companion** and download the zip. Only you can see it.
2. **Your PC:** unzip it somewhere permanent, for example `Documents\GuildLedger`, and double-click
   `start-companion.cmd`. It asks whether it should start together with Windows: answer **y**. It finds your game by itself.
3. **In the game, only officers:** `/amazing`, **Settings**, **Collector (officers)**, tick the box, **Reload now**. This counts for all
   your characters on this WoW account. With a second account, do it there once too.

The window says "your upload link works", and after a `/reload` "sent to our Discord".

## Every day

Nothing. The companion starts with Windows; you can minimise the window. If it was not running while you played, it sends
everything at the next start. It also updates itself when it starts; `config.toml` stays as it is.

## Questions

- **Start with Windows on or off:** `start_with_windows` in `config.toml`, `true` or `false`.
- **It does not find my game:** write your World of Warcraft folder into `config.toml` at `wow_folder`.
- **A new PC, or the link is lost:** press the button in Discord again.
- **Only a new website key:** on the website, **Officers**, **Companion**, **Get my key file**. Put the file
  `website.toml` into this folder. The companion moves the key into `config.toml` and deletes the file.
- **A line has no text:** during boss fights the game hides the chat from addons. Only the author and the time are known.
- **From the old version:** it kept a copy of the chat in `spool.db` and in the folder `logs`. Nobody needs them any more,
  you can delete them.
- **I stop doing this:** set `start_with_windows = false`, start the companion once more, close it and delete the folder.
  In the game, untick the box. The admin switches off your link.
- **Something is wrong:** send the admin a picture of the window. Never send `config.toml` or the zip.
