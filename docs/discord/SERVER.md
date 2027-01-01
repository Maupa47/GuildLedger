# Discord server: admin guide

For the guild's Discord admin. This covers part 3 of the project, the Discord community: the bot's
permissions, channels and roles, the sign-up with the bot check, role menus, the character forum, and which
other bots are still needed. The collection system (uploads, log channels, collectors, server) is in
[../collection/ADMIN.md](../collection/ADMIN.md). What members do is in [MEMBERS.md](MEMBERS.md).

Every setting in this guide is made **in Discord** with `/setup …` (you need *Manage Server*); `/setup show`
lists them all. `bot\config.toml` keeps only the token, the IDs the bot needs to start, and the webhooks.

## 1. The bot application (once)

1. https://discord.com/developers/applications → your app → **Bot**: under *Privileged Gateway
   Intents* turn on **Message Content Intent** (needed to read the collectors' uploads) and **Server Members Intent**
   (the sign-up: who leaves the server, which roles nobody holds), then **Save Changes**. The bot
   starts without the second one, but the new sign-up (section 3) cannot be switched on. After changing it, restart the
   bot: `ssh <server> sudo systemctl restart guildledger-bot`.
2. **Installation**: scopes `bot` and `applications.commands`. Permissions, all of them and nothing more (never
   Administrator):
   - Manage Roles (guest, member, rank, class and menu roles), Manage Nicknames (nickname = main character)
   - View Channels, Send Messages, Embed Links, Read Message History, Add Reactions
   - Create Posts, Send Messages in Threads, Manage Threads (character forum)
   - Manage Channels, Connect, Speak, Pin Messages: give them **only in the channel group of the raids**, for `/setup raidrooms`
   - Manage Webhooks: give it **only in `#gl-ingest`** (channel settings → Permissions), for `/collector invite`
3. **Server Settings → Roles**: drag the bot's role **above** every role it hands out: guest, member, verified,
   the rank roles and every class, interest and language role. Discord refuses
   anything else and the bot says so in `#gl-ops`.
4. **Members must be allowed to use the bot's commands** (`/link`, `/main`, `/chars`, `/whois` …). Two places
   can block them, and a blocked command looks to the member as if it did not exist or "is not allowed":
   - **Server Settings → Integrations → the bot → Manage**: under *Roles & Members* `@everyone` (or the members'
     role) must be allowed, and each member command must not be limited to other roles or channels there.
   - **Channel permissions**: the members' role needs **Use Application Commands** in the channels where they
     type commands (it is on by default; check it was not switched off in a category).
   Officer and admin commands (`/linkapprove`, `/setup`, `/collector`) are hidden from members by Discord on
   their own, because of the permission each needs (Manage Roles, Manage Server).

## 2. Channels

| Channel | Who sees it | Who writes | For |
|---|---|---|---|
| verify channel (e.g. `#welcome`) | everyone | nobody (only the button) | the Verify button |
| officers' channel (e.g. `#signup-officers`) | officers, the bot | officers, the bot | Approve / Decline for characters not on the member list yet, warnings |
| roles channel (e.g. `#pick-roles`) | members | nobody | the role panel |
| character forum (e.g. `#characters`, a **forum** channel) | linked members | only the bot | one post per member |
| `#gl-ingest`, `#guild-chat-log`, `#guild-roster-log`, `#gl-ops` | admins/officers | bot, collectors | collection system ([ADMIN.md](../collection/ADMIN.md)) |

In the forum and the roles channel, members get no *Send Messages* / *Create Posts*. In the forum, create
**tags named after the classes** (Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid): each
member's post gets the tag of their main's class. (A forum may have at most 20 tags.)

## 3. Sign-up: bot check → your character → in-game link

What a new member sees, in one private message that changes as they go: **Verify** → a small task (press the named
one of five buttons) → **I play in the guild** or **I am a guest** → the name of their main and its class (a question
only its player is likely to know at once) → more characters if they like → languages and interests → **Finish**.
They are in at once, with limited access. The in-game link (as before: code, `/gl link CODE`, Confirm) later opens the
rest. Pressing **Verify** again always goes on where they stopped; a finished member sees their characters there.

### The three access roles

The bot only gives and takes the roles. **What each opens is set by you**, in the permissions of the channels or
categories:

| Role | Who has it | Let it see | Set with |
|---|---|---|---|
| Guest | guests; people waiting for an officer; people whose characters all left the guild (after 7 days) | voice channels | `/setup signup guest_role:` |
| Member | named a character | voice channels, the Discord guild chat (not the channels that show the in-game guild chat) | `/setup gate role:` |
| Verified | linked a character in game (keeps Member) | everything else: in-game guild chat, forums, bank | `/roles verified` |

**Use a new role for Member.** People who are in today have the old role from the old check. If you leave that role and
its permissions alone and give `/setup gate` a new one (e.g. `@Member (named)`), nobody who is in today loses anything;
the bot never touches anybody who has not signed up, named or linked a character.

Set it up, step by step:

**It is off until you switch it on in step 4**; until then Verify works as it always did.

1. Section 1: **Server Members Intent** on, then restart the bot.
2. Server Settings → Roles → **Create Role**: `Guest` and `Member (named)`. On *Permissions* leave everything as it is.
   You have the verified role already (`/roles show` names it). Drag the bot's role above them.
3. Make a channel only officers and the bot can see, e.g. `#signup-officers` (the bot needs View Channel and Send
   Messages there).
4. Type these commands:

| Command | What it does |
|---|---|
| `/setup signup state:on guest_role:@Guest officer_channel:#signup-officers class_roles:on` | switches the new sign-up on (`state:off`: back to the old way) and names what is still missing; the guests' role; where officers get questions; one coloured role per class. `protected_rank_index:` guild ranks from 0 to this number need the in-game link (default 1: guild master and the rank below; -1: none). A value you leave out stays as it is |
| `/setup gate channel:#welcome role:@Member (named) min_account_age_days:7` | posts the Verify button; who names a character gets that role. Accounts younger than the age (0 = off) are told to ask an officer. Delete the old button's message |
| `/setup welcome` | a window to write your own welcome text (empty = the default text; the link steps are always added) |
| `/setup addon url:https://…` | the addon pack's download page, shown in the welcome |
| `/setup nickname mode:on` | nickname = the member's main character, whole name (the server owner's cannot be set by a bot) |
| `/setup announce channel:#general` | optional public line "👋 @member joined us, main **Name**" after their first in-game link (default: none) |
| `/setup show` | check what is set |

5. Channel permissions: for the voice category add `Guest` and `Member (named)` with View Channel and Connect; for the
   Discord guild chat channel add `Member (named)` with View Channel, Send Messages and Read Message History.
6. Try it with a second account (round "Sign-up round 2" in docs/dev/checks/discord.md).

### 3b. The linking week (moving today's members to a linked character)

Members with the old role keep everything until you end the week, and may look at the whole website without a link.
Whoever links gets the role of `/roles verified` and loses the old one. Needs: Server Members Intent, the bot's role
above both roles, `/roles verified` and `/setup gate` set to roles **other** than the old one.

| Command | What it does |
|---|---|
| `/setup week start role:@Guild Member ends:2027-01-04 20:00` | a preview: how many people, and the text. With `sure:True` it starts: the website opens for them and each gets a private message (about 40 minutes for 150 people), again three days and one day before the end. Repeat it with another `ends:` to move the end |
| `/setup week status` | linked, not linked, who takes no private messages |
| `/setup week end` | how many would lose the role; with `sure:True` the website closes for them at once and the role goes over the next minutes. **Nothing ends without this command** |
| `/setup week undo` | gives the role back to everybody who lost it |

Announce it yourself: the bot never writes to a channel about it, except the officers' channel when the time is over
and when the roles are gone. Post the Verify button again (`/setup gate`): it now has **Get my link code** beside it.

### Class roles

With `class_roles:on` the bot makes a role per class the first time somebody's main has it, without permissions and at
the bottom of the list. Class, language and interest roles **the bot made** are deleted again when nobody has had them
for 7 days; roles you made by hand never are. **A class colour only shows on a name when no role above it has a
colour**: take the colour off the rank roles if you want to see the classes.

### What the officers see

- "X says they play **Name** (Mage), who is not on the member list yet": **Approve** or **Decline** (Manage Roles). It
  settles itself when a later member list has that name with that class.
- A wrong class twice (that character is closed for that person for a day), three times a day (the whole sign-up is).
- Someone linked a character in game that another person had only named: the link wins.
- Someone left the server a week ago: their characters are free again.

Naming a character is **not proof**: a class is public, so anybody can look it up. That is why it opens little, gives no
rank role and is shown as "not verified" everywhere. A wrong one is removed with `/unlink user:@member`.

Rules of the check: three wrong tries → ten minutes' wait; a task expires after two minutes; passes and lockouts
are logged to `#gl-ops`. It keeps scripted accounts out; the proof that someone is in the guild is the in-game link.

Officer shortcuts:
- `/linkapprove user:@member character:Name` links a current guild member at once (for members who cannot wait
  for a collector). Recorded as approved by you.
- `/linkstatus` counts verified, named and neither; `/unlink user:@member` (also what they only named), `/roles …`.

### Moving over from Pandez Guard (decision 1)

Keep the two roles Pandez Guard uses: the one members get after its check, and the one for bots.

1. `/setup gate` in a **test channel**. Try it with a second Discord account: Verify → task → name a character →
   Finish → role and private message.
2. `/setup gate` again in the real verify channel (the old button in the test channel can be deleted).
3. Switch off Pandez Guard's verify panel, delete its message.
4. Rename the members' role if you like: a rename keeps the role's ID, so channel permissions stay.
5. Before removing Pandez Guard: check in Server Settings → Roles that the members' role is an **ordinary role**
   (not "managed by an integration"). A bot's own role disappears with the bot.
6. Remove Pandez Guard.

## 4. Roles for linked members, role menus

**By guild rank** (as before): `/roles verified role:@guild-member`, `/roles rank rank:<rank> role:@role` for
each rank, `/roles show`, `/roles sync`.

**Role menus** (interests and languages; members pick them themselves):

| Command | What it does |
|---|---|
| `/setup rolemenu preset group:languages` | registers 20 languages (English, Deutsch, Français, …, Other). A role is **made the first time a member picks it** (plain role, no permissions); a role you made by hand with the same name is used instead |
| `/setup rolemenu preset group:interests` | Raids, Dungeons, PvP, Levelling, Crafting, Social |
| `/setup rolemenu add group:interests label:Raids role:@Raiders emoji:⚔️` | add or change one entry, with your own role |
| `/setup rolemenu remove group:… label:…` | remove an entry (the role itself stays) |
| `/setup rolemenu post channel:#pick-roles` | posts the panel: one menu per group, at most 25 entries each |

After changing a menu, post the panel again and delete the old message. A member's choice adds and removes
only the roles of that menu, never any other role. Roles with moderator permissions are refused.

## 5. Characters

- **Right-click a member → Apps → Characters** and `/chars user:` show all their characters (main first) with
  level, class, rank, last seen and an armory link. `/whois character:` suggests names while typing.
- Who may look up others (decision 5): everyone with the linked-member role (`/roles verified`); without such a
  role, everyone who linked a character. Officers always.
- **Character forum:** `/setup directory forum:#characters`. The bot keeps one post per member who named or linked a
  character (title: the main; body: one line per character, "not verified" when it is not linked in game), "Not linked yet: A-C" … posts listing everybody else, and a help post.
  It checks every 10 minutes and writes at most 10 changes per round, so the first fill of a big guild takes
  a while. A member whose characters all left gets "(left)" for the grace period (`[link] grace_days`, 7), then
  the post goes.
- **Armory links:** `/setup armory url:https://worldofwarcraft.blizzard.com/en-us/forever/eu/armory/character/{name}`
  is the default (decision 11); an empty `url` switches the links off. Only characters level 10 and up get one.
  Names with a special letter (ä, é, …) get none until such a name has been checked once.
- Members choose their main with `/main character:` (else the highest level counts).
- **Profession forum (0.7.0):** `/setup professions forum:#professions` (a forum nobody but the bot posts in;
  the bot needs the same rights there as in the character forum). One post per profession: the crafters with
  their skill and last seen, then every recipe someone in the guild knows ("Recipe - Name, Name (+3)"), kept up
  to date every 10 minutes. The data comes from Amazing Hub through the collectors' companions, so it needs the
  0.7.0 bot deployed first and a collector who runs the 0.7.0 companion. Members look things up with `/craft`.
- **Guild bank (0.7.0):** `/setup bank channel:#guild-bank ledger_channel:#bank-ledger`. The bank channel gets one
  message for the gold and one per tab (items by name with counts, when and by whom it was read), edited in
  place every 5 minutes; members should only read it. The ledger channel (who put in or took out what) must be
  **officers only**: the bot warns when everyone can see it, and posts only lines that arrive after it was set.
  The bot needs Send Messages and Read Message History in both. The picture comes from Amazing Hub: it is as
  new as the last time a member with the hub opened the bank. Members ask with `/bank item:`.
- **Published raids (0.13.0):** `/setup raids channel:#raids`. One message per published week: each raid with its date and
  time (shown in every reader's own time), the raid lead and how many seats are open. When the officers publish the
  week again, the message is updated and a short second one says what changed. Nobody is pinged. `rosters:True` also
  lists who sits in which raid; without it there are no names, because in game a roster shows only to those seated in
  it. `usual_start:19:30` if raids do not start at 20:00 server time. The bot hears of a published week once a
  collector's game has saved it (log out or `/reload`). It needs View Channel, Send Messages and Read Message History.
- **Raid channels and raid messages:** `/setup raidrooms`. Every published raid gets a text channel, a voice room (from one
  hour before the raid until two hours after it, later while somebody is still in it) and a role; an extended raid keeps the
  same text channel and voice room for all its nights, and their names show the days; only the raiders seated in it, the officers' role
  and the bot see them. Two days after the raid the bot deletes the text channel with everything in it, and the role. It
  deletes only what it made itself.
  1. In the channel group for the raids (Edit Category → Permissions → the bot's role) allow: View Channel, Send Messages,
     Read Message History, Connect, Speak, **Manage Channels**, and Pin Messages. Manage Roles it has on the server already.
  2. `/setup raidrooms category:RAIDS officers:@<officers' role> state:preview`: the officers' channel gets a list of what
     the bot would make, and who has no linked Discord account. Nothing is made.
  3. `state:one raid raid:1`: a test with that raid only. Then `state:on`.
  4. `messages:me`: the private messages with **I'll be there** and **Can't make it** go only to you. Then `messages:on`.

  `/raidping message:` in a raid's text channel pings everybody in that raid (the raid's role) and sends each
  of them the same text as a private message that names the channel, one a second. Nobody who pressed **Stop these messages** or
  switched messages off on the website gets one; `messages:` above also counts here. For that raid's lead and the officers; the
  answer names the seated raiders it could not reach because they have no linked Discord account. Discord
  itself also lets everybody in the channel mention the role. The bot keeps a note with the useful commands in each raid
  channel.

  `state:off` stops new channels and changes; what exists is still removed after its raid. The answers are kept in the
  website's data and need its switch *Send website raid plans into the game* (website > Admin) to reach the game, at an
  officer's next login with a connected companion. A week published in game reaches the bot after a collector's log out
  or `/reload`, one published on the website within a minute. For a raid guest, give the raid's role by hand: the bot
  leaves it alone. To get rid of a raid channel early, delete it by hand; it is not made again.

## 6. Checklist

- [ ] Bot permissions as in section 1; its role above every role it gives
- [ ] Verify channel, roles channel, character forum with class tags; members cannot post in the last two
- [ ] Server Members Intent on (section 1), only for the new sign-up
- [ ] Three access roles and their channel permissions (section 3)
- [ ] `/setup gate`, `/setup signup`, `/setup welcome`, `/setup addon`, `/setup nickname on`
- [ ] `/roles verified`, `/roles rank …`
- [ ] `/setup rolemenu preset …`, `/setup rolemenu post`
- [ ] `/setup directory`
- [ ] Profession forum (members cannot post), `/setup professions`
- [ ] Bank channel (read only for members) and an officers-only ledger channel, `/setup bank`
- [ ] Raid channel (read only for members), `/setup raids`
- [ ] Raid channels and messages: the bot's rights in the group, `/setup raidrooms`
- [ ] Remove *Change Nickname* from the member roles if nicknames should stay equal to the main
- [ ] Pin the text from [MEMBERS.md](MEMBERS.md) section "Pinned post"

## 7. The other bots (judged by their commands, 2026-11-18)

Not jobs for our bot: moderation, tickets, giveaways, music, patch news, stream alerts, levels.

| Bot | Verdict |
|---|---|
| Pandez Guard | replaced by the sign-up (section 3); remove after the cutover |
| Invite Tracker | remove: invite tracking is not wanted now, its verify is replaced, giveaways and message counts exist twice |
| ServerStats | remove if the counter channels are not needed, or after `/setup counters category:` (our bot keeps "Guild members: N" and "Linked: N" current, every 15 minutes; needs *Manage Channels* in that category only) |
| Discohook Utils | if its welcomer is in use, our welcome replaces it; keep it only if buttons on Discohook messages are used |
| Koya | overlaps with Dyno and Arcane; keep only for what is really used. Role menus set up in Koya, Dyno or Arcane move to section 4 |
| EasyPoll | Discord's built-in polls may be enough: your call |
| Dyno | keep as the one moderation bot; switch off its poll and giveaway modules |
| Arcane | keep for levels; switch off its moderation commands |
| GiveawayBot, Ticket Tool, PatchBot, NotifyMe, Wowhead Bot, the music bot | keep |

Decision 10: we remove none; this is your checklist.
