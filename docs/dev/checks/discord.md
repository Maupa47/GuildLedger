# In-game checks: Discord: sign-up, links, roles and forums (the bot's community side)

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

## Community round 0.7.0 (2026-11-24) — run when ready

Needs: the 0.7.0 bot deployed (`.\tools\deploy.ps1`), a second Discord account for the sign-up checks, a
member without the addon for C8, the 0.7.0 addon pack on the admin's PC for C15–C18. Setup steps are in
docs/discord/SERVER.md. Paste what you see in the right column when it differs.

| # | Do | Expect |
|---|---|---|
| C0 | **Link chain (before anything else):** a member types `/link` in Discord, then `/gl link CODE` in game on their main; a collector `/reload`s | Discord DM "the character … used your link code"; **Confirm** → "Linked"; `/chars` lists the main. Then the member logs in on an alt (same WoW account), the collector `/reload`s again: a second DM "… logged in on the same WoW account", Confirm → both listed |
| C1 | admin: `/setup gate channel:#test role:@<members' role>` in a test channel | "Verify button posted …"; the message with a green **Verify** button in `#test` |
| C2 | second account: press **Verify** | a message only you see: "press **the …**" and five emoji buttons |
| C3 | press a wrong button twice, then the right one | "That was not it (2 tries left). Press …", then "(1 try left)", then "Thanks, checking done"; the role appears; `#gl-ops` "✅ Bot check passed" (if monitoring is on) |
| C4 | a fresh check: press three wrong buttons | "Try again in 10 minutes"; Verify again within 10 minutes says the same |
| C5 | after passing: the bot's DM | your welcome text (default if none), the addon link (`/setup addon`), three link steps, a **Get my link code** button that answers with a code |
| C6 | second account with DMs from server members off: pass the check | the same welcome shown right after the check, only to you |
| C7 | `/setup welcome`, write a text, Save | "Saved. New members get:" with the text and the link steps |
| C8 | a member **without the addon**: Get my link code, then in WoW write `!link CODE` in guild chat; a collector `/reload`s | DM to confirm that character; `#guild-chat-log` shows `!link ••••`, never the code |
| C9 | `!link CODE` with a code older than 10 minutes | no DM (the bot log says "code expired") |
| C10 | officer: `/linkapprove user:@member character:<their character>` | "Linked: … (approved by you)"; their roles/nickname follow; a second time: "already linked" |
| C11 | member: `/main character:` (names suggested), with `/setup nickname mode:on` | "Main character: …"; the server nickname becomes that name within a minute |
| C12 | admin: `/setup rolemenu preset group:languages`, `/setup rolemenu preset group:interests`, `/setup rolemenu post channel:#pick-roles` | a panel with two menus; a member picks "Deutsch" and "Raids": "Done: added Deutsch, Raids"; the role Deutsch now exists (made by the bot). Picking nothing in Interests removes Raids only |
| C13 | admin: `/setup directory forum:#characters` (forum with class tags), wait 10–30 minutes | a help post, one post per linked member titled with their main (class tag), "Not linked yet: A-C" … posts; a later rank change edits exactly that post |
| C14 | right-click a member → Apps → **Characters**; `/whois character:` (type 2 letters) | their characters with level, class, rank, armory link (level 10+), forum post; `/whois` suggests names |
| C15 | addon 0.7.0: log in (not /reload) | the sprite's greeting about 30 s after login, not before |
| C16 | two players share the map in the same zone, the other opens the world map | the dot moves about every 3 s and glides instead of jumping; `/gl status` → World map shows no throttling |
| C17 | collector: a member types `/gl link CODE` while you are online; open `/amazing` → Ledger | "Link requests waiting: 1" and **Send now**; press it: the interface reloads, the line is gone, the DM follows after the upload |
| C18 | Discord `/joined character:` for a member whose join the archive did not see | a date with "first guild chat line in the archive" when they wrote before the member list first showed them |

Result: (pending)

## Sign-up 2, phase F0: fixes from the community round (2026-12-01) — after deploying the bot

Deploy first: `powershell -ExecutionPolicy Bypass -File .\tools\deploy.ps1`. Then repeat these from the community
round; write what differs in the last column.

| # | Do | Expect |
|---|---|---|
| F0-1 (C5) | second Discord account: **Get my link code**, use it in game on a character that is **already linked to your first account**; a collector `/reload`s | a private message: "… is already linked to another Discord account …". With private messages from the server off: press **Get my link code** again, the same text is shown above the new code |
| F0-2 (C8) | the same with `!link CODE` in guild chat | the same message; `#guild-chat-log` still shows `!link ••••` |
| F0-3 (C10) | officer: `/linkapprove user:@member character:` and type 3 letters of a name | names that contain those letters, not only names from A; the answer comes at once ("Linked: …" or why not) |
| F0-4 (C11) | as a member: `/main` | if Discord still blocks it, check SERVER.md section 1 step 4 (Integrations and *Use Application Commands*); the suggestions are only your own linked characters |
| F0-5 (C12) | `/setup rolemenu post channel:#pick-roles` | "Role panel posted …" and the panel in the channel |

Result: (pending)

## Sign-up round 2 (2026-12-08) — after deploying the bot and the steps of docs/discord/SERVER.md section 3

Accounts: **you** (admin, officer) and **T**, a second Discord account that plays a guild character (below: "Tess", a
rank that is not protected). T starts without any role. If T is linked from an earlier round: `/unlink user:@T` first.

| # | Do | Expect |
|---|---|---|
| S0 | you: start of the bot; `/setup show` | the bot is online; a line "New sign-up: on; guests: @Guest; officers' channel: …; ranks …: index 0 to 1; class roles: on" |
| S1 | somebody who has a role today and never signed up | nothing changes for them, also an hour later |
| S2 | T: **Verify**, press the named button | the same message now asks **Who are you?**; T has no role yet |
| S3 | T: **I am a guest** | T gets Guest; the text says the voice channels are open; T sees only those. One button: **I play in the guild now** |
| S4 | T: press it, type two letters that many names have | at most five names with their level, never a class; "type the surname too"; **Search again**, **Not on the list** |
| S5 | T: **Search again**, the name of the guild master | pressing it: "needs the in-game link", with **Get my link code** |
| S6 | T: **Search again**, a character you linked | "already taken" |
| S7 | T: a stranger's character, the wrong class twice | "one more try", then "closed for you for 24 hours"; a line in the officers' channel |
| S8 | T: Tess, the right class | "Tess is yours"; **Continue**, **Add another character** |
| S9 | you: restart the bot (`ssh <server>`, `sudo systemctl restart guildledger-bot`); T: press **Continue** in the same message | it goes on: the two menus (if set up) |
| S10 | T: pick a language, **Finish** | Guest gone; roles Member (named), the class (coloured), the language; nickname Tess; a private message with the link steps. T sees voice and the Discord guild chat, not the in-game guild chat |
| S11 | T: **Verify** again | the summary: Tess (main), not verified; Add a character, (Change main), Change roles, Get my link code |
| S12 | T: **Add a character**, a made-up name, **Not on the list**, a class | "waits for an officer"; the officers' channel has Approve / Decline |
| S13 | you: **Decline** | the message says who declined; T gets a private message. Once more with another name and **Approve**: it says approved |
| S14 | right-click T → Apps → **Characters**; `/whois character:Tess`; `/linkstatus` | Tess "not verified"; "named by @T (not verified)"; three numbers: verified, named, neither |
| S15 | T: **Get my link code**, `/gl link CODE` in game on Tess; a collector `/reload`s; **Confirm** | Verified and the rank role; the whole server is open; Tess is shown without "not verified" |
| S16 | a link takes a named character: T adds a character you play but have not linked; then you link it in game | it is yours; T gets a private message; the officers' channel a line |
| S17 | T: **Verify** → **Change main** (with two characters) | nickname and class role follow |
| S18 | T's characters all leave the guild (or: wait for a real case) | nothing for 7 days, then Guest and one private message |
| S19 | T leaves the server and comes back within a week | roles are there again |
| S20 | C9 and C13 to C18 from the community round above | as written there |

Result: (pending)
## Round DR: the bot posts published raids (2026-12-15) - after deploying the bot

Set-up: the new bot is deployed; a text channel for the raids where the bot may View Channel, Send Messages and Read
Message History.

| # | Do | Expect |
|---|---|---|
| DR-1 | `/setup show` | "Published raids: not set": nothing is posted until you choose a channel |
| DR-2 | `/setup raids channel:#your-channel` | the answer names the channel and says "Without names"; a warning if the bot cannot write there |
| DR-3 | Wait five minutes with a published week in the archive | one message for the week: each raid with date and time (in your own time zone), lead, seats taken and open; nobody is pinged, no player names except the lead |
| DR-4 | Compare the dates and times with Raids > This week in game, also one raid that starts after midnight | the same |
| DR-5 | In game: move one raid to another night, Publish; `/reload` on a collector's PC; wait five minutes | the same message is updated; a second, short message says what changed |
| DR-6 | `/setup raids channel:#your-channel rosters:True`, wait five minutes | the message now lists tanks, healers and damage; after the next change it also says who moved |
| DR-7 | `/setup raids` without a channel | "Raid posts off"; nothing more is posted |

Result: (pending)

## Instant link with a matching key (0.16.0)

Needs: the 0.16.0 bot, companion and pack. First on **your** PC: log in, wait three minutes, `/reload`, wait three
minutes (makes this week's guild key and hands it out). **M**: a member below officer rank, not linked, with 0.16.0.

| # | Do | Expect |
|---|---|---|
| IK-1 | You: `/gl status`, under Discord link | "Weekly guild key: here, from …" |
| IK-2 | M, online with you for two minutes: `/gl status` | the same line |
| IK-3 | You log out. M: **Get my link code** in Discord, `/gl link CODE` in game | at once in chat: "your matching key is ABCD-EFGH …" |
| IK-4 | M: **Enter matching key** under the code, type the key | "Linked: … is now your character." and the Linked Member role, without any `/reload` of yours |
| IK-5 | You: a new code, `/gl link CODE`, enter the key | "The key is right, but an officer's character is not linked by a key …"; after your `/reload` the old message, if you are not linked yet |
| IK-6 | M (or anybody): a new code, `/gl link CODE` on another character that is not linked, then send the key to the bot as a private message | the same answer in the private chat |
| IK-7 | anybody: a new code, three wrong keys | "does not match", the third time "closed for matching keys" |

Result: (pending)

## Link codes without an officer (0.15.0)

Needs: 0.15.0 on **your** PC (collector) and on a member's (**M**, rank below officer, not linked) and a second
member's (**B**); the 0.15.0 bot. Vox and Moonboy offline, or on 0.15.0 too.

| # | Do | Expect |
|---|---|---|
| LK-1 | You are logged out. M: **Get my link code** in Discord, `/gl link CODE` in game while B is online | M's chat: "link code sent. You are done here …". B: `/gl status`, under Discord link: "Kept for other members until a collector is online: 1." |
| LK-2 | M logs out. More than 30 minutes later you log in, wait two minutes, then `/reload` | M gets the private message to confirm; B's `/gl status` no longer has the "Kept for other members" line |
| LK-3 | M, alone online with the pack, types a new code and logs out; later you and M are both online for 20 minutes, then you `/reload` | M gets the private message |
| LK-4 | You: a new code, `/gl link CODE` on your own PC, `/reload` | "This PC is a collector …", then your private message |
| LK-5 | You are logged out, B is online: a member without the pack writes `!link CODE` in guild chat. Later you log in, wait three minutes, `/reload` | that member gets the private message |

Result: (pending)

## Linking week (2026-12-25) — after deploying the bot and the website, before the announcement

**You** and **T**, a second Discord account with no linked character. `/setup week start` writes to every member
without a link, so LW-1 to LW-8 use a **test role** that only T has.

| # | Do | Expect |
|---|---|---|
| LW-1 | Make a role `Week test`, give it to T only. `/setup week start role:@Week test ends:` a day in the next week, like `2027-01-04 20:00` | "Preview, nothing has happened. 1 member(s) …" and the text of the message |
| LW-2 | the same with `sure:True`, at any hour | "The week is open until …"; within two minutes T gets the private message with **Get my link code** |
| LW-3 | T: open amazing-forever.com, sign in with Discord (wait five minutes after LW-2) | a yellow bar "You are looking around", every page of the menu opens, no Officers page |
| LW-4 | T: Loot > an item > add to the wishlist, or vote in a poll | nothing is saved; "To take part, link your character first" |
| LW-5 | T: **Get my link code**, `/gl link CODE` in game; you `/reload`; T: **Confirm** | T has the linked members' role and not `Week test`; T's server name is the main's name; the yellow bar is gone |
| LW-6 | `/unlink user:@T`, take the linked role from T, give T `Week test` again, wait five minutes; `/setup week end` | "Nothing has happened. 1 member(s) …" |
| LW-7 | `/setup week end sure:True` | T's website closes at once; within two minutes the role is gone and the officers' channel says "1 member(s)" |
| LW-8 | `/setup week undo` | T has the role back within two minutes; then `/setup week end sure:True` again to finish the test |

Result 2026-12-25, run by Claude in the admin's browser with one test account: LW-1, LW-2 (private message at 05:12, after
the night limit was removed), LW-6 (without the `/unlink` part, T was never linked) passed; LW-7 and LW-8 passed for the
role and the counts. LW-5 passed in two halves: the admin linked their own account with `!link CODE` and **Confirm**, and
the test account got the linked members' role, lost `Week test` and got the main's name through `/linkapprove`. Open: LW-3,
LW-4; in LW-5 the yellow bar; in LW-7 the website closing at once and the officers' channel line. The test week was closed
at 05:46.

**The real week** was started 2026-12-25 06:29 (`/setup week start`, 157 members without a link, end 2027-01-02 20:00).
Only the admin decides on `/setup week end`.

## RC: raid channels and raid messages (2026-12-28), after deploying the bot

Needs: the linking week over, the bot's rights in the RAIDS group (docs/discord/SERVER.md, "Raid channels"), a published week
with a raid ahead in which **you** have a seat, and **M**, a linked member with a seat in the same raid.

| # | Do | Expect |
|---|---|---|
| RC-1 | `/setup raidrooms category:RAIDS officers:@Amazing Officer state:preview` | "Raid channels: preview"; within a minute the officers' channel lists each raid's channel, how many raiders can be let in and who is not linked. No channel is made |
| RC-2 | `/setup raidrooms state:one raid raid:1` | within a minute `raid1〡day〡place` stands in RAIDS with a pinned post: date, lead, line-up, two buttons |
| RC-3 | M looks at RAIDS; then a member **without** a seat looks | M sees the channel and can write; the other one does not see it |
| RC-4 | M presses **Can't make it** in the channel | only M sees "you can't make it" with a button to undo; within a minute the channel is gone for M, and says "Can't make it: M" and the open seats |
| RC-5 | M presses **I'll be there** in the answer | M has the channel back within a minute |
| RC-6 | `/setup raidrooms messages:me` | you get one private message with your raids, the link to the channel and the buttons; nobody else gets one |
| RC-7 | press **I'll be there** in it | "you'll be there", and the message above shows ✅ |
| RC-8 | website > Admin: *Send website raid plans into the game* is on. An officer with a connected companion logs in, waits two minutes; look at Raids > This week | your answer from RC-7 is there |
| RC-9 | change the published week (another time for raid 1), then `/reload` as a collector | the channel says "New time", you get "Your raids changed" |
| RC-10 | one hour before the raid | the voice room opens, the raid's role is pinged once |
| RC-11 | two hours after the raid; two days after | the voice room is gone (once it is empty); the channel and the role are gone, every other channel is there |
| RC-12 | `/setup raidrooms state:on messages:on` | channels for all published raids; the private messages go out slowly, about four a minute |
| RC-13 | extend a published raid to a second night (Draft > Extend, publish), `/reload` as a collector | the same channel says "One more night" and its name has both days; the voice room stays from the first night to two hours after the second, the role is pinged an hour before each night |
| RC-14 | open a raid's channel | below the post with the line-up stands "Commands for this channel"; a click on `/raidping` there puts the command into the message box |
| RC-15 | as officer or that raid's lead: `/raidping message:Test` in the raid's channel | one message "📣 @Raid … your name: Test", the raiders get a ping; only you see "Sent", how many got the private message and who was not reached |
| RC-16 | a raider who is neither lead nor officer uses `/raidping` | "Only this raid's lead and the officers can ping the whole raid.", no message |
| RC-17 | after RC-15, look at your own private messages (you need a seat in that raid) | "📣 your name in #raid channel (Raid n …): Test" with the button **Stop these messages**; a click on the channel opens it |
| RC-18 | a raider who said yes declines in the addon, then an officer with the companion types `/reload` | within about two minutes the raid's post shows them under "Can't make it" and the seat as open |

Result: (pending)
