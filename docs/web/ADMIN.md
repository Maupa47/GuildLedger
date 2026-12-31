# The guild website, for the admin and the officers

Members' guide: [MEMBERS.md](MEMBERS.md). How it is built: [../dev/WEB_SPEC.md](../dev/WEB_SPEC.md).

## 1. What it is, in three lines

- A second small program on the bot's server (`guildledger-web`). It **reads** the bot's archive and never writes it.
- Its own data (sign-ins, website sign-ups, drafts, guides, gallery, polls, settings) lies in `web.db` beside the archive.
- Caddy, which already answers for `amazing-forever.com`, passes visitors on to it. No new port is opened.

## 2. Putting it on the server (admin, once)

You need, before you start:

| What | Where to find it |
|---|---|
| Your Discord user id | Discord > Settings > Advanced > Developer Mode on; then right-click yourself > Copy User ID |
| The Discord application's **Client ID** and **Client Secret** | discord.com/developers > Applications > the bot's application ("Chatlogger") > OAuth2. "Reset Secret" shows the secret once. It is not the bot token and resetting it does not disturb the bot |
| The Blizzard client's **Client ID** and **Client Secret** | develop.battle.net > API Access > "Amazing Forever Guild Website". Optional: Enter skips it |
| An invite link to the Discord server (optional) | shown only to somebody who signed in with Discord and is not on our server (Admin > Switches > "Discord invite for signed-in visitors") |

The return address `https://amazing-forever.com/auth/discord/callback` is already entered in the Discord
application (OAuth2 > Redirects, 2026-12-24).

Then, in PowerShell in the repository folder:

```
.\tools\deploy-web.ps1 -FirstTime
```

It asks the questions above (the two secrets are typed hidden), copies the code, installs it, writes
`/etc/guildledger/web.toml` on the server, starts the website and points Caddy at it. The secrets travel over SSH and
exist only in that file. The old Caddyfile is kept beside the new one (`Caddyfile.before-web-<date>`); if Caddy does
not accept the change, the old one is put back and the script says which lines to enter by hand.

Every later update: `.\tools\deploy-web.ps1` (settings and data stay). The bot's own deploy (`.\tools\deploy.ps1`)
is separate and neither touches the other. **Never run `deploy.ps1 -FirstTime` again.**

`-DryRun` lists what would be sent and sends nothing. `-NoCaddy` leaves Caddy alone.

## 3. After the first deploy (admin, ten minutes)

1. Open `https://amazing-forever.com`, press **Members' area**, **Sign in with Discord**. You land on Home and the
   side menu shows **Admin**.
2. **Admin > Picture on the visitors' page**: upload a guild picture. Since 2026-12-25 only somebody who signed in with
   Discord sees it (people who are not on our server yet, on their page with the invite); still take one without names over the
   heads (in game Ctrl+V hides name plates, Alt+Z the interface). Without a picture a drawn landscape shows.
3. **Admin > Texts**: the line under the guild's name, "who we are", "how to join".
4. **Admin > Blizzard check**: type a character's name. When "Character", "Gear" and "Picture" answer 200, switch on
   **Character pictures and gear from Blizzard** under Switches. If one does not, copy the page's text to Claude:
   the build machine could not reach Blizzard, so this is the first real contact.
5. **Admin > See the site as…**: look at the site as a member, a guest, an officer.

## 4. The switches (Admin)

On from the start: raid sign-up, roster builder, wishlist, craft orders, bank requests, gallery uploads, polls, the
application form, the Discord invite for signed-in visitors, boss progress on the page for signed-in visitors, Wowhead tooltips.

Off from the start: **Send website sign-ups into the game** and **Send website raid plans into the game**. Tested
(round W5, 2026-12-25), so they can stay on; see "Into the game" below.

Marked **waits** and off: they need the bot round (section 8). Switching one on early does no harm, but nothing happens.

### Into the game

The companion on an officer's PC fetches what is new on the website every five minutes and puts it into the hub's
folder; the hub reads it at that officer's next login or `/reload` and passes it on to the guild. One officer is
enough. To connect a PC: website > **Officers** > **Companion** > **Get my key file**, put the file `website.toml` into the
companion's folder; it moves the key into `config.toml` and deletes the file. The page also shows what is still waiting, and lets the admin take back anybody's
key. The file is like a password. Members on a pack before 0.14.0 keep seeing their older sign-up in their own hub; the
officers see the new one.

**Companions for members** (switch "Companion for members", off at first; `docs/collection/ADMIN.md` 3): a member's own sign-ups
and wishlists take the same way, for their own characters only. They stay in the list "Waiting for the game" until an officer's
game has them too. Chat, bank and drops from members carry the mark "unconfirmed".

### From the game

Calendar events, craft orders, bank requests and needs, polls and the bulletin of the Amazing Hub show on the website, marked
"in the game". They come with a collector's upload, so a few minutes after that collector's `/reload` or logout. The website
only shows them: they are answered, taken and closed in the game. Nobody sees who voted for what, guests see none of it, and an
order sent to one crafter shows only to the two.

## 5. What officers do on the website

**Officers** (side menu; ranks 0 to 3 of a linked character):

- **Applications** from the form (only somebody who signed in with Discord can send one; the row shows the account, one open application per account): read, then "Accepted, I invite them" or "Decline". The invite itself happens
  in game.
- **This week: who has not answered**, **Raid sign-ups** (level 60 mains that are out of date or missing; tap a name
  to enter or correct a sign-up for them).
- **Raid guests**: accept a guest for the website with their Discord id and character name. They then see their
  sign-up, seats, points, calendar and guides.
- **Raid leads**: name a linked member as raid lead; they may use the roster builder and write guides.
- **Notices** for the home page, **not linked to Discord**, **not seen for two weeks**, **how fresh the data is**
  (which collector uploaded when), **addon errors**, and the log of what officers did here.
- **Data** (button on top; 2026-12-26): who declined, came late or did not show up, raid by raid, and **downloads** for
  Excel: raiders, every raider on every raid, raids, points, loot, sign-ups. Excusing somebody happens in game
  (Leadership > Data) and reaches the website with the next upload.
- **Chat** (in the main menu since 2026-12-25): members with a linked character read the guild channel. Officers also
  choose the officer channel and every other stream the collectors recorded; a member never sees those lines.

**Picture for Discord** (Raids > Picture for Discord; officers): the published week as one picture with day, lead and names in class
colours. **Save picture** or **Copy picture**, then post it. On the website a roster shows only to those seated; the picture shows it to everybody who can read the channel.

**Roster builder** (Raids > Roster builder; raid leads and officers): "Propose a week" seats the sign-ups, drag or
tap to move players, the sliders change what the planner prefers ("Reliable" = how much declines and no-shows count), **Publish** shows the week on the website and tells
everybody whose seat changed. The planner works as the Propose button in the game: from the same sign-ups it makes the same
week, with the start at which most of the seated can come. A player's characters share one sign-up: never two of them on one night, first choices first
("1st", "2nd" and "if needed" on a name say which), a second seat in the same raid only when it would stay empty. It does not know what only the game holds: your own planner
settings there, pins and closed nights, and which lead offers you approved (here everybody who offered counts). Players of
other guilds stay on the bench until you seat them. Each raid shows how many can come at its hours, with a button when
another start suits more of them, and how many like it competitive or relaxed. With "Send website
raid plans into the game" on, a published week also appears in the hub (section 4, "Into the game"); with it off it stays on
the website. Where both exist, the newer one counts.

**Guides**: raid leads and officers write; "Start this guide" makes a frame with the raid's bosses. Write in our own
words; other sites are linked, not copied. Videos: paste YouTube addresses.

## 6. Looking after it

| Task | How (on the server) |
|---|---|
| Is it running? | `systemctl status guildledger-web` |
| What did it say? | `journalctl -u guildledger-web -n 50` |
| Check the settings | `sudo -u guildledger /opt/guildledger/web-venv/bin/python -m amazing_web check` |
| Change a setting | `sudo nano /etc/guildledger/web.toml`, then `sudo systemctl restart guildledger-web` |
| A sign-in link for a member who cannot use Discord's sign-in | Admin > One-time sign-in link (works once, 15 minutes) |
| Backups | daily 04:40, `/var/lib/guildledger/backups/web-<date>.db.gz`, 14 days. Gallery pictures (`/var/lib/guildledger/web-files`) are **not** in it |
| Restore | stop the service, `gunzip -c web-<date>.db.gz > /var/lib/guildledger/web.db` as user `guildledger`, start it |
| Room for the gallery | `gallery_cap_mb` in `web.toml` (2000 at first); the setup prints the free space |
| Back to the old page | `sudo cp /etc/caddy/Caddyfile.before-web-<date> /etc/caddy/Caddyfile && sudo systemctl reload caddy`; `sudo systemctl disable --now guildledger-web` |

`web.toml` holds two secrets. Do not copy it into the repository, a chat or a screenshot.

## 7. When something is wrong

- **"Signing in with Discord is not set up"**: `[discord] client_id` or `client_secret` is empty in `web.toml`.
- **Discord shows "Invalid OAuth2 redirect_uri"**: the address in the Discord application (OAuth2 > Redirects) must be
  exactly `https://amazing-forever.com/auth/discord/callback`, and `base_url` in `web.toml` exactly
  `https://amazing-forever.com`.
- **Signed in, but the page says "This page needs: …"**: the Discord account has no linked character yet (or not the rank). `/link` in Discord, then
  `/gl link CODE` in game; a collector's next upload brings it to the server.
- **Pages are empty or old**: the website shows what collectors uploaded. Officers > "How fresh the data is".
- **The old landing page still shows**: Caddy was not changed. Run `.\tools\deploy-web.ps1` again and read its last
  lines; they print the block to put into `/etc/caddy/Caddyfile`.

## 8. What comes with the later rounds

- **Bot round** ([../dev/WEB_ROUND_BOT.md](../dev/WEB_ROUND_BOT.md)): the bot hands out sign-in links and reminds
  unlinked members, Discord shows on the website, notifications as Discord messages, a channel and a voice room per
  raid. It needs three more bot permissions (Manage Channels, Manage Roles, Manage Events) and two switches in the
  Developer Portal (Server Members Intent, Presence Intent).
- **Addon round** ([../dev/WEB_ROUND_ADDON.md](../dev/WEB_ROUND_ADDON.md)): built: the way into the game (section 4),
  the game's calendar, orders, bank requests, polls and bulletin on the website, and the hub's planner in the builder.

## Wishlists

Three switches in `/admin`: **the wishlist** itself; **everybody sees all wishlists** (on; off = only officers see the lists of
others); **send website wishlists into the game** (off at first). Switch the last one on when the officer who runs the companion
has the companion and the addon pack with wishlists (`docs/dev/checks/wishes.md`).
