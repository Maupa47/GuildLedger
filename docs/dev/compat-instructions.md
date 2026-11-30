# Other-addon compatibility: test round, error capture and self-repair. Instructions for Claude Code (Phases K0 to K7)

Revision 1, 2026-11-30. Written in the claude.ai project chat. Extends `CLAUDE.md`; it does not replace it.
Save this file as `docs/dev/compat-instructions.md`.

Read for this revision, the same day:

- This repo at `a39f6a9` ("Hub: Now page as widgets, Forever look on every screen, other-addon safety").
- Addon lists and download rankings for WoW: Forever, and bug reports about addon conflicts on the Forever
  client (section 15). None of the other addons' **code** was read: that is Phase K0 to K2.

You (Claude Code) are preparing the pack (GuildLedger + Amazing Hub) for about 600 to 1000 guild members who
each run their own mix of other addons. Read this whole file, then `CLAUDE.md`, `STATUS.md`,
`docs/dev/DECISIONS.md` and `docs/addon/HUB_AUDIT.md`. Section 4 holds the hard rules. Stop after every phase.

---

## 1. Goal

1. **Know** where the pack touches things other addons also touch, before anybody tests in game.
2. **Catch** every error and blocked action that involves the pack, on the admin's PC during the test round
   and later on members' PCs, with enough detail to find the cause without the member's help.
3. **Keep working** when something clashes: the clashing feature steps back to a simpler way or switches
   itself off, the rest of the pack carries on, and nobody has to disable their other addons.
4. **Test** in game with the addons members most likely run, in as few sessions as possible.

Non-goals: changing or disabling other addons, changing their settings, copying their code, fixing their
bugs, rewriting the hub's layout, anything that reads the screen or memory.

What "self-repair" means here, so nobody expects more: the addon cannot rewrite its own code at run time
and cannot know for certain which other addon caused an error. It **can** (a) prefer designs that do not
clash, (b) notice that one of its features keeps failing and step that feature back or off, (c) apply a
prepared adjustment when it sees a known addon, and (d) report what happened so the next release fixes it.
Sections 9 and 12 build exactly these four things.

## 2. What already exists (do not rebuild it)

Hub (`addon/AmazingHub`, generated from GuildOS 1.40.0; never edit by hand):

- `AmazingHub:RunStartup` (`Core/Core.lua`): each module starts inside `xpcall` with a stack; a failure
  is recorded in `State.startup.failed / stacks / failedFeatures`, the feature's window refuses to open,
  the next module still starts. In debug mode the error is also handed to `geterrorhandler()`.
- `AmazingHub:RecordError` and `AmazingHub:SafeCall`: a ring of 50 messages in `AmazingHub.State.errors`,
  shown by `/amazing errors`. **Session only, not saved.** `SafeCall` uses `pcall`, so it keeps no stack.
- `Core/Probe.lua`: records `ADDON_ACTION_BLOCKED`, `ADDON_ACTION_FORBIDDEN`, `MACRO_ACTION_*` once per
  (event, addon, function) into the same ring, for **every** addon, not only ours. `/amazing probe` lists
  which APIs and events this client lacks.
- `Modules/SelfTest.lua`: `/amazing selftest` runs registered pure-logic cases.
- No `StaticPopup` (own dialogs, upstream #315, because of the gamepad taint in section 3 C);
  `ToggleGuildFrame` is only post-hooked, never replaced; chat sends go through `Compat.GuardedChat`.
- Bundled LibSerialize is registered under a private name (`AmazingHub-LibSerialize`), because another
  addon's copy with a higher minor replaced the shared one and was broken on Forever.
- Since `a39f6a9`: `PATCHES` in `tools/rebrand-hub.py` make the helper functions of `UI/MemberDetail.lua`
  and `UI/RosterFrame.lua` file-local; `test_no_global_functions_with_generic_names` in
  `addon/tests/test_hub.py` guards it.

GuildLedger (`addon/GuildLedger`, our own, library-free):

- `ns.On` dispatches events inside `pcall`, `ns.Safe` wraps timers; `ns.errors` and `ns.lastError` show in
  `/gl status`. Not saved. Every Blizzard call sits in `Compat.lua` behind an existence check.

Tests: `addon/tests` (pytest + lupa) run the real Lua files against `wowstub.lua`; the hub's own upstream
checks are the Lua files in `addon/AmazingHub/tools/`.

## 3. How addons clash on Forever (the classes this work is organised by)

Forever is the Midnight retail client (Interface 16001). Each class below names what the pack does today;
"candidate" means found by reading our code, not yet seen failing in game.

**A. Same name.** Two addons cannot share a folder name; they silently share globals, SavedVariables
names, frame names, slash commands, key-binding names and addon-message prefixes.
Ours: folders `GuildLedger`, `AmazingHub`; globals `AmazingHub`, `AmazingHubDB`, `AmazingHubInbox`,
`AmazingHubItemCatalog`, `AmzHubNet`, `GuildLedgerDB`, `GuildLedgerAPI`; about 70 named frames, all
starting `AmazingHub` or `AmzHub`; slash `/amazing`, `/amazinghub`, `/gl`, `/guildledger`; prefixes
`GuildLedger`, `AMAZINGHUB`, `AmazingHubLM`, `AmazingHubTC`, `AmazingHubProbe`, `AmzHub*`.
**Finding to settle first (K0):** CurseForge has another Forever addon called *Guild Ledger* (author
ravenfall, file `GuildLedger-0.29.4`, 8 Nov 2026, All Rights Reserved, commands `/ledger` and
`/guildledger`, syncs over the guild addon channel). Its folder, SavedVariables and prefix names are not
on its page. If its folder is `GuildLedger`, the two cannot be installed together and an addon manager
will overwrite one with the other.

**B. Shared libraries.** A library loaded through `LibStub` (or as a global) exists once per client: the
copy with the highest minor wins for everyone. Ours: LibStub, CallbackHandler-1.0 (minor 8), AceComm-3.0
(minor 14), ChatThrottleLib (version 31, global `ChatThrottleLib`), LibDeflate, `LibAmzHubMesh`.
The LibSerialize case in section 2 is this class.

**C. Taint.** When addon code touches data that Blizzard's secure code later reads, that code runs
"tainted" and protected actions fail, often blamed on an addon that is not in the stack. On Forever there
is a known wide case (WoWUIBugs #896, the reporter's analysis, no Blizzard answer yet): with the **native
gamepad UI** on, an addon that opens a context menu, calls `ShowUIPanel` / `HideUIPanel` or opens bags
taints the gamepad binding state; a later ESC or panel close then fails at
`SetPreferredGamepadInteractTarget()` and the controller stops responding until `/reload`. 54 issues
across 32 addon projects are linked there, GuildOS among them.
Candidates in the pack: `UIDropDownMenuTemplate` (UI/RosterFrame.lua, UI/Minimap.lua, UI/GuildFinder.lua,
UI/Window.lua); `UISpecialFrames` inserts (UI/Helpers.lua twice, UI/CraftFinder.lua, UI/RosterFrame.lua);
`HideUIPanel(GuildFrame / CommunitiesFrame)` in the guild-key swap (Core/Core.lua `HookGuildFrame`);
`Compat.OpenWorldMap` (`ToggleWorldMap` / `ShowUIPanel`) in both addons.

**D. Replaced or reshaped Blizzard frames.** Another addon hides, re-parents, resizes or rebuilds a frame
we attach to.

| We attach to | How (file) | Addons that reshape it (to check in K2) |
|---|---|---|
| World map canvas | GuildLedger `Map.lua`: plain frames parented to `WorldMapFrame:GetCanvas()`, strata HIGH | OpenMap (own window), Leatrix Maps, Mapster, MapUtils, BetterMaps, DandyMap, Magnify, Resizable World Map, High Fidelity World Map, the "green map" fixes; overlays: Questie, HandyNotes, TomTom, RareScanner, GatherLite, Shortest Path Forever |
| `Minimap` | hub `UI/Minimap.lua`: own button `AmazingHubMinimapButton`, child of `Minimap`, no LibDBIcon, no LibDataBroker launcher | BasicMinimap, Forever Square Minimap, Mappy Continued, EllesmereUI minimap; button collectors: MinimapButtonButton, HidingBar, Minimap Button: Forever, NytheraMinimap, Leatrix Plus |
| Chat frames | hub `Modules/ChatTweaks.lua`: message event filters (the guild tag); `Core/Compat.lua` hooks the edit box `ParseText` and `FCF_OpenTemporaryWindow`; output with `DEFAULT_CHAT_FRAME:AddMessage` | Chattynator, Better Forever Chat, ElvUI, Leatrix Plus chat options |
| Guild key and guild window | hub `HookGuildFrame`: post-hook on `ToggleGuildFrame`, then hides Blizzard's window | every other guild addon (class H), UI suites with their own micro menu |
| `GuildBankFrame` | hub `UI/GuildBankPanel.lua` (host) | Baganator, Bagnon / BagBrother, BetterBags |
| Fonts, UI scale | hub reads the game's font objects (`GameFontNormal` and others) | UI suites and font addons that replace them |
| Window position and strata | hub windows on `UIParent` | MoveAny, Forever Move, UI suites |

**E. Hook chains.** Several addons post-hook the same Blizzard function; order is load order and each hook
runs for every caller. Ours: `HandleModifiedItemClick` (six separate hooks: Modules/LootMaster.lua,
UI/CraftFinder.lua, UI/CraftOrdersPanel.lua twice, UI/Links.lua, UI/GuildBankPanel.lua),
`ChatEdit_InsertLink` (two), `ContainerFrameItemButton_OnModifiedClick`, `SetItemRef` (Core/Utils.lua),
`SendMail`, `ToggleGuildFrame`, `WorldMapFrame.OnMapChanged` (the hub's own map, off by decision).
An addon that **replaces** one of these functions instead of hooking it can cut our hook off or call it
with other arguments.

**F. Secret values.** Midnight's restriction: in combat, encounters and chat lockdown many values are
"secret" and any comparison or string operation on them raises an error. Our own reads are guarded; the
open question is values that reach us through another addon's callback, hook argument or library.

**G. Shared budgets.** Addon-message throughput (ChatThrottleLib is shared), guild roster requests
(several guild addons each asking), CPU in the roster and chat events. The hub already coalesces roster
passes (`AmazingHub:Coalesce`).

**H. The same job twice.** Other guild addons do what the hub does: take over the guild key, annotate
guild chat, greet at login, keep a roster window. Known on Forever: GuildOS itself (the hub's upstream),
ForeverGuild+, Forever GMS, GuildTool, Guildy (binds J), SystematicGuild, Guild Muster,
Guild Ledger, GuildSpy, Forever Guild Hub, xeR's Forever GuildLink, Whereabouts, Guildon.

**I. Load order and timing.** Our code assumes a Blizzard addon is loaded (the world map, the guild and
communities window and the guild bank load on demand; their addon names are in `/vendor-ref`) or that our
hook is installed before another addon changes the frame.

## 4. Rules (in addition to `CLAUDE.md` section 10 and the pack rules)

1. **No invented API.** Every function, event, CVar and template must be found in `/vendor-ref` (Blizzard
   `forever` branch) or be proven in game. Names in this file marked "verify" are leads, not facts.
   Other addons' public APIs must be found in the corpus (K0) before an adapter uses them.
2. **Other addons' code is read, never copied.** Many are All Rights Reserved. Record facts about them
   (a name, a hook, a file and line); quote at most the one line that shows the fact. The corpus stays in
   `/vendor-ref` (git-ignored) and is never committed or packed.
3. **Never touch another addon**: no calls to disable it, no writes into its tables, SavedVariables or
   frames, no replacing its functions. An adapter may call an addon's **documented public API** and
   nothing else. The dev tool in K5 may enable and disable addons, on the admin's install only.
4. **Never call `seterrorhandler`**, never replace a Blizzard global, never use a Blizzard shared pool or
   `StaticPopup`. Reading errors goes through our own guards and through BugGrabber's callbacks if it is
   installed (verify in the corpus).
5. **A guard must not hide errors from a developer.** With debug on (`/amazing debug`, `/gl debug on`)
   every caught error is also passed to `geterrorhandler()`, as `RunStartup` already does.
6. **Silent by default** (decision 2026-11-13): a feature that steps back or switches off prints nothing.
   It shows in `/amazing compat`, `/amazing errors`, `/gl status` and as a small mark in the hub.
7. **GuildLedger and the hub stay independent.** Each gets its own small guard; GuildLedger stays
   library-free and works with the hub disabled. The hub reads GuildLedger's state through
   `GuildLedgerAPI` (read-only), as today.
8. **Hub changes** are files in `addon/hub-extra` or entries in `PATCHES` that match exactly once.
   If a guard must load before upstream's modules, extend `tools/rebrand-hub.py` with an "early" list
   (EXTRAS only appends); say so in `HUB_AUDIT.md`.
9. **Collectors first.** Chat and roster capture on a collector is the one thing that must not be
   switched off quietly: if it steps back, `/gl status` says so in plain words and the hello message
   carries a flag so the admin can see it.
10. **Saved data**: new keys in `AmazingHubDB` and `GuildLedgerDB` must be readable by
    `companion/guildledger/svparse.py` and follow `CLAUDE.md` rule 6 (schema, migration) where the
    companion or bot reads them. No chat text, no character names of other players in error records.
11. **New addon messages** need a written budget in `shared/schema.md` first (pack rule 9). K7 only.
12. After each phase: update `docs/dev/INGAME_TESTS.md` (checks `K<phase>-<n>`), `STATUS.md`,
    `DECISIONS.md` if the admin decided something, then **stop and ask**.

## 5. Findings from reading the repo (confirm each in K1, do not take them as proven)

| # | Finding | Why it matters |
|---|---|---|
| F1 | The name twin *Guild Ledger* (3 A) | possible hard conflict: folder, `/guildledger`, perhaps `GuildLedgerDB` and the prefix |
| F2 | Gamepad taint candidates (3 C): dropdown template in four files, four `UISpecialFrames` inserts, `HideUIPanel` in the guild-key swap, `OpenWorldMap` | widely reported on Forever (54 linked issues); shows as a frozen controller, not as a Lua error |
| F3 | Entry points without a guard in the hub: the main event frame in `Core/Core.lua` calls `OnLogin`, `OnEnterWorld`, `OnGuildRosterUpdate` directly; `Compat.After` and `Compat.NewTicker` hand callbacks to `C_Timer` unwrapped; most `SetScript` handlers | an error there reaches the player as a Lua error and is not in our ring |
| F4 | The error ring is not saved, holds text only, and mixes other addons' blocked actions with ours | nothing survives `/reload`; no stack, no "which feature", no "which addons were loaded" |
| F5 | Map dots live on Blizzard's canvas only | OpenMap, with several million downloads one of the most installed Forever-made addons, has its own window: members there see no guild dots and will report it as a bug |
| F6 | Own minimap button, not LibDBIcon, no LibDataBroker launcher, no addon-compartment entry | button collectors and panel addons may miss it or misplace it |
| F7 | Six separate `HandleModifiedItemClick` hooks | every shift-click anywhere in the game runs all six; one faulty argument from another addon's caller errors six times |
| F8 | The generic-global test sees only `function X(` at column 0, and luacheck excludes the hub | an accidental global inside a function (a missing `local`) is not caught |
| F9 | Shared library minors (3 B) are whatever upstream bundled | compare with what the popular addons ship |

## 6. Phase K0: the corpus (other addons' code, on disk, read-only)

Why: most Forever addons are not on GitHub, but every installed addon is plain Lua and XML. Reading them
by hand does not scale (hundreds of thousands of lines), so K2 scans them and you read only what the scan
flags.

**How the code gets to you**

- The admin installs the addons of section 11 with the CurseForge app into the game (they may stay
  disabled at the character screen; disabled addons are still on disk).
- `tools/snapshot-addons.ps1` (new): **copies** `…\_forever_\Interface\AddOns` to
  `vendor-ref/addons/<date>/` with `robocopy /E`, skipping `GuildLedger`, `AmazingHub*`, `GLMeterProbe`
  and `Blizzard_*`. Reuse the folder search of `tools/install.ps1`.
  **Do not link or junction** the AddOns folder into the repo or the repo into it: on 2026-11-24 the
  CurseForge app deleted repo files through such links (`STATUS.md`).
- Do not add the live AddOns folder as a workspace folder for editing. If you need to read the live
  `WTF` or `Logs` folders (K5), ask the admin to start Claude Code with `--add-dir "<path>"` or type
  `/add-dir <path>`, and treat them as read-only.
- Addons the admin does not want installed: download the zip from its CurseForge page by hand into
  `vendor-ref/addons-zips/`; the script unpacks them next to the snapshot. Optional later: a fetch script
  using the CurseForge API (needs an API key; check its terms and the Forever game-version filter first;
  never commit the key).

**Deliverable** `docs/dev/COMPAT_CORPUS.md`: one row per addon folder: title, version, Interface lines,
author, licence if stated, where it came from, snapshot date, and which addon *project* it belongs to
(one project often ships several folders). Mark the ones that are not built for 16001.

**First task with the corpus:** settle F1. Record the *Guild Ledger* folder name, SavedVariables names,
globals, slash keys and prefix. Then stop and present the options to the admin (section 13, D1).

Acceptance: snapshot exists, nothing of it is tracked by git (`git status` clean, `.gitignore` covers it),
the manifest lists every folder, F1 is answered.

## 7. Phase K1: our own surface (generated, then guarded by tests)

Build `tools/compat-scan.py` (stdlib only). Mode `--self` reads `addon/GuildLedger` and `addon/AmazingHub`
(skip `tools/`, `Libs/` is listed separately) and writes `docs/dev/COMPAT_SURFACE.md`:

1. TOC facts: Interface, SavedVariables, dependencies, files (follow XML includes).
2. Every global written: column-0 assignments and `function X(` not declared local, `_G.x =`,
   `_G["x"] =`, `setglobal`; `SLASH_*`, `SlashCmdList[...]`, `BINDING_*`, `Bindings.xml` names.
3. Every named frame (`CreateFrame(type, "Name"`, XML `name=`), every inherited template.
4. Every library: major, minor, whether shared or private.
5. Every prefix registered, every channel sent on.
6. Every hook: `hooksecurefunc` targets, `HookScript` / `SetScript` on frames we did not create, chat
   message filters with their events.
7. Every Blizzard frame or table we write to or attach to: `UISpecialFrames`, `UIDropDownMenu*`,
   `ShowUIPanel` / `HideUIPanel`, `WorldMapFrame`, `Minimap`, `GuildFrame`, `CommunitiesFrame`,
   `GuildBankFrame`, `ChatFrame*`, `GameTooltip`, `UIParent`.
8. Every entry point and whether it is guarded: event handlers, timers, tickers, frame scripts, hook
   bodies, comm handlers, slash handlers, binding handlers. This is the work list for K3 (F3).

Regular expressions over comment-stripped Lua are enough; where a pattern is ambiguous, list it under
"unsure" instead of guessing. If `luacheck` is available, use its global report as a second source.

Tests to add (they keep the surface from growing unnoticed):

- **Runtime global trap** (F8): in the lupa harness, after the stub is set up, put a metatable on `_G`
  whose `__newindex` records every new global with the file that wrote it; load both addons, build every
  hub window in both styles, fire the stub's login. The set of new globals must equal an allow-list in
  the test.
- **Surface snapshot**: the lists 2 to 6 of `COMPAT_SURFACE.md` are regenerated in the test and compared
  with the committed file, like `test_hub_matches_the_script`.
- **Foreign-global tolerance**: before loading the pack, define hostile globals a careless addon could
  leave behind (`UI`, `L`, `db`, `C`, `Helpers`, `Style`, `Utils`, `Print`, `Debug`, `frame`, `self`,
  `i`, `_`) as tables or numbers; the pack must load and build its windows unchanged. This catches code
  that reads a global where it meant a local.

Confirm or strike F2 to F9 with file and line. Acceptance: tests green; `COMPAT_SURFACE.md` committed;
a short list "what I would change before any in-game test" for the admin. Stop.

## 8. Phase K2: scan the corpus and cross it with our surface

`tools/compat-scan.py --corpus vendor-ref/addons/<date>` extracts the same facts per addon (raw output as
JSON under `vendor-ref/`, not committed), plus:

- functions it **replaces** instead of hooking: an assignment to, or definition of, a name that is a
  Blizzard global function in `/vendor-ref` (for example `ToggleGuildFrame`, `HandleModifiedItemClick`,
  `SetItemRef`, `ChatEdit_InsertLink`, `ToggleWorldMap`);
- what it does to the frames of section 3 D: `:Hide()`, `:SetParent(`, `:SetScale(`, `:SetSize(`,
  `:ClearAllPoints(`, `:UnregisterAllEvents(`, `:SetScript(`, `.Show =`, key bindings it overrides
  (`SetOverrideBinding`, `SetBinding`), fonts it replaces (`GameFont…:SetFont`, `STANDARD_TEXT_FONT =`);
- the public API it offers (a documented global table with register functions, `LibDataBroker-1.1`,
  `LibDBIcon-1.0`, pin or data-provider APIs of map addons, filter or message APIs of chat addons).

Then cross both sides into `docs/dev/COMPAT_REPORT.md`, one section per finding, most severe first:

| Severity | Meaning | Examples |
|---|---|---|
| hard | cannot both work | same folder, same global with another meaning, same SavedVariables name, same prefix with another format, same slash command |
| likely | will misbehave in a defined situation | it replaces a function we hook; it rebuilds a frame we attach to; a shared library with a higher minor |
| watch | same hook target, same event filter, same job | only testing shows |

Each finding: class (A to I), our file and line, their file and line, what a player would see, and the
proposed handling: nothing, test in game (which set in section 11), change on our side (remove the
touchpoint, see 9.1), adapter (9.3), or "cannot coexist, say so on the CurseForge page".
For every "likely" finding, open the flagged files and read them properly before writing the verdict.

Also produce from the scan: the **registry seed** for 9.3 (addon folder name, what it reshapes, whether it
has a public API) and a re-ranked test list for section 11 (addons that touch what we touch come first,
whatever their download count).

Acceptance: report covers every corpus addon with a verdict (clean, watch, adapter, change on our side,
cannot coexist); the admin gets the top ten as a short summary. Stop.

## 9. Phases K3 and K4: capture and self-repair

### 9.1 First remove what clashes by design (K3a)

Cheaper than repairing at run time. For each, check `/vendor-ref` and upstream GuildOS (a newer upstream
commit may already have it; then re-pin instead of patching), propose, and ask before a large change:

- **Dropdowns and context menus** (F2): one menu path for the whole hub. Candidates: the hub's own
  dropdown list (`AmazingHubDropdownList` in `UI/Helpers.lua`) for all four places, or the client's Menu
  API if `/vendor-ref` has it and it does not hit the gamepad path (WoWUIBugs #896 names
  `MenuUtil.CreateContextMenu` as a trigger, so an own frame is the safer candidate).
- **ESC to close** (F2): decide between `UISpecialFrames` and an own key handler; verify in `/vendor-ref`
  which keyboard methods are restricted in combat before choosing.
- **Guild-key swap** (F2, class H): when the native gamepad UI is on (`InputUtil.IsGamepadUIEnabled`,
  verify), or another addon also reacts to the guild key (9.3), do not hide Blizzard's window; the hub
  opens by its own binding, slash command and minimap button.
- **One shift-click hook** (F7): a single `HandleModifiedItemClick` hook in a hub-extra file that
  dispatches to registered listeners inside the guard; the six call sites register with it.
- **Minimap button** (F6): keep the own button; additionally register a LibDataBroker launcher **only if**
  `LibStub("LibDataBroker-1.1", true)` returns a library another addon already loaded (do not bundle it),
  and add the TOC addon-compartment fields if `/vendor-ref` shows them on Forever (verify the field names).
- **Unknown input in hooks**: every hook body checks its arguments' types and `IsSecret` before use.

### 9.2 The guard and the black box (K3b)

One mechanism per addon, same idea:

- `Guard(feature, fn)` returns a wrapped function: `xpcall` with a handler that takes `debugstack`
  (bounded length), records, and returns nothing. In debug mode it also calls `geterrorhandler()`.
- Wrap **every entry point** from the K1 work list: event dispatch, `Compat.After` / `NewTicker`
  callbacks, frame scripts set by the Helpers factories, hook bodies, comm handlers, slash and binding
  handlers. Prefer wrapping the few central places (the dispatcher, `Compat.After`, the Helpers factories)
  over touching 200 call sites; check which callers cached a function reference before a late wrap.
- **Feature names** come from the hub's start list (`MODULE_START` in `Core/Core.lua`: its `feature` and
  `ui` ids, which `RunStartup` already records) and its feature registry (`UI.features` in
  `UI/FeatureRegistry.lua`), plus a short fixed list for GuildLedger (`chat`, `roster`, `relay`, `map`,
  `link`, `welcome`, `comms`).
- **Record** (saved, ring of about 100 per addon, grouped by signature):
  `sig` (hash of the message with numbers and quoted strings normalised, plus the top stack line that is
  ours), `msg`, `stack` (ours and the first foreign frames, truncated), `feature`, `n`, `first`, `last`,
  pack version, client build, `combat` / `lockdown` flags, `foreign` (other addon folder names found in
  the stack or message), and `set` (9.4). Never store a secret value: test before `tostring`.
- **What our guards cannot see**: errors in code that runs outside them (XML scripts, a callback another
  addon calls). If BugGrabber is loaded, register for its "bug grabbed" callback (verify the API name and
  signature in the corpus copy of `!BugGrabber`) and keep those whose text contains
  `AddOns/AmazingHub/` or `AddOns/GuildLedger/`.
- **Blocked actions**: persist the ones the events attribute to our two folders; keep others' in the
  session ring only. Add the active restriction types the probe already knows how to read.
- **`/amazing compat`**: a window with one copy box: versions, build, locale, the loaded addon list with
  versions (`C_AddOns`, verify the functions in `/vendor-ref`), features that stepped back (9.3), the
  recorded signatures with counts, GuildLedger's block through `GuildLedgerAPI`. This is what a member
  pastes into Discord. `/gl status` gains one line.

Tests (lupa): an error in an event handler, a timer, a script and a hook is recorded with feature and
stack and does not stop the next handler; debug mode re-raises to the handler; a secret in the error path
does not raise inside the guard; the ring survives a simulated reload and stays inside its size.

### 9.3 Self-repair (K4)

**a. Fallback ladders.** Every touchpoint of section 3 D gets a declared ladder in one table
(`hub-extra/Compat*.lua`, GuildLedger `Compat.lua`), each step feature-detected, never by addon version:

| Touchpoint | Normal | Step back | Last |
|---|---|---|---|
| Guild key | swap to the hub | leave Blizzard's window, hub by own key | off |
| Map dots | frames on Blizzard's canvas | members' zones in the hub's member list (check that the column is shown) | off |
| Chat tag | message filter | not shown; Settings says which chat addon shows chat instead | off |
| Minimap button | own button | launcher only | hidden |
| Guild bank panel | docked to `GuildBankFrame` | free-standing | off |
| Menus, ESC, shift-click | as built in 9.1 | disabled for that window | off |

A step back happens when its **check** fails (the frame is missing, hidden, re-parented or not the visible
one; a needed function is gone) or when the breaker (b) trips for that feature.

**b. Circuit breaker.** Per feature: 3 recorded errors within 60 s, or 10 in a session, or one blocked
action attributed to us inside that feature, moves the feature one step down its ladder for the session.
The strike is saved with the signature, pack version, client build and addon set (9.4).
Next session the feature starts normally again (probation). If it trips in two sessions in a row with the
same set, it stays stepped back until the pack version, the client build or the addon set changes, or the
player presses "try again" in `/amazing compat`. A feature that is off shows a one-line reason in its
window, as `FeatureStartFailed` already does for start-up failures. Collectors: rule 9.

**c. Adapters for known addons.** A registry (`hub-extra/CompatRegistry.lua`, generated from K2's seed and
then edited by hand): addon folder name → small function, run once when that addon is loaded
(`ADDON_LOADED`, and at login for those loaded earlier), inside the guard. An adapter may: choose a ladder
step up front, anchor to the other addon's frame **through its public API**, register our data with it
(for example a pin provider for a map addon, a launcher for a panel addon), or switch one of our duplicate
jobs off (class H: another guild addon owns the guild key). Each adapter names the corpus version it was
written against and has a lupa test with a stub of that API. No adapter without a K2 finding or a K6 test
result behind it.

**d. Never**: disable or reconfigure another addon, retry a failing call in a loop, swallow an error
without recording it, hide a step-back from `/amazing compat`.

### 9.4 The addon set

`set` = a short hash of the sorted folder names of the loaded addons, plus the list itself kept locally
for the report. It answers "did this start when the member installed something". It leaves the PC only in
the copy box, or in K7 if the admin decides for it.

Acceptance K3: checks in `INGAME_TESTS.md` (provoke an error with a dev command, see it in
`/amazing compat` after `/reload`; BugSack still shows it in debug mode). Acceptance K4: a dev command
makes a feature fail three times, it steps back without a chat line, the rest works, "try again" restores
it; with a stub of a registry addon loaded in the lupa test the adapter picks its step. Stop after each.

## 10. Phase K5: the lab (dev addon and a collector script; admin's install only)

Claude Code cannot run the game. These two tools make one in-game session produce files you can read.

**`addon/AmazingHubDev/Lab.lua`** (never packed; needs `AmazingHubDevFeatures`):

- **Sets**: `Lab.SETS` lists addon folder names per set (section 11, filled from the corpus manifest).
- `/amazing lab run <set>`: remembers the current enabled state once, enables exactly: the pack, the dev
  addon, `!BugGrabber`, `BugSack` and the set (plus each one's dependencies), then reloads.
  Verify `C_AddOns.EnableAddOn` / `DisableAddOn` / `GetAddOnDependencies` in `/vendor-ref`. A reload must
  come straight from the admin's own command or click and never in combat (comments in the hub's
  `UI/Onboarding.lua`: on Forever a reload in combat was blocked, and so was one from a click that had
  first hidden its window), so each step ends with "type `/amazing lab next`".
- **Smoke run** after the reload, step by step on timers, each step inside the guard and logged with the
  errors, blocked actions and step-backs it produced: open the hub; show every tab the feature registry
  lists (`UI.featureOrder`), in both styles; open Settings and every section; the title-bar search; a
  member's menu; the member detail; open and close the world map; `/gl status`; `/amazing selftest`;
  close with ESC.
  Then print the **manual steps** a script cannot do (section 11) and wait for `/amazing lab done`.
- `/amazing lab bisect`: when a set fails and the culprit is not obvious, halve the set over successive
  reloads (keeping dependencies together) until one addon or one pair remains; the state machine lives in
  the dev addon's SavedVariables.
- `/amazing lab restore`: back to the remembered state.
- Results in `AmazingHubDevDB.lab[<run>]`: set, addon versions, steps, records.

**`tools/compat-collect.py`** (stdlib; reuse `companion/guildledger/svparse.py` and `detect.py`): after a
session reads, for the admin's account, the SavedVariables of the dev addon, both pack addons and
BugGrabber (verify its saved-variable name in the corpus), and `Logs/taint.log` if present, and writes
`docs/dev/compat-runs/<date>-<set>.md`: per step what failed, each signature once, taint lines that name
our folders. Strip character names and chat text before writing (`CLAUDE.md` rule 7).
Taint log: the admin types `/console taintLog 1` before the round and `/console taintLog 0` after
(verify the CVar on Forever; if it is missing, the TaintSentry addon from CurseForge is the fallback).

Acceptance: a dry run with set S0 produces a run file; `restore` returns the admin's addons exactly.

## 11. Phase K6: the in-game round (what the admin does)

Per set: `/amazing lab run <set>`, wait for the smoke run, do the manual steps, `/amazing lab done`,
`/reload`. Afterwards Claude Code runs `tools/compat-collect.py` and triages. Debug mode stays on for the
whole round so BugSack shows everything.

Manual steps for every set (keep them identical so results compare):

1. Shift-click an item from the bags into chat and into the hub's craft search; click an item link in chat.
2. Open the world map, change zone and continent, hover a guild dot, click a quest pin and a flight point.
3. Left-click, right-click and drag the minimap button; open the hub with the guild key and with its binding.
4. Write a guild chat line and read one from somebody else (the chat tag); whisper from the member menu.
5. At a bank and at the guild bank: open, change tab, close with ESC. At a mailbox: open, close.
6. Open a profession window; open the hub's Crafts tab.
7. In combat with a mob: open and close the hub, the map, the guild key; type `/gl status`.
8. Once per round, with a controller or the native gamepad UI switched on: steps 2, 3 and 5, then press ESC twice.

Sets. Starting list from the download rankings and guides in section 15; K2 re-ranks it. Addons that do the
same job exclude each other, so they run one at a time inside their set.

| Set | Addons | What it can break |
|---|---|---|
| S0 | pack + BugGrabber + BugSack | the baseline every other set is compared with |
| S1 UI suites, one at a time | EllesmereUI; ElvUI (if a Forever build exists; sources disagree); ClassicUI Forever; ForeverUI; NDui; DaylightUI; FlareUI. Then with each: DarkMode, MoveAny or Forever Move, BetterBlizzFrames | fonts, scale, strata, micro menu and guild key, skinned templates |
| S2 world map, one at a time | OpenMap; Leatrix Maps; Mapster; MapUtils; BetterMaps; DandyMap; Magnify; High Fidelity World Map. Together with any one: Questie, HandyNotes with plugins, TomTom, RareScanner, GatherLite, Shortest Path Forever, a green-map fix | map dots, opening the map from the hub |
| S3 minimap | BasicMinimap or Forever Square Minimap or Mappy Continued; MinimapButtonButton; HidingBar; Minimap Button: Forever; Leatrix Plus; Node Sight | the minimap button |
| S4 chat, one at a time | Chattynator; Better Forever Chat; Leatrix Plus chat options | chat tag, link insertion, our output lines |
| S5 bags, trade, professions | Baganator + Syndicator, or Bagnon, or BetterBags; Auctionator; SkillUp Forever; CraftProfit Forever; Mastercraft Forever; OneForAll; ForeverMail; Extended Vendor Forever; Pawn; AtlasLoot Classic Forever; Keep or Toss | guild bank panel, shift-click hooks, tooltips, mail hook |
| S6 combat | Deadly Boss Mods; BigWigs + LittleWigs; Details!; Plater or Platynator or Threat Plates; ThreatClassic2; GTFO; ForeverAuras or Musca Auras; TellMeWhen; Glowing Bars | shared libraries, addon-message budget, behaviour in lockdown |
| S7 the typical levelling member | Questie, RestedXP, TUGs or Guidelime, Leatrix Plus, Forever Quest Tint, Forever Loot Sparkles or Lueur, GearQuest Forever, DungeonJournal, Naowh Forever, Talents Forever, Immersion, DynamicCam, Spy | everything at once, load time |
| S8 other guild and social addons, one at a time | GuildOS; ForeverGuild+; Forever GMS; GuildTool; Guildy; SystematicGuild; Guild Muster; Guild Ledger (only if K0 shows it can be installed beside ours); GuildSpy; Forever Guild Hub; xeR's Forever GuildLink; Attune; Social Diary; Total RP 3 | class H, class A, roster request storms |
| S9 controller | the native gamepad UI alone; then Improved Forever or PadSkinForever | class C |
| S10 kitchen sink | the 25 addons the census (K7) or the admin's guess says are most common together | interaction of three or more |

Acceptance: for every set either "no record, no step-back, manual steps fine" or a row in
`COMPAT_REPORT.md` with the handling decided. Whatever was fixed is re-run. The CurseForge page text
(`docs/addon/CURSEFORGE.md`) gains a short "works with / known limits" paragraph from the report.

## 12. Phase K7: the field (optional; design first, then ask)

The admin's PC covers a few dozen combinations; members run hundreds. Two things, each a decision (D4, D5):

- **Census**: which known addons members run, so the test list follows real use. A bit mask over the
  registry's numbered addon list, about 20 characters, at most once a week per member.
- **Error beacons**: signature hash, feature, pack version, the same bit mask. At most a few per session,
  sent minutes later with a random delay, never in lockdown, suppressed when the same signature was
  already heard from enough members that day.

Both ride GuildLedger's existing comms to an online collector, then companion → bot → a compact table in
`#gl-ops` ("signature X: 14 members, 13 of them with addon Y"). That correlation is how a conflict nobody
can reproduce gets found. The hub's records have to reach GuildLedger's comms: `GuildLedgerAPI` is
read-only today (pack rule 4), so propose either one narrow write function or a pull from GuildLedger's
side, and ask. Write the message formats and worst-case budgets for 1000 members into
`shared/schema.md` and the privacy wording for the CurseForge page **before** any code, then stop.
Without K7 the copy box of 9.2 is the only channel, which is enough to start.

## 13. Decisions for the admin (ask at the phase named)

- **D1 (K0)** If *Guild Ledger* uses our folder or names: rename ours (SavedVariables migration, every
  collector's data path, companion `detect.py`; list what else reads the name) or keep the name and
  declare the two incompatible on the CurseForge page. Recommended: decide by its real install count in the guild.
- **D2 (K3a)** Guild-key swap off automatically while the gamepad UI is on, or while another guild addon
  is loaded? Recommended: yes to both.
- **D3 (K4)** May a feature switch itself off without a chat line (current rule: silent)? Recommended:
  silent, with the mark in the hub and one line the first time the member opens the hub afterwards.
- **D4 (K7)** Census: on by default with an off switch, opt-in, or not at all.
- **D5 (K7)** Error beacons: same three choices.
- **D6 (K6)** Which UI suites and other guild addons do members really use? A one-question poll in Discord
  shortens S1 and S8 a lot.

## 14. Not verified yet

- The folder, SavedVariables and prefix names of *Guild Ledger* (K0).
- Every "verify" in this file: `InputUtil.IsGamepadUIEnabled`, the `C_AddOns` functions, the addon
  compartment TOC fields, the `taintLog` CVar on Forever, BugGrabber's callback and saved-variable names.
- Whether the gamepad taint mechanism is as WoWUIBugs #896 describes (the reporter did not run the repro)
  and whether a later Forever build fixed it. Test S9 decides.
- Whether ElvUI has a Forever build (an October article says no; a November listing shows one).
- Which map and chat addons offer a public API (K2).
- All download numbers change daily; they only order the first test list.

## 15. Sources

- This repo: `CLAUDE.md`, `STATUS.md`, `docs/dev/DECISIONS.md`, `docs/addon/HUB_AUDIT.md`,
  `tools/rebrand-hub.py`, `addon/tests/`.
- Gamepad taint on Forever: https://github.com/Stanzilla/WoWUIBugs/issues/896 ;
  https://github.com/Questie/Questie/issues/7899 ; https://github.com/EllesmereGaming/EllesmereUI/issues/2625
- Blocked actions on Forever, examples: https://github.com/openmap-world/openmap/issues/538 ;
  https://github.com/d4kir92/TrainerSpells/issues/8
- *Guild Ledger*: https://www.curseforge.com/wow/addons/guild-ledger
- Addon lists and conflicts between addons: https://kami-labs.fr/en/addons-wow-forever/ ;
  https://blog.curseforge.com/wow-forever-usefull-addon-list/ ;
  https://mobalytics.gg/wow-forever/guides/wow-forever-addons-guide-scorpius
- Download rankings: https://creativecult.digital/research/wow-forever-addons ;
  https://realmfirst.net/news/best-new-wow-forever-addons/ ; https://warcraftmaps.com/addons ;
  https://wowforeveraddons.com/
- Error tools and the bisect method: https://theforeverguides.com/addons/troubleshooting/ ;
  https://www.wowace.com/projects/13344 (BugGrabber callbacks)
- Taint and the taint log: https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting
- Claude Code, extra folders: https://code.claude.com/docs/en/permissions
