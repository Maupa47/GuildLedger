# Tour

Teaches the hub one thing at a time (admin, 2026-12-26; before: a tour of fourteen steps everybody had to go through).

- **The first-run welcome**: two pages, the look and where to start. The only part that is compulsory.
- **"Start here"**: the first card on the Now page, at most four things a member can do, each with a yellow "!" (also on
  its tab) and a button that plays a lesson of up to three steps on the real page. An entry is ticked by what the member
  really did, never by clicking through; the x takes it off. With nothing left to do the card is gone. Officers have three entries more (plan a
  raid week, run a loot night, what is new for them): walks that press nothing, ticked when read to the end.
- **For everybody, at any level** (admin, 2027-01-01): the search (type, click a result) and the Crafts tab (find a recipe, who makes
  it, how to order; the lesson sends nothing). Last in the list, ticked when read to the end.
- **The practice roll**: the real roll window with a pretend item (`Features/Loot/PracticeRoll.lua`); nothing is sent.
- **"Help"** at the right end of the tabs (until 2026-12-28 a small "?"; gold as long as a lesson is open): what the open page is for,
  its lesson, and **All lessons**.
- **All lessons** (admin, 2026-12-28: "tutorial more obvious"): the card with every lesson, the done ones with "Again"; until the window closes.

**Files, in load order**: the original hub's `Onboarding.lua`; ours `Tour.lua` (plays a lesson: the gold frame, the box
beside it), `Lessons.lua` (the entries, the lessons, the texts of the "?"), `StartHere.lua` (the card, the ticks, the "!"
on the tabs), `PageHelp.lua` ("Help").

**A new lesson**: an entry in `Lessons.ENTRIES` (its fields: the file's head comment; a step's fields: `Tour.lua`). **A new
tab** needs a text in `Lessons.PAGES`; the test fails without one. Texts: a few words, no abbreviations; the test counts.

**Joined to the rest** (wraps nothing; `test_tour_wraps_no_function_of_another_file`): `Now/NowWidgets.lua` makes room
for `StartHere.Banner` and refreshes it; `UI/Window.lua` has the "Help" button and tells `PageHelp.TabChanged`; the
`/amazing` command (`Core/Commands.lua`) asks `PackTour.Command` first; the Settings button and the search open the list
through `PackTour.Restart`. The lessons read `OrgPanelFrame.views` and the Raids tab's `SubTab(key)`, `Wishes.Mine`, `Ledger.linkRow` and the Crafts panel's
`state.open`, `detail` and `RecipeOpen`, and the search's `packSearchBox`, `PackSearch.drop` and `PackSearch.picked`. A guest has no list, no lesson and no "?" (`PackTour.Start`, `StartHere.Pending`,
`PageHelp.TabChanged` ask `Guest.Is`).

**Saved data** (account-wide): `AmazingHubDB.startHere` = `{ done = { [entry] = time }, off = { [entry] = true } }`,
`AmazingHubDB.style`. `AmazingHubDB.packTour`, the old tour's version, is no longer read.

**Messages**: none.

**Known limit**: the addon knows that a Discord code was sent, not that Discord confirmed it; a member linked another way
takes the entry off with the x.

**Checks**: `docs/dev/checks/tour.md` (round ST). Tests: `addon/tests/test_hub_tour.py` (`hub_tour.lua`: the player with
a made-up lesson; `hub_tour_hooks.lua`: list, texts, practice roll, welcome, on the whole hub).
