# CurseForge: project text and how to publish a version

For the admin. Copy the blocks below into the CurseForge project; the upload steps are at the end.

---

## Project settings

| Field | Value |
|---|---|
| Name | Amazing Forever Guild Pack |
| Game | World of Warcraft → WoW: Forever (interface 16001) |
| Categories | Guild, Chat & Communication (main); Professions, Map & Minimap |
| Licence | MIT |
| Logo | 400×400 PNG; avoid Blizzard art |

## Summary (the one line under the name)

```
A guild window and a silent guild-chat helper for WoW: Forever: roster, professions and recipes, calendar, Discord link.
```

## Description (paste into the description editor, Markdown mode)

```markdown
# Amazing Forever Guild Pack

Everything a **WoW: Forever** guild needs in one install: a guild window for every member, raid sign-ups and
weekly raid planning, one fair loot system, every member's professions and recipes, and a silent helper that
keeps your guild's chat log complete for your officers.

The pack contains two addons. Each works on its own; together they show each other's information.

---

## 🏰 Amazing Hub — your guild window (`/amazing`)

- **Now** — what matters to you right now, as widgets you choose, order and size: your next raid, what needs
  you, craft orders, guild chat, activity, the guild bank and more.
- **Raids** — sign up once: your roles in order, the raids you want (10, 20, 40), how many nights a week and the
  nights that suit you. Officers plan the week (the addon proposes it, they adjust it) and publish it to the guild
  calendar. You see your raids under *This week* and answer **I'll be there** or **Can't make it**; the raid lead
  puts a backup in. Raid leads invite everyone with one click per step.
- **Loot** — one set of loot rules for the whole guild: reserve two items a raid on your wishlist, bid with
  your points for the rest, main spec before off spec. Officers choose the rules. All your characters share your
  points. *Wishlists* shows who wishes for what, *History* what dropped in your raids.
- **Roster** — every member with rank, class, level, item level, last seen and professions; the columns are yours
  to choose.
- **Crafts** — who in the guild can craft what, with materials and what teaches the recipe. Send a craft order to
  everyone or to one crafter (who gets a whisper); each order says who brings the materials.
- **Search** — the box in the title bar finds members (also by rank or class), recipes, items, the guild bank,
  every setting and places like "raid sign-up". Words may come in any order.
- **Calendar** — raids, events and birthdays by month. **Guild** — activity, bulletin and polls. **Bank** — the guild bank's contents. **Ledger** — the Discord link.
- **Start here** — a short list on the first page shows you how to get into a raid, practise a loot roll and connect
  your Discord, one thing at a time. **Help** beside the tabs explains the page you are on.
- **Classic or Modern look** — looks like the game's own windows by default; *Settings → Interface style*
  switches to a flat, dark Modern look in colours you choose.

Your professions and recipes are read automatically — no window to open — and shared only with guild members
who also use the hub.

## 📜 GuildLedger — install it and forget it

GuildLedger runs silently in the background. It remembers recent guild chat (at most 2,000 lines / 3 days)
and, when one of your officers missed some lines, quietly hands them over through the game's hidden addon
channel. Lines an officer has received are deleted from your copy right away.

- **No setup, no chat spam, no windows.** Nothing appears unless you type a command.
- **Guild members on the world map:** see where your guildmates are on the map of your zone, as class-coloured
  dots you can restyle. Never shown inside instances or during boss fights, never saved.
- **Discord link (opt-in):** type `/link` in your guild's Discord, then `/gl link CODE` in game (or use the box
  in the hub's Ledger tab) and enter the matching key it answers with in Discord.

## ⌨️ Most important commands

| Command | |
|---|---|
| `/amazing` | open the guild window |
| `/amazing tour` | the "Start here" list again |
| `/amazing help` | all hub commands |
| `/amazing craft <item>` | who in the guild can craft it |
| `/amazing search <text>` | search everything |
| `/amazing compat` | what stepped back because of another addon, and a report to copy for Discord |
| `/gl status` | what GuildLedger is doing right now, in plain words |
| `/gl link CODE` | link your character to the guild's Discord |
| `/gl map share off` · `/gl map pins off` | hide yourself on the map · hide the dots |

## 🔒 Safe by design

- Talks **only** to your own guild, your group or a guild member — never in public channels, /say or /yell.
- Never posts in chat on its own. Features that would (loot announcements, consumable checks, `!note`) stay off
  until an officer switches them on.
- GuildLedger sends nothing during boss fights, as the game requires.
- No programs, no external downloads — just two addon folders.

## 🛡️ For guild officers

- **Raids:** *Planning* (the sign-ups in numbers, correct or remove a sign-up, what limits the raids,
  approving raid leads, all settings), *Draft* (**Propose**, change seats or add a raid by hand, **Publish**), *Raid night* (invite, who is missing or
  runs no raid addon, tonight's loot, **Close the night** counts who came).
- **Loot:** award and charge points, the raid's boss kills pay by themselves; the numbers (price, off-spec share,
  cap, floor) are the guild's and reach every officer.
- **Settings > Officers:** every setting only officers can change, on one page.
- GuildLedger is the in-game half of a guild logging system: officers who run it as a *collector* send the guild
  chat, every join, leave, kick and rank change, and the raid sign-ups to a permanent archive and to Discord. That
  part needs a small companion program and a personal upload link from your guild's admin; it is **not** part of
  this download. In game: `/gl collector on`, then `/reload`.

Guilds that don't use the logging system can still use everything else; GuildLedger then simply does nothing.

## 🧩 Works with other addons

Tested in game with every common UI suite on WoW: Forever — **EllesmereUI**, **ClassicUI Forever**, **ForeverUI**,
**NDui**, **DaylightUI**, **FlareUI**, **GW2 UI**, **SpartanUI**, **LUI** — and with **MoveAny**, **BlizzMove**,
**BetterBlizzFrames** and **DarkMode**. About **400 more addons** were checked by reading their code; none clashes.
Known limits:

- **ClassicUI Forever** and **EllesmereUI** (its Guild & Communities skin) keep the guild key for their own guild
  window; open the hub with `/amazing`, its key binding, the minimap button or the game's addon menu. In
  EllesmereUI you can switch that skin off (`/eui` → Blizzard Skins+ → Blizzard Window Skins → Guild &
  Communities) and the guild key opens the hub again.
- If a feature keeps failing next to another addon, it switches itself off quietly and the hub's footer says
  "1 off". `/amazing compat` shows why and what to do, and gives a report you can copy into your guild's Discord.

## Privacy

Members' guild chat is shared only with the guild's own officers' collectors, which archive it for the guild.
Positions on the world map are shared only with guild members looking at the same zone and are never stored.
A raid sign-up (roles, raids, the nights and hours that suit you, whom you would like to raid with, competitive or relaxed) is shared
with your guild's members and officers; an officer can correct or remove it, and you see who did. The
officers' collectors keep it for the guild so it survives updates; withdraw it at any time.
The hub tells your guild whether DBM or BigWigs runs (with its version) and which look you use, so officers can help before
a raid; no other addon is named.
If one of the two addons catches an error, it tells the guild's officers' collectors which part failed, the
addon versions and up to three other addon names involved — never chat, names or anything you typed — at most
three times a session.

---

Made by **Maupa**. Amazing Hub is based on the MIT-licensed guild addon *GuildOS* — thank you!
Licence: MIT (see `LICENSE.txt` and `AmazingHub/THIRD_PARTY.md`).
```

## Changelog for 0.17.0

0.16.1 was prepared and never uploaded; its changes are in here.

```
FROM 6 JANUARY: RESERVES AND BIDDING
Both start by themselves on 6 January. Everybody should have this version by then. Officers and everybody who hands
out loot must have it.
- Reserve two items a raid on your wishlist, before the raid starts. If somebody who reserved an item goes for it,
  only those who reserved it can roll for it.
- Nobody reserved it: you bid with your points, and the highest bid wins. Two with the same
  bid: a roll decides.

LOOT WITHOUT AN OFFICER
- Members of the rank just below the officers (Veterans) can be loot master in every raid. Nobody has to name them.
- The lead of a published raid can hand out the loot too, from 2 hours before its start.
- Set them as master looter in the game as usual: the loot table opens by itself.
- After a raid without an officer, the addon of a Veteran or of the raid's lead tells the officers who was there, which
  bosses died and what dropped. Officers choose who may report what: Settings > Officers.

HANDING OUT LOOT
- The "Hand over" list shows who won what and how long it can still be traded. It stays after a /reload.
- Item tooltips show "Reserved by" and "Wished for by".
- Guests without the addon can reserve on softres.it: the loot master pastes the sheet's Gargul or CSV export
  (/amazing softres).

WISHLISTS
- Loot > Wishlists takes the place of Loot > Items. It is the same page as Raids > Wishlists.
- A wishlist holds 60 items. The search covers all raids. Filter by slot, by what your class can wear, and by what
  others of your class wish for.
- See how many players reserved an item, and who. The roll and bid window tells you when an item is on your wishlist
  or reserved by you.
- Guests from other guilds who have the addon get a wishlist too, and can reserve on it.
- Missing wishlists arrive by themselves. "Up" and "Main/Off" are gone.

THREE NEW LOOKS TO TRY
- Settings > Interface > Interface style: Bronze, War table and Open book. They are unfinished and still have bugs: we
  want to know what you like, what you don't, and your own ideas. Classic and Modern stay as they are.

RAID SIGN-UP
- "All on one page" shows every question of My sign-up at once, if you like that better than the steps.
- The calendar shows the next 12 weeks, and you can set 60 single dates instead of 20.
- The reminder every two days also leads to your wishlist.

LEADING A RAID
- /amazing lead opens a small second window for whoever leads the raid. It stays where you drag it.
- It shows who lacks class buffs, blessings, flask or elixirs, and food. "Tell" posts the names in raid chat, only when
  you click. In a fight the game does not let it read buffs.
- Buttons for target marks, ready check, countdown, invites, assistants and the loot table.
- Raid night lists everybody by role: tanks, healers, damage. Veterans see this page too.

ALSO NEW
- Crafts: recipes start sorted by skill. Click SKILL to turn the order.
- Two new lessons under Help: find anything with the search, and have something crafted. The Help button is always red.
- Officers: one page with all officer settings (Settings > Officers), and a start time of its own for every raid in
  the draft.
- The Roster's right-click menu no longer offers Promote, Demote and Set Rank: the game lets no addon change a rank.
```

## Changelog for 0.16.0

```
FROM 6 JANUARY: BIDDING AND SOFT RESERVES
Both start by themselves on 6 January. Until then nothing changes: the highest roll wins, for 30 and 20 points.
Everybody should have this version by then, and every loot master must have it.
- Bidding: you bid with your points, from 60 for main spec, from 40 for off spec. The highest bid wins, main spec
  goes before off spec, and only the winner pays, exactly the bid. No number needed: the button alone bids the
  lowest that wins. A new bid in the last seconds gives everybody at least 10 seconds to answer. Members start with
  30 points, players of other guilds with 60.
- Soft reserves: reserve two items a raid on your wishlist (Raids > Wishlists, "Reserve"). As soon as somebody who
  reserved an item goes for it, only those who reserved it can get it: they roll, and the highest roll wins for 40.
  Reserve before the raid starts.
- Officers can switch each of them on and off: Loot > Rules.

LOOT, FROM TODAY
- Every roll made in the window shows in raid chat at once, also for players without the addon.
- The roll window lists what everybody rolled. Pass closes it, and it closes when the loot master cancels.
- The buttons say Main spec and Off spec instead of MS and OS. Shift + left click on the item links it in chat.
- Loot master: the new button "Call /roll" shows the item to the whole raid and asks for /roll.
- Officers: name a raid loot leader for a raid without an officer (Raids > Raid night).

START HERE
- The long tour is gone. The Now page shows a short list instead: get into a raid, practise a loot roll,
  wish for an item, connect your Discord. Officers get their own lessons. A line is ticked when it is done.
- Practise a loot roll with a pretend item: the real window, made-up players, no points.
- The button "Help" beside the tabs explains the page you are on. "All lessons" plays any lesson again.

RAID SIGN-UP, STEP BY STEP
- My sign-up asks one thing at a time: roles, raids, your week, dates that differ, your group, a last look.
- Want, Can, Backup and No stand side by side, each with what it means. No day is filled in for you.
- Once you are signed up you see everything on one page: click a date in the calendar to change it, or Change
  beside a line. Your sign-up stays valid; please go through the steps once.
- Nothing gets lost: closing the window, /reload or logging out saves your changes.
- Every two days a small window asks whether your next raid days are still right. Change a day right there.
  Never in a fight or an instance. Settings > Chat switches it off. It replaces the question on Thursdays.
- One sign-up for all your characters: days, dates and raids count for each of them. Per character you choose the
  roles and how much you want to raid on it: First choice, Also good, Only if needed or Not raiding.
  You get one seat a night, whichever character it is. Your characters must be linked; the first page helps.
- Going or Absent in the calendar also answers for your seat in This week, and the other way round.
- Not signed up and not interested? "I don't raid" on the weekly card stops it.

LINKING YOUR CHARACTER TO DISCORD
- /gl link CODE answers with a matching key at once. Press "Enter matching key" under your code in Discord and you
  are linked, no officer needed.
- No key shown, or you are an officer? Then it works as before: your code is passed on and Discord asks you to confirm.

WISHLISTS AND ITEMS
- Raids > Wishlists: wish for items of the open raids and see what the others wish for.
- Raid items show their quality colour.
- Loot > Items lists the raid items of the open raids and which boss drops them.

RAIDS AND TABS
- Raids are numbered by date: the first raid of the week is raid 1.
- My sign-up and This week (officers: also Planning, Draft, Raid night) are right under Raids now.
- Calendar has its own tab at the top. Audit and Raid Tools are gone. Officers find Sync under Leadership.
- Officers: "Extend" in the draft copies a raid's group to a second night and shows which day suits most.
- Officers: Propose knows who plays which characters and never plans two of them on one night.
  All officers who plan raids must update.
```

## Changelog for 0.15.0

```
LINKING YOUR CHARACTER TO DISCORD
- /gl link CODE now works when no officer is online. Your game and every guild member online with this version
  keep your code and pass it on as soon as an officer's PC is there. You don't have to type it again.
- It counts when you type the code, not when it arrives. So type it within 30 minutes of getting it in Discord;
  the private message to confirm can come later.
- Officers: /gl link on the PC that collects the guild chat works too.

GOOD TO KNOW
- Please update, even if you are linked already: the more of us have this version, the surer a code arrives.
```

## Changelog for 0.14.0

```
RAID SIGN-UP AND THE GUILD WEBSITE
- What you save in the raid sign-up on our guild website now reaches the game too. "My sign-up" then says
  "Changed on the website" with the date. It can take a while: an officer's PC brings it into the game.
- Change your sign-up here or there: the newest one counts.
- I'll be there and Can't make it, answered on the website, show on your raid in the game.

RAID PLANNING (OFFICERS)
- A raid week published on the website appears in the hub for the whole guild: the raids, the seats and the
  calendar entries.
- Planning shows "from the website" beside a sign-up that was saved there.
- One officer whose PC is connected to the website is enough for the whole guild. The website shows how to
  connect one: Officers > Companion.

GOOD TO KNOW
- Please update: on 0.13.0 or older, "My sign-up" keeps showing your older sign-up after you changed it on the
  website. The officers already see the new one.
- Nothing else changed. You don't need the website: signing up in the game works as before.
```

## Changelog for 0.13.0

```
OFFICERS: PLEASE ALL UPDATE TOGETHER
- Loot points no longer overwrite each other, but only between officers on 0.13.0. Until everybody has it,
  don't press Sync on the Points page and don't change loot settings on an older version.

RAID SIGN-UP
- Say whether you like your raids competitive or relaxed. Players who like the same are put together where it fits.
- Name up to three members you would like to raid with. The more names, the less each one counts.
- Raid hours can start at 10:00 and end at 09:00. An hour after midnight counts for the evening before, and the
  form says so.
- The days have colours: Want green, Can yellow, Backup orange, No red. Going, Tentative and Absent in the calendar
  have them too.
- The Raid News card also tells you when your raid starts at another time, and once when the week is published and
  you have no seat.

RAID PLANNING (OFFICERS)
- Planning: correct a member's sign-up (Edit) or take them off it (Remove). The member sees who did it, and what
  they save afterwards counts.
- Draft: hand a seat to somebody else in one step, or let a player play their other role. Players who named two
  roles show up with both.
- Draft: add another group or a second night by hand, empty or with the same players.
- Raid night: who tanks, heals and deals damage at a glance, who runs neither DBM nor BigWigs, and a second page
  for the loot: loot table, rules, your group's points and what dropped tonight.
- Leadership > Addons and look: who runs DBM or BigWigs, and how many use Classic or Modern.

LOOT
- The highest roll wins: main spec still goes before off spec, then the higher roll. Points only decide a tie on
  the same roll, and whether you have enough to ask. Only loot masters on 0.13.0 give items this way.
- The roll window shows everybody's answers and rolls as they come in, highest first, and stays open after you
  answer. Your own line is green.
- Click an item in Loot > Items: under "Won by", click a name to see who rolled what. Only raids you were in.
- Points you missed while offline arrive by themselves, usually within three minutes of logging in, when an
  officer who has them is online.
- Loot > History > All drops: every green or better item your PC saw drop in a raid, night by night, with the boss
  and who got it. Kept on your PC only.

GUILD CHAT AND LOOK
- Short alt tags are on again for everybody. Your own tag can only use letters of your main's name, in their
  order. You can still switch it off afterwards.
- Modern look: choose the base and the accent colour yourself (Settings > Interface > Your colours).

FIXED
- A guild member whose name the loot master's addon read without the surname was treated as a guest and needed
  30 points to ask for main spec. Members need 0 again.
- The guild calendar starts on Monday.
- Changing a loot setting no longer replaces everybody's points with that officer's list.
- A loot setting changed by a second officer is no longer ignored.
- "Since your last login" no longer repeats what happened while you were online.
- The sign-up fits a narrow window, the loot rules follow when you resize, scroll bar arrows are whole.
- Modern: pop-ups stand out from the window behind them, links and tabs no longer run into each other.
- Classic: whole section bars, clear lines around number boxes, no black corners, and the chosen UI scale shows.

GOOD TO KNOW
- An officer still on 0.11.0 plans with the first of the three names only, and dates a raid that starts between
  06:00 and 09:00 a day too early.
- A member still on 0.11.0 does not see it when an officer corrects their sign-up.
- The addon tells your guild whether DBM or BigWigs runs and which look you use. No other addon is named.
```

## Changelog for 0.11.0

```
RAIDS
- Raids last 3 hours now, from 20:00 to 23:00 server time (were 2 hours).
- My sign-up: say from which hour to which hour you can raid (one window for all days). Each raid starts at
  the hour most of its players can come, and your raid card shows that time.
- Tanks and healers may sign up with only that role; the form warns that a second role gets you a seat
  more often.
- Every Thursday the Raid News card asks whether your sign-up is still right: press Still right, or Open
  to change it.
- Officers, Draft: tick "keep this raid as it is" and press Propose again: that raid keeps its night and its
  players, the rest is planned anew.
- Officers: before you publish a changed week, the dialog lists who is moved, no longer seated or newly
  seated. They see it on their Raid News card.
- Officers: a raid's card says how many can come, and when all of them could stay longer.
- Officers, Planning: each sign-up's status fits on one line and no longer runs into the next rows.

LOOT
- Loot > History: click an item to see who asked for it (main spec or off spec), every roll and who won.
- Disenchanters and bank characters are one list each for the whole guild (Loot > Rules, set by officers).
  An item goes to the first of them who is in the raid; with no disenchanter in the raid, nothing is given.

GOOD TO KNOW
- Officers: please update. A player on 0.10.0 still shows raids as 2 hours until an officer on 0.11.0 has
  been online, and does not see a tank or healer who signed up with one role.
```

## Changelog for 0.10.0

```
CLEANER AND LIGHTER
- Amazing Hub lost the parts that never worked on WoW: Forever or that nobody used: the alliance tools, the
  recruiting tools (welcome lines, auto-invite), guild achievements, guild founding, Mythic+, the retail loot
  council and the attunement tracker. Raids, loot, crafts, roster and bank work as before.
- The Korean and Chinese translations are gone.

FIXES
- Classic look: a search field keeps room for the × on the right, so long text no longer runs under it.

GOOD TO KNOW
- After the update, /amazing compat may list an error you saw before one more time, as new.
```

## Changelog for 0.9.6

```
- Officers are now guild ranks 0 to 3 (were 0 and 1). An officer can still change this in Settings.
```

## Changelog for 0.9.5

```
RAIDS
- A planned raid now shows only to the players who have a seat in it: in the calendar, on the dashboard and in
  This week. Nobody else sees it or can answer it. Officers still see the whole plan in This week.
- Raids are always listed by date, earliest first.
- Officers: "No raids on" in Draft closes single nights of a week, e.g. when a raid opens later than the reset.
- Officers: the planner fills tank seats first and is content with five different classes in a 10.
- Officers: below the raids, Draft lists who has no raid at all that week, and who has no 10 or no 20 and can
  look for a group (guests included).

OTHER
- Guild chat: the short alt tag is on by default: [M] on a main, the main's name on an alt. It also knows the
  alts the officers confirmed for points.
```

## Changelog for 0.9.4

```
RAIDS
- First come, first served: with more sign-ups than seats, the earlier sign-up gets the seat. Changing your sign-up
  keeps your place; withdrawing loses it.
- New box in the sign-up: "Reserve raid lead", if you can lead in an emergency.
- A card appears on your screen when you get, lose or change a raid seat, or still have to answer. Officers also see
  who can't come and which guests are waiting.
- Raid times also show in your own time zone if it differs from the server's.
- Officers: Propose also plans raids that have no raid lead yet.

LOOT AND POINTS
- Points belong to the player: all your characters share one balance. Link yours with /amazing myalts; an officer
  confirms each alt once.
- Nobody can fall below -30 points. You need at least 0 points for main spec and -10 for off spec (players outside
  the guild: 30 and 20).
- The loot table shows your own points. Guests see their points change during the raid.
- Officers: name fields list the raid, the guild and the guests; a first name is enough. The loot table says whether
  anybody in the guild already knows a recipe.

ITEMS AND CRAFTING
- Item card: click an item in the search, the guild bank or the loot history to see where it drops, who can craft
  it, how many the bank holds and who won it.
- Loot > Items: raids and dungeons, their bosses and what the guild saw them drop. It fills for everybody as we raid.
- Item tooltips say where an item drops, once the guild has seen it.
- Crafts: the new column LEARN shows the skill you need to learn a recipe.
- Item and recipe data of game build 1.60.1.71309.

OTHER
- "Discord" in the bottom bar: the link to join our Discord.
- Shorter alt tags in guild chat.
- Removed the pages Raids > Sessions and Loot > History > Equity. Attendance is still recorded.

FIXED
- Players were listed twice in the points, and raid points went to the wrong entry. Old double entries are merged.
- The window stuck to the mouse after making it very small.
- Your own dot on the world map.
- A Lua error when pointing at a spell or buff during a fight.
- Trading a won item to a player with a surname.
```

## Changelog for 0.9.3

```
Amazing Hub:
- Guests: players outside the guild who raid with us can install the pack. Their hub (/amazing) shows only
  the raid sign-up, their own raids and the loot rules; the J key keeps opening the game's own window.
  A guest's sign-up reaches the officers while the guest is in a group with a guild member who has the pack.
- Officers: new guests show first in Raids > Organisation > Planning as "guest, waiting"; press Accept guest.
  Propose gives accepted guests only the seats the guild leaves open.
- Loot > Rules: the guild's loot rules on one page in plain words, with your own points on top.
- Fixed: the points for attending a raid night (20) were never paid by themselves.
- Officers, Loot > Rules: settings, and a list of special items that go to the bank character or the
  disenchanter without a roll. Loot > Points > Account settings: the off-spec price and how far below zero.
- Loot master: the loot table says what the winner will pay before you award, and what to do with an item
  nobody asked for (a button sends it to the guild bank).
GuildLedger:
- Does nothing in a guild that is not ours.
```

## Changelog for 0.9.2

```
Amazing Hub:
- Fixed: after using a Whisper or "Ask them" button of the hub, /ginvite typed in chat was blocked by
  the game ("blocked from an action only available to the Blizzard UI") until a /reload. The hub no
  longer writes into the game's chat box: its whisper buttons open a small box of the hub's own;
  write or keep the text, press Enter or Send. Answers arrive in chat as usual.
- Raid sign-up, "I would like to raid with": as you type, matching guild members are listed (class
  colour, level, online); click one. Beside the box the chosen member is shown, or a note when the
  name is not a guild member.
- The guided tour: its texts are no longer cut off; no close button any more, also when shown again
  (Next leads through it); Settings > Profile > "Start the guided tour" and the search ("tour",
  "tutorial", "welcome") start it. Everyone gets the tour once more, also those who finished it.
```

## Changelog for 0.9.1

```
Amazing Hub:
- The tour is now a guided tour that leads you through the hub once (about a minute): a gold frame
  shows each feature, you type in the search and click the tabs yourself, and it ends on the raid
  sign-up. Closing the hub only pauses it; it continues where you left. Everyone sees it once, also
  those who already saw the short tour of 0.9.0.
- /amazing tour shows it again (with a close button); /amazing tour skip ends it.
```

## Changelog for 0.9.0

```
Raids (the Raids tab is on for everyone now):
- Raids > Organisation > My sign-up: your roles in order, the raids you want (10, 20, 40), how many nights a
  week, your week in two rows of wide buttons (Want / Can / Backup only / No) and single dates for the next
  six weeks. Each character has its own sign-up; officers confirm they received it ("Received by ...").
- This week: your raids with night, 20:00 to 22:00 server time, lead and role; I'll be there / Can't make it;
  where you are a backup and why you got no raid; the whole plan.
- For officers: Planning (the sign-ups in numbers, what limits the raids, nights against roles, settings,
  approving raid leads), Draft (the week proposed by the addon, changed by hand, published as calendar
  events), Raid night (invite in one click per step, who is missing, close the night, counts per raider).
- "My raids" widget on the Now page.

Loot (the Loot tab is on for everyone now):
- One loot system for the whole guild: points with a fixed price. Main spec before off spec, then the most
  points, then the roll. Main spec 30, off spec 20, the price shows on the roll buttons.
- Wishlists, soft reserves, bidding and the other loot models are hidden (their data stays).

Amazing Hub:
- A short tour of the important places the first time you open the hub; /amazing tour shows it again.
- Search finds words in any order ("bank guild"), members by rank or class, every setting, and places
  like "raid sign-up" or "craft orders".
- The member list has no left panel any more: rank and class are columns.
- Role icons (tank, healer, damage) in front of guild chat lines: off by default, switch them on in
  Settings -> Chat.
- Craft orders: no "materials delivered" step and no trade bars; each order says who brings the
  materials. "Ask them" on an enchant whispers the enchanter.
- /amazing compat shows what you can do about a feature that stepped back on its own line, in gold.

For officers who collect: the raid sign-ups, published weeks and counts go into the guild's archive too.
```

## Changelog for 0.8.0

```
Amazing Hub, new look and new start page:
- The whole window in the WoW: Forever style: parchment pages, leather bars, the guild's tabard on top,
  cut-corner cards and buttons, a bigger resize grip.
- The Now page is made of widgets: Needs me, Next raid, Craft orders, Guild chat, Activity, Next event,
  Guild pulse, Guild bank, Your loot, Raid opens, Recruitment. Choose which ones show, their order, how
  many per row, their size, and make single widgets 2 or 3 places high (Settings -> Interface -> Now page
  widgets, or the "Adjust widgets" widget).
- The server time, with its time zone, at the bottom right: the same clock for everyone in the guild.
- "Game guild window" is now "Classic Guild UI"; the member search says "Search members".
- An unknown /amazing command now points to /amazing help.

Works with other addons (tested with every common UI suite):
- Errors are caught and kept instead of popping up; /amazing compat (Settings -> Data -> Other addons)
  shows them with your addon list, ready to copy for Discord.
- A feature that keeps failing next to another addon switches itself off quietly ("1 off" in the footer);
  "Try every feature again" brings it back.
- The guild key leaves Blizzard's guild window alone with the gamepad UI, ClassicUI Forever or
  EllesmereUI's guild skin.
- Open the hub from the game's addon menu (under the minimap) and from info-bar addons.
- Guild bank bars no longer float over bag addons' windows.

GuildLedger:
- Errors are caught the same way and reported to the guild's collectors (which part, versions,
  other addons involved; never chat or names), so officers see problems without anyone having to ask.
```

## Changelog for 0.7.0

```
Amazing Hub, rebuilt on the newest version of its base (big update):
- Search box in the title bar ("Search everything"): members, recipes, items, bank, settings and tabs
  as you type. Click a line to go there; Enter opens the marked line; Shift + click links an item.
- Crafts: an opened recipe shows how many of each material the guild bank holds, the recipe itself and
  what teaches it (plans, pattern, formula ...). Shift + click links the item, the recipe or the plans.
- Craft orders: send an order to one crafter and they also get a whisper telling them about it.
- Members list: a Reset button (rank, class, search and sort back to normal); sorting by a column mixes
  online and offline members (Settings -> Interface -> Member list to keep online first).
- Every search field has an x to empty it. Windows of the hub come to the front when opened or clicked.
- A window closed while folded to the bar opens full size again.
- Shift + click links items from materials, wishlists, loot and search results into chat.
- Guild chat annotation on by default: level and alt tag, no class icon (once; your own choice stays).
  Set your own tag in Settings -> Chat -> Guild chat ("My own tag").
- UI scale from 60 % to 140 %.
- Whispers from the hub (warnings, add-on reminders, order notes) now reach members with a surname.
- The officers' Joined column also uses GuildLedger's earlier join dates (marked ~).
- Your saved hub data is carried over to the new format automatically.

GuildLedger:
- The login greeting with the message of the day comes 30 seconds after login.
- Guild members' dots on the world map move more often and glide.
- Join dates worked out from a member's first guild chat line.
```

## Changelog for 0.6.0

```
- Settings → Collector (officers): one switch, "I am a collector (I run the GuildLedger companion on this PC)",
  with a "Reload now" button after a change. Replaces typing /gl collector on|off. Players change nothing.
- Bottom bar of the hub: "Game guild window" opens the game's own guild window and always shows.
  (Settings → General → "Guild button opens Amazing Hub" off: the guild key opens the game's window.)
- Roster "Last seen" also shows the game's last login, so members without the addon have a time.
- Leadership → Ranks: the up/down arrows show only for members below your own rank.
- Leadership: the Engagement tab is gone (it counted recruiting posts and invites, which WoW: Forever
  does not allow addons to do).
- Settings → UI scale: five buttons (80 % to 120 %) instead of the slider that jumped around.
- Loot equity: plain words ("due loot", "lots of loot") and a line saying what the table compares.
- Everything from 0.5.4 (below) is included.
```

## Changelog for 0.5.4

```
- New Settings → Chat messages → Developer mode (or /gl dev on): GuildLedger tells you in chat what it
  shares with other players: chat history found after login, which collector asked for missing chat text,
  how many lines came from which player, how many are still missing, and when everything is complete.
- Collectors fetch long gaps faster: while players keep sending missing lines, the collector asks again
  after about a minute instead of waiting 15 minutes.
- /gl status → Sharing with other players: lines still without text (with times), and who filled how many.
- Item tooltips: "Crafted by" lists at most 5 guild members (online first) and counts the rest.
- The minimap button and guild-window button now say "Amazing Hub" everywhere.
- A greeting when you log in, from Maupa's sprite, with the guild's message of the day
  (switch it off in Settings → Chat messages or with /gl welcome off).
- Click a column heading in the DKP standings and the Professions tables to sort by it; click again for the
  other direction.
- World map: your own dot is hidden (the game's arrow shows you); Settings → World map → "Show my own dot"
  brings it back (/gl map me on).
- Your own tag in guild chat: with "Annotate guild chat" on, the hub writes a tag such as "(alt of …)" in
  front of each guild line. Settings → General → Chat → "What others see in the brackets for my lines": type
  a short text (e.g. "Floy", 16 characters at most) or tick "Show no tag at all". Empty = the usual alt tag.
- Settings → Loot opens with the LOOT SYSTEM section unfolded, so DKP / Points is easy to find.
- Wishlist window: "Import from Discord" adds the wishes you entered in your guild's Discord (/wish export there).
```

## Changelog for 0.5.3

```
- Quiet by default: neither addon writes anything in chat by itself any more (no login line, no sync notices).
  The answers to your own commands and clicks still show.
- New Settings → Chat messages: switch the pack's chat messages back on (or /gl messages on).
- Guild members on the map, new options in Settings → World map:
  - show only members in your zone or on your continent (e.g. in Elwynn Forest: only those in Elwynn Forest)
  - choose on which maps dots appear: zone maps, continent maps, the world map
  - names next to the dots
  - "Who sees me": only players who open the map of your zone, not continent or world maps
```

## Changelog for 0.5.2 (already released)

```
- Settings: every section folds open and closed (all closed at first), so the page stays tidy.
- New Settings → World map section: show/hide your position and the guild members' dots, and style the dots:
  round or square, size, dark outline, and a colour for every class (with a live preview).
  Also by command: /gl map shape round|square, /gl map size 6-24, /gl map outline on|off, /gl map reset.
- The map switches moved from the Ledger tab to Settings → World map.
- The download unpacks cleanly into two folders, GuildLedger and AmazingHub.
```

## Changelog for 0.5.1 (already released)

```
- Amazing Hub looks like the game's own windows by default (Classic); Modern in Settings → Interface style.
- Raids, Loot and Trials tabs are off by default; switch them on in Settings → Modules.
- Discord link box in the hub's Ledger tab.
```

---

## Publish a new version

1. **Version number** — raise it in four places, all the same (e.g. `0.5.2`); a test fails if they differ:
   - `addon/GuildLedger/GuildLedger.toc` → `## Version:`
   - `addon/GuildLedger/Store.lua` → `S.VERSION`
   - `addon/AmazingHub/AmazingHub.toc` → `## Version:`
   - `addon/AmazingHub/Core/Config.lua` → `AmazingHub.VERSION`
2. **Run the tests:** `python -m pytest addon/tests`, then the same for `companion/tests`, `bot/tests` and `tools/tests`
   (all must pass).
3. **Build the packages:** `powershell -ExecutionPolicy Bypass -File .\tools\package-collector.ps1`
   → `dist\Amazing-Forever-Guild-Pack-<version>.zip` (and the collector zip, which is **never** uploaded).
4. **Upload:** CurseForge → your project → *Files* → *Upload File* → choose the Pack zip.
   - Game version: WoW: Forever 1.60.1 (interface 16001)
   - Release type: *Release* (or *Beta* for a test round)
   - Changelog: the lines for this version (as above)
5. CurseForge checks every file; the pack contains only Lua, TOC, XML, fonts, textures and text, so there is
   nothing for its scan to flag. Approval usually takes a few hours.
