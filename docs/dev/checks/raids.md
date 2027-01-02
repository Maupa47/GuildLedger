# In-game checks: Hub, raid organisation (Raids)

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

Earlier rounds all passed on 2026-12-24; they are in the archive.

## Raids TB: fewer tabs, "Call /roll" and Shift + click on loot (2026-12-26)

Before: `.\tools\install.ps1 -Copy`, restart the game, `/console scriptErrors 1` or BugSack. TB-6 to TB-9 need a raid
group; two people are enough (make the group a raid).

| # | Do | Expect |
|---|---|---|
| TB-1 | `/amazing`, look at the tabs | **Calendar** stands between Raids and Loot |
| TB-2 | Click **Raids** | One row of sub-tabs: My sign-up, This week, Planning, Draft, Raid night. No Organisation, Audit or Raid Tools |
| TB-3 | Click each of the five | Each opens the screen it opened before; your sign-up is unchanged |
| TB-4 | Click **Calendar**, then **Guild** | The month as before; Guild opens on Activity and has no Calendar |
| TB-5 | Click **Leadership > Sync**, then **Sync now** | The list who has the addon and which version |
| TB-6 | In a raid as leader or assistant: as master looter, Alt + click an item in your bags (the loot table opens) and press **Call /roll** | One raid warning with the item, "want it? Type /roll (main spec) or /roll 99 (off spec)" |
| TB-7 | The other player types `/roll` while the roll is open | The roll appears in the loot table as before |
| TB-8 | In the roll popup: open a chat box (Enter), then Shift + left click the item's name | The item's link is in the chat box. Pointing at the name shows its tooltip |
| TB-9 | The same on an item in the loot table's left list | The link is in the chat box; the selected item does not change |
| TB-10 | A member who is no officer opens Raids | My sign-up and This week only; no Leadership tab |
| TB-11 | BugSack | No new Lua error |

Result: (pending)

## Raids SU: the sign-up in steps and the reminder (2026-12-26)

Before: `.\tools\install.ps1 -Copy`, restart the game, `/console scriptErrors 1` or BugSack. SU-1 to SU-6 need a character of
level 58 or more that is **not** signed up (or press **Withdraw** first; that gives up its place in the order of sign-ups, so use an alt).

| # | Do | Expect |
|---|---|---|
| SU-1 | `/amazing` > **Raids** > **My sign-up** | "What do you play?" with three roles; six steps on top; **Next** is grey and a yellow line says what is missing |
| SU-2 | Click a role, then an answer under "Would you lead a raid?", then **Next** | Step 2, "Which raids, and how often?"; step 1 on top is green |
| SU-3 | Pick a raid and a number of nights, **Next** | "Your usual week": no day has an answer; the four columns say what they mean |
| SU-4 | Answer all seven days, one click each | The line counts down ("3 days still need an answer."), then **Next** is red and works |
| SU-5 | On "Is anything different ...": click a date, pick **No** | A small menu opens at the date; afterwards the date is marked. **Next** works |
| SU-6 | **Next** past the group page, read "Is this right?", **Sign up** | The page shows your answers in words; then the overview "Your raid sign-up" with the calendar |
| SU-7 | In the overview click a date, pick another answer, then **Undo**; again, then **Save** | "Not saved yet." beside the buttons; Undo takes it back; Save keeps it |
| SU-8 | Press **Change** beside "Raids", change the nights, **Save** | Only that page opens; you are back at the overview with the new number |
| SU-9 | On a character that was signed up before the update: open **My sign-up** | The overview with your old answers and a yellow line asking you to go through the steps once; **Go through all steps** has them filled in |
| SU-10 | Pull the window as narrow as it goes and look at steps 3 and 4 and the overview; the same in the other look (Settings > Interface) | Nothing is cut off or on top of each other |
| SU-11 | On a level 60 character whose sign-up was confirmed more than two days ago: log in and wait up to a minute | "Can you still raid on these days?" with seven days. No line in chat |
| SU-12 | Click a day in it, pick an answer, **Save**; `/reload` and wait a minute | The window closes; My sign-up shows the change; the window does not come back |
| SU-13 | As an officer: **Raids > Planning**, **Edit** beside a member, **Cancel** | The one-page form as before; back at the list, nothing changed |
| SU-14 | BugSack | No new Lua error |

Result: (pending)

## Raids AL: one sign-up for all your characters (2026-12-26)

Before: `.\tools\install.ps1 -Copy`, restart the game, `/console scriptErrors 1` or BugSack. You need two characters of level 58 or more on your
account, both in the guild (called Main and Alt here). Log in once on each.

| # | Do | Expect |
|---|---|---|
| AL-1 | With Main and Alt **not** linked: on Main `/amazing` > **Raids** > **My sign-up**, first step (or **Change** beside "Role") | "What do you play?" for Main only, and a line that names Alt with the button **Link my characters** |
| AL-2 | Press it; an officer confirms under **Loot > Points > Alts** | The page becomes "Who do you raid with?" with a row for Main and one for Alt |
| AL-3 | Main: a role, **First choice**. Alt: another role, **Also good**. Go through the steps, **Sign up** | The overview says "For all your characters" and names both with roles and priority |
| AL-4 | Log in on Alt, open **My sign-up** | The same days, raids and wishes; nothing to fill in |
| AL-5 | On Alt click a date, pick **No**, **Save**; log in on Main | Main shows the same date as No |
| AL-6 | On Main set Alt to **Not raiding**, **Save**; as an officer open **Raids > Planning** | Alt is no longer in the list; the number of sign-ups did not change |
| AL-7 | Set Alt back to **Also good**; officer: **Planning** | Alt's line says "also good, alt of Main" |
| AL-8 | Officer: **Raids > Draft**, **Propose** | Main and Alt never sit in raids on the same night; everybody else has a first seat before one of them has a second |
| AL-9 | In the draft, click a seat of the night where Main sits and look at **Replace with** | Alt is not offered as a free player for that night |
| AL-10 | Publish. Log in on the character that has **no** seat, open **This week** | "With ...:" your other character's raid, and that you answer on that character |
| AL-11 | Press **Withdraw** on Main, look at Alt | Both are off the list |
| AL-12 | BugSack | No new Lua error |

Result: (pending)

## Round DN: a seat given back is not "sat out" (2026-12-26)

Needs a published raid week in which somebody said "Can't make it" and an officer used **Put in ...**.

| # | Do | Expected |
|---|---|---|
| DN-1 | The week after, as officer: Raids > Draft, that next week, **Propose** | whoever gave the seat back is not placed ahead of earlier sign-ups; whoever asked for a raid and got none still is |

Result: (pending)

## Round NR: the record of a raid night (2026-12-26)

Needs the next pack version on the officers' PCs. Nothing new is visible yet: the record is read by Claude from the saved file or the
archive. No click is needed during the raid.

| # | Do | Expected |
|---|---|---|
| NR-1 | Publish a raid week; one raider presses "Can't make it", an officer uses **Put in ...**; raid as usual, at least one officer in the group with the pack | no Lua error, no new chat line |
| NR-2 | After the raid leave the instance, wait 25 minutes or log out, then `/reload` with the companion running | the companion's log names "raid nights" with a number above 0 |
| NR-3 | Tell Claude who declined, who came late, who was missing | the record says the same |

Result: (pending)

## Round DT: Leadership > Data (2026-12-26)

Needs the next pack version. DT-2 to DT-7 need at least one published raid that is over.

| # | Do | Expected |
|---|---|---|
| DT-1 | As officer: Leadership > **Data** | four buttons: Raiders, Raid nights, Loot and points, Sign-ups; Export on the right |
| DT-2 | **Raid nights** | your last raids with their date, who came, declined, did not show up, bosses down and length. A raid no officer's addon saw says "not recorded" |
| DT-3 | Compare one raid you remember; click it | each raider with the result, who was missing on top. It is what happened |
| DT-4 | **Raiders**, click somebody with a decline or a no-show | their raids, newest first, with what each added or took away |
| DT-5 | There: **Excuse** on one line, then **Undo** | "Excused by you" and fewer strikes in the line on top; Undo brings the old result back |
| DT-6 | A second officer opens the same raider after your Excuse | sees "Excused by ..." |
| DT-7 | **Export**, copy the text into an empty spreadsheet | one line per raider, columns split |
| DT-8 | In a published raid you have a seat in: Raids > This week > **Can't make it**, then one of the three reasons, then **I'll be there** | the reasons appear only after "Can't make it"; the chosen one is marked; the last click takes you back in |
| DT-9 | A member who is no officer; BugSack | no Leadership tab; no new Lua error |

Result: (pending)

## Round RW: declines and no-shows in the roster (2026-12-26)

Needs a raid night recorded with at least one decline or no-show (Leadership > Data > Raiders shows strikes).

| ID | Do | Expect |
|---|---|---|
| RW-1 | Raids > Planning, scroll to "The solver's weights" | a line "Taken off for: declines and no-shows (0 = off)" with 8 |
| RW-2 | Raids > Draft, **Propose** for a week with more sign-ups than seats | raiders with strikes lose the last seats to raiders without; a raid that is not full still seats them |
| RW-3 | the list "No raid at all this week" under the draft | behind a raider with strikes: "placed later: 1 no-show" (their own numbers) |
| RW-4 | set the weight to 0, Save, **Propose** again | strikes change nothing, "placed later" is gone; set it back to 8 |
| RW-5 | publish, then look at the week as a member | no word about strikes anywhere |

Result: (pending)

## Raids SV: Save where you look, and nothing lost (2026-12-28)

Before: `.\tools\install.ps1 -Copy`, restart the game, `/console scriptErrors 1` or BugSack. SV-1 to SV-4 with a character that is signed up,
SV-5 and SV-6 with an alt that is not (level 58 or more), SV-7 to SV-9 with a character that has a seat in a published raid.

| # | Do | Expect |
|---|---|---|
| SV-1 | **Raids > My sign-up**, click **Change** beside "Raids" | **Save** and **Cancel** stand on the left, right under the last answer |
| SV-2 | **Cancel**. In the calendar click a date, pick another answer, close the window with the X, open it again | The date has the new answer, and "Your changes were saved when you left the page." |
| SV-3 | Change another date, then type `/reload`; open My sign-up | The change is there |
| SV-4 | Change a date, click **Undo**, close the window, open it again | The date has its old answer |
| SV-5 | The alt: answer steps 1 to 3, type `/reload`, open My sign-up | "Your answers from last time are filled in."; the page is step 4. The officers' list (Planning) does not have the alt |
| SV-6 | Go on to step 6 "Is this right?" and close the window without **Sign up**; open it again | The overview: the alt is signed up. **Withdraw** if it should not be |
| SV-7 | **Calendar**, click the raid's day, click **Absent**; then **Raids > This week** | "Can't make it" is marked, the seat is open for the officers |
| SV-8 | In This week click **I'll be there**; then the calendar | **Going** is marked |
| SV-9 | In the calendar click **Tentative**; then This week | Still "I'll be there" |
| SV-10 | BugSack | No new Lua error |

Result: (pending)

## Raids EX: numbers by date and the second night (2026-12-28)

Before: `.\tools\install.ps1 -Copy`, restart the game, BugSack on. As an officer, with a week that has sign-ups. EX-7 and EX-8 after the bot's
and the website's deploy.

| # | Do | Expect |
|---|---|---|
| EX-1 | **Raids > Draft**, next week, **Propose** | The raids are numbered by date: the earliest is "raid 1", whatever its size |
| EX-2 | Move raid 1 to the last day of the week with its day list | It has the last number now, the others moved up |
| EX-3 | On a raid click **Extend: add a second night ...** | The days after it, best first, each with "7 of 10 can come"; on top maybe "Move it to ..., second night ..." |
| EX-4 | Pick a day | A new raid "raid N, second night" with the players who can come; the note says how many cannot. The first one has no **Extend** any more |
| EX-5 | **Discard draft**, then on a published raid of the week **Extend** and a day, then **Publish** | The published raid stays as it was, the second night appears in **This week** and in the calendar |
| EX-6 | The calendar's raids of the week | The same numbers as in This week |
| EX-7 | The bot's week post in Discord | The same numbers |
| EX-8 | The website: the raid page and the roster builder | The same numbers |
| EX-9 | BugSack | No new Lua error |

Result: (pending)

## Raids UN: unusual sign-ups (2026-12-28)

A friendly line on the raid card, and a list for the officers. The game can hardly show all four kinds in one evening; the rules are tested
with made-up raids. An officer with a second character or a helper:

| # | Do | Expect |
|---|---|---|
| UN-1 | **Raids > My sign-up**: every day on No, **Save**, close the window, wait half a minute outside a fight | A card "A word about your raids": your sign-up says no on every day of the next raid week |
| UN-2 | **Open** on the card | My sign-up opens |
| UN-3 | `/reload`, wait a minute | The card does not come again for that week |
| UN-4 | Less than a day before a raid, with a seat and no answer: log in | The card says the raid starts in less than a day, once |
| UN-5 | As an officer: **Leadership > Data > Unusual** | The players of UN-1 and UN-4 are in the list, each with what is unusual; most of the guild is not |
| UN-6 | **Export** on that page | The same rows as text to copy |
| UN-7 | A member who is not an officer | Sees no such list, and is told nothing about others |
| UN-8 | BugSack | No new Lua error |

Result: (pending)

## Raids NS: no-shows count until worked off (2026-12-28)

The game cannot show 12 weeks at once; the rule is tested with made-up raids. After the pack and the website's deploy:

| # | Do | Expect |
|---|---|---|
| NS-1 | **Leadership > Data > Raiders** | The text says a no-show stays until raids attended have taken it away |
| NS-2 | The website, **Data** (officers) | The same text, and the same strikes as in the game |
| NS-3 | In spring: a raider with one no-show older than 12 weeks who never came since | Still 4 strikes in both |

Result: (pending)

## Raids OP: all on one page, and a raid's own time (2027-01-01)

Not in 0.16.1: the version after it. OP-7 to OP-12 as an officer, on next week's draft.

| # | Do | Expect |
|---|---|---|
| OP-1 | `/amazing` > **Raids** > **My sign-up** (you are signed up), click **All on one page** at the top | All questions under each other with your answers: roles, raids, week, dates, group; **Withdraw** and **Step by step** at the top right |
| OP-2 | Scroll down, change one day | **Save** and **Undo** appear at the bottom, "Not saved yet." |
| OP-3 | Click **Save** | The buttons go; the page stays as one page |
| OP-4 | `/reload`, open My sign-up again | Still one page, with the change |
| OP-5 | Change something, do not save, click **Step by step** | The overview, with the change and "Not saved yet." Click **Undo** |
| OP-6 | On a character that is not signed up: **All on one page** | A yellow line beside **Sign up** names what is missing; once all is answered **Sign up** works |
| OP-7 | **Raids > Draft**: **Add a raid ...** > Another 10, **on ...** a day, **at ...** 18:00, **Add** | The new raid's card says "18:00 to 21:00"; the note says it too |
| OP-8 | Put two players in with **+ tank** and **+ healer** | The time stays 18:00 to 21:00; beside it how many of them can come |
| OP-9 | Click the time on the card | A list: "When most can come: ..." on top, then every hour with how many can |
| OP-10 | Pick **When most can come** on one raid, another hour on a second one, **Publish** | This week, the calendar and the raid's card on **Now** show these times |
| OP-11 | **Change the published plan**, swap a player, look at the times | No time moved |
| OP-12 | Discord, after a `/reload` of an officer with the companion, and the website | The raid's channel, the week post and the website show the same times; the voice room opens an hour before the raid's own start. A changed time is posted in the channel as "New time" |

Result: (pending)

## Raids VR: a raid without an officer is reported (2027-01-02)

You are the officer, V a Veteran (the rank just below the officers). Both have this version. VR-4 to VR-9 need a real raid of at least 10 minutes
without an officer in it, best a published one in which V has a seat.

| # | Do | Expect |
|---|---|---|
| VR-1 | You: **Settings > Officers**, click **Raids without an officer: who may pass on what** | Five lines, each with a rank; all say Veteran (your guild's name for it) "and above" |
| VR-2 | Set **Boss kills and wipes** to "Officers only", `/reload`, look again; set it back | It stayed. In the first line (loot) nothing below Veteran can be chosen |
| VR-3 | V: **Raids** | The tab **Raid night** is there, with **Raid lead window**; no "Close the night", no "Raid loot leader". A member of a lower rank does not have the tab |
| VR-4 | You stay out of the raid but online. V's raid kills or wipes on a boss, a green or better item drops, everybody leaves | Nothing appears in chat that was not there before |
| VR-5 | Wait 5 minutes, then **Leadership > Data > Raid nights** | The raid has its numbers (came, no-show, bosses, length) instead of "not recorded" |
| VR-6 | Click the raid | On top "Reported by V"; each raider is right. Somebody who came late says so |
| VR-7 | **Loot > History > All drops**, that evening | The items of that raid, with who got them |
| VR-8 | Excuse a raider who did not come, `/reload`, look again | Still excused |
| VR-9 | The same with all officers offline during the raid and for 10 minutes after it; then log in while V is online and wait 5 minutes | As VR-5 to VR-7 |
| VR-10 | No officer online: a seated raider clicks **Can't make it**. Then you log in (V online, the raider offline), wait 5 minutes | Raids > This week shows the no |
| VR-11 | BugSack on both | No new Lua error |

## Raids DT60: 60 single dates and a calendar of 12 weeks (2027-01-02)

Not in 0.16.1: the version after it.

| # | Do | Expect |
|---|---|---|
| DT60-1 | `/amazing`, **Raids**, **My sign-up**, scroll down | The calendar shows 12 weeks, this week first |
| DT60-2 | Click a date in the first row, one in the middle and one in the last row, pick **No** each time | The small menu is readable each time, above or below the date |
| DT60-3 | Set more than 20 dates, **Save**, `/reload`, look again | All dates are still there, also those in the last weeks |
| DT60-4 | An officer on 0.16.1 or 0.16.0: **Raids**, **Planning** | You are still in the list of sign-ups (that version knows your nearest 20 dates) |
| DT60-5 | An officer on the new version: **Planning**, **Edit** on your sign-up, scroll down | The same 12 weeks with all your dates |
| DT60-6 | **Go through all steps**, step 4 | "Nothing is different" stands above the calendar when no date is set |

Result: (pending)
