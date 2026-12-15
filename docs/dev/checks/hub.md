# In-game checks: The whole hub: rounds that cover many features

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

## Hub round U3 (Amazing Hub on GuildOS 1.40.0, branch repin-140, 2026-11-24) — run when ready

Needs: the branch checked out, `.\tools\install.ps1` run once more (it links the new folder `AmazingHubDev`), a
`/reload`. Back up `WTF\Account\<ACCOUNT>\SavedVariables\AmazingHub.lua` first (copy it somewhere): the hub's
saved data moves to a new key (H8) and the old hub cannot read it back. Paste what differs.

**With the developer addon** (your own install; the character screen's AddOns list shows "Amazing Hub (developer
features)" ticked):

| # | Do | Expect |
|---|---|---|
| H1 | log in, `/amazing` | the window opens, no Lua error (BugSack); the About text says "Amazing Forever Guild Pack" |
works
| H2 | Settings → each sub-tab (Profile, Interface, Chat, Modules, Rules, Data) | every heading has + or −; the first section of a page is open, the others closed; a click opens or closes it |
works
| H3 | Settings → Chat → "Chat messages"; Interface → "World map"; Profile → "Collector (officers)" | our three sections at the end of those pages, switches work as in 0.6 |
works
| H4 | Settings → Chat → Guild chat | under "Short tag": "What others see in the brackets for my lines" with a Save button, and "Show no tag at all" |
text gets shortenend to "brackets for my li..." also "Floy. Empty: the us...", i understands [M] on main, [Main] on an alt says main or the mains name? if it says the main put in the brackets "your maincharacters name" , also who does it work now with saving alts?
| H5 | Settings → Interface → UI scale | five buttons 80%–120%, the current one gold; a click rescales at once |
works, do a bigger range like 60 70 ... 130 140%
| H6 | Groups tab → create a group | "Also post in guild chat" and "Invite whoever asks" are there, both **unticked** |
i did it, i coulkd do both once, looking for group and looking for members, once i was able to post it through the ui in guildchat, bute the other times nothing happend, after /reload looking for group works, but looking for members i cant get to work, trtied different actions, group configs, post to guild on and off , its get posted on the active tab but not published in guildchat
| H7 | Leadership tab | sub-tabs "Bulk actions", "Without AmazingHub", "Chat alerts", "Alert rules" are there |
tested bulk actions, can set filter and all, i see preview but when i actuall click next nothing happens, like actual command doesnt get written in chat maybe same issue as h6, reminder whisper to get the addon also didnt work
| H8 | Bank tab (officer, at the bank) | the Cleanup sub-tab and the Cleanup button in the bank bar |
seems work, i was able to post a request
| H9 | a member's detail → Warn | the "Only record it, without a whisper" box is there |
also whisper didnt go out
| H10 | Ranks sub-tab | arrows only on members below your rank |
yes
tested professions tab, orders get posted but whispers again dont go out
| H11 | Loot window → Accounts (DKP standings) i see the tabs but couldnt test it, Professions → Recipes and Crafters | clicking a heading sorts, again flips, with an arrow | yeah sorting works, but if u do a sort by lvl exampl it should mix the offline and online players, not list first all onlines by level and then all offlines by level
| H12 | Wishlist window | "Import from Discord" in the title bar | couldnt test it but was there
| H13 | the data you had before 21/11 and since (Raids, wishlists, notes) | both are there; in the SavedVariables file the old key `"<guild>-"` still exists and `_packRealmMerged` names it |

**Without the developer addon** (untick "Amazing Hub (developer features)" in the AddOns list, log in; this is
what CurseForge players get):

| # | Do | Expect |
|---|---|---|
| H14 | Groups tab → create a group | neither "Also post in guild chat" nor "Invite whoever asks"; nothing is said in /g | ah answers it from before
| H15 | Leadership tab | no "Bulk actions", "Without AmazingHub", "Chat alerts", "Alert rules"; `/amazing bulk` says "Not available" | answered later
| H16 | Bank tab | no Cleanup sub-tab, no Cleanup button at the bank | works
| H17 | Warn a member | no "Only record it" box; the text label says it is kept with the warning; the member gets **no** whisper |
| H18 | a second player with the old 0.6 pack online at the same time | no Lua errors on either side; roster and professions sync both ways |

ah okay that answer some things in regards to issues i emntioned

Tick the developer addon again afterwards.

Result (2026-11-24): H1–H3, H5, H7 (list and preview), H8, H10–H12 work; H13–H18 not run yet. Fixed after the round:
- **No whisper ever went out** (H7 reminder, H9 warn, profession orders): our guild-members-only check did not
  know Forever's whisper form "First-Surname". It now compares names without case, spaces and hyphens against
  the roster (`Compat.InOurGuild`, test `test_whispers_reach_guild_members_by_their_whisper_name_only`).
- **H7 Next did nothing visible**: on Forever the game refuses /gpromote from an addon, so the hub prints the line
  to type, and our quiet-chat setting hid it (the secure Next button was not a counted click). Every mouse click
  now counts (`GLOBAL_MOUSE_DOWN`, PackTweaks).
- **H6 only the first post reached /g**: upstream's limit of one hub line in guild chat per 5 minutes (LFG and
  group share it), kept on purpose. The repeat every 10 minutes is dropped by Forever (needs a click); the button
  "Post in chat" on your own group shows the minutes left ("in 3m").
- H4: the field is "My own tag" with the explanation as a note under it; the short tag reads "[M] on a main,
  the main's name on an alt". H5: nine buttons 60 %–140 %. H11: the roster mixes online and offline members
  except when sorted by Last seen.

### Hub round U3b (after the fixes; `/reload` is enough, the folders are linked)

| # | Do | Expect |
|---|---|---|
| H19 | warn a guild member who is online, without "Only record it" | they get the whisper | works
| H20 | Leadership → Without AmazingHub → remind one member | they get the whisper | works
| H21 | Professions → an order to an online crafter | they get the whisper | no whisper got send
| H22 | Bulk actions → set up a promote → Next | chat says "Type /gpromote … in chat"; typing it works; Next shows the one after | yeah but thats useless, i also know the command for kicking, it just says what i need to type, how come it can whisper but not automatically type this?
| H23 | Settings → Chat → Guild chat | "My own tag" with Save, the note under it is whole; Interface → UI scale 60 %–140 % | yeah works, but instead of lines write textlines otherwise its confusing what is ment
| H24 | Members list, sort by Level, then by Last seen | Level mixes online and offline; Last seen puts online first | yes works perfect
| H25 | H13–H18 above | as written |

Result (2026-11-25): H19, H20, H23, H24 work. H13, H17, H18 still open. Fixed after the round:
- H21: an order reaches the crafter through the hub (guild addon message), never by whisper (my expectation in
  H21 was wrong). But the Whisper buttons (Orders, the craft finder, Recipes "Can you craft …?") opened
  `/w First Surname`, which whispers "First" with "Surname" as the text. They now use the whisper form
  "First-Surname" (`AmazingHub:OpenWhisper`).
- H22: works as the game allows. Promote, demote and remove are protected actions: WoW lets only Blizzard's own
  code run them, and blocks an addon even from a click (Forever 1.60.1, measured 2026-11-04 for guild invites:
  the call, a secure macro button and a line left in the chat box were all refused). A whisper is not
  protected, so the hub may send it. Nothing to fix.
- H23: the tag texts say "guild chat messages" instead of "lines".

### Hub round U3c (`/reload`)

| # | Do | Expect |
|---|---|---|
| H26 | Professions → Orders → Whisper on an order of a member with a surname; Recipes → "Can you craft"; the craft finder's whisper | the chat box opens on `/w First-Surname …`; Enter sends it to the right person |
| H27 | Settings → Chat → Guild chat | the note and "No tag at all in front of my guild chat messages" read clearly |
| H28 | H13, H17, H18 | as written |

Result: (pending)

## 0.9.0 before distributing (2026-12-04)

| # | Do | Expect |
|---|---|---|
| P9-1 | an account that never saw the tour: open the hub | after a moment the Now page, a pulsing gold frame around the window, a small box in its middle: "Amazing Hub", 1 / 14, **no close button**; **Next** is grey for about a second and a half |
| P9-1a | Next, Next | the gold frame goes around the widgets, then around the "Adjust widgets" card; the rest of the window is dimmed; the box jumps each time (right of the window, then under the card) |
| P9-1b | Next: "Search" | the search box is framed, green line "Type two letters.", no Next; type two letters: the step moves on by itself, the result list is framed; Next empties the box |
| P9-1c | Next | "Classic Guild UI": the footer link is framed, the box above it |
| P9-1d | "Click the Crafts tab." | the Crafts tab is framed and nothing happens until you click it; then Crafts is framed. The same for **Settings** and **Raids** |
| P9-1e | after the Raids tab | "This week" is shown and framed; Next; "Click My sign-up." frames that button; click it: "Sign up!" with **Done** (on a character below level 58: "Opens at level 58. ...") |
| P9-1f | **Done** | the tour is gone, you are on Raids > Organisation > My sign-up; it does not come back; `/amazing tour` shows it again, now **with** a close button |
| P9-1g | on any step: close the hub (ESC), open it again; enter combat | the box and the frame disappear with the hub and in combat; back on the same step afterwards; nothing is marked as seen |
| P9-1h | on a "Click the ... tab." step: wait 20 seconds; or make the window so narrow that the tab moves into the » menu | a Next appears that opens the tab itself |
| P9-1i | on a step that shows a tab: click another tab | within a second you are back on the step's tab |
| P9-1j | `/amazing tour skip` | the tour ends and counts as seen (for officers who help somebody) |
| P9-1k | look at the gold frame and the dimming in both styles (Classic, Modern), at UI scale 0.8 and 1.2, with the window at the right screen edge | the frame sits on the feature, the dimming covers the window and nothing else, the box stays on the screen |
| P9-2 | Roster | no left panel; Rank and Class columns (an account that chose its own columns keeps them) |
| P9-3 | someone with roles set (or a raid sign-up) writes in guild chat | no icons at first (off by default); Settings > Chat > "Role icons" on: icons in front of the line; off again removes them |
| P9-4 | search "bank guild", "officer", "priest", "raid sign", a word from a setting you never opened | Guild bank; members of that rank / class; the place "Raid sign-up"; the setting (click: Settings opens on its page) |
| P9-5 | Crafts: an enchant, **Ask them** on a crafter | the chat box opens: "/w <name> Can you craft <enchant>?" |
| P9-6 | send a craft order, the crafter accepts | the order says "Materials: <you / name> brings them" or "Materials: the crafter's own"; the crafter has **Done** and Whisper; no trade bar on the trade window, no mail bar |
| P9-7 | `/amazing compat` with EllesmereUI's guild skin on | a gold "What to do:" block above the report; in the report a line "WHAT TO DO: type /eui, open …" |
| P9-8 | save a raid sign-up, `/amazing reset`, log in again | the sign-up is still there |
| P9-9 | a collector `/reload`s; after the bot's next round | the archive holds the sign-ups (admin: `sqlite3` on the server, `SELECT member, at FROM raid_signups`) |

Result: (pending)

## 0.9.2 fixes (2026-12-05)

Install the new pack (or `tools\install.ps1`), `/reload`.

| # | Do | Expected |
|---|---|---|
| P10-1 | Crafts: open an enchant, click **Ask them** next to a crafter who is a guild member | A small hub box "Whisper to <name>" with "Can you craft [enchant]?" in it; the game's chat box does **not** open |
| P10-2 | Press Enter in that box | The whisper appears in chat as sent by you; the box closes |
| P10-3 | Right after P10-2, type `/ginvite <a name not in the guild>` in the normal chat box (an officer who may invite) | The invite goes out; **no** "blocked" message, no offer to disable an addon |
| P10-4 | Roster: right-click a member, Whisper (and the Whisper on a craft order) | The same hub box; Escape closes it without sending |
| P10-5 | Raids > Organisation > My sign-up, "I would like to raid with": type two letters of a member's name | A list of matching members (class colour, level, offline marked) under the box |
| P10-6 | Click a name in that list | The name is in the box; beside it the member in class colour with level; Save works |
| P10-7 | Type a name that is not in the guild | Beside the box, in orange: "Not a guild member: pick a name from the list." |
| P10-8 | `/amazing tour`, go through all steps | Every box shows its whole text (Crafts "... Order from them.", Settings "... The search finds settings too." in full, nothing cut off with "..."); no × on the box, also on this replay. A player who finished the 0.9.1 tour gets it again once after updating |
| P10-9 | Settings > Profile > Getting started | The button says "Start the guided tour" and starts it; the old welcome window does not open |
| P10-10 | Type `tutorial` (and `welcome`) in the hub's search | A line "Guided tour (welcome tutorial)"; clicking it starts the tour |

## Hub V1: display faults fixed and colours for the sign-up's answers (2026-12-15)

Set-up: `.\tools\install.ps1 -Copy`, restart the game, `/console scriptErrors 1` or BugSack. VC1 proves the new build.

**Classic look** (Settings > Interface > style Classic)

| # | Do | Expect |
|---|---|---|
| VC1 | `/amazing` > Raids > Organisation > My sign-up, click a day four times | the line at the button's foot goes green (Want), yellow (Can), orange (Backup only), red (No); soft at both ends, no plain yellow bar |
| VC2 | the same page, "Single dates": click a later date four times | the same four colours with W, C, B, N; the fifth state (like the weekday) has no line |
| VC3 | drag the window narrow (until just before the tabs fold away) | Saturday, all seven date columns, the three raids and "I can lead a raid" stay inside; day buttons may say "Backup" |
| VC4 | Loot > Rules: drag the window wider and narrower | the page follows while you drag; the brown bars end before the scroll bar |
| VC5 | look at the scroll bar's arrows on Loot > Rules, Raids > Raid Tools, Raids > Audit, Leadership | both arrows whole, nothing cut on the right |
| VC6 | brown bars on Loot > Rules, Raids > My sign-up, Groups | angled corners on both sides, the first bar whole at its top, the text under it not touched |
| VC7 | Roster: the number boxes at the top; also Groups and Bank | a clear thin line all around each box |
| VC8 | search fields and number fields, the window's four corners | no black corners |
| VC9 | the minus button folds the window, plus unfolds it | folded: a plain dark bar, readable; unfolded: as before, no black corners |
| VC10 | Settings > Interface > UI scale, click another size | the chosen size is dark with the gold line, the others are not |

**Modern look** (Settings > Interface > Modern)

| # | Do | Expect |
|---|---|---|
| VM1 | choose the other style | the question "Reload the interface now ..." stands in its own lighter box with a border |
| VM2 | press Reload, open the window at once | footer links side by side; Settings sub-tabs not touching, also after leaving the game and logging in again |
| VM3 | Raids > My sign-up | the same four colours; the lines above "Raids I want" and "My week" do not touch the tick box or the drop-down |
| VM4 | open a few other popups (a member, a raid in the calendar > edit, Loot > import) | each lighter than the window behind it |

| # | Do | Expect |
|---|---|---|
| VX1 | Guild > Calendar, an event of the game's own: Going, Tentative, Absent (also on the Now tab's next raid) | your answer has a green, yellow or red line |
| VX2 | save the sign-up, `/reload`, open it again | the days are as saved |
| VX3 | BugSack | no new Lua error |

Result: (pending)
## Hub round ND: the December notes (2026-12-15)

Set-up: `.\tools\install.ps1 -Copy`, restart the game, `/console scriptErrors 1` or BugSack. "Officer" = rank 0 to 3.
ND-8 to ND-13 need a raid group; ND-12 needs a second player.

| # | Do | Expect |
|---|---|---|
| ND-1 | Play a few minutes (somebody crafts, joins or loots something), log out to the character screen, log in again at once | the window "since your last login" does not open, or shows only what happened while you were out; nothing from before your logout |
| ND-2 | Look at guild chat after the first login with this version | every alt's line has the short tag of its main again, yours too, also if you had switched it off before |
| ND-3 | Settings > Chat > My own tag: type a few letters of your main's name in their order (a main called Floyd Mainchar could take `Flom`), Save | it is taken; your next guild line shows it to others with this version |
| ND-4 | Type letters that are not in that order (for Floyd Mainchar `molF`), Save | a sentence says why it is not taken; the old tag stays |
| ND-5 | Switch your tag off, `/reload` | it stays off (the reset happens only once) |
| ND-6 | Raids > Organisation > My sign-up: fill one, two, then all three boxes of "I would like to raid with", Save, `/reload` | all three are as saved; a name twice is kept once; an empty box in the middle closes up |
| ND-7 | The same page, the hours: open "from" | the list starts at 10:00 and ends at 09:00; choosing 02:00 shows the line "02:00 is after midnight: for Friday that is the night from Friday to Saturday." |
| ND-8 | Officer: Raids > Organisation > Raid night with a published raid | two buttons, Raid and Loot. Raid: when, lead, who tanks, heals and deals damage, who is missing |
| ND-9 | Officer: press Loot there | your master looter line, five buttons (Loot table, Points, Loot rules, Loot history, All drops), the points of your group, what dropped tonight |
| ND-10 | Press each of the five buttons | each opens its place; no Lua error |
| ND-11 | In a raid: loot a boss, then Loot > History > All drops | every green, blue and epic item is there once, with the boss and the time; no grey or white one |
| ND-12 | In the same raid: another player gets an item while you stand near, then far away | All drops names the player who got it; write down whether it worked near and far, and whether the surname is there |
| ND-13 | Choose a raid night in the drop-down there | only that night's items |
| ND-14 | Officer, with DBM or BigWigs running: Leadership > Addons and look | your own line names the addon and its version; members on older packs say "not known"; the line "Look: ... Classic, ... Modern" counts each player once |
| ND-15 | Switch DBM and BigWigs off, `/reload`, the same page; then Raid night | your line says "no raid addon"; in a raid you are seated in, your name stands after "No raid addon" |
| ND-16 | Settings > Interface > Modern, Reload. Then Settings > Interface > Your colours: click Base colour, move the wheel, press Okay; the same with Accent colour; press Reload | the small preview changes while you move; after the reload the whole window has the colours and all text is readable. "Back to the original colours" and Reload: as before. Cancel in the wheel: nothing changes |
| ND-17 | Officer of rank 2 or 3: Guild > Calendar | the button "New Event" is there; an event made with it shows for another member too. If the button is missing: Settings > Guild rules > "Who is an officer in Amazing Hub", write down which ranks are ticked; an officer who still sees the ticks ticks the rank there once and the whole guild gets it |
| ND-18 | Officer: publish a week, then change one raid's start hour and publish again | a player in that raid gets the Raid News card with the new time |
| ND-19 | A signed-up player without a seat, after the week is published | the card says once that the week is published and they have no seat |
| ND-20 | BugSack / `/amazing debug` | no new Lua error |

Result: (pending)

## Hub round RX: 0.12.0 beside 0.11.0, before the release (2026-12-15)

Two characters in the guild, online at the same time: **A** on the new build (close the game, `.\tools\install.ps1 -Copy`,
start it) and **B** on 0.11.0 from CurseForge (a second PC, or a member who has not updated). At least one is an officer.
Stop at the first check that differs and do not release.

| # | Do | Expect |
|---|---|---|
| RX1 | A: `/amazing compat`, read the first line | "Amazing Hub 0.12.0, GuildLedger 0.12.0, client 1.60.1..." |
| RX2 | Both: `/amazing`, Roster | each sees the other online, with the right class and level |
| RX3 | B: Raids > Organisation > My sign-up, change a night, Save; the officer looks in Planning. Then A changes a night and adds a second name to raid with | both changes show within a minute; B's hub shows no error |
| RX4 | The officer: Loot > Points: Award 1 point to the other character (Reason "Other (type it)", text: test), then Charge 1 | the other character sees +1 within a minute, then the old balance |
| RX5 | A (officer): Leadership > Addons and look | B's line says "not known (pack 0.11.0)" |
| RX7 | A (officer): Loot > Points > Account settings: change "Off spec pays", save; then set it back | B's points are all as before; B's Loot > Rules shows the number; no error on B |
| RX8 | only if B is an officer: B changes "Off spec pays", saves | A's points are all as before. A may keep the old number (known: the officer must update); set it back on A |
| RX9 | A (officer): Raids > Organisation > Planning, **Edit** beside B, change a day, Save | A sees the change; B's own My sign-up still shows the old one (known) and no error |
| RX6 | Last, both: `/amazing errors` | no new error; the known "result 9" and "tried UNKNOWN()" lines (OPEN.md section 2) do not count |

Result: (pending)
