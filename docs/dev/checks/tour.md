# In-game checks: the tutorial (Start here)

How to use this file: do the steps in order, note under "Result" what differs. `/console scriptErrors 1` or BugSack, so that
Lua errors are visible. When every check of a round has passed, the round moves whole to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

## Tour ST: the Start here list, the practice roll, the "?" (2026-12-26)

Before: `.\tools\install.ps1 -Copy`, restart the game. No second player needed. ST-9 needs a character below level 58, ST-10 a
group.

| # | Do | Expect |
|---|---|---|
| ST-1 | `/amazing` | No tour starts. At the top of **Now** a card **START HERE**, at most four lines. What you have done has a green tick (signed up: "Get into a raid"); "Win your first item" is open, because nobody has practised yet |
| ST-2 | Look at the tabs | A yellow **!** on **Loot**, and on the tab of every other open line; none on a tab without one |
| ST-3 | Click **Practise** | The loot roll window opens with "Practice Sword", beside it a box "A boss dropped a sword". The window says: nothing is sent and no points change |
| ST-4 | Click **Main spec** | Bramble 61, Oakley 97 and you with 84 are listed; the box says you win, because main spec goes first |
| ST-5 | **Next**, then **Done** | "What it costs" names the guild's prices; then both windows are gone. On **Now** the line is ticked, or the whole card is gone if it was the last one. Your points in **Loot > Points** are unchanged |
| ST-6 | On **Raids** click the **Help** at the right end of the tabs | A card says what the page is for, with a button **Show me**. A click on another tab closes it |
| ST-7 | Click **Help** on Raids again, then **Show me** | A gold frame on the Raids tab, then on your sign-up (its steps, or the overview once you are signed up); the box has a **Later** button and an **X**. The X ends it and nothing changed |
| ST-8 | The **Help** on every other tab, once | Each has its own text, nothing is cut off or lies over another text |
| ST-9 | On a character below level 58: `/amazing` | "Find anything" and "Have something crafted", no "Get into a raid" |
| ST-10 | Start any lesson, then get into combat; after combat look again | The box is hidden in combat and back afterwards, no error |
| ST-11 | `/amazing tour skip`, then `/amazing tour` | The card is gone; then it is back with what is not done |
| ST-12 | **Settings > Profile > Getting started > Open the Start here list** | The Now page with the list |
| ST-13 | Close the hub, type `/run AmazingHub:SetSetting("onboarded", false)`, then `/reload` | The welcome has two pages; its last button **Open my list** opens Now |
| ST-14 | `/amazing`, make the window as narrow as it goes | The list keeps title and button; the **Help** is still there and no tab lies under it |
| ST-15 | On a character from level 58 with an empty wishlist: **Wish for an item > Show me** | Gold frame on Raids, then on **Wishlists**, then on the items. One click on **Wish** ends the lesson; the line on Now is ticked or gone |
| ST-16 | As an officer: **Plan a raid week > Show me** | Three boxes: Planning, Draft, This week. Nothing is planned or published by it; after **Done** the line is ticked or gone |
| ST-17 | As an officer: **Run a loot night > Show me** | Three boxes: Raid night, Loot > Points, Raid night. Nobody is invited, no points change |
| ST-18 | A member who is no officer looks at Now | No "Plan a raid week" and no "Run a loot night" |
| ST-19 | BugSack | No new Lua error |
| ST-20 | `/amazing`, look at the right end of the tabs | A button **Help**, always red, also when START HERE is done or put away (Modern look: red line and red text) |
| ST-21 | **Help** on any page, then **All lessons** | The Now page with every lesson; the done ones have a green tick and a button **Again** |
| ST-22 | **Again** on "Bid for your first item" | The practice window opens again; nothing is sent |
| ST-23 | **Show less**, or close the hub and open it | The short list is back, or gone if all is done |
| ST-24 | **Practise** beside "Bid for your first item" | A pretend item with a bid box; the box beside it says who wins and what it costs. It is open for everybody once, also for those who practised a roll before |
| ST-25 | As an officer: **New for officers > Show me** | Three boxes: Draft (a second night), Raid night (raid loot leader), Leadership > Data (unusual sign-ups). Nothing is changed by it |
| ST-26 | `/amazing`, **Help > All lessons**, then **Show me** beside "Find anything" | A gold frame around the search box at the top, the box beside it says "Type two letters or more" |
| ST-27 | Type `ra` | By itself the next box: the gold frame is around the results, and the box covers none of them |
| ST-28 | Click a line of the results | The hub goes there; the last box says that Shift + click puts an item's link into your chat. **Done**: the search box is empty again |
| ST-29 | The same lesson again, but click somewhere else while the results are open | The results close, the gold frame goes to the search box; a click into it brings them back |
| ST-30 | **All lessons > Have something crafted > Show me**, **Next**, then click any recipe | The gold frame is around the opened recipe: who can make it, who brings the materials, Send order. Press **Done**, not Send order: no order was sent |
| ST-31 | **Help** on the Now page and on Crafts | Each has **Show me** for its new lesson |
| ST-32 | BugSack | No new Lua error |

Result: (pending)

**Before the release**: three members who hardly know the hub try it while the admin watches and says nothing. Can each of
them, without a question, sign up for a raid and say how a loot roll works? What they stumble on is fixed first.
