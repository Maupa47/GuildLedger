# Smoke test: does the pack still work?

One account, at most 15 minutes. Run it after a cleanup phase (docs/dev/cleanup-instructions.md) or before a release.
It only looks for things that broke; it does not test everything.

Write `ok` in the last column, or what you saw instead. If a Lua error appears: copy its text, note the row, go on.

**Before you start:** stay out of combat and out of dungeons. Best on an officer character of level 58 or higher.

| # | Do | Expect | Result |
|---|---|---|---|
| **Login** | | | |
| 1 | Log in. Type `/amazing compat`, read the first line of the window's text, write it here →. Close the window | "Amazing Hub ..., GuildLedger ..., client ...": both numbers the same, and the version you installed | |
| 2 | Type `/console scriptErrors 1` and press Enter | nothing visible. From now on every Lua error opens a window (with BugSack installed, look at BugSack instead) | |
| 3 | Type `/reload` | no Lua error | |
| **GuildLedger** | | | |
| 4 | Type `/gl status` | in the chat, gold headings: Guild chat, Member list, Sharing with other players, Saving, Settings; near the top the line "Problems: none." | |
| **The window** | | | |
| 5 | Type `/amazing` | the guild window opens | |
| 6 | Click every tab once, from left to right. Write their names here → | each shows its page: nothing empty that was not empty before, no Lua error. You see at least Now, Roster, Raids, Loot, Crafts, Guild, Settings, Ledger; as an officer also Leadership | |
| **Search** | | | |
| 7 | In the search box at the top, type the first letters of a guild member's name | a list opens; the member is under MEMBERS | |
| 8 | Empty the box, type `linen` | an entry under ITEMS | |
| 9 | Empty the box, type `widget` | under SETTINGS: "Widgets on the Now page: which, order, size". Click it: Settings opens on its page | |
| **Raid sign-up** (only on a character that **is already signed up** and with version 0.9.4 or newer; otherwise skip 10 to 12) | | | |
| 10 | Raids > **Organisation** > **My sign-up**. Under "Single dates", click the **last** date once, then **Save**. (This is your real sign-up: the last date is weeks away, and saving again keeps your place in "first come, first served".) | as an officer: "Saved. You are an officer: your sign-up is in your own list."; as a member a line that begins with "Saved." | |
| 11 | `/reload`, open the same page again | the date is still as you set it | |
| 12 | Click the same date until it looks as before, then **Save** | "Saved." again | |
| **Loot** | | | |
| 13 | Loot > **Points** | a list of names with points; your own name is there, once | |
| 14 | Loot > **Rules** | the guild's loot rules in plain words | |
| **Crafts** | | | |
| 15 | Crafts: pick a profession, click a recipe | the recipe's materials are listed | |
| **Settings** | | | |
| 16 | Settings: open each page (Profile, Interface, Chat and alerts, Modules, Guild rules, Data and support), and on each page every folded heading | each page and each heading opens, no Lua error | |
| 17 | Settings > **Profile** > heading "Getting started" > **Start the guided tour** | a small box "Amazing Hub" and a gold frame around the window | |
| 18 | Type `/amazing tour skip` | box and frame are gone | |
| **The pack's own checks** | | | |
| 19 | Type `/amazing selftest`. Write the numbers here → | in the chat: "SelfTest: ... passed, ... failed". The first run sets the standard: write down every line with FAIL or ERROR. Later runs must show no new FAIL or ERROR line (fewer passed is fine after a phase that removes something) | |
| 20 | Type `/amazing compat` | a window "Other addons: report ..." that says "Stepped back: nothing". Close it | |
| **Logout** | | | |
| 21 | Log out to the character selection, log in again, `/amazing` | no Lua error; the window opens | |
| 22 | Type `/console scriptErrors 0` | nothing visible (error windows are off again) | |

## Results

| Date | Version | What failed (row, what you saw) |
|---|---|---|
| | | |
