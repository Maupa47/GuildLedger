# Amazing Forever Guild Pack

Two addons for WoW: Forever guilds, made by Maupa:

- **GuildLedger** — silently helps your officers keep a complete log of guild chat. Nothing to set up.
- **Amazing Hub** — a guild window (`/amazing`): roster, professions and recipes, calendar, and more.

**Install** with the CurseForge app, or by hand: open the zip and drag the two folders `GuildLedger` and
`AmazingHub` into `World of Warcraft\_forever_\Interface\AddOns\`. (Windows' *Extract All* puts them into an
extra folder named after the zip; the game does not look inside it. Either type the AddOns folder as the
destination, or move the two folders out of the extra folder.) In the end you need
`AddOns\GuildLedger\GuildLedger.toc` and `AddOns\AmazingHub\AmazingHub.toc`.

Both addons work on their own; together the hub shows GuildLedger's state and its world-map options.

## GuildLedger

While you play, GuildLedger remembers recent guild chat lines (at most 2,000 lines, nothing older than 3 days).
When an officer's GuildLedger missed some lines (for example because the officer was offline), yours sends
them over in the background through the game's hidden addon channel. Lines an officer has received are deleted
from your copy right away. It never writes in chat and shows no messages unless you type a command.

If your guild does not use GuildLedger, the addon does nothing useful; it does not hurt either.

Commands (all optional):

| Command | What it does |
|---|---|
| `/gl status` | What GuildLedger is doing right now, in plain words |
| `/gl who` | Everyone online with GuildLedger: role, version, how much they shared |
| `/gl map share off` / `on` | Stop / resume showing your position to guild members on the world map (never in instances or boss fights, never saved) |
| `/gl map pins off` / `on` | Hide / show other members' dots on your world map |
| `/gl map near any` / `continent` / `zone` | Show only guild members on your continent / in your zone |
| `/gl map zone` / `continent` / `world on` / `off`, `/gl map names on` / `off` | On which kinds of map dots appear; names next to the dots |
| `/gl map share zone` | Only guild members who open the map of *your zone* see you (not on continent or world maps) |
| `/gl map shape round` / `square`, `/gl map size 6-24`, `/gl map outline on` / `off`, `/gl map reset` | The look of the dots (colours per class: in the hub's Settings) |
| `/gl link CODE` | Link your characters to your Discord account (see below) |
| `/gl messages on` / `off` | Show / hide chat messages nobody asked for (off by default; also in the hub's Settings) |
| `/gl welcome off` / `on` | Login greeting and the guild's message of the day, 30 seconds after login (on by default; also in the hub's Settings) |
| `/gl map me on` / `off` | Your own dot on the world map (off by default: the game's arrow shows you) |
| `/gl dev on` / `off` | Developer mode: reports in chat of what GuildLedger sends and receives (missing chat text asked for, lines received from whom, what is still missing). Off by default; also in the hub's Settings |

**Discord link (opt-in):** in your guild's Discord type `/link`; the bot answers with an 8-character code. Type
that code in game with `/gl link CODE` (or into the box in the hub's Ledger tab). The game answers with a **matching
key**: press **Enter matching key** under the code in Discord, and you are linked at once. No key shown, or an officer's
character? Then it takes a little longer: no officer needs to be
online: your game and every guild member online with the pack keep the code and pass it on to the next officer's
collector (up to 7 days). Then Discord asks you to confirm. Your other characters are offered to you too; press "Not me" for anything
that is not yours. `/unlink` in Discord removes the link.

## Amazing Hub: `/amazing`

A guild window with:

- **Search everything** in the title bar: members (also by rank or class), recipes, items, the guild bank, every
  setting, tabs and places such as "raid sign-up" or "craft orders", as you type; words may come in any order.
  Click a line to go there (Enter opens the marked one); Shift + click links an item into chat.
  `/amazing search <text>` opens it with the text filled in.
- **Roster** with rank, class, last seen and alts as columns. Sorting by a column mixes online and offline members (*Settings →
  Interface → Member list* to keep online members first); **Reset** puts rank, class, search and sort back.
- **Crafts**: every member's professions and known recipes, and who can craft an item (`/amazing craft <item>`).
  An opened recipe shows its materials (times the quantity you order), how many the guild bank holds, the
  recipe itself and what teaches it (plans, pattern, formula ...). *Learn* is the skill needed to learn it. Shift + click links the item, an enchant's
  recipe, or the plans. **Craft orders**: send one to everyone or to one crafter, who then also gets a whisper;
  each order says who brings the materials. For an enchant, *Ask them* whispers the enchanter.
- **Bank**: the guild bank's contents from the last member with the hub who opened it.
- **Calendar**: the month with raids, events, birthdays; a tab of its own
- **Guild**: activity, bulletin, polls
- **Ledger**: what GuildLedger is doing and the Discord link box
- **Settings**: every section folds open and closed; *Chat messages* switches the pack's chat lines on (off by
  default: the pack stays quiet, only answers to your own commands and clicks show); *World map* has the map switches and the look of the guild
  members' dots: round or square, size, outline, a colour per class; *Chat → Guild chat* sets the tag others see
  in front of your guild chat lines ("My own tag": letters of your main's name, in their order); *Interface → UI scale* from 60 % to 140 %.
- **Raids**; the whole evening step by step: `RAID_GUIDE.md`:
  - *My sign-up*: six short steps. Your roles in order (a tank or healer with no second role is warned: fewer seats) and whether you
    would lead a raid; the raids you want and how many nights a week; your usual week, one answer per day (Want, Can, Backup,
    No) and, if they differ, your raid hours; up to 60 dates in the next 12 weeks that differ; competitive or relaxed and up to three
    members you would like to raid with (the more names, the less each one counts); a last look. Afterwards the page shows your
    sign-up with the calendar: click a date, or **Change** beside a line. **Save**.
    Rather everything at once? **All on one page** at the top right; **Step by step** brings the steps back. The hub remembers it.
    The line under it says when an officer received it, or that an officer changed or removed it (save again if that is wrong), or that it was changed on the guild website (the newest counts). From level 58.
    **Several characters**: linked characters share one sign-up. Your days, dates, raids and wishes count for all; on the first page each one
    gets its roles and how much you want to raid on it (First choice, Also good, Only if needed, Not raiding). You get one seat a night, whichever
    character it is. Not linked yet? The page offers **Link my characters**; an officer confirms the link.
  - *This week*: your raids (night, start time (3 hours, from 20:00 unless the raid says otherwise), lead, your role). Click **I'll be there** or
    **Can't make it** (the raid lead then puts a backup in). Where you are a backup and why you got no raid.
  - Officers: *Planning* (the sign-ups in numbers, **Edit** and **Remove** beside each one, nights against roles, settings (also how much First choice, Also good and Only if needed count), approve raid leads), *Draft*
    (**Propose**, change seats by hand, **Add a raid ...** for another group, with its own time if you like, a raid's start time on its card, **Extend** for a second night with the same one, *keep this raid as it is* to keep a raid whole while the rest is proposed again,
    **Publish**: one calendar event per raid; the dialog names who a change moves), *Raid night* (**Start raid**
    invites the seated raiders step by step, who is missing, who runs no raid addon, **Close the night** counts who came;
    its *Loot* page has the loot table, your group's points and what dropped tonight).
  - Guests: players outside the guild who raid with you can install the pack; they see only the raids, their own
    wishlist and the loot rules. An officer accepts them once in *Planning*.
- **Loot**: the guild's loot rules (points: main spec before off spec; from 6 January 2027 the
  highest bid wins and is what the winner pays, from 60 for main spec and 40 for off spec; until then the highest roll, for 30 and 20). *Rules* explains them, *Points* shows the standings. All
  characters of a player share one balance: link yours with `/amazing myalts`, an officer confirms. Officers award
  and charge points there. *Wishlists*: the raids, their bosses and items; wish for some and reserve two a raid (the same page as
  *Raids → Wishlists*). Click an item (also in the search, the bank or *History*) for its card: where it drops, who crafts it, the bank's stock, who won it (click a name: who rolled what). The roll window lists everybody's answers and rolls
  as they come in. *History → All drops*: every green or better item your PC saw
  drop in a raid, per night, with who got it.
- **Start here**: the first card on the Now page, a short list of what you can do: get into a raid, practise a loot roll,
  wish for an item, connect your Discord, find anything with the search, have something crafted; officers also plan a raid week and run a loot night. Each line has a lesson of a few clicks and is ticked when you really did it; the x takes a line
  off. A yellow ! marks the tabs it leads to. **Help** at the right end of the tabs explains the open page.
  `/amazing tour` brings the list back, `/amazing tour skip` puts it away.

Shift + click links items from any hub list (materials, wishlists, loot, search results). Every search field has
an × to empty it. A hub window comes to the front when it opens or is clicked; a window closed while folded to
its bar opens full size again. Guild chat shows each member's level and alt tag in front of their lines (on by default; *Settings → Chat*);
role icons (tank, healer, damage) can be switched on there too.

The window looks like the game's own windows (**Classic**); *Settings → Interface style* switches to a flat
**Modern** look (or `/amazing style modern`), whose base and accent colour you can choose (*Settings → Interface → Your
colours*). `/amazing help` lists all commands.

Your own professions and recipes are read automatically and shared with guild members who also have the hub.
So are your look (Classic or Modern) and whether DBM or BigWigs runs, for the officers; no other addon is named.
The hub talks only to your guild, your group or a guild member: never in public channels, /say or /yell.
Features that post in chat (loot announcements, consumable checks, `!note`) are off until an officer switches
them on.

## For officers: becoming a collector

Collectors are the officers whose PCs send the guild log to Discord. That needs two things that are not part
of this download:

1. In game: *Settings → Profile → Collector (officers)* in the hub (or `/gl collector on`), then `/reload`. The
   addon then also reads the guild chat history, tracks joins, leaves and kicks, and asks members for lines it
   missed.
2. The **GuildLedger companion** (a small program for your PC) and your personal upload link. Ask your guild's
   GuildLedger admin for the collector package; it contains a step-by-step guide (`README.md`).

## Licence and credits

GuildLedger: MIT licence (`LICENSE.txt`). Amazing Hub is based on the MIT-licensed guild addon GuildOS; its
notice is in `AmazingHub\THIRD_PARTY.md`.
