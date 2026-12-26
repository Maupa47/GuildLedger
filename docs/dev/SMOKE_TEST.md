# Smoke test: does the pack still work?

One account, at most 15 minutes. Run it after a larger change (as after each cleanup phase, docs/dev/archive/cleanup-instructions.md) or before a release.
It only looks for things that broke; it does not test everything.

Write `ok` in the last column, or what you saw instead. If a Lua error appears: copy its text, note the row, go on.

**Before you start:** stay out of combat and out of dungeons. Best on an officer character of level 58 or higher.

| # | Do | Expect | Result |
|---|---|---|---|
| **Login** | | | |
| 1 | Log in. Type `/amazing compat`, read the first line of the window's text, write it here →. Close the window | "Amazing Hub ..., GuildLedger ..., client ...": both numbers the same, and the version you installed | | Amazing Hub 0.9.6, GuildLedger 0.9.6, client 1.60.1.71346, enUS
Addons loaded (17, set 5c6ecfd4): AmazingHub 0.9.6, AmazingHubDev 1, Details #Details.20261124.15450.172, Details_Compare2, Details_EncounterDetails, Details_RaidCheck, Details_Streamer, Details_TWW v2.2, Details_TinyThreat, Details_Vanguard, DungeonNav 1.9.1, ForeverLevelingBiS v1.15.1, ForeverProfiteer 0.6.8, ForeverRecipes 2.11.4, Goldmind 0.2.17, GuildLedger 0.9.6, WritsAndFavors 0.23.3
Stepped back: nothing, every feature runs normally
Errors recorded: 5 kinds
[52221c3a] AuditPanel ×2, 0.9.4, last 2026-12-09 01:32
  stack overflow
    [C]: in function 'GetChildren'
    [Interface/AddOns/AmazingHub/UI/AuditPanel.lua]:68: in function <Interface/AddOns/AmazingHub/UI/AuditPanel.lua:67>
    [Interface/AddOns/AmazingHub/UI/AuditPanel.lua]:616: in function <Interface/AddOns/AmazingHub/UI/AuditPanel.lua:615>
    [C]: in function 'xpcall'
[6d4b6607] unknown ×10, 0.9.5, last 2026-12-11 20:51
  Addon message on GUILD was not sent (result 9)
[980c35f4] unknown ×4, 0.9.0, last 2026-12-05 00:31
  Addon message on WHISPER was not sent (result 9)
[9f6c8668] unknown ×1, 0.9.0, last 2026-12-05 00:03
  ADDON_ACTION_FORBIDDEN: AmazingHub tried Invite()
[ffba9e30] chattag ×3, 0.7.0, last 2026-11-30 23:10
  compat test: a made-up error in chattag
    [Interface/AddOns/AmazingHub/UI/CompatGuard.lua]:289: in function 'Command'
    [Interface/AddOns/AmazingHub/Core/Commands.lua]:403: in function <Interface/AddOns/AmazingHub/Core/Commands.lua:213>
    [tail call]: ?
    [Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua]:271: in function 
    Amazing Hub 0.9.6, GuildLedger 0.9.6, client 1.60.1.71346, enUS

| 2 | Type `/console scriptErrors 1` and press Enter | nothing visible. From now on every Lua error opens a window (with BugSack installed, look at BugSack instead) | | no error
| 3 | Type `/reload` | no Lua error | | no error
| **GuildLedger** | | | |
| 4 | Type `/gl status` | in the chat, gold headings: Guild chat, Member list, Sharing with other players, Saving, Settings; near the top the line "Problems: none." | | good 
| **The window** | | | |yes
| 5 | Type `/amazing` | the guild window opens | | good
| 6 | Click every tab once, from left to right. Write their names here → | each shows its page: nothing empty that was not empty before, no Lua error. You see at least Now, Roster, Raids, Loot, Crafts, Guild, Settings, Ledger; as an officer also Leadership | |
| **Search** | | | |
| 7 | In the search box at the top, type the first letters of a guild member's name | a list opens; the member is under MEMBERS | |good
| 8 | Empty the box, type `linen` | an entry under ITEMS | |good
| 9 | Empty the box, type `widget` | under SETTINGS: "Widgets on the Now page: which, order, size". Click it: Settings opens on its page | |good
| **Raid sign-up** (only on a character that **is already signed up** and with version 0.9.4 or newer; otherwise skip 10 to 12) | | | | good
| 10 | Raids > **My sign-up**. Under "Single dates", click the **last** date once, then **Save**. (This is your real sign-up: the last date is weeks away, and saving again keeps your place in "first come, first served".) | as an officer: "Saved. You are an officer: your sign-up is in your own list."; as a member a line that begins with "Saved." | | good
| 11 | `/reload`, open the same page again | the date is still as you set it | | good
| 12 | Click the same date until it looks as before, then **Save** | "Saved." again | | good
| **Loot** | | | |good
| 13 | Loot > **Points** | a list of names with points; your own name is there, once | | good
| 14 | Loot > **Rules** | the guild's loot rules in plain words | | good
| **Crafts** | | | |good
| 15 | Crafts: pick a profession, click a recipe | the recipe's materials are listed | | good
| **Settings** | | | | good
| 16 | Settings: open each page (Profile, Interface, Chat and alerts, Modules, Guild rules, Data and support), and on each page every folded heading | each page and each heading opens, no Lua error | | good
| 17 | Settings > **Profile** > heading "Getting started" > **Open the Start here list** | the Now page with the card START HERE (or a chat line that everything on it is done) | |
| 18 | Type `/amazing tour skip` | the card is gone | | good
| **The pack's own checks** | | | |
| 19 | Type `/amazing selftest`. Write the numbers here → | in the chat: "SelfTest: ... passed, ... failed". The first run sets the standard: write down every line with FAIL or ERROR. Later runs must show no new FAIL or ERROR line (fewer passed is fine after a phase that removes something) | | Fail layout.scroll_child_follows_frame -- inital width 588 wnat 590 but all others good
| 20 | Type `/amazing compat` | a window "Other addons: report ..." that says "Stepped back: nothing". Close it | |
| **Logout** | | | | good
| 21 | Log out to the character selection, log in again, `/amazing` | no Lua error; the window opens | | good
| 22 | Type `/console scriptErrors 0` | nothing visible (error windows are off again) | | good

## Results

| Date | Version | What failed (row, what you saw) |
|---|---|---|
| 2026-12-14 | branch `cleanup/c3-4-meter-probe` (after C3 step 4, the closing round of C3) | nothing: everything passed (admin) |
