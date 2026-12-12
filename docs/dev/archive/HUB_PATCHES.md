# How the hub differs from GuildOS 1.40.0

Generated once on 2026-12-12 (cleanup C2 step 1) from `tools/rebrand-hub.py` at commit `b18568f`; the script itself
is kept beside this file as `rebrand-hub.py.txt` (every patch's exact old and new text is there). Until C2 that
script built `addon/AmazingHub` from GuildOS; from C2 on the hub is our own code and edited directly
(`docs/dev/DECISIONS.md`, 2026-12-09, decision 1). Use this record to copy a useful upstream fix by hand: find
the file below, see what we changed there and why.

Last check before the script was retired: `test_hub_matches_the_script` **passed** at `b18568f` (the committed
hub was exactly the script's output) and the hub checks were "same as the baseline".

- Upstream: GuildOS 1.40.0, commit `1f9fa9d`, MIT (c) 2026 danielcosta42 (`addon/AmazingHub/LICENSE`, `THIRD_PARTY.md`).
- 194 patches whose anchor occurs exactly once, 6 whose anchor occurs a known number of times, 54 files patched.
- 51 files of our own appended to the TOC, plus our `.tga` art in `Media/`.

## A. What was not copied

- Folders: `.git`, `.github`, `__pycache__`, `docs`, `specs`, and every dotfile or dot-folder (upstream's repository, not the addon).
- Files: `CHANGELOG.md`, `CURSEFORGE.md`, `GuildOSM.png`, `README.md`, `RELEASE_NOTES.md`, `chehulnet.lock`.
- In `tools/`: upstream's release and CI scripts (`.py`, `.sh`, `.ps1`, `.yml`, `.yaml`, `.md`, `.cmd`). Its Lua
  checks and their data were kept (run by `addon/tests/test_hub.py`, never packed).
- Text files (.json, .lua, .toc, .xml) were renamed and patched; everything else copied as is.

## B. Renames

Applied in this order to every text file's content and to file paths (in game nothing says GuildOS or its
author: admin's decision 2026-11-14).

| # | Pattern (regular expression) | Becomes |
|---|---|---|
| 1 | `(?:https?://)?guildos\.me(?:/[\w./#?=&-]*)?` | `the guild website` |
| 2 | `Chehul \(danielcosta42\)` | `Maupa` |
| 3 | `GuildOS` | `AmazingHub` |
| 4 | `GUILDOS` | `AMAZINGHUB` |
| 5 | `\\|cffFFD700Guild\\|r \\|cffD4AC0DOS\\|r` | `\|cffFFD700Amazing\|r \|cffD4AC0DHub\|r` |
| 6 | `Guild OS` | `Amazing Hub` |
| 7 | `GUILD OS` | `AMAZING HUB` |
| 8 | `Guild-OS` | `Amazing Hub` |
| 9 | `Chehul(?=[A-Z])` | `AmzHub` |
| 10 | `(?<![\w/])/guildos\b` | `/amazing` |
| 11 | `(?<![\w/])/gos\b` | `/amazing` |
| 12 | `guildos` | `amazinghub` |
| 13 | `CHEHUL` | `MAUPA` |
| 14 | `Chehul` | `Maupa` |
| 15 | `chehul` | `maupa` |

In upstream's test scripts (`tools/`) these ran first, so the test character keeps its length and sort place:

| Pattern | Becomes |
|---|---|
| `CHEHUL(?![A-Z])` | `CHAUPA` |
| `Chehul(?![A-Z])` | `Chaupa` |
| `chehul(?![a-z])` | `chaupa` |
| `43686568756c` | `436861757061` |

Old names that must not survive outside the credit places (`LICENSE`, the TOC's `X-Upstream` line): `guild[ -]?os\|guild\\|r \\|c[0-9a-f]{8}os\\|r\|chehul\|danielcosta` (case-insensitive). `addon/tests/test_hub.py` `test_no_upstream_names_left` checks this now.

## C. Patches

Section headings are the script's own, with its numbers: code comments that say "HUB_PATCHES.md section 12"
mean these patch sections (the parts of this file are lettered). "Why" is the script's reason text. The full old and new text of each patch
is in `rebrand-hub.py.txt` at the line given.

| # | Section | File | Why | Line |
|---|---|---|---|---|
| 1 | 1. Nothing leaves our guild: one guard at every outbound choke point | `Core/Compat.lua` | outbound guard for queued addon messages | 59 |
| 2 | 1. Nothing leaves our guild: one guard at every outbound choke point | `Core/Compat.lua` | outbound guard for immediate addon messages | 116 |
| 3 | 1. Nothing leaves our guild: one guard at every outbound choke point | `Core/Compat.lua` | outbound guard for chat lines | 121 |
| 4 | 1. Nothing leaves our guild: one guard at every outbound choke point | `Core/Compat.lua` | never join channels | 126 |
| 5 | 1. Nothing leaves our guild: one guard at every outbound choke point | `Libs/LibAmzHubMesh.lua` | mesh guard: guild, group or guild member only | 131 |
| 6 | 1. Nothing leaves our guild: one guard at every outbound choke point | `Libs/LibAmzHubMesh.lua` | mesh prefix root renamed | 142 |
| 7 | 1. Nothing leaves our guild: one guard at every outbound choke point | `Modules/AmzHubNet.lua` | no alert senders | 146 |
| 8 | 2. Off until an officer turns it on (decision 7) and features that leave the guild | `Core/Core.lua` | network and chat-posting features start off | 151 |
| 9 | 2. Off until an officer turns it on (decision 7) and features that leave the guild | `Core/Core.lua` | chat-posting modules start off | 156 |
| 10 | 2. Off until an officer turns it on (decision 7) and features that leave the guild | `Core/Core.lua` | Raids, Loot, Trials tabs off until switched on | 162 |
| 11 | 2. Off until an officer turns it on (decision 7) and features that leave the guild | `Modules/NoteCommand.lua` | !note replies start off | 170 |
| 12 | 2. Off until an officer turns it on (decision 7) and features that leave the guild | `Modules/CraftOrders.lua` | officers may cancel any craft order | 176 |
| 13 | 2. Off until an officer turns it on (decision 7) and features that leave the guild | `UI/CalendarPanel.lua` | a planned raid's event only for its seats | 181 |
| 14 | 2. Off until an officer turns it on (decision 7) and features that leave the guild | `Core/Core.lua` | officers are ranks 0 to 3 | 188 |
| 15 | 3. GuildLedger does these (docs/addon/HUB_AUDIT.md section 4) | `Modules/GuildChat.lua` | guild chat capture off | 193 |
| 16 | 3. GuildLedger does these (docs/addon/HUB_AUDIT.md section 4) | `Modules/GuildMap.lua` | guild map off | 199 |
| 17 | 3. GuildLedger does these (docs/addon/HUB_AUDIT.md section 4) | `Modules/GuildMap.lua` | guild map never sends | 204 |
| 18 | 3. GuildLedger does these (docs/addon/HUB_AUDIT.md section 4) | `Modules/GuildMap.lua` | guild map ignores positions | 208 |
| 19 | 3. GuildLedger does these (docs/addon/HUB_AUDIT.md section 4) | `UI/SettingsPanel.lua` | About links: ours, not the upstream project's | 212 |
| 20 | 3. GuildLedger does these (docs/addon/HUB_AUDIT.md section 4) | `tools/site-loot.lua` | test fixture (compressed, cannot be renamed) still holds the original test character | 221 |
| 21 | 3. GuildLedger does these (docs/addon/HUB_AUDIT.md section 4) | `tools/style.lua` | style test: the reload names the style Classic | 226 |
| 22 | 3. GuildLedger does these (docs/addon/HUB_AUDIT.md section 4) | `tools/style.lua` | style test: the wizard check with upstream's order | 230 |
| 23 | 3. GuildLedger does these (docs/addon/HUB_AUDIT.md section 4) | `tools/guild-block.lua` | test fixture (compressed, cannot be renamed) still holds the original test character | 238 |
| 24 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `Core/Style.lua` | classic style by default | 244 |
| 25 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `Core/Style.lua` | flat until resolved | 250 |
| 26 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `tools/style.lua` | style test: order | 255 |
| 27 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `tools/style.lua` | style test: names | 259 |
| 28 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `tools/style.lua` | style test: aliases | 263 |
| 29 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `tools/style.lua` | style test: fallback message | 269 |
| 30 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `tools/style.lua` | style test: classic default | 273 |
| 31 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `tools/style.lua` | style test: modern palette check picks modern | 279 |
| 32 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `tools/style.lua` | style test: Classic (in use) is listed first | 283 |
| 33 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `tools/style.lua` | style test: press Modern's Apply (the second button) | 287 |
| 34 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `Core/Style.lua` | /amazing style lists classic and modern | 291 |
| 35 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `Core/Style.lua` | unknown style names classic and modern | 295 |
| 36 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `tools/style.lua` | style test: list wording | 299 |
| 37 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `Core/Style.lua` | style names Classic and Modern | 303 |
| 38 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `Core/Style.lua` | classic default falls back to modern | 311 |
| 39 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `Core/Style.lua` | style aliases | 317 |
| 40 | Classic look by default (admin's wish 2026-11-14): the game's own frames, buttons, tabs and font; "Modern" (the flat dark look with its own fonts) is chosen in Settings or with /amazing style modern. | `Core/Style.lua` | style aliases in apply | 321 |
| 41 | 5. Slash command: /amazing and /amazinghub | `Core/Commands.lua` | second slash alias | 327 |
| 42 | 6. Small wishes (0.5.4) | `UI/ProfessionsPanel.lua` | Professions headings are sort buttons | 332 |
| 43 | 6. Small wishes (0.5.4) | `Modules/DataCollector.lua` | own chat tag travels with the player's data | 341 |
| 44 | 6. Small wishes (0.5.4) | `Modules/ChatTweaks.lua` | chat lines: the author's own tag | 349 |
| 45 | 6. Small wishes (0.5.4) | `Modules/ChatTweaks.lua` | chat prefix: the author's own tag replaces the alt tag | 354 |
| 46 | 7. Officer and window fixes (0.6.1) | `Modules/GuildManager.lua` | rank changes allowed only below your own rank; last login as a time | 365 |
| 47 | 7. Officer and window fixes (0.6.1) | `UI/ManagementPanel.lua` | Suggestions: Promote only where allowed | 390 |
| 48 | 7. Officer and window fixes (0.6.1) | `UI/ManagementPanel.lua` | Leadership: Engagement sub-tab removed | 395 |
| 49 | 7. Officer and window fixes (0.6.1) | `UI/RosterFrame.lua` | roster rows: the game's last login | 400 |
| 50 | 7. Officer and window fixes (0.6.1) | `UI/RosterFrame.lua` | Last seen sorts by the game's last login too | 406 |
| 51 | 7. Officer and window fixes (0.6.1) | `UI/RosterFrame.lua` | Last seen shows the game's last login too | 413 |
| 52 | 7. Officer and window fixes (0.6.1) | `UI/Window.lua` | bottom bar: Classic Guild UI button stays | 419 |
| 53 | 7. Officer and window fixes (0.6.1) | `UI/Window.lua` | bottom bar: no guild website link | 426 |
| 54 | 7. Officer and window fixes (0.6.1) | `UI/RosterFrame.lua` | member list: the search field says what it searches | 430 |
| 55 | 7. Officer and window fixes (0.6.1) | `UI/Window.lua` | window: the stock frame's insets | 436 |
| 56 | 7. Officer and window fixes (0.6.1) | `UI/RosterFrame.lua` | member list: a thin strip of tiles in the Classic look | 452 |
| 57 | 7. Officer and window fixes (0.6.1) | `UI/RosterFrame.lua` | member list tiles: the number | 459 |
| 58 | 7. Officer and window fixes (0.6.1) | `UI/RosterFrame.lua` | member list tiles: caption over a second line | 468 |
| 59 | 7. Officer and window fixes (0.6.1) | `UI/RosterFrame.lua` | member list tiles: the second line | 472 |
| 60 | 7. Officer and window fixes (0.6.1) | `UI/RosterFrame.lua` | member list tiles: the caption | 476 |
| 61 | 7. Officer and window fixes (0.6.1) | `UI/GuildBankPanel.lua` | guild bank grid: slot frames in the Classic look | 480 |
| 62 | 7. Officer and window fixes (0.6.1) | `UI/Window.lua` | window tabs: officers' tabs last | 486 |
| 63 | 7. Officer and window fixes (0.6.1) | `UI/Window.lua` | window tabs: room for the gap | 494 |
| 64 | 7. Officer and window fixes (0.6.1) | `UI/Window.lua` | window tabs: the gap before the officers' tabs | 498 |
| 65 | 7. Officer and window fixes (0.6.1) | `UI/CraftOrdersPanel.lua` | craft orders: one status word under the step bar | 504 |
| 66 | 7. Officer and window fixes (0.6.1) | `UI/RosterFrame.lua` | member list: rows in the Classic look | 510 |
| 67 | 7. Officer and window fixes (0.6.1) | `UI/RosterFrame.lua` | member list: a row knows its place | 516 |
| 68 | 7. Officer and window fixes (0.6.1) | `UI/Window.lua` | window: the wordmark is reachable | 521 |
| 69 | 7. Officer and window fixes (0.6.1) | `UI/Window.lua` | window: the toolbar row starts where StyleForever.lua says | 525 |
| 70 | 7. Officer and window fixes (0.6.1) | `UI/MemberDetail.lua` | member detail: helpers are not globals | 532 |
| 71 | 7. Officer and window fixes (0.6.1) | `UI/RosterFrame.lua` | roster: helpers are not globals | 542 |
| 72 | 7. Officer and window fixes (0.6.1) | `UI/GuildBankPanel.lua` | guild bank drawer: dock only to a visible bank | 555 |
| 73 | 7. Officer and window fixes (0.6.1) | `UI/GuildBankPanel.lua` | guild bank bar: anchor only to a visible bank | 558 |
| 74 | 7. Officer and window fixes (0.6.1) | `UI/GuildBankPanel.lua` | guild bank sell bar: anchor only to a visible bank | 561 |
| 75 | 7. Officer and window fixes (0.6.1) | `Core/Core.lua` | errors: the saved black box | 566 |
| 76 | 7. Officer and window fixes (0.6.1) | `Core/Core.lua` | errors: SafeCall keeps the stack; guards; one shift-click hook | 570 |
| 77 | 7. Officer and window fixes (0.6.1) | `Core/Core.lua` | errors: start-up failures keep their stack | 574 |
| 78 | 7. Officer and window fixes (0.6.1) | `Core/Core.lua` | errors: the core event frame is guarded | 578 |
| 79 | 7. Officer and window fixes (0.6.1) | `Core/Core.lua` | guild key: the hook is guarded and can step back | 582 |
| 80 | 7. Officer and window fixes (0.6.1) | `Core/Core.lua` | guild key: the guard's closing bracket | 586 |
| 81 | 7. Officer and window fixes (0.6.1) | `Core/Compat.lua` | timers: Compat.After callbacks are guarded | 590 |
| 82 | 7. Officer and window fixes (0.6.1) | `Core/Compat.lua` | timers: Compat.NewTicker callbacks are guarded | 594 |
| 83 | 7. Officer and window fixes (0.6.1) | `Modules/LootMaster.lua` | shift-click: loot master | 598 |
| 84 | 7. Officer and window fixes (0.6.1) | `UI/CraftFinder.lua` | shift-click: craft finder, and only a link that is text | 602 |
| 85 | 7. Officer and window fixes (0.6.1) | `UI/GuildBankPanel.lua` | shift-click: guild bank | 606 |
| 86 | 7. Officer and window fixes (0.6.1) | `Core/Commands.lua` | /amazing compat and /amazing lab | 610 |
| 87 | 7. Officer and window fixes (0.6.1) | `Core/Commands.lua` | an unknown command points to /amazing help, not upstream /gos | 614 |
| 88 | 7. Officer and window fixes (0.6.1) | `tools/commands-in-ui.lua` | test: /amazing compat is in Settings | 619 |
| 89 | 7. Officer and window fixes (0.6.1) | `tools/commands-in-ui.lua` | test: /amazing lab is chat-only | 624 |
| 90 | 7. Officer and window fixes (0.6.1) | `UI/LootWindow.lua` | Loot equity: what the table compares | 630 |
| 91 | 7. Officer and window fixes (0.6.1) | `UI/LootWindow.lua` | Loot equity: 'dry' in plain words | 634 |
| 92 | 7. Officer and window fixes (0.6.1) | `UI/LootWindow.lua` | Loot equity: 'well-fed' in plain words | 635 |
| 93 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Core/Config.lua` | hub version; developer features flag | 642 |
| 94 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Modules/AllianceLink.lua` | alliance link never starts | 649 |
| 95 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Core/Compat.lua` | whispers only to guild members | 654 |
| 96 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Core/Compat.lua` | never a line into a channel | 659 |
| 97 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Core/Compat.lua` | never join a private channel | 664 |
| 98 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Modules/CommSystem.lua` | alt links: our own versions decide who is legacy | 669 |
| 99 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `tools/whisper-not-found.lua` | test comment without the upstream author's name | 673 |
| 100 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/SettingsPanel.lua` | no minimap-dots switch for the switched-off hub map | 677 |
| 101 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/SettingsPanel.lua` | Settings: what others see in the brackets | 683 |
| 102 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/SettingsPanel.lua` | UI scale: buttons 60%-140% instead of the slider | 690 |
| 103 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/FeaturePanels.lua` | wishlist window: Import from Discord | 749 |
| 104 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/PointsPanel.lua` | DKP standings headings are sort buttons | 758 |
| 105 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/PointsPanel.lua` | DKP standings sorted by the chosen column | 775 |
| 106 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/ProfessionsPanel.lua` | Professions recipes sorted by the chosen column | 782 |
| 107 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/ProfessionsPanel.lua` | Professions crafters sorted by the chosen column | 790 |
| 108 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/ManagementPanel.lua` | Ranks: arrows only where allowed | 798 |
| 109 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Modules/LFGBoard.lua` | group lines in guild chat start off | 805 |
| 110 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Modules/LFGBoard.lua` | auto-invite starts off; developer-only prefs | 809 |
| 111 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Modules/LFGBoard.lua` | group prefs: guild posts and auto-invite read off without the developer addon | 815 |
| 112 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Modules/LFGBoard.lua` | no group lines in guild chat | 820 |
| 113 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Modules/Groups.lua` | groups: no auto-invite without the developer addon | 825 |
| 114 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/GroupsPanel.lua` | groups: guild-post and auto-invite switches hidden | 830 |
| 115 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/ManagementPanel.lua` | Leadership: bulk actions, reminders and chat alerts only for developers | 841 |
| 116 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Modules/AddonReminder.lua` | no addon reminder whispers | 854 |
| 117 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Core/Commands.lua` | /amazing bulk only for developers | 859 |
| 118 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Core/Commands.lua` | /amazing altgroup only for developers | 865 |
| 119 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/MemberDetail.lua` | member window: alt group promote/demote only for developers | 871 |
| 120 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Modules/GuildBankCleanup.lua` | bank cleanup only for developers | 875 |
| 121 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Modules/Discipline.lua` | warnings are recorded, not whispered | 879 |
| 122 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/WarnDialog.lua` | warn window: no whisper option | 883 |
| 123 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Modules/ModAlerts.lua` | ModAlerts: chat alerts only for developers | 893 |
| 124 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Modules/ModFlood.lua` | ModFlood: chat alerts only for developers | 897 |
| 125 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Modules/Newcomer.lua` | Newcomer: chat alerts only for developers | 901 |
| 126 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Modules/RecruitmentSystem.lua` | welcome lines start off | 905 |
| 127 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Core/Core.lua` | saved data without the realm is copied to the realm's key | 909 |
| 128 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/RosterFrame.lua` | roster: a column sort mixes online and offline members | 921 |
| 129 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/SettingsPanel.lua` | settings: the short tag's label says what [Main] stands for (U3) | 928 |
| 130 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Core/Utils.lua` | OpenWhisper: the chat box on a whisper, surname-safe | 934 |
| 131 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/CraftOrdersPanel.lua` | craft orders: Whisper button with a surname | 953 |
| 132 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/CraftFinder.lua` | craft finder: whisper with a surname | 957 |
| 133 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/RecipesPanel.lua` | recipes: whisper with a surname (item link) | 961 |
| 134 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `UI/RecipesPanel.lua` | recipes: whisper with a surname (item name) | 965 |
| 135 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `tools/probe.lua` | probe test: five events more (Amazing Hub) | 969 |
| 136 | 8. Re-pin to GuildOS 1.40.0 (docs/addon/HUB_AUDIT.md section 10, 2026-11-24) | `Core/Probe.lua` | probe: the events our own files register | 973 |
| 137 | 9. Round H answers (2026-11-26) | `UI/RosterFrame.lua` | roster: a Reset button for rank, class, search and sort | 980 |
| 138 | 9. Round H answers (2026-11-26) | `UI/RosterFrame.lua` | roster: Reset between Analytics and the search box | 1003 |
| 139 | 9. Round H answers (2026-11-26) | `UI/RosterFrame.lua` | roster: a toolbar item may be there only while it applies (Reset) | 1008 |
| 140 | 9. Round H answers (2026-11-26) | `Core/Commands.lua` | /amazing search <text> searches (only /amazing find <text> did) | 1012 |
| 141 | 9. Round H answers (2026-11-26) | `UI/ProfessionsPanel.lua` | crafts: Shift-click links the item, an enchant its recipe | 1020 |
| 142 | 9. Round H answers (2026-11-26) | `UI/ProfessionsPanel.lua` | crafts: the opened recipe knows what teaches it (UI/Materials.lua) | 1034 |
| 143 | 9. Round H answers (2026-11-26) | `Core/Compat.lua` | Compat.SpellLink: a recipe's link | 1039 |
| 144 | 10. Raid organisation (docs/dev/organisation-instructions.md O2, docs/addon/ORG_AUDIT.md item 1) | `UI/RosterFrame.lua` | Raids: the Organisation sub-tab, first | 1054 |
| 145 | 10. Raid organisation (docs/dev/organisation-instructions.md O2, docs/addon/ORG_AUDIT.md item 1) | `UI/RosterFrame.lua` | Raids: hidden sub-tabs | 1064 |
| 146 | 10. Raid organisation (docs/dev/organisation-instructions.md O2, docs/addon/ORG_AUDIT.md item 1) | `UI/RosterFrame.lua` | Raids: an unknown sub-tab key changes nothing | 1075 |
| 147 | 10. Raid organisation (docs/dev/organisation-instructions.md O2, docs/addon/ORG_AUDIT.md item 1) | `UI/RosterFrame.lua` | Raids: Organisation is the default sub-tab | 1084 |
| 148 | 10. Raid organisation (docs/dev/organisation-instructions.md O2, docs/addon/ORG_AUDIT.md item 1) | `UI/RosterFrame.lua` | Raids: the Core Sign-up button follows the hidden list | 1098 |
| 149 | 11. One loot system (docs/dev/loot-instructions.md L1) | `tools/loot-window.lua` | loot window test: LootPack.lua reads wishlistOnlyMode as off and saves nothing | 1103 |
| 150 | 11. One loot system (docs/dev/loot-instructions.md L1) | `UI/LootWindow.lua` | Loot: hidden sub-tabs (Lists) and the pack's names | 1109 |
| 151 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/LootWindow.lua` | Loot > Items | 1122 |
| 152 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/LootWindow.lua` | Loot > History: a click opens the item's card | 1126 |
| 153 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/GuildBankPanel.lua` | bank list: a click opens the item's card | 1134 |
| 154 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/ProfessionsPanel.lua` | crafts: the skill to learn a recipe instead of yellow-grey | 1139 |
| 155 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/ProfessionsPanel.lua` | crafts: the column says Learn | 1143 |
| 156 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/ProfessionsPanel.lua` | crafts: the opened recipe says Learn and the colours | 1147 |
| 157 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/LootWindow.lua` | Loot rule tab: no choice of core (start) | 1152 |
| 158 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/LootWindow.lua` | Loot rule tab: no choice of core (end) | 1159 |
| 159 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/LootWindow.lua` | Loot rule tab: no model picker | 1165 |
| 160 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/LootWindow.lua` | Loot rule tab: switches that do nothing in the guild's rule | 1169 |
| 161 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/LootWindow.lua` | Loot rule tab: no rule editor | 1175 |
| 162 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/PointsPanel.lua` | Points: no choice of core | 1179 |
| 163 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/PointsPanel.lua` | Points: no Apply Decay | 1184 |
| 164 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/PointsPanel.lua` | Points: no mode switch | 1189 |
| 165 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/PointsPanel.lua` | Points: fields that do nothing in the guild's rule | 1193 |
| 166 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/PointsPanel.lua` | Points: the Alts button (hub-extra/LootAlts.lua) | 1197 |
| 167 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/PointsPanel.lua` | Points: the Alts button in the officers' row | 1202 |
| 168 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/PointsPanel.lua` | Points: a player's other characters | 1207 |
| 169 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/PointsPanel.lua` | Points: the pack's own numbers (hub-extra/LootScreens.lua) | 1212 |
| 170 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/PointsPanel.lua` | Points: no decay rounding (start) | 1217 |
| 171 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/PointsPanel.lua` | Points: no decay rounding (end) | 1222 |
| 172 | The item database (0.9.4, docs/dev/database-instructions.md) | `Modules/LootMaster.lua` | Loot table: attendance only while a minimum is set | 1226 |
| 173 | The item database (0.9.4, docs/dev/database-instructions.md) | `Modules/LootMaster.lua` | Loot table: no arrow, the game's font has none | 1231 |
| 174 | The item database (0.9.4, docs/dev/database-instructions.md) | `tools/loot-window.lua` | its check of that line | 1235 |
| 175 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/LootWindow.lua` | Loot > History: no Equity page | 1238 |
| 176 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/PointsPanel.lua` | Points: the Who box lists names | 1248 |
| 177 | The item database (0.9.4, docs/dev/database-instructions.md) | `UI/PointsPanel.lua` | Points: an unknown name is refused | 1253 |
| 178 | The item database (0.9.4, docs/dev/database-instructions.md) | `Modules/LootMaster.lua` | Raider's popup: no lists chip | 1259 |
| 179 | 12. Craft orders, simpler (admin, 2026-12-04): no materials-delivered step, no trade, a plain note on who brings the materials; "Ask them" on a craft that makes no item (an enchant) whispers the crafter. | `UI/CraftOrdersPanel.lua` | craft orders: who brings the materials, in words | 1265 |
| 180 | 12. Craft orders, simpler (admin, 2026-12-04): no materials-delivered step, no trade, a plain note on who brings the materials; "Ask them" on a craft that makes no item (an enchant) whispers the crafter. | `UI/CraftOrdersPanel.lua` | craft orders: no trade step for the one who ordered | 1271 |
| 181 | 12. Craft orders, simpler (admin, 2026-12-04): no materials-delivered step, no trade, a plain note on who brings the materials; "Ask them" on a craft that makes no item (an enchant) whispers the crafter. | `UI/CraftOrdersPanel.lua` | craft orders: the crafter marks it done, no materials step | 1277 |
| 182 | 12. Craft orders, simpler (admin, 2026-12-04): no materials-delivered step, no trade, a plain note on who brings the materials; "Ask them" on a craft that makes no item (an enchant) whispers the crafter. | `UI/CraftOrdersPanel.lua` | craft orders: no trade and mail hint | 1288 |
| 183 | 12. Craft orders, simpler (admin, 2026-12-04): no materials-delivered step, no trade, a plain note on who brings the materials; "Ask them" on a craft that makes no item (an enchant) whispers the crafter. | `UI/CraftOrdersPanel.lua` | craft orders: Ask them whispers for an enchant | 1292 |
| 184 | 12. Craft orders, simpler (admin, 2026-12-04): no materials-delivered step, no trade, a plain note on who brings the materials; "Ask them" on a craft that makes no item (an enchant) whispers the crafter. | `UI/CraftOrdersPanel.lua` | craft orders: no trade and mail bars | 1302 |
| 185 | 13. Roster without the left rail; rank a default column; role icons in chat (admin, 2026-12-04) | `UI/RosterFrame.lua` | roster: no left rail | 1312 |
| 186 | 13. Roster without the left rail; rank a default column; role icons in chat (admin, 2026-12-04) | `UI/RosterFrame.lua` | roster: the rail stays hidden | 1317 |
| 187 | 13. Roster without the left rail; rank a default column; role icons in chat (admin, 2026-12-04) | `UI/RosterFrame.lua` | roster: rail buttons keep their width | 1321 |
| 188 | 13. Roster without the left rail; rank a default column; role icons in chat (admin, 2026-12-04) | `Modules/RosterColumns.lua` | roster: rank is a default column | 1325 |
| 189 | 13. Roster without the left rail; rank a default column; role icons in chat (admin, 2026-12-04) | `Modules/ChatTweaks.lua` | chat: the author's key for the role icons | 1329 |
| 190 | 14. The guided tour replaces the old first-run intro on the Settings button (admin, 2026-12-05) | `UI/SettingsPanel.lua` | settings: the button starts the guided tour | 1335 |
| 191 | 15. First-run wizard: only what this guild has (2026-12-08): no wishlists, no choice of loot system | `UI/Onboarding.lua` | wizard: welcome | 1343 |
| 192 | 15. First-run wizard: only what this guild has (2026-12-08): no wishlists, no choice of loot system | `UI/Onboarding.lua` | wizard: getting started | 1347 |
| 193 | 15. First-run wizard: only what this guild has (2026-12-08): no wishlists, no choice of loot system | `UI/Onboarding.lua` | wizard: privacy | 1351 |
| 194 | 15. First-run wizard: only what this guild has (2026-12-08): no wishlists, no choice of loot system | `UI/Onboarding.lua` | wizard: officers | 1355 |

Patches whose anchor occurs a known number of times (all occurrences replaced):

| # | File | Why | Times | Line |
|---|---|---|---|---|
| 1 | `UI/CraftOrdersPanel.lua` | shift-click: craft orders | 2 | 1363 |
| 2 | `Modules/ChatTweaks.lua` | chat tag: the filters are guarded and can step back | 3 | 1366 |
| 3 | `tools/site-loot.lua` | test fixture: the original test character's name | 4 | 1369 |
| 4 | `tools/site-loot.lua` | test fixture: the same name as a key | 4 | 1371 |
| 5 | `tools/style.lua` | style test: blocks that check the flat look pick Modern (nothing saved is Classic now) | 5 | 1372 |
| 6 | `tools/settings-panel.lua` | settings test: the short tag's new label (U3) | 2 | 1375 |

Patches per file:

`UI/RosterFrame.lua` 24, `UI/PointsPanel.lua` 14, `UI/LootWindow.lua` 12, `tools/style.lua` 12, `Core/Core.lua` 11, `Core/Compat.lua` 10, `UI/CraftOrdersPanel.lua` 9, `Core/Style.lua` 8, `UI/ProfessionsPanel.lua` 8, `UI/Window.lua` 8, `Core/Commands.lua` 6, `UI/GuildBankPanel.lua` 6, `UI/SettingsPanel.lua` 6, `Modules/ChatTweaks.lua` 4, `Modules/LFGBoard.lua` 4, `Modules/LootMaster.lua` 4, `UI/ManagementPanel.lua` 4, `UI/Onboarding.lua` 4, `Modules/GuildMap.lua` 3, `tools/site-loot.lua` 3, `Libs/LibAmzHubMesh.lua` 2, `UI/CraftFinder.lua` 2, `UI/MemberDetail.lua` 2, `UI/RecipesPanel.lua` 2, `tools/commands-in-ui.lua` 2, `tools/loot-window.lua` 2, `Core/Config.lua` 1, `Core/Probe.lua` 1, `Core/Utils.lua` 1, `Modules/AddonReminder.lua` 1, `Modules/AllianceLink.lua` 1, `Modules/AmzHubNet.lua` 1, `Modules/CommSystem.lua` 1, `Modules/CraftOrders.lua` 1, `Modules/DataCollector.lua` 1, `Modules/Discipline.lua` 1, `Modules/Groups.lua` 1, `Modules/GuildBankCleanup.lua` 1, `Modules/GuildChat.lua` 1, `Modules/GuildManager.lua` 1, `Modules/ModAlerts.lua` 1, `Modules/ModFlood.lua` 1, `Modules/Newcomer.lua` 1, `Modules/NoteCommand.lua` 1, `Modules/RecruitmentSystem.lua` 1, `Modules/RosterColumns.lua` 1, `UI/CalendarPanel.lua` 1, `UI/FeaturePanels.lua` 1, `UI/GroupsPanel.lua` 1, `UI/WarnDialog.lua` 1, `tools/guild-block.lua` 1, `tools/probe.lua` 1, `tools/settings-panel.lua` 1, `tools/whisper-not-found.lua` 1.

## D. The chat guard's shadows

After patching, every hub Lua file outside `tools/` and other than `Core/Compat.lua` (which holds the guard) that
names one of these chat functions outside a comment (and not right after a `"`) got file-local replacements at
its very top, under the comment line `-- Amazing Hub guard (...)`. Replacing the globals themselves would taint
Blizzard's chat frame. Since C2, `test_every_direct_chat_call_is_shadowed` in `addon/tests/test_hub.py` enforces it:
a file that names one must carry exactly this line within its first five lines.

Pattern: `(?<![.\w:])(SendChatMessage\|JoinChannelByName\|JoinTemporaryChannel\|ChatFrame_OpenChat\|ChatFrame_SendTell)(?!\w)`

| Name | Line put in front |
|---|---|
| `SendChatMessage` | `local SendChatMessage = function(...) return AmazingHub.Compat.GuardedChat(...) end` |
| `JoinChannelByName` | `local JoinChannelByName = nil` |
| `JoinTemporaryChannel` | `local JoinTemporaryChannel = nil` |
| `ChatFrame_OpenChat` | `local ChatFrame_OpenChat = function(...) local f = AmazingHub.PackWhisperOpenChat; if f then return f(...) end end` |
| `ChatFrame_SendTell` | `local ChatFrame_SendTell = function(...) local f = AmazingHub.PackWhisperSendTell; if f then return f(...) end end` |

## E. The TOC header

The script replaced GuildOS's header block with this one (the file list below it stayed upstream's, then ours):

```text
## Interface: 16001
## Title: |cffFFD700Amazing Hub|r |cff888888(Amazing Forever Guild Pack)|r
## Notes: Guild window for the Amazing guild: roster, professions and recipes, calendar, guild members on the map.
## Author: Maupa
## Version: 0.9.6
## SavedVariables: AmazingHubDB
## DefaultState: enabled
## IconTexture: Interface\AddOns\AmazingHub\Media\minimap-logo
## AddonCompartmentFunc: AmazingHub_OnAddonCompartmentClick
## OptionalDeps: GuildLedger, AmazingHubDev
## X-License: MIT
## X-Category: Guild
## X-Upstream: GuildOS 1.40.0 (1f9fa9d) https://github.com/danielcosta42/GuildOS
```

## F. Our own files

Copied from `addon/hub-extra/` (removed in C2) and appended to the TOC in this order, after upstream's files:

| # | File | Folder in the hub |
|---|---|---|
| 1 | `PackMigrate.lua` | `UI/` |
| 2 | `PackTweaks.lua` | `UI/` |
| 3 | `TableSort.lua` | `UI/` |
| 4 | `ChatTag.lua` | `UI/` |
| 5 | `WishImport.lua` | `UI/` |
| 6 | `LedgerPanel.lua` | `UI/` |
| 7 | `SettingsPlus.lua` | `UI/` |
| 8 | `Windows.lua` | `UI/` |
| 9 | `Links.lua` | `UI/` |
| 10 | `ClearBox.lua` | `UI/` |
| 11 | `Materials.lua` | `UI/` |
| 12 | `Joined.lua` | `UI/` |
| 13 | `SearchBox.lua` | `UI/` |
| 14 | `OrderWhisper.lua` | `UI/` |
| 15 | `WhisperBox.lua` | `UI/` |
| 16 | `NowWidgets.lua` | `UI/` |
| 17 | `StyleProbe.lua` | `UI/` |
| 18 | `StyleForever.lua` | `UI/` |
| 19 | `StyleKit.lua` | `UI/` |
| 20 | `StyleWire.lua` | `UI/` |
| 21 | `CompatGuard.lua` | `UI/` |
| 22 | `CompatLadder.lua` | `UI/` |
| 23 | `CompatLauncher.lua` | `UI/` |
| 24 | `ServerClock.lua` | `UI/` |
| 25 | `OrgSolver.lua` | `UI/` |
| 26 | `Org.lua` | `UI/` |
| 27 | `OrgPool.lua` | `UI/` |
| 28 | `OrgPlan.lua` | `UI/` |
| 29 | `OrgPlanning.lua` | `UI/` |
| 30 | `OrgDraft.lua` | `UI/` |
| 31 | `OrgWeek.lua` | `UI/` |
| 32 | `OrgNight.lua` | `UI/` |
| 33 | `OrgPanel.lua` | `UI/` |
| 34 | `LootPack.lua` | `UI/` |
| 35 | `LootScreens.lua` | `UI/` |
| 36 | `LootAlts.lua` | `UI/` |
| 37 | `Tour.lua` | `UI/` |
| 38 | `Guest.lua` | `UI/` |
| 39 | `ItemCatalog.lua` | `Data/` |
| 40 | `ItemCatalog.lua` | `UI/` |
| 41 | `RecipeLearn.lua` | `Data/` |
| 42 | `RecipeSkill.lua` | `UI/` |
| 43 | `TrainerSeen.lua` | `UI/` |
| 44 | `DropSeen.lua` | `UI/` |
| 45 | `ItemSources.lua` | `Data/` |
| 46 | `ItemDB.lua` | `UI/` |
| 47 | `ItemCard.lua` | `UI/` |
| 48 | `DropShare.lua` | `UI/` |
| 49 | `RaidFixes.lua` | `UI/` |
| 50 | `Names.lua` | `UI/` |
| 51 | `RaidNews.lua` | `UI/` |

Art from `tools/make-hub-art.py` went into `Media/` beside upstream's.

## G. Version

The script wrote `HUB_VERSION` (last `0.9.6`) into the TOC's `## Version:` and, by a patch, into
`Core/Config.lua` `AmazingHub.VERSION`. Since C2 these are edited directly; `docs/addon/CURSEFORGE.md` lists them.
