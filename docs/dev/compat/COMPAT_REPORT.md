# Compatibility report

What touches what between the pack and other addons, most severe first (docs/dev/archive/compat-instructions.md). Part 1 is
our own code (phase K1, 2026-11-30); part 2, the corpus crossed with it, comes with phase K2.

Tools: `tools/compat-scan.py --self` (our surface: [COMPAT_SURFACE.md](COMPAT_SURFACE.md)),
`tools/snapshot-addons.ps1` (the other addons' code, git-ignored; manifest: [COMPAT_CORPUS.md](COMPAT_CORPUS.md)),
`addon/tests/test_compat.py` (every global read and write, from the compiled code).

## Part 1: our own code (K1)

The guide's findings F1 to F9, checked against the code at `a39f6a9` plus this phase.

| # | Verdict | Where | Notes |
|---|---|---|---|
| F1 | **closed by decision** | folder `GuildLedger`, `GuildLedgerDB`, `/guildledger`, prefix `GuildLedger` | The other *Guild Ledger* is not looked at: nobody in the guild uses it (admin, D1, 2026-11-30). Our names stay |
| F2 | confirmed, larger than listed | `UIDropDownMenuTemplate`: UI/GuildFinder.lua:96, UI/Minimap.lua:136, Features/Roster/RosterFrame.lua:1939, UI/Window.lua:146. `UISpecialFrames`: **27 places** (COMPAT_SURFACE 7), not 4. `HideUIPanel(GuildFrame / CommunitiesFrame)`: Core/Core.lua:692-693. `ShowUIPanel` / `ToggleWorldMap`: Core/Compat.lua:359-368; GuildLedger/Compat.lua:360 | Shows as a frozen controller with the native gamepad UI on, not as a Lua error. K3a and decision D2 |
| F3 | confirmed | Core/Core.lua:118-135: the hub's event frame calls `Initialize`, `OnLogin`, `OnEnterWorld`, `OnGuildRosterUpdate` without a guard. Core/Compat.lua:206 and 213: `Compat.After` / `Compat.NewTicker` hand callbacks to `C_Timer` unwrapped. COMPAT_SURFACE 8 lists every frame script, timer and hook body not visibly guarded | An error there reaches the player as a Lua error and is not in our ring. GuildLedger's dispatcher (`ns.On`) is guarded. K3b |
| F4 | confirmed | Core/Core.lua:878: `RecordError` keeps `{ msg, when }` in `State.errors`, session only; `SafeCall` (:889) uses `pcall`, no stack | K3b |
| F5 | confirmed | GuildLedger/Map.lua:322: the dots are frames on `WorldMapFrame:GetCanvas()` only | OpenMap is in the corpus (MIT): K2 looks for a pin API |
| F6 | confirmed | UI/Minimap.lua: own button `AmazingHubMinimapButton`, no LibDataBroker, no LibDBIcon, no compartment entry | LibDataBroker-1.1 is already loaded by 10 corpus folders, LibDBIcon-1.0 by 9: a launcher through an existing copy is practical (9.1). The compartment TOC fields are not in our `vendor-ref` checkout yet (verify) |
| F7 | confirmed, one real risk | Six `HandleModifiedItemClick` hooks: Features/Loot/LootMaster.lua:366, Features/Crafts/CraftFinder.lua:269, Features/Crafts/CraftOrdersPanel.lua:905 and :1111, Features/Bank/GuildBankPanel.lua:99, Features/Pack/Links.lua:58 | Features/Crafts/CraftFinder.lua:270 calls `link:match` after only `not link`: a non-string or a secret value from another addon's caller raises there. The others check `type(link)` or the item location first |
| F8 | **resolved** | `addon/tests/test_compat.py` | Every global write and read now comes from the compiled code of every file, inside functions too: the pack writes only the 16 allowed names, the bundled libraries only `LibStub`, `ChatThrottleLib` (and `_ENV` in LibSerialize, only where `require` exists, never in WoW), and no file reads any of 30 names a careless addon could leave behind as a global |
| F9 | checked | ours: LibStub 2, CallbackHandler-1.0 8, AceComm-3.0 14, ChatThrottleLib 31, LibDeflate, LibSerialize private (cleanup C3 step 3f, 2026-12-13, removed CallbackHandler-1.0 and AceComm-3.0 with the mesh) | Corpus: LibStub 2 everywhere; CallbackHandler 8 (two copies of 7, ours wins over them); AceComm 14 (same); **ChatThrottleLib 32** in two folders: theirs replaces ours for everyone, as designed. Watch in S6 (combat set) |

How the guide's runtime traps were done instead: the "runtime global trap" and the "foreign-global tolerance" of
section 7 read the compiled code rather than run the addons on a fake client. That covers every line, not only the
ones a test happens to run, and needs no stub of the whole game.

### What I would change before any in-game test

1. **Guard the central entry points** (F3): the hub's event frame, `Compat.After`, `Compat.NewTicker`, and the frame
   scripts the Helpers factories set. A few central wraps cover most of the 200 call sites. (K3b)
2. **Save what the guards catch** (F4): signature, short stack, feature, pack version, client build, the loaded addon
   set; shown in `/amazing compat`. (K3b)
3. **One shift-click hook** (F7) that checks its argument's type and `IsSecret` once, with the six features as
   listeners; fixes Features/Crafts/CraftFinder.lua:270 on the way. (K3a)
4. **Gamepad**: leave Blizzard's guild window alone while the native gamepad UI is on, and one menu path for the
   four dropdowns. Needs decision D2 and a verified gamepad check. (K3a)

Map dots in OpenMap (F5) and the minimap launcher (F6) wait for K2, which reads those addons.

## Part 1b: what K3 and K4 built (2026-11-30)

| Finding | Built |
|---|---|
| F3 entry points | The hub's core event frame, `Compat.After`, `Compat.NewTicker` and every `SafeCall` run guarded with a stack (patches in tools/rebrand-hub.py); GuildLedger's timers too (`C.After`, `C.Ticker` through `ns.Safe`). Debug mode still hands every caught error to BugSack |
| F4 black box | `AmazingHubDB.compat.errors` (100 kinds) and `GuildLedgerDB.errs` (50): signature, feature, stack, counts, versions, other addons in the stack, addon-set hash. No secret values, double-quoted text blanked. `/amazing compat` (also Settings > Data > Other addons) shows everything in one copy box |
| F7 shift-click | One `HandleModifiedItemClick` hook (`AmazingHub:OnShiftClick`) for the six features; secret values never reach them; a failing one does not stop the next; Features/Crafts/CraftFinder.lua checks the link is text |
| F2 / D2 guild key | The swap's hook is guarded and steps back while the gamepad UI is on (`InputUtil.IsGamepadUIEnabled`) or ClassicUI Forever, EllesmereUI's Blizzard skins or the hub's upstream is loaded |
| F6 minimap | A LibDataBroker launcher (only through another addon's copy) and the game's addon compartment (`## AddonCompartmentFunc`) |
| self-repair | Ladders for the guild key, the chat tag, the minimap button and shift-click; breaker 3 errors in 60 s or 10 a session; probation; "Try every feature again" |
| field | Error reports to the collectors (kind E) and the daily `#gl-ops` count (shared/schema.md 9) |

Not built: one menu path for the four `UIDropDownMenuTemplate` menus and an own ESC handler in place of the 27
`UISpecialFrames` entries (F2). Both are larger changes; the in-game controller set (S9) shows whether they are needed.

### EllesmereUI and Blizzard's guild window

The scan put EllesmereUI only on the watch list, because it does not replace or hide anything we use. Read by hand,
it touches Blizzard's guild window three ways: EllesmereUIBlizzardSkin restyles the whole Guild & Communities window
(EllesmereUIBlizzardSkin_WindowPacks.lua:2336-3690, re-skinning each time it is shown), EllesmereUIQoL's Shifter moves
it and treats it as a window that must be handled securely (EllesmereUIQoL_Shifter.lua:165-178: "an insecure ... write
of ours taints the window's tree ... the Guild & Communities list hands secret club data to a call allowed only
untainted"), and its streamer overlay hooks its show (EllesmereUIQoL.lua:2128-2182). Our guild key hid that same
window from addon code in the same frame it was shown, while the skin was being applied. That is the likely cause of
the errors seen with EllesmereUI; the error text from BugSack would confirm it. Since K4 the swap leaves Blizzard's
window alone while EllesmereUI's skins are loaded, and the hub opens by its key binding, `/amazing`, the minimap button,
a panel launcher or the addon compartment.

EllesmereUI has its own switch for that skin (`/eui` > Blizzard Skins+ > Blizzard Window Skins > Guild & Communities,
saved as `EllesmereUIDB.reskinGuild`, reload needed) and a public read-only getter,
`EllesmereUI.GetBlizzWindowStyle("guild")`, which answers `"off"` when it is switched off
(EllesmereUIBlizzardSkin.lua:270). Since 2026-11-30 the guild key steps back only while that getter does not say
`"off"`, and `/amazing compat` names the switch. We never switch it ourselves: that would be a write into another
addon's saved settings (compat-instructions.md rule 3), and EllesmereUI's profiles would undo it anyway. A member who
wants the hub on the guild key turns the skin off in EllesmereUI. The other two touches (Shifter, streamer overlay)
stay; neither needs our swap to change.

### The in-game round (K6, 2026-12-01)

S0 (the pack alone) and S1a-S1j (EllesmereUI, ClassicUI Forever, ForeverUI, NDui, DaylightUI, FlareUI, GW2 UI,
SpartanUI, LUI, frame movers and DarkMode): every run good, 56 smoke steps each with no error, blocked action or
step-back, manual steps fine (docs/dev/compat/compat-runs/). The other sets were left to the field by the admin's choice:
the corpus scan covers them, and since 0.8.0 errors are recorded (`/amazing compat`) and reported to the collectors.

## Part 2: the corpus crossed with our surface (K2, snapshot `2026-11-30`)

GENERATED by `python tools/compat-scan.py --corpus vendor-ref/addons/2026-11-30` in 202 s: 736 folders in 306 projects; 225 data files over 768 KB skipped. Raw facts: `vendor-ref/compat-scan-2026-11-30.json` (not committed).

Machine verdicts before reading: hard 0, likely 23, watch 233, clean 50. A "likely" is read by hand before it becomes a finding (part 3).


### likely (23)

- **!WilduTools** `!WilduTools`
  - !WilduTools: watch: `GameTooltip:Hide` at !WilduTools/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - !WilduTools: likely: `Minimap:Hide` at !WilduTools/modules/minimap.lua:317
  - !WilduTools: watch: also hooks `ChatEdit_InsertLink` at !WilduTools/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - !WilduTools: watch: also hooks `ChatEdit_InsertLink` at !WilduTools/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - !WilduTools: watch: also hooks `FCF_OpenTemporaryWindow` at !WilduTools/modules/ui.lua:1281
  - !WilduTools: watch: has a map pin API or provider (:AddDataProvider( at !WilduTools/modules/map.lua:408): adapter candidate for our dots
- **AddonFactory by Thaoky** `AddonFactory` (+15 folders)
  - AddonFactory: watch: also hooks `SendChatMessage` at AddonFactory/Libs/ChatThrottleLib/ChatThrottleLib.lua:212
  - Altoholic: likely: replaces `ChatEdit_InsertLink` (we hook or call it) at Altoholic/Main.lua:11
  - DataStore: watch: also hooks `SendChatMessage` at DataStore/Libs/ChatThrottleLib/ChatThrottleLib.lua:212
  - DataStore_Mails: watch: also hooks `SendMail` at DataStore_Mails/DataStore_Mails.lua:593
- **ArkInventory [Classic-Forever]** `ArkInventory` (+3 folders)
  - ArkInventory: watch: `GameTooltip:Hide` at ArkInventory/Libs/ArkDewdrop/ArkDewdrop.lua:666
  - ArkInventory: watch: `ItemRefTooltip:Hide` at ArkInventory/Core/ArkInventory.lua:13844
  - ArkInventory: likely: `GuildBankFrame:SetParent` at ArkInventory/Core/ArkInventory.lua:14188
  - ArkInventory: watch: also hooks `ChatEdit_InsertLink` at ArkInventory/Externals/Ace3/AceGUI/widgets/AceGUIWidget-EditBox.lua:25
  - ArkInventory: watch: also hooks `ChatEdit_InsertLink` at ArkInventory/Externals/Ace3/AceGUI/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **Attune** `Attune`
  - Attune: watch: `GameTooltip:Hide` at Attune/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Attune: likely: `WorldMapFrame:Hide` at Attune/Attune.lua:6465
  - Attune: watch: also hooks `SendChatMessage` at Attune/Libs/AceComm-3.0/ChatThrottleLib.lua:240
  - Attune: watch: also hooks `ChatEdit_InsertLink` at Attune/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Attune: watch: also hooks `ChatEdit_InsertLink` at Attune/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **Baganator** `Baganator`
  - Baganator: watch: `GameTooltip:Hide` at Baganator/ItemViewCommon/ItemButton.lua:553
  - Baganator: likely: `GuildBankFrame:SetScript` at Baganator/SingleViews/GuildView.lua:122
- **BlizzHUDTweaks** `BlizzHUDTweaks`
  - BlizzHUDTweaks: watch: `GameTooltip:Hide` at BlizzHUDTweaks/Core/Init.lua:65
  - BlizzHUDTweaks: likely: `Minimap:Hide` at BlizzHUDTweaks/Modules/MouseoverFrameFading.lua:363
- **Chattynator** `Chattynator`
  - Chattynator: likely: replaces `FCF_OpenTemporaryWindow` (we hook or call it) at Chattynator/Core/Overrides.lua:46
  - Chattynator: watch: `GameTooltip:Hide` at Chattynator/Core/Initialize.lua:153
- **ClassicUI Forever** `ClassicUIForever`
  - ClassicUIForever: likely: replaces `ToggleGuildFrame` (we hook or call it) at ClassicUIForever/Social/GuildOpeners.lua:262
  - ClassicUIForever: watch: `GameTooltip:Hide` at ClassicUIForever/UI/Dialogs.lua:449
- **Dialogue UI** `DialogueUI`
  - DialogueUI: likely: `Minimap:Hide` at DialogueUI/Code/Camera.lua:67
  - DialogueUI: watch: `GameTooltip:Hide` at DialogueUI/Code/Dialogue/RewardTooltipCode.lua:290
- **Edit Mode Expanded** `EditModeExpanded`
  - EditModeExpanded: watch: `GameTooltip:Hide` at EditModeExpanded/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - EditModeExpanded: likely: `Minimap:Hide` at EditModeExpanded/FrameHandlers/Minimap.lua :51
  - EditModeExpanded: watch: `MinimapCluster:SetWidth` at EditModeExpanded/FrameHandlers/Minimap.lua :131
  - EditModeExpanded: watch: also hooks `ChatEdit_InsertLink` at EditModeExpanded/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - EditModeExpanded: watch: also hooks `ChatEdit_InsertLink` at EditModeExpanded/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **FarmHud** `FarmHud`
  - FarmHud: watch: `GameTooltip:Hide` at FarmHud/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - FarmHud: likely: `Minimap:Hide` at FarmHud/FarmHud.lua:803
  - FarmHud: watch: also hooks `ChatEdit_InsertLink` at FarmHud/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - FarmHud: watch: also hooks `ChatEdit_InsertLink` at FarmHud/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - FarmHud: watch: has a map pin API or provider (HereBeDragons-Pins at FarmHud/libs/HereBeDragons/HereBeDragons-Pins-2.0.lua:3): adapter candidate for our dots
- **Forever Dual Gathering** `ForeverDualGathering`
  - ForeverDualGathering: watch: `GameTooltip:Hide` at ForeverDualGathering/Libs/LibDBIcon-1.0/LibDBIcon-1.0.lua:84
  - ForeverDualGathering: likely: `Minimap:SetParent` at ForeverDualGathering/CombatLayout.lua:92
  - ForeverDualGathering: watch: has a map pin API or provider (HereBeDragons-Pins at ForeverDualGathering/TerrainMarkers.lua:127): adapter candidate for our dots
- **HandyNotes** `HandyNotes` (+11 folders)
  - HandyNotes: watch: `GameTooltip:Hide` at HandyNotes/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - HandyNotes: watch: also hooks `ChatEdit_InsertLink` at HandyNotes/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - HandyNotes: watch: also hooks `ChatEdit_InsertLink` at HandyNotes/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - HandyNotes: watch: has a map pin API or provider (HereBeDragons-Pins at HandyNotes/Libs/HereBeDragons/HereBeDragons-Pins-2.0.lua:3): adapter candidate for our dots
  - HandyNotes_ClassicCataclysm: watch: `GameTooltip:Hide` at HandyNotes_ClassicCataclysm/handler/handler.lua:380
  - HandyNotes_ClassicCataclysm: watch: has a map pin API or provider (HereBeDragons-Pins at HandyNotes_ClassicCataclysm/handler/providers/routes_minimap.lua:6): adapter candidate for our dots
  - HandyNotes_Directions: watch: `GameTooltip:Hide` at HandyNotes_Directions/Directions.lua:203
  - HandyNotes_DungeonLocations (Classic): watch: `GameTooltip:Hide` at HandyNotes_DungeonLocations (Classic)/forever.lua:173
  - … 11 more in the raw facts
- **LUI** `LUI` (+1 folders)
  - LUI: watch: `GameTooltip:Hide` at LUI/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - LUI: likely: `Minimap:SetParent` at LUI/modules/minimap/minimap.lua:157
  - LUI: watch: also hooks `ChatEdit_InsertLink` at LUI/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - LUI: watch: also hooks `ChatEdit_InsertLink` at LUI/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - LUI: watch: also hooks `SendChatMessage` at LUI/libs/AceComm-3.0/ChatThrottleLib.lua:240
  - LUI: watch: chat filter on `CHAT_MSG_SYSTEM` at LUI/scripts/talentspam.lua:42
- **Mappy Continued** `Mappy`
  - Mappy: watch: `GameTooltip:Hide` at Mappy/Libraries/LibDropdown-1.0.lua:357
  - Mappy: likely: `Minimap:SetScript` at Mappy/Mappy.lua:540
  - Mappy: watch: `MinimapCluster:SetWidth` at Mappy/Mappy.lua:1742
- **Mapster** `Mapster`
  - Mapster: watch: `GameTooltip:Hide` at Mapster/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Mapster: likely: `WorldMapFrame:SetScript` at Mapster/Mapster.lua:88
  - Mapster: watch: also hooks `ChatEdit_InsertLink` at Mapster/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Mapster: watch: also hooks `ChatEdit_InsertLink` at Mapster/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **RestedXP Guides** `RXPGuides` (+2 folders)
  - EUI-RestedXP: watch: `GameTooltip:Hide` at EUI-RestedXP/Reskin.lua:422
  - EUI-RestedXP: watch: also hooks `SetItemRef` at EUI-RestedXP/Core.lua:674
  - RXPGuides: watch: `GameTooltip:Hide` at RXPGuides/SettingsPanel.lua:3968
  - RXPGuides: likely: `WorldMapFrame:Hide` at RXPGuides/map.lua:970
  - RXPGuides: watch: has a map pin API or provider (HereBeDragons-Pins at RXPGuides/libs/embeds_Mainline.xml :21): adapter candidate for our dots
  - RestedXP-TomTom: watch: `GameTooltip:Hide` at RestedXP-TomTom/WaypointManager.lua:567
- **SexyMap** `SexyMap`
  - SexyMap: watch: `GameTooltip:Hide` at SexyMap/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - SexyMap: likely: `Minimap:Hide` at SexyMap/SexyMap.lua :466
  - SexyMap: watch: also hooks `ChatEdit_InsertLink` at SexyMap/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - SexyMap: watch: also hooks `ChatEdit_InsertLink` at SexyMap/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **SkillCapped** `SkillCapped`
  - SkillCapped: likely: `Minimap:Hide` at SkillCapped/retail/SkillCapped.lua:136
  - SkillCapped: watch: `GameTooltip:Hide` at SkillCapped/retail/SkillCapped.lua:821
- **SpartanUI** `SpartanUI`
  - SpartanUI: watch: `GameTooltip:Hide` at SpartanUI/libs/Ace3/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - SpartanUI: likely: `Minimap:SetScript` at SpartanUI/Modules/Minimap/Minimap.lua:539
  - SpartanUI: watch: `MinimapCluster:SetScale` at SpartanUI/Modules/Minimap/Minimap.lua:2760
  - SpartanUI: watch: also hooks `ChatEdit_InsertLink` at SpartanUI/libs/Ace3/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - SpartanUI: watch: also hooks `ChatEdit_InsertLink` at SpartanUI/libs/Ace3/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - SpartanUI: watch: also hooks `SendChatMessage` at SpartanUI/libs/Ace3/AceComm-3.0/ChatThrottleLib.lua:240
  - SpartanUI: watch: has a map pin API or provider (WorldMapFrame:AddDataProvider at SpartanUI/Modules/TeleportAssist/WorldMapIntegration.lua:1240): adapter candidate for our dots
- **TradeSkillMaster** `TradeSkillMaster`
  - TradeSkillMaster: likely: replaces `SendMail` (we hook or call it) at TradeSkillMaster/LibTSMWoW/Source/API/Inbox.lua:282
  - TradeSkillMaster: likely: replaces `HandleModifiedItemClick` (we hook or call it) at TradeSkillMaster/LibTSMWoW/Source/API/Item.lua:199
  - TradeSkillMaster: likely: replaces `ChatEdit_InsertLink` (we hook or call it) at TradeSkillMaster/LibTSMWoW/Source/API/Item.lua:203
  - TradeSkillMaster: watch: `GameTooltip:ClearAllPoints` at TradeSkillMaster/LibTSMUI/Source/Tooltip/Tooltip.lua:56
  - TradeSkillMaster: watch: also hooks `SendChatMessage` at TradeSkillMaster/EmbeddedLibs/ChatThrottleLib/ChatThrottleLib.lua:235
  - TradeSkillMaster: watch: also hooks `SendMail` at TradeSkillMaster/LibTSMWoW/Source/API/Inbox.lua:258
  - TradeSkillMaster: watch: chat filter on `CHAT_MSG_SYSTEM` at TradeSkillMaster/LibTSMWoW/Source/API/ChatFrame.lua:64
  - TradeSkillMaster: watch: chat filter on `CHAT_MSG_SYSTEM` at TradeSkillMaster/LibTSMWoW/Source/API/ChatFrame.lua:66
- **Twitch Emotes** `TwitchEmotes`
  - TwitchEmotes: likely: replaces `SendMail` (we hook or call it) at TwitchEmotes/TwitchEmotes.lua:154
  - TwitchEmotes: watch: `GameTooltip:Hide` at TwitchEmotes/TwitchEmotes.lua:963
- **Waypoint UI** `WaypointUI`
  - WaypointUI: watch: `GameTooltip:Hide` at WaypointUI/Code/MapPinFrame/MapPinFrame.lua:621
  - WaypointUI: likely: `Minimap:SetScript` at WaypointUI/Code/Map/MinimapPinPlacement.lua:121
  - WaypointUI: watch: also hooks `SetItemRef` at WaypointUI/Code/Map/AutoTrackChatLinkPin.lua:11
  - WaypointUI: watch: has a map pin API or provider (HereBeDragons-Pins at WaypointUI/libs/HereBeDragons/HereBeDragons-Pins-2.0.lua:3): adapter candidate for our dots

### watch (233)

- **Kaliel's Tracker** `!KalielsTracker`
  - !KalielsTracker: watch: `GameTooltip:Hide` at !KalielsTracker/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - !KalielsTracker: watch: also hooks `ChatEdit_InsertLink` at !KalielsTracker/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - !KalielsTracker: watch: also hooks `ChatEdit_InsertLink` at !KalielsTracker/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **Lib: Ace3** `Ace3`
  - Ace3: watch: `GameTooltip:Hide` at Ace3/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Ace3: watch: also hooks `ChatEdit_InsertLink` at Ace3/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Ace3: watch: also hooks `ChatEdit_InsertLink` at Ace3/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - Ace3: watch: also hooks `SendChatMessage` at Ace3/AceComm-3.0/ChatThrottleLib.lua:240
- **Advanced Interface Options** `AdvancedInterfaceOptions`
  - AdvancedInterfaceOptions: watch: `GameTooltip:Hide` at AdvancedInterfaceOptions/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - AdvancedInterfaceOptions: watch: also hooks `ChatEdit_InsertLink` at AdvancedInterfaceOptions/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - AdvancedInterfaceOptions: watch: also hooks `ChatEdit_InsertLink` at AdvancedInterfaceOptions/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **Adventure Guide Forever** `AdventureGuideForever`
  - AdventureGuideForever: watch: `GameTooltip:Hide` at AdventureGuideForever/Libs/ForeverCore/UI/TrackerSection.lua:206
  - AdventureGuideForever: watch: has a map pin API or provider (HereBeDragons-Pins at AdventureGuideForever/Integrations/RestedXP.lua:200): adapter candidate for our dots
- **AllTheThings** `AllTheThings`
  - AllTheThings: watch: `GameTooltip:Hide` at AllTheThings/src/base.lua:628
  - AllTheThings: watch: also hooks `SetItemRef` at AllTheThings/src/Commands.lua:38
- **Altoholic by Thaoky** `Altoholic` (+6 folders)
  - Altoholic_Grids: watch: `GameTooltip:Hide` at Altoholic_Grids/Grid_Equipment.lua:117
- **Alts Forever** `AltsForever`
  - AltsForever: watch: `GameTooltip:Hide` at AltsForever/Mail.lua:266
  - AltsForever: watch: also hooks `SendMail` at AltsForever/Mail.lua:321
- **Angleur** `Angleur`
  - Angleur: watch: `GameTooltip:Hide` at Angleur/tabs/standard_camelot.lua:132
- **Azeroth Pilot Reloaded** `APR`
  - APR: watch: `GameTooltip:Hide` at APR/APR-Core/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - APR: watch: also hooks `ChatEdit_InsertLink` at APR/APR-Core/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - APR: watch: also hooks `ChatEdit_InsertLink` at APR/APR-Core/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - APR: watch: also hooks `SendChatMessage` at APR/APR-Core/libs/AceComm-3.0/ChatThrottleLib.lua:240
  - APR: watch: has a map pin API or provider (HereBeDragons-Pins at APR/APR-Core/libs/HereBeDragons/HereBeDragons-Pins-2.0.lua:3): adapter candidate for our dots
- **Arcane Wizard: Library** `ArcaneWizardLibrary` (+1 folders)
  - ArcaneWizardLibrary: watch: `GameTooltip:ClearAllPoints` at ArcaneWizardLibrary/modules/addon/AddonLauncher.lua:105
- **Armory** `Armory` (+1 folders)
  - Armory: watch: `GameTooltip:Hide` at Armory/Core/ArmoryLDB.lua:78
  - Armory: watch: also hooks `SendChatMessage` at Armory/Libs/AceComm-3.0/ChatThrottleLib.lua:240
  - Armory: watch: also hooks `SendMail` at Armory/Core/ArmoryInventory.lua:922
  - Armory: watch: also hooks `ContainerFrameItemButton_OnModifiedClick` at Armory/Frames/ArmoryInventoryFrame.lua:135
  - ArmoryGuildBank: watch: also hooks `ContainerFrameItemButton_OnModifiedClick` at ArmoryGuildBank/Frames/ArmoryGuildBank.lua:724
  - ArmoryGuildBank: watch: also hooks `HandleModifiedItemClick` at ArmoryGuildBank/Frames/ArmoryGuildBank.lua:732
  - ArmoryGuildBank: watch: another guild addon that asks for the roster (ArmoryGuildBank/Core/AgbBase.lua:705)
- **Atlas** `Atlas` (+5 folders)
  - Atlas: watch: `GameTooltip:Hide` at Atlas/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Atlas: watch: also hooks `ChatEdit_InsertLink` at Atlas/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Atlas: watch: also hooks `ChatEdit_InsertLink` at Atlas/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - AtlasQuest: watch: `GameTooltip:Hide` at AtlasQuest/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - AtlasQuest: watch: also hooks `ChatEdit_InsertLink` at AtlasQuest/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - AtlasQuest: watch: also hooks `ChatEdit_InsertLink` at AtlasQuest/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **AtlasLoot Forever [Core]** `AtlasLootClassic` (+8 folders)
  - AtlasLootClassic: watch: also hooks `SendChatMessage` at AtlasLootClassic/Libs/AceComm-3.0/ChatThrottleLib.lua:212
  - AtlasLootClassic: watch: also hooks `SetItemRef` at AtlasLootClassic/Addons/Favourites.lua:532
  - AtlasLootClassic: watch: chat filter on `CHAT_MSG_CHANNEL` at AtlasLootClassic/Addons/Favourites.lua:583
  - AtlasLootClassic: watch: chat filter on `CHAT_MSG_GUILD` at AtlasLootClassic/Addons/Favourites.lua:585
  - AtlasLootClassic: watch: chat filter on `CHAT_MSG_OFFICER` at AtlasLootClassic/Addons/Favourites.lua:586
  - AtlasLootClassic_Options: watch: `GameTooltip:Hide` at AtlasLootClassic_Options/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - AtlasLootClassic_Options: watch: also hooks `ChatEdit_InsertLink` at AtlasLootClassic_Options/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:22
  - AtlasLootClassic_Options: watch: also hooks `ChatEdit_InsertLink` at AtlasLootClassic_Options/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:19
- **AtlasLoot Continued [Core]** `AtlasLootContinued` (+10 folders)
  - AtlasLootContinued: watch: also hooks `SendChatMessage` at AtlasLootContinued/Libs/AceComm-3.0/ChatThrottleLib.lua:212
  - AtlasLootContinued_Favourites: watch: also hooks `SetItemRef` at AtlasLootContinued_Favourites/Favourites.lua:553
  - AtlasLootContinued_Favourites: watch: chat filter on `CHAT_MSG_CHANNEL` at AtlasLootContinued_Favourites/Favourites.lua:604
  - AtlasLootContinued_Favourites: watch: chat filter on `CHAT_MSG_GUILD` at AtlasLootContinued_Favourites/Favourites.lua:606
  - AtlasLootContinued_Favourites: watch: chat filter on `CHAT_MSG_OFFICER` at AtlasLootContinued_Favourites/Favourites.lua:607
  - AtlasLootContinued_Options: watch: `GameTooltip:Hide` at AtlasLootContinued_Options/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
- **Auctionator** `Auctionator`
  - Auctionator: watch: `GameTooltip:Hide` at Auctionator/Source/Components/Mixins/Tooltip.lua:18
- **AuctionMaster** `AuctionMaster`
  - AuctionMaster: watch: `GameTooltip:Hide` at AuctionMaster/src/config/Options.lua:151
  - AuctionMaster: watch: also hooks `SetItemRef` at AuctionMaster/src/Changelog.lua:108
  - AuctionMaster: watch: also hooks `SendMail` at AuctionMaster/src/inventory/Mailbox.lua:162
  - AuctionMaster: watch: also hooks `HandleModifiedItemClick` at AuctionMaster/src/ui/BargainsPanel.lua:858
- **AutoBar[Game]** `AutoBar`
  - AutoBar: watch: `GameTooltip:Hide` at AutoBar/libs/LibKeyBound-1.0/LibKeyBound-1.0.lua:561
  - AutoBar: watch: also hooks `ChatEdit_InsertLink` at AutoBar/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - AutoBar: watch: also hooks `ChatEdit_InsertLink` at AutoBar/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **AutoLayer** `AutoLayer`
  - AutoLayer: watch: `GameTooltip:Hide` at AutoLayer/Lib/Ace3/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - AutoLayer: watch: also hooks `ChatEdit_InsertLink` at AutoLayer/Lib/Ace3/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:22
  - AutoLayer: watch: also hooks `ChatEdit_InsertLink` at AutoLayer/Lib/Ace3/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:19
  - AutoLayer: watch: also hooks `SendChatMessage` at AutoLayer/Lib/ChatThrottleLib.lua:240
  - AutoLayer: watch: chat filter on `CHAT_MSG_SYSTEM` at AutoLayer/AutoLayer.lua:593
- **AzerothGPS** `AzerothGPS` (+40 folders)
  - AzerothGPS: watch: `GameTooltip:Hide` at AzerothGPS/QuestWays.lua:330
  - AzerothGPS: watch: also hooks `SetItemRef` at AzerothGPS/Import.lua:1592
  - AzerothGPS: watch: has a map pin API or provider (HereBeDragons-Pins at AzerothGPS/OpenXP.lua:34): adapter candidate for our dots
- **BadBoy** `BadBoy` (+1 folders)
  - BadBoy_CCleaner: watch: chat filter on `CHAT_MSG_CHANNEL` at BadBoy_CCleaner/BadBoy_CCleaner.lua:34
- **BagBrother** `BagBrother` (+6 folders)
  - Bagnon: watch: `GameTooltip:Hide` at Bagnon/src/../../BagBrother/core/../libs/Sushi-3.2/classes/core/Tipped.lua:51
  - Bagnon_ItemInfo: watch: `GameTooltip:Hide` at Bagnon_ItemInfo/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Bagnon_ItemInfo: watch: also hooks `ChatEdit_InsertLink` at Bagnon_ItemInfo/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Bagnon_ItemInfo: watch: also hooks `ChatEdit_InsertLink` at Bagnon_ItemInfo/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - Bagnonium: watch: `GameTooltip:Hide` at Bagnonium/src/../../BagBrother/core/../libs/Sushi-3.2/classes/core/Tipped.lua:51
- **BagSync** `BagSync`
  - BagSync: watch: `GameTooltip:Hide` at BagSync/wireframe/wrapper.lua:343
- **Bartender4** `Bartender4`
  - Bartender4: watch: `GameTooltip:Hide` at Bartender4/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Bartender4: watch: `GuildMicroButton:SetParent` at Bartender4/MicroMenu.lua:246
  - Bartender4: watch: also hooks `ChatEdit_InsertLink` at Bartender4/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Bartender4: watch: also hooks `ChatEdit_InsertLink` at Bartender4/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **BasicMinimap** `BasicMinimap` (+1 folders)
  - BasicMinimap_Options: watch: `GameTooltip:Hide` at BasicMinimap_Options/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - BasicMinimap_Options: watch: also hooks `ChatEdit_InsertLink` at BasicMinimap_Options/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - BasicMinimap_Options: watch: also hooks `ChatEdit_InsertLink` at BasicMinimap_Options/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **BetterBags** `BetterBags` (+5 folders)
  - BetterBags: watch: `GameTooltip:Hide` at BetterBags/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - BetterBags: watch: also hooks `ChatEdit_InsertLink` at BetterBags/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - BetterBags: watch: also hooks `ChatEdit_InsertLink` at BetterBags/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - BetterBags: watch: also hooks `ShowUIPanel` at BetterBags/next/guildbank.lua:180
- **BetterBlizzFrames** `BetterBlizzFrames`
  - BetterBlizzFrames: watch: `Minimap:SetScale` at BetterBlizzFrames/shared/minimapTweaks.lua:346
  - BetterBlizzFrames: watch: `GameTooltip:Hide` at BetterBlizzFrames/shared/hideTooltip.lua:33
  - BetterBlizzFrames: watch: chat filter on `CHAT_MSG_SYSTEM` at BetterBlizzFrames/forever/modules/chatFrame.lua:178
  - BetterBlizzFrames: watch: chat filter on `CHAT_MSG_SYSTEM` at BetterBlizzFrames/forever/modules/chatFrame.lua:190
- **Better Forever Chat** `BetterForeverChat`
  - BetterForeverChat: watch: `GameTooltip:Hide` at BetterForeverChat/AlertOptions.lua:115
- **Better Vendor Price** `BetterVendorPrice`
  - BetterVendorPrice: watch: also hooks `HandleModifiedItemClick` at BetterVendorPrice/KeepList.lua:225
- **BigWigs** `BigWigs` (+28 folders)
  - BigWigs_Options: watch: `GameTooltip:Hide` at BigWigs_Options/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - BigWigs_Options: watch: also hooks `ChatEdit_InsertLink` at BigWigs_Options/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - BigWigs_Options: watch: also hooks `ChatEdit_InsertLink` at BigWigs_Options/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - BigWigs_Transcriptor: watch: `GameTooltip:Hide` at BigWigs_Transcriptor/Transcriptor.lua:301
- **BiS-Tooltip** `Bistooltip`
  - Bistooltip: watch: `GameTooltip:Hide` at Bistooltip/Bislist.lua:130
- **Blackthornes Butler** `Blackthornes_Butler`
  - Blackthornes_Butler: watch: `GameTooltip:Hide` at Blackthornes_Butler/Logic/SearchWords.lua:333
- **BlizzMove** `BlizzMove` (+1 folders)
  - BlizzMove: watch: `GameTooltip:Hide` at BlizzMove/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - BlizzMove: watch: also hooks `ChatEdit_InsertLink` at BlizzMove/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - BlizzMove: watch: also hooks `ChatEdit_InsertLink` at BlizzMove/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **BlizzThreatPlates-Forever** `BlizzThreatPlates-Forever`
  - BlizzThreatPlates-Forever: watch: `GameTooltip:Hide` at BlizzThreatPlates-Forever/Options.lua:974
- **BootyBayBroker Bag Check** `BootyBayBrokerCompanion`
  - BootyBayBrokerCompanion: watch: `GameTooltip:Hide` at BootyBayBrokerCompanion/BootyBayBrokerCompanion.lua:975
- **BtWQuests** `BtWQuests` (+1 folders)
  - BtWQuests: watch: `GameTooltip:Hide` at BtWQuests/BtWQuestsMinimapButton.lua:104
  - BtWQuests: watch: also hooks `ChatEdit_ParseText` at BtWQuests/BtWQuests.lua:1270
  - BtWQuests: watch: also hooks `SetItemRef` at BtWQuests/BtWQuests.lua:1282
  - BtWQuests: watch: has a map pin API or provider (:AddDataProvider( at BtWQuests/BtWQuests.lua:990): adapter candidate for our dots
- **BuffReminders** `BuffReminders`
  - BuffReminders: watch: `GameTooltip:Hide` at BuffReminders/UI/Components.lua:257
  - BuffReminders: watch: also hooks `ChatEdit_InsertLink` at BuffReminders/Options/Pages/Externals.lua:1242
- **BuffTimers** `BuffTimers`
  - BuffTimers: watch: `GameTooltip:Hide` at BuffTimers/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - BuffTimers: watch: also hooks `ChatEdit_InsertLink` at BuffTimers/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - BuffTimers: watch: also hooks `ChatEdit_InsertLink` at BuffTimers/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **BugSack** `BugSack`
  - BugSack: watch: `GameTooltip:Hide` at BugSack/sack.lua:368
  - BugSack: watch: also hooks `SendChatMessage` at BugSack/Libs/AceComm-3.0/ChatThrottleLib.lua:240
- **CandyBuckets** `CandyBuckets`
  - CandyBuckets: watch: `GameTooltip:Hide` at CandyBuckets/core.lua:875
  - CandyBuckets: watch: also hooks `SetItemRef` at CandyBuckets/core.lua:1423
  - CandyBuckets: watch: has a map pin API or provider (:AddDataProvider( at CandyBuckets/core.lua:997): adapter candidate for our dots
- **Can I Mog It?** `CanIMogIt`
  - CanIMogIt: watch: `GameTooltip:Hide` at CanIMogIt/options.lua:257
- **Capping** `Capping` (+1 folders)
  - Capping_Options: watch: `GameTooltip:Hide` at Capping_Options/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Capping_Options: watch: also hooks `ChatEdit_InsertLink` at Capping_Options/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Capping_Options: watch: also hooks `ChatEdit_InsertLink` at Capping_Options/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **ChatCopyPaste** `ChatCopyPaste`
  - ChatCopyPaste: watch: `GameTooltip:Hide` at ChatCopyPaste/Lib/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - ChatCopyPaste: watch: also hooks `ChatEdit_InsertLink` at ChatCopyPaste/Lib/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - ChatCopyPaste: watch: also hooks `ChatEdit_InsertLink` at ChatCopyPaste/Lib/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - ChatCopyPaste: watch: also hooks `SetItemRef` at ChatCopyPaste/ChatCopyPaste.lua:512
  - ChatCopyPaste: watch: chat filter on `CHAT_MSG_CHANNEL` at ChatCopyPaste/ChatCopyPaste.lua:486
  - ChatCopyPaste: watch: chat filter on `CHAT_MSG_WHISPER` at ChatCopyPaste/ChatCopyPaste.lua:489
  - ChatCopyPaste: watch: chat filter on `CHAT_MSG_GUILD` at ChatCopyPaste/ChatCopyPaste.lua:493
- **Chonky Character Sheet** `ChonkyCharacterSheet`
  - ChonkyCharacterSheet: watch: `GameTooltip:Hide` at ChonkyCharacterSheet/Retail/characterSheet.lua:923
- **CLM Core Loot Manager** `ClassicLootManager` (+3 folders)
  - ClassicLootManager: watch: `GameTooltip:Hide` at ClassicLootManager/Libs/Ace3/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - ClassicLootManager: watch: also hooks `ChatEdit_InsertLink` at ClassicLootManager/Libs/Ace3/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - ClassicLootManager: watch: also hooks `ChatEdit_InsertLink` at ClassicLootManager/Libs/Ace3/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - ClassicLootManager: watch: also hooks `SendChatMessage` at ClassicLootManager/Libs/Ace3/AceComm-3.0/ChatThrottleLib.lua:240
  - ClassicLootManager: watch: chat filter on `CHAT_MSG_SYSTEM` at ClassicLootManager/Modules/Ledger/CrossGuildSyncManager/CrossGuildSyncManager.lua:72
- **Clique** `Clique`
  - Clique: watch: `GameTooltip:Hide` at Clique/options/OptionsPanel.lua:219
- **Completao!!** `Completao`
  - Completao: watch: `GameTooltip:Hide` at Completao/Modules/UI/FocusWindow.lua:120
- **Console Port** `ConsolePort` (+8 folders)
  - ConsolePort: watch: `GameTooltip:Hide` at ConsolePort/Libs/External/LibActionButton-1.0/LibActionButton-1.0.lua:1255
  - ConsolePort_Bar: watch: `GameTooltip:Hide` at ConsolePort_Bar/Widget/Watch/Watch.lua:226
  - ConsolePort_Config: watch: `GameTooltip:Hide` at ConsolePort_Config/Widget/Settings/Settings.lua:101
  - ConsolePort_Cursor: watch: `GameTooltip:Hide` at ConsolePort_Cursor/Controller/Scripts.lua:82
  - ConsolePort_Menu: watch: `GameTooltip:Hide` at ConsolePort_Menu/View/Ring.lua:422
  - ConsolePort_Rings: watch: `GameTooltip:Hide` at ConsolePort_Rings/View/Ring/Button.lua:65
  - ConsolePort_World: watch: `GameTooltip:Hide` at ConsolePort_World/Controller/Pet.lua:196
- **Cooldown Manager Centered by Wildu** `CooldownManagerCentered`
  - CooldownManagerCentered: watch: `GameTooltip:Hide` at CooldownManagerCentered/libs/LibActionButton-1.0/LibActionButton-1.0.lua:1195
- **Coolinator** `Coolinator`
  - Coolinator: watch: `GameTooltip:Hide` at Coolinator/Display/Cooldown.lua:94
- **Crafter's Journal** `CraftersJournal`
  - CraftersJournal: watch: `GameTooltip:Hide` at CraftersJournal/Waypoints.lua:744
- **CrossGambling** `CrossGambling`
  - CrossGambling: watch: `GameTooltip:Hide` at CrossGambling/Core/ModeRegistry.lua:102
  - CrossGambling: watch: also hooks `SendChatMessage` at CrossGambling/Libs/ChatThrottleLib/ChatThrottleLib.lua:240
- **CursorTrail** `CursorTrail`
  - CursorTrail: watch: `GameTooltip:Hide` at CursorTrail/Libs/UDControls.lua:1365
- **DandersFrames** `DandersFrames` (+2 folders)
  - DandersFrames: watch: `GameTooltip:Hide` at DandersFrames/Libs/DandersUI/Widgets.lua:50
- **DandersMover** `DandersMover`
  - DandersMover: watch: `GameTooltip:Hide` at DandersMover/Libs/DandersUI/Widgets.lua:50
- **DandyMap** `DandyMap`
  - DandyMap: watch: `GameTooltip:Hide` at DandyMap/modules/shared/MoverControls.lua:160
  - DandyMap: watch: `WorldMapFrame:SetAlpha` at DandyMap/modules/map/NativeTerrain.lua:196
  - DandyMap: watch: has a map pin API or provider (AddWorldMapIconMap at DandyMap/modules/integrations/QuestieIntegration.lua:123): adapter candidate for our dots
- **DarkMode by D4KiR** `DarkMode`
  - DarkMode: watch: `GameTooltip:Hide` at DarkMode/libs/D4Lib/D4GuildMap.lua:686
  - DarkMode: watch: also hooks `SetItemRef` at DarkMode/libs/D4Lib/D4GuildInvite.lua:56
  - DarkMode: watch: also hooks `FCF_OpenTemporaryWindow` at DarkMode/libs/D4Lib/D4SlashCmds.lua:91
- **Glowey's Essentials** `DaylightEssentials`
  - DaylightEssentials: watch: `GameTooltip:Hide` at DaylightEssentials/Libs/GloweyLib/Host.lua:506
- **Glowey's Fishing** `DaylightFishing`
  - DaylightFishing: watch: `GameTooltip:Hide` at DaylightFishing/Libs/GloweyLib/Host.lua:506
- **Glowey's Recipes** `DaylightRecipes` (+2 folders)
  - DaylightRecipes: watch: `GameTooltip:Hide` at DaylightRecipes/Libs/GloweyLib/Host.lua:506
- **DaylightUI by Daylight** `DaylightUI` (+14 folders)
  - DaylightAddonSkins: watch: `GameTooltip:Hide` at DaylightAddonSkins/Packs/LayerSwap.lua:724
  - DaylightAddonSkins: watch: also hooks `ShowUIPanel` at DaylightAddonSkins/Core.lua:1515
  - DaylightUI: watch: `GameTooltip:Hide` at DaylightUI/Pad.lua:896
  - DaylightUI: watch: also hooks `HandleModifiedItemClick` at DaylightUI/Options/Widgets.lua:1692
  - DaylightUI: watch: also hooks `SendMail` at DaylightUI/Mail/Ledger.lua:458
  - DaylightUI_ActionBars: watch: `GameTooltip:SetAlpha` at DaylightUI_ActionBars/Skin.lua:1209
  - DaylightUI_AuctionHouse: watch: `GameTooltip:Hide` at DaylightUI_AuctionHouse/BuyPage.lua:1171
  - DaylightUI_Bags: watch: `GameTooltip:Hide` at DaylightUI_Bags/Items.lua:1396
  - … 7 more in the raw facts
- **<DBM Core> Main Core** `DBM-Core` (+29 folders)
  - DBM-GUI: watch: `GameTooltip:Hide` at DBM-GUI/modules/PanelPrototype.lua:682
  - DBM-Raids-Vanilla: watch: also hooks `SendChatMessage` at DBM-Raids-Vanilla/VanillaNaxx/SoD_Hardmode.lua :104
- **<DBM Core> Status Bar Timers** `DBM-StatusBarTimers` (+1 folders)
  - DBM-Core: watch: also hooks `SendChatMessage` at DBM-Core/Libs/ChatThrottleLib/ChatThrottleLib.lua:240
- **Decursive  -Ace3-** `Decursive`
  - Decursive: watch: `GameTooltip:Hide` at Decursive/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Decursive: watch: also hooks `ChatEdit_InsertLink` at Decursive/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Decursive: watch: also hooks `ChatEdit_InsertLink` at Decursive/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - Decursive: watch: also hooks `SendChatMessage` at Decursive/Libs/AceComm-3.0/ChatThrottleLib.lua:240
- **Details! Damage Meter** `Details` (+8 folders)
  - Details: watch: `GameTooltip:Hide` at Details/Libs/DF/scrollbox.lua:1024
  - Details: watch: also hooks `SendChatMessage` at Details/Libs/AceComm-3.0/ChatThrottleLib.lua:240
  - Details: watch: chat filter on `CHAT_MSG_CHANNEL` at Details/frames/window_spellcategory.lua:243
  - Details: watch: chat filter on `CHAT_MSG_SYSTEM` at Details/frames/window_spellcategory.lua:252
  - Details_EncounterDetails: watch: `GameTooltip:Hide` at Details_EncounterDetails/Details_EncounterDetails.lua:666
  - Details_Streamer: watch: `GameTooltip:Hide` at Details_Streamer/Details_Streamer.lua:169
  - Details_TWW: watch: `GameTooltip:Hide` at Details_TWW/lib/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Details_TWW: watch: also hooks `ChatEdit_InsertLink` at Details_TWW/lib/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - … 3 more in the raw facts
- **DockWatch** `DockWatch`
  - DockWatch: watch: `GameTooltip:Hide` at DockWatch/DockWatchFlights.lua:469
- **Dominos** `Dominos` (+4 folders)
  - Dominos: watch: `GameTooltip:Hide` at Dominos/libs/LibKeyBound-1.0/LibKeyBound-1.0.lua:561
  - Dominos_Config: watch: `GameTooltip:Hide` at Dominos_Config/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Dominos_Config: watch: also hooks `ChatEdit_InsertLink` at Dominos_Config/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Dominos_Config: watch: also hooks `ChatEdit_InsertLink` at Dominos_Config/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - Dominos_Progress: watch: `GameTooltip:Hide` at Dominos_Progress/progressBar/bar.lua:484
- **DugiGuidesViewer 1.099** `DugisGuideViewerZ`
  - DugisGuideViewerZ: watch: `GameTooltip:Hide` at DugisGuideViewerZ/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - DugisGuideViewerZ: watch: `WorldMapFrame:SetAlpha` at DugisGuideViewerZ/Modules.lua:210
  - DugisGuideViewerZ: watch: also hooks `ChatEdit_InsertLink` at DugisGuideViewerZ/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:22
  - DugisGuideViewerZ: watch: also hooks `ChatEdit_InsertLink` at DugisGuideViewerZ/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:19
  - DugisGuideViewerZ: watch: also hooks `ShowUIPanel` at DugisGuideViewerZ/DugisGuideViewer.lua:6105
  - DugisGuideViewerZ: watch: has a map pin API or provider (HereBeDragons-Pins at DugisGuideViewerZ/Libs/HereBeDragons-1.0/HereBeDragons-Pins-2.0.lua:3): adapter candidate for our dots
- **Dungeon Master** `DungeonMaster`
  - DungeonMaster: watch: `GameTooltip:Hide` at DungeonMaster/Threat.lua:98
- **Dungeon Maps Navigation** `DungeonNav`
  - DungeonNav: watch: `GameTooltip:Hide` at DungeonNav/DungeonNav.lua:246
  - DungeonNav: watch: `Minimap:SetAlpha` at DungeonNav/DungeonNav.lua:1931
  - DungeonNav: watch: `MinimapCluster:SetAlpha` at DungeonNav/DungeonNav.lua:1950
- **DynamicCam** `DynamicCam`
  - DynamicCam: watch: `GameTooltip:Hide` at DynamicCam/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - DynamicCam: watch: also hooks `ChatEdit_InsertLink` at DynamicCam/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - DynamicCam: watch: also hooks `ChatEdit_InsertLink` at DynamicCam/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **Easy Experience Bar** `EasyExperienceBar`
  - EasyExperienceBar: watch: `GameTooltip:Hide` at EasyExperienceBar/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - EasyExperienceBar: watch: also hooks `ChatEdit_InsertLink` at EasyExperienceBar/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - EasyExperienceBar: watch: also hooks `ChatEdit_InsertLink` at EasyExperienceBar/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **Easy Frames** `EasyFrames`
  - EasyFrames: watch: `GameTooltip:Hide` at EasyFrames/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - EasyFrames: watch: also hooks `ChatEdit_InsertLink` at EasyFrames/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - EasyFrames: watch: also hooks `ChatEdit_InsertLink` at EasyFrames/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **Elkano's BuffBars** `ElkBuffBars`
  - ElkBuffBars: watch: `GameTooltip:Hide` at ElkBuffBars/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - ElkBuffBars: watch: also hooks `ChatEdit_InsertLink` at ElkBuffBars/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - ElkBuffBars: watch: also hooks `ChatEdit_InsertLink` at ElkBuffBars/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **EllesmereUI** `EllesmereUI` (+22 folders)
  - EllesmereUI: watch: `GameTooltip:Hide` at EllesmereUI/EllesmereUI.lua:532
  - EllesmereUIActionBars: watch: `GameTooltip:Hide` at EllesmereUIActionBars/EUI_ActionBars_DataBars.lua:562
  - EllesmereUIAuraBuffReminders: watch: `GameTooltip:Hide` at EllesmereUIAuraBuffReminders/EUI_AuraBuffReminders_Icons.lua:956
  - EllesmereUIBags: watch: `GameTooltip:Hide` at EllesmereUIBags/EUI_Bags_Footer.lua:399
  - EllesmereUIBlizzardSkin: watch: `GameTooltip:Hide` at EllesmereUIBlizzardSkin/EllesmereUIBlizzardSkin_CharacterSheet.lua:1651
  - EllesmereUIChat: watch: `GameTooltip:Hide` at EllesmereUIChat/EllesmereUIChat.lua:944
  - EllesmereUIChat: watch: also hooks `SetItemRef` at EllesmereUIChat/EUI_Chat_Links.lua:423
  - EllesmereUIChat: watch: chat filter on `CHAT_MSG_SYSTEM` at EllesmereUIChat/EUI_Chat_Init.lua:141
  - … 14 more in the raw facts
- **ElvUI WindTools [AllowLoadGameType standard, camelot]** `ElvUI_WindTools` (+1 folders)
  - ElvUI_MerathilisUI: watch: `GameTooltip:Hide` at ElvUI_MerathilisUI/Core/Installer.lua:107
  - ElvUI_MerathilisUI: watch: also hooks `SetItemRef` at ElvUI_MerathilisUI/Modules/Chat/Invite.lua:191
- **Enhance QoL Core** `EnhanceQoL` (+17 folders)
  - EnhanceQoL: watch: `GameTooltip:Hide` at EnhanceQoL/General/functions.lua:2339
  - EnhanceQoL: watch: `MinimapCluster:SetScale` at EnhanceQoL/EnhanceQoL_Camelot.lua:5004
  - EnhanceQoL: watch: also hooks `SendChatMessage` at EnhanceQoL/libs/AceComm-3.0/ChatThrottleLib.lua:240
  - EnhanceQoLBags: watch: `GameTooltip:Hide` at EnhanceQoLBags/Toolbar.lua:419
  - EnhanceQoLChatSocial: watch: `GameTooltip:Hide` at EnhanceQoLChatSocial/ChatIM/ChannelHistory.lua:3588
  - EnhanceQoLChatSocial: watch: also hooks `FCF_OpenTemporaryWindow` at EnhanceQoLChatSocial/Init.lua:146
  - EnhanceQoLChatSocial: watch: chat filter on `CHAT_MSG_WHISPER` at EnhanceQoLChatSocial/ChatIM/Core.lua:173
  - EnhanceQoLChatSocial: watch: chat filter on `CHAT_MSG_SYSTEM` at EnhanceQoLChatSocial/Init.lua:99
  - … 9 more in the raw facts
- **ErrorFilter** `ErrorFilter`
  - ErrorFilter: watch: `GameTooltip:Hide` at ErrorFilter/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - ErrorFilter: watch: also hooks `ChatEdit_InsertLink` at ErrorFilter/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - ErrorFilter: watch: also hooks `ChatEdit_InsertLink` at ErrorFilter/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **EUI Raid Frames (Standalone)** `EUIStandaloneRaidFrames`
  - EUIStandaloneRaidFrames: watch: `GameTooltip:Hide` at EUIStandaloneRaidFrames/EUICoreStandaloneRaidFrames.lua:533
- **Extended Vendor Forever** `ExtendedVendorForever`
  - ExtendedVendorForever: watch: `GameTooltip:Hide` at ExtendedVendorForever/UI.lua:396
- **F1 Forever by Sarcasm** `F1Forever`
  - F1Forever: watch: `GameTooltip:Hide` at F1Forever/UI.lua:511
- **Factionizer 7.0.1** `Factionizer`
  - Factionizer: watch: `GameTooltip:Hide` at Factionizer/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Factionizer: watch: also hooks `ChatEdit_InsertLink` at Factionizer/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Factionizer: watch: also hooks `ChatEdit_InsertLink` at Factionizer/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - Factionizer: watch: also hooks `SendChatMessage` at Factionizer/libs/AceComm-3.0/ChatThrottleLib.lua:240
- **Five Second Rule** `FiveSecondRule`
  - FiveSecondRule: watch: `GameTooltip:Hide` at FiveSecondRule/Modules/OptionsPanel.lua:433
- **FlareUI** `FlareUI`
  - FlareUI: watch: `GameTooltip:Hide` at FlareUI/Core.lua:1628
  - FlareUI: watch: also hooks `FCF_OpenTemporaryWindow` at FlareUI/Modules/Chat.lua:1066
  - FlareUI: watch: has a map pin API or provider (HereBeDragons-Pins at FlareUI/Modules/Minimap.lua:2335): adapter candidate for our dots
- **FojjiCore** `FojjiCore` (+9 folders)
  - FojjiCore: watch: `GameTooltip:Hide` at FojjiCore/Movers.lua:352
  - FojjiCore: watch: also hooks `FCF_OpenTemporaryWindow` at FojjiCore/QoL.lua:1803
  - FojjiCore_Battlegrounds: watch: `GameTooltip:Hide` at FojjiCore_Battlegrounds/Init.lua:62
  - FojjiCore_BiS: watch: `GameTooltip:Hide` at FojjiCore_BiS/Stage.lua:372
  - FojjiCore_BiS: watch: also hooks `HandleModifiedItemClick` at FojjiCore_BiS/Gear.lua:938
  - FojjiCore_Codex: watch: `GameTooltip:Hide` at FojjiCore_Codex/Codex.lua:2654
  - FojjiCore_DungeonJournal: watch: `GameTooltip:Hide` at FojjiCore_DungeonJournal/Kit.lua:521
  - FojjiCore_Games: watch: `GameTooltip:Hide` at FojjiCore_Games/Base/Kit.lua:336
  - … 3 more in the raw facts
- **ForeverAuras** `ForeverAuras` (+4 folders)
  - ForeverAuras: watch: `GameTooltip:Hide` at ForeverAuras/ForeverAuras.lua:1472
  - ForeverAuras: watch: `ItemRefTooltip:Hide` at ForeverAuras/Transmission.lua:850
  - ForeverAuras: watch: also hooks `SendChatMessage` at ForeverAuras/Libs/AceComm-3.0/ChatThrottleLib.lua:240
  - ForeverAuras: watch: chat filter on `CHAT_MSG_SYSTEM` at ForeverAuras/Libs/Chomp/Internal.lua:464
  - ForeverAuras: watch: chat filter on `CHAT_MSG_CHANNEL` at ForeverAuras/Transmission.lua:253
  - ForeverAuras: watch: chat filter on `CHAT_MSG_GUILD` at ForeverAuras/Transmission.lua:255
  - ForeverAurasOptions: watch: `GameTooltip:Hide` at ForeverAurasOptions/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - ForeverAurasOptions: watch: also hooks `ChatEdit_InsertLink` at ForeverAurasOptions/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - … 2 more in the raw facts
- **ForeverCore** `ForeverCore`
  - ForeverCore: watch: `GameTooltip:Hide` at ForeverCore/UI/TrackerSection.lua:206
- **DungeonJournal** `ForeverDungeonJournal`
  - ForeverDungeonJournal: watch: `GameTooltip:Hide` at ForeverDungeonJournal/Systems/MapMarkers.lua:89
- **Forever Fishing** `ForeverFishing`
  - ForeverFishing: watch: `GameTooltip:Hide` at ForeverFishing/Minimap.lua:103
  - ForeverFishing: watch: has a map pin API or provider (WorldMapFrame:AddDataProvider at ForeverFishing/GuideMap.lua:143): adapter candidate for our dots
- **Forever Leveling BiS** `ForeverLevelingBiS`
  - ForeverLevelingBiS: watch: `GameTooltip:Hide` at ForeverLevelingBiS/Widgets.lua:278
- **ForeverMail** `ForeverMail`
  - ForeverMail: watch: `GameTooltip:Hide` at ForeverMail/Libs/LibDBIcon-1.0/LibDBIcon-1.0.lua:73
  - ForeverMail: watch: also hooks `ContainerFrameItemButton_OnModifiedClick` at ForeverMail/Core.lua:1559
- **ForeverMove** `ForeverMove`
  - ForeverMove: watch: `GameTooltip:Hide` at ForeverMove/KitOverview.lua:191
  - ForeverMove: watch: also hooks `ShowUIPanel` at ForeverMove/ForeverMove.lua:352
  - ForeverMove: watch: also hooks `HideUIPanel` at ForeverMove/ForeverMove.lua:359
- **ForeverUI** `ForeverUI`
  - ForeverUI: watch: `GameTooltip:Hide` at ForeverUI/Core/Movers.lua:516
  - ForeverUI: watch: `Minimap:SetSize` at ForeverUI/Modules/Minimap/Minimap.lua:325
  - ForeverUI: watch: also hooks `SetItemRef` at ForeverUI/Modules/Chat/Chat.lua:267
  - ForeverUI: watch: also hooks `FCF_OpenTemporaryWindow` at ForeverUI/Modules/Chat/Chat.lua:958
- **Forever Unit Frames** `ForeverUnitFrames`
  - ForeverUnitFrames: watch: `GameTooltip:Hide` at ForeverUnitFrames/Units/Units.lua:57
- **FrameSort** `FrameSort`
  - FrameSort: watch: `GameTooltip:Hide` at FrameSort/Configuration/Options.lua:73
- **Gargul v8.1.4** `Gargul` (+1 folders)
  - Gargul: watch: `GameTooltip:Hide` at Gargul/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Gargul: watch: also hooks `ChatEdit_InsertLink` at Gargul/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Gargul: watch: also hooks `ChatEdit_InsertLink` at Gargul/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - Gargul: watch: also hooks `SendChatMessage` at Gargul/Libs/AceComm-3.0/ChatThrottleLib.lua:240
  - Gargul: watch: chat filter on `CHAT_MSG_SYSTEM` at Gargul/bootstrap.lua:84
- **Gathering** `Gathering`
  - Gathering: watch: `GameTooltip:Hide` at Gathering/Elements/Interface.lua:237
  - Gathering: watch: also hooks `SendChatMessage` at Gathering/Libraries/ChatThrottleLib.lua:212
- **GatherLite** `GatherLite`
  - GatherLite: watch: `GameTooltip:Hide` at GatherLite/scripts/libraries/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - GatherLite: watch: also hooks `ChatEdit_InsertLink` at GatherLite/scripts/libraries/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - GatherLite: watch: also hooks `ChatEdit_InsertLink` at GatherLite/scripts/libraries/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - GatherLite: watch: also hooks `SendChatMessage` at GatherLite/scripts/libraries/AceComm-3.0/ChatThrottleLib.lua:240
  - GatherLite: watch: has a map pin API or provider (HereBeDragons-Pins at GatherLite/scripts/libraries/HereBeDragons/HereBeDragons-Pins-2.0.lua:3): adapter candidate for our dots
- **GatherMate2** `GatherMate2` (+4 folders)
  - GatherMate2: watch: `GameTooltip:Hide` at GatherMate2/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - GatherMate2: watch: also hooks `ChatEdit_InsertLink` at GatherMate2/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - GatherMate2: watch: also hooks `ChatEdit_InsertLink` at GatherMate2/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - GatherMate2: watch: has a map pin API or provider (WorldMapFrame:AddDataProvider at GatherMate2/Display.lua:253): adapter candidate for our dots
- **GatherPath Forever** `GatherPathForever`
  - GatherPathForever: watch: `GameTooltip:Hide` at GatherPathForever/Theme.lua:116
  - GatherPathForever: watch: has a map pin API or provider (WorldMapFrame:AddDataProvider at GatherPathForever/Core.lua:1432): adapter candidate for our dots
- **GearQuest Forever** `GearQuestForever` (+11 folders)
  - GearQuestForever: watch: `GameTooltip:Hide` at GearQuestForever/Pins.lua:185
- **Grail** `Grail` (+5 folders)
  - Wholly: watch: has a map pin API or provider (WorldMapFrame:AddDataProvider at Wholly/Wholly.lua:791): adapter candidate for our dots
- **Grid2** `Grid2` (+2 folders)
  - Grid2: watch: `GameTooltip:Hide` at Grid2/modules/IndicatorTooltip.lua:60
  - Grid2Options: watch: `GameTooltip:Hide` at Grid2Options/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Grid2Options: watch: also hooks `ChatEdit_InsertLink` at Grid2Options/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Grid2Options: watch: also hooks `ChatEdit_InsertLink` at Grid2Options/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - Grid2Options: watch: also hooks `SendChatMessage` at Grid2Options/Libs/AceComm-3.0/ChatThrottleLib.lua:240
- **GSE** `GSE` (+3 folders)
  - GSE: watch: also hooks `SendChatMessage` at GSE/Lib/AceComm-3.0/ChatThrottleLib.lua:240
  - GSE: watch: also hooks `SetItemRef` at GSE/API/Serialisation.lua:478
  - GSE: watch: chat filter on `CHAT_MSG_CHANNEL` at GSE/API/Serialisation.lua:461
  - GSE: watch: chat filter on `CHAT_MSG_GUILD` at GSE/API/Serialisation.lua:463
  - GSE: watch: chat filter on `CHAT_MSG_OFFICER` at GSE/API/Serialisation.lua:464
  - GSE_GUI: watch: `GameTooltip:Hide` at GSE_GUI/DebugWindow.lua:1215
  - GSE_Utils: watch: `GameTooltip:Hide` at GSE_Utils/Tracker.lua:1383
- **GSE Utility Functions** `GSE_Utils` (+1 folders)
  - GSE_Actionbar: watch: `GameTooltip:Hide` at GSE_Actionbar/ActionBar.lua:221
  - GSE_Options: watch: `GameTooltip:Hide` at GSE_Options/Options.lua:411
- **GTFO** `GTFO`
  - GTFO: watch: `GameTooltip:Hide` at GTFO/Retail/GTFO_Retail.lua:960
- **Guild Roster Manager** `Guild_Roster_Manager`
  - Guild_Roster_Manager: watch: `GuildMicroButton:SetScript` at Guild_Roster_Manager/Core/GRM_Core.lua:3635
  - Guild_Roster_Manager: watch: `GameTooltip:Hide` at Guild_Roster_Manager/Core/GRM_Core.lua:10647
  - Guild_Roster_Manager: watch: also hooks `FCF_OpenTemporaryWindow` at Guild_Roster_Manager/Utils/GRM_SysMsgHandler.lua:108
  - Guild_Roster_Manager: watch: chat filter on `CHAT_MSG_SYSTEM` at Guild_Roster_Manager/Core/GRM_Core.lua:2509
  - Guild_Roster_Manager: watch: chat filter on `CHAT_MSG_SYSTEM` at Guild_Roster_Manager/Core/GRM_Core.lua:2581
  - Guild_Roster_Manager: watch: chat filter on `CHAT_MSG_SYSTEM` at Guild_Roster_Manager/Utils/GRM_SysMsgHandler.lua:322
  - Guild_Roster_Manager: watch: another guild addon that asks for the roster (Guild_Roster_Manager/Compatibility/GRM_Compatibility.lua:63)
- **GuildOS Guild Manager** `GuildOS`
  - GuildOS: watch: `GameTooltip:Hide` at GuildOS/Core/Core.lua:998
  - GuildOS: watch: also hooks `SendChatMessage` at GuildOS/Libs/ChatThrottleLib.lua:240
  - GuildOS: watch: also hooks `ToggleGuildFrame` at GuildOS/Core/Core.lua:901
  - GuildOS: watch: also hooks `SetItemRef` at GuildOS/Core/Compat.lua:950
  - GuildOS: watch: chat filter on `CHAT_MSG_WHISPER` at GuildOS/Modules/AllianceChat.lua:420
  - GuildOS: watch: chat filter on `CHAT_MSG_GUILD` at GuildOS/Modules/ChatTweaks.lua:202
  - GuildOS: watch: chat filter on `CHAT_MSG_OFFICER` at GuildOS/Modules/ChatTweaks.lua:205
  - GuildOS: watch: another guild addon that asks for the roster (GuildOS/Core/Core.lua:673)
- **GW2 UI Midnight [AllowLoadGameType standard]** `GW2_UI`
  - GW2_UI: watch: `GameTooltip:Hide` at GW2_UI/Core/../Settings/welcome.lua:601
  - GW2_UI: watch: `Minimap:SetSize` at GW2_UI/Core/../Games/Shared/Immersive/minimap.lua:62
  - GW2_UI: watch: `MinimapCluster:ClearAllPoints` at GW2_UI/Core/../Games/Shared/Immersive/minimap.lua:617
  - GW2_UI: watch: also hooks `FCF_OpenTemporaryWindow` at GW2_UI/Core/../Games/Shared/Chat/Modules/nameInChat.lua:66
  - GW2_UI: watch: also hooks `SetItemRef` at GW2_UI/Core/../Games/Shared/Tooltip/Modules/ids.lua:140
- **Hardcore 0.11.61c** `Hardcore`
  - Hardcore: watch: `GameTooltip:Hide` at Hardcore/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Hardcore: watch: also hooks `ChatEdit_InsertLink` at Hardcore/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Hardcore: watch: also hooks `ChatEdit_InsertLink` at Hardcore/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - Hardcore: watch: also hooks `SendChatMessage` at Hardcore/Libs/ChatThrottleLib.lua:212
  - Hardcore: watch: chat filter on `CHAT_MSG_SYSTEM` at Hardcore/Hardcore.lua:1014
  - Hardcore: watch: chat filter on `CHAT_MSG_GUILD` at Hardcore/Hardcore.lua:3727
  - Hardcore: watch: chat filter on `CHAT_MSG_CHANNEL` at Hardcore/Hardcore.lua:3757
- **HealBot** `HealBot` (+2 folders)
  - HealBot: watch: also hooks `SetItemRef` at HealBot/HealBot_Share.lua:205
- **HealerProtection by D4KiR** `HealerProtection`
  - HealerProtection: watch: `GameTooltip:Hide` at HealerProtection/libs/D4Lib/D4InstancePins.lua:265
  - HealerProtection: watch: also hooks `SetItemRef` at HealerProtection/libs/D4Lib/D4GuildInvite.lua:56
  - HealerProtection: watch: also hooks `FCF_OpenTemporaryWindow` at HealerProtection/libs/D4Lib/D4SlashCmds.lua:91
  - HealerProtection: watch: chat filter on `CHAT_MSG_CHANNEL` at HealerProtection/libs/D4Lib/D4Lib.lua:524
- **HealForever** `HealForever`
  - HealForever: watch: `GameTooltip:Hide` at HealForever/Modules/Frames/Frames.lua:1273
- **Healium** `Healium`
  - Healium: watch: `GameTooltip:Hide` at Healium/retail/HealiumHealButton.lua:69
- **HealKit: Healing Frames** `HealKit`
  - HealKit: watch: `GameTooltip:Hide` at HealKit/FrameAuras.lua:132
- **HealthBarColor** `HealthBarColor`
  - HealthBarColor: watch: `GameTooltip:Hide` at HealthBarColor/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - HealthBarColor: watch: also hooks `ChatEdit_InsertLink` at HealthBarColor/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - HealthBarColor: watch: also hooks `ChatEdit_InsertLink` at HealthBarColor/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **HidingBar** `HidingBar` (+1 folders)
  - HidingBar_Options: watch: `GameTooltip:Hide` at HidingBar_Options/libs/LibSFDropDown/LibSFDropDown.lua:527
- **High Fidelity World Map** `HighFidelityWorldMap` (+1 folders)
  - HighFidelityWorldMap: watch: `GameTooltip:Hide` at HighFidelityWorldMap/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - HighFidelityWorldMap: watch: also hooks `ChatEdit_InsertLink` at HighFidelityWorldMap/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - HighFidelityWorldMap: watch: also hooks `ChatEdit_InsertLink` at HighFidelityWorldMap/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - HighFidelityWorldMap: watch: also hooks `ToggleWorldMap` at HighFidelityWorldMap/MapMemory.lua:165
- **Hunter's Field Guide** `HuntersFieldGuide`
  - HuntersFieldGuide: watch: `GameTooltip:Hide` at HuntersFieldGuide/Map.lua:344
  - HuntersFieldGuide: watch: has a map pin API or provider (WorldMapFrame:AddDataProvider at HuntersFieldGuide/Map.lua:933): adapter candidate for our dots
- **Hyperspawn** `Hyperspawn`
  - Hyperspawn: watch: `GameTooltip:Hide` at Hyperspawn/Core/Util.lua:81
- **IceHUD -Ace3-** `IceHUD` (+1 folders)
  - IceHUD: watch: `GameTooltip:Hide` at IceHUD/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - IceHUD: watch: also hooks `ChatEdit_InsertLink` at IceHUD/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - IceHUD: watch: also hooks `ChatEdit_InsertLink` at IceHUD/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **Immersion** `Immersion` (+1 folders)
  - Immersion_ExtraFade: watch: `GameTooltip:Hide` at Immersion_ExtraFade/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Immersion_ExtraFade: watch: also hooks `ChatEdit_InsertLink` at Immersion_ExtraFade/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Immersion_ExtraFade: watch: also hooks `ChatEdit_InsertLink` at Immersion_ExtraFade/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **Improved Forever** `ImprovedForever`
  - ImprovedForever: watch: `GameTooltip:Hide` at ImprovedForever/Window.lua:171
  - ImprovedForever: watch: also hooks `HandleModifiedItemClick` at ImprovedForever/Input.lua:185
- **ItemEra - Filter Expansion Items** `ItemEra`
  - ItemEra: watch: `GameTooltip:Hide` at ItemEra/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - ItemEra: watch: also hooks `ChatEdit_InsertLink` at ItemEra/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - ItemEra: watch: also hooks `ChatEdit_InsertLink` at ItemEra/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **ItemRack Universal** `ItemRack` (+1 folders)
  - ItemRack: watch: `GameTooltip:Hide` at ItemRack/ItemRack.lua:7597
  - ItemRackOptions: watch: `GameTooltip:Hide` at ItemRackOptions/ItemRackOptions.lua:3414
- **Keep or Toss: Forever** `KeepOrToss`
  - KeepOrToss: watch: `GameTooltip:Hide` at KeepOrToss/Window.lua:1090
  - KeepOrToss: watch: also hooks `ChatEdit_InsertLink` at KeepOrToss/Window.lua:273
- **LayerSwap** `LayerSwap`
  - LayerSwap: watch: `GameTooltip:Hide` at LayerSwap/LayerSwap.lua:6113
- **Leatrix Maps** `Leatrix_Maps`
  - Leatrix_Maps: watch: `WorldMapFrame:SetScale` at Leatrix_Maps/Leatrix_Maps.lua:6543
- **LFG Bulletin Board** `LFGBulletinBoard`
  - LFGBulletinBoard: watch: `GameTooltip:Hide` at LFGBulletinBoard/LibGPIMinimapButton.lua:53
  - LFGBulletinBoard: watch: also hooks `SetItemRef` at LFGBulletinBoard/GroupBulletinBoard.lua:211
- **LFG Forever** `LFGForever`
  - LFGForever: watch: `GameTooltip:Hide` at LFGForever/core/main.lua:718
- **Lib: AceGUIWidgets** `LibAceGUIWidgets` (+2 folders)
  - GuildRoster: watch: another guild addon that asks for the roster (GuildRoster/LibGuildRoster-1.0.lua:530)
  - LibAceGUIWidgets: watch: `GameTooltip:Hide` at LibAceGUIWidgets/LibAceGUIWidgets-1.0.lua:345
  - VersionCheck-1.0: watch: also hooks `ChatEdit_ParseText` at VersionCheck-1.0/VersionCheck-1.0.lua:846
- **LiteMount** `LiteMount`
  - LiteMount: watch: `GameTooltip:Hide` at LiteMount/UI/MountFlagBitTemplate.lua:48
- **Lorekeeper** `Lorekeeper` (+3 folders)
  - Lorekeeper: watch: `GameTooltip:Hide` at Lorekeeper/Lorekeeper.lua:679
  - Lorekeeper: watch: has a map pin API or provider (HereBeDragons-Pins at Lorekeeper/Libs/HereBeDragons/HereBeDragons-Pins-2.0.lua:3): adapter candidate for our dots
  - Lorekeeper_Items: watch: `GameTooltip:Hide` at Lorekeeper_Items/Lorekeeper_Items.lua:554
  - Lorekeeper_Mail: watch: `GameTooltip:Hide` at Lorekeeper_Mail/Lorekeeper_Mail.lua:306
- **LuckyoneUI Mists [AllowLoadGameType mists]** `LuckyoneUI`
  - LuckyoneUI: watch: `GameTooltip:Hide` at LuckyoneUI/Modules/Misc/MailboxFavorites.lua:110
- **Lueur** `Lueur`
  - Lueur: watch: `GameTooltip:Hide` at Lueur/Skin.lua:144
- **Macro Toolkit** `MacroToolkit` (+1 folders)
  - MacroToolkit: watch: `GameTooltip:Hide` at MacroToolkit/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - MacroToolkit: watch: also hooks `ChatEdit_InsertLink` at MacroToolkit/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - MacroToolkit: watch: also hooks `ChatEdit_InsertLink` at MacroToolkit/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - MacroToolkit: watch: also hooks `SendChatMessage` at MacroToolkit/libs/AceComm-3.0/ChatThrottleLib.lua:240
- **MapUtils by D4KiR** `MapUtils`
  - MapUtils: watch: `GameTooltip:Hide` at MapUtils/libs/D4Lib/D4GuildMap.lua:686
  - MapUtils: watch: also hooks `SetItemRef` at MapUtils/libs/D4Lib/D4GuildInvite.lua:56
  - MapUtils: watch: also hooks `FCF_OpenTemporaryWindow` at MapUtils/libs/D4Lib/D4SlashCmds.lua:91
- **Masque** `Masque` (+3 folders)
  - Masque: watch: `GameTooltip:Hide` at Masque/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Masque: watch: also hooks `ChatEdit_InsertLink` at Masque/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Masque: watch: also hooks `ChatEdit_InsertLink` at Masque/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **Mastercraft** `Mastercraft`
  - Mastercraft: watch: `GameTooltip:Hide` at Mastercraft/Widgets.lua:814
  - Mastercraft: watch: also hooks `SendMail` at Mastercraft/Inventory.lua:195
  - Mastercraft: watch: also hooks `ChatEdit_InsertLink` at Mastercraft/Recipes.lua:287
  - Mastercraft: watch: also hooks `SetItemRef` at Mastercraft/Tooltip.lua:495
  - Mastercraft: watch: chat filter on `CHAT_MSG_SYSTEM` at Mastercraft/WhisperGuard.lua:98
  - Mastercraft: watch: chat filter on `CHAT_MSG_SYSTEM` at Mastercraft/WhisperGuard.lua:100
  - Mastercraft: watch: chat filter on `CHAT_MSG_SYSTEM` at Mastercraft/Network.lua:1308
  - Mastercraft: watch: has a map pin API or provider (WorldMapFrame:AddDataProvider at Mastercraft/Nodes.lua:1249): adapter candidate for our dots
- **MaxDps** `MaxDps` (+9 folders)
  - MaxDps: watch: `GameTooltip:Hide` at MaxDps/Libs/StdUi/widgets/Spell.lua:27
- **MinimapButtonBag-Reborn** `MBB`
  - MBB: watch: `GameTooltip:Hide` at MBB/MBB.lua:991
- **MCL - Mount Collection Log** `MCL`
  - MCL: watch: `GameTooltip:Hide` at MCL/libs/LibDBIcon-1.0/LibDBIcon-1.0.lua:99
- **MerfinPlus** `MerfinPlus`
  - MerfinPlus: watch: `GameTooltip:Hide` at MerfinPlus/Libs/Ace3/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - MerfinPlus: watch: also hooks `ChatEdit_InsertLink` at MerfinPlus/Libs/Ace3/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - MerfinPlus: watch: also hooks `ChatEdit_InsertLink` at MerfinPlus/Libs/Ace3/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - MerfinPlus: watch: also hooks `SendChatMessage` at MerfinPlus/Libs/LibVersionCheck-1.0/Dependencies/ChatThrottleLib.lua:235
- **Routine** `MidnightRoutine`
  - MidnightRoutine: watch: `GameTooltip:Hide` at MidnightRoutine/UI/Components/Tooltip.lua:87
  - MidnightRoutine: watch: has a map pin API or provider (WorldMapFrame:AddDataProvider at MidnightRoutine/UI/Components/MapWaypoint.lua:63): adapter candidate for our dots
- **MiniAuras** `MiniAuras`
  - MiniAuras: watch: `GameTooltip:Hide` at MiniAuras/Libs/MiniFramework/GUI/ColorSwatch.lua:160
- **MiniMapster** `MiniMapster`
  - MiniMapster: watch: `GameTooltip:Hide` at MiniMapster/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - MiniMapster: watch: `Minimap:SetScale` at MiniMapster/MiniMapster.lua :353
  - MiniMapster: watch: also hooks `ChatEdit_InsertLink` at MiniMapster/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - MiniMapster: watch: also hooks `ChatEdit_InsertLink` at MiniMapster/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **Missing Class Buff** `MissingClassBuff`
  - MissingClassBuff: watch: `GameTooltip:Hide` at MissingClassBuff/Libs/Ace3/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - MissingClassBuff: watch: also hooks `ChatEdit_InsertLink` at MissingClassBuff/Libs/Ace3/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - MissingClassBuff: watch: also hooks `ChatEdit_InsertLink` at MissingClassBuff/Libs/Ace3/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **MobInfo2 Retail Forever** `MobInfo2`
  - MobInfo2: watch: `GameTooltip:SetScript` at MobInfo2/MI2_Events.lua:172
- **MoveAny by D4KiR** `MoveAny`
  - MoveAny: watch: `GameTooltip:Hide` at MoveAny/libs/D4Lib/D4GuildMap.lua:686
  - MoveAny: watch: `Minimap:SetAlpha` at MoveAny/ele/minimap.lua:917
  - MoveAny: watch: also hooks `SetItemRef` at MoveAny/libs/D4Lib/D4GuildInvite.lua:56
  - MoveAny: watch: also hooks `FCF_OpenTemporaryWindow` at MoveAny/libs/D4Lib/D4SlashCmds.lua:91
  - MoveAny: watch: also hooks `SetItemRef` at MoveAny/settings.lua:1623
- **Method Raid Tools** `MRT`
  - MRT: watch: `GameTooltip:Hide` at MRT/ExLib.lua:613
- **MyRolePlay** `MyRolePlay`
  - MyRolePlay: watch: `GameTooltip:Hide` at MyRolePlay/UI_Editor.lua:615
  - MyRolePlay: watch: also hooks `SendChatMessage` at MyRolePlay/Libs/ChatThrottleLib/ChatThrottleLib.lua:235
  - MyRolePlay: watch: also hooks `SetItemRef` at MyRolePlay/Init.lua:75
  - MyRolePlay: watch: chat filter on `CHAT_MSG_SYSTEM` at MyRolePlay/Libs/Chomp/Internal.lua:482
- **Myslot** `Myslot`
  - Myslot: watch: `GameTooltip:Hide` at Myslot/gui.lua:1141
  - Myslot: watch: also hooks `SetItemRef` at Myslot/share.lua:735
- **Naowh Forever** `NaowhForever` (+14 folders)
  - NaowhForever: watch: `GameTooltip:Hide` at NaowhForever/Core/Integrations/RestedXP/Window.lua:618
  - NaowhForever: watch: has a map pin API or provider (WorldMapFrame:AddDataProvider at NaowhForever/Core/Waypoint.lua:126): adapter candidate for our dots
  - NaowhForever_BiS: watch: `GameTooltip:Hide` at NaowhForever_BiS/StatWeights/UI/Window.lua:247
  - NaowhForever_BiS: watch: also hooks `HandleModifiedItemClick` at NaowhForever_BiS/BiS/Marks.lua:30
  - NaowhForever_BiS: watch: also hooks `ShowUIPanel` at NaowhForever_BiS/CharacterPanel/Move.lua:75
  - NaowhForever_BiS: watch: also hooks `HideUIPanel` at NaowhForever_BiS/CharacterPanel/Move.lua:76
  - NaowhForever_Combat: watch: `GameTooltip:Hide` at NaowhForever_Combat/ConsumableBar/UI/Ask.lua:30
  - NaowhForever_Discovery: watch: `GameTooltip:Hide` at NaowhForever_Discovery/View/View.lua:23
  - … 12 more in the raw facts
- **Narcissus** `Narcissus` (+6 folders)
  - Narcissus: watch: `GameTooltip:Hide` at Narcissus/NarciDB/NarciAPI.lua:3040
- **NDui** `NDui` (+1 folders)
  - NDui: watch: `GameTooltip:Hide` at NDui/Core/Functions.lua:567
  - NDui: watch: `ChatFrame1:ClearAllPoints` at NDui/Modules/Chat/Core.lua:49
  - NDui: watch: `WorldMapFrame:ClearAllPoints` at NDui/Modules/Maps/WorldMap.lua:280
  - NDui: watch: `Minimap:SetSize` at NDui/Modules/Maps/Minimap.lua:496
  - NDui: watch: also hooks `FCF_OpenTemporaryWindow` at NDui/Modules/Chat/Core.lua:416
  - NDui: watch: also hooks `SetItemRef` at NDui/Modules/Chat/Hyperlink.lua:103
  - NDui: watch: also hooks `SetItemRef` at NDui/Modules/Tooltip/TooltipID.lua:151
  - NDui: watch: chat filter on `CHAT_MSG_SYSTEM` at NDui/Modules/Chat/Filter.lua:297
  - … 5 more in the raw facts
- **NeedRoll** `NeedRoll`
  - NeedRoll: watch: `GameTooltip:Hide` at NeedRoll/Core/Init.lua:1477
  - NeedRoll: watch: chat filter on `CHAT_MSG_SYSTEM` at NeedRoll/Core/Drops.lua:1028
- **NodeSight** `NodeSight`
  - NodeSight: watch: `GameTooltip:Hide` at NodeSight/Collect.lua:1197
- **NodeSight Sparkles** `NodeSightSparkles`
  - NodeSightSparkles: watch: `GameTooltip:Hide` at NodeSightSparkles/SparkleWindow.lua:370
- **Northern Sky Raid Tools** `NorthernSkyRaidTools` (+1 folders)
  - NorthernSkyRaidTools: watch: `GameTooltip:Hide` at NorthernSkyRaidTools/ReadyCheckConsumables.lua:712
  - NorthernSkyRaidTools_UI: watch: `GameTooltip:Hide` at NorthernSkyRaidTools_UI/UI/Components.lua:135
- **Nova Instance Tracker** `NovaInstanceTracker`
  - NovaInstanceTracker: watch: `GameTooltip:Hide` at NovaInstanceTracker/Lib/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - NovaInstanceTracker: watch: also hooks `ChatEdit_InsertLink` at NovaInstanceTracker/Lib/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - NovaInstanceTracker: watch: also hooks `ChatEdit_InsertLink` at NovaInstanceTracker/Lib/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - NovaInstanceTracker: watch: also hooks `SendChatMessage` at NovaInstanceTracker/Lib/AceComm-3.0/ChatThrottleLib.lua:240
  - NovaInstanceTracker: watch: has a map pin API or provider (HereBeDragons-Pins at NovaInstanceTracker/Lib/HereBeDragons/HereBeDragons-Pins-2.0.lua:3): adapter candidate for our dots
- **NugComboBar** `NugComboBar` (+1 folders)
  - NugComboBarGUI: watch: `GameTooltip:Hide` at NugComboBarGUI/../NugComboBar/Options/../Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - NugComboBarGUI: watch: also hooks `ChatEdit_InsertLink` at NugComboBarGUI/../NugComboBar/Options/../Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - NugComboBarGUI: watch: also hooks `ChatEdit_InsertLink` at NugComboBarGUI/../NugComboBar/Options/../Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **NugEnergy** `NugEnergy`
  - NugEnergy: watch: `GameTooltip:Hide` at NugEnergy/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - NugEnergy: watch: also hooks `ChatEdit_InsertLink` at NugEnergy/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - NugEnergy: watch: also hooks `ChatEdit_InsertLink` at NugEnergy/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **NugRunning** `NugRunning` (+1 folders)
  - NugRunningOptions: watch: `GameTooltip:Hide` at NugRunningOptions/../NugRunning/Options/../Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - NugRunningOptions: watch: also hooks `ChatEdit_InsertLink` at NugRunningOptions/../NugRunning/Options/../Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - NugRunningOptions: watch: also hooks `ChatEdit_InsertLink` at NugRunningOptions/../NugRunning/Options/../Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **OneForAll** `OneForAll`
  - OneForAll: watch: `GameTooltip:Hide` at OneForAll/QoL.lua:1242
  - OneForAll: watch: also hooks `HandleModifiedItemClick` at OneForAll/QoL.lua:3949
  - OneForAll: watch: chat filter on `CHAT_MSG_CHANNEL` at OneForAll/UI/ProfessionGuild.lua:477
- **OpenMap** `OpenMap` (+1 folders)
  - OpenMap: watch: `GameTooltip:Hide` at OpenMap/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - OpenMap: watch: also hooks `ChatEdit_InsertLink` at OpenMap/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - OpenMap: watch: also hooks `ChatEdit_InsertLink` at OpenMap/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - OpenMap: watch: also hooks `ShowUIPanel` at OpenMap/Map/Window.lua:437
  - OpenMap: watch: has a map pin API or provider (:AddDataProvider( at OpenMap/Map/WorldMap.lua:1768): adapter candidate for our dots
  - OpenMap_MiniMap: watch: `Minimap:SetSize` at OpenMap_MiniMap/Frame.lua:1396
  - OpenMap_MiniMap: watch: `GameTooltip:Hide` at OpenMap_MiniMap/Pins.lua:294
  - OpenMap_MiniMap: watch: has a map pin API or provider (HereBeDragons-Pins at OpenMap_MiniMap/Frame.lua:1217): adapter candidate for our dots
- **OPie** `OPie`
  - OPie: watch: `GameTooltip:Hide` at OPie/Libs/NotGameTooltip.lua:23
- **PallyPower Forever** `PallyPower`
  - PallyPower: watch: `GameTooltip:Hide` at PallyPower/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - PallyPower: watch: also hooks `ChatEdit_InsertLink` at PallyPower/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - PallyPower: watch: also hooks `ChatEdit_InsertLink` at PallyPower/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - PallyPower: watch: also hooks `SendChatMessage` at PallyPower/Libs/AceComm-3.0/ChatThrottleLib.lua:240
- **Pawn** `Pawn`
  - Pawn: watch: `GameTooltip:Hide` at Pawn/PawnUI.lua:1713
- **Permoks Account Manager** `PermoksAccountManager`
  - PermoksAccountManager: watch: `GameTooltip:Hide` at PermoksAccountManager/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - PermoksAccountManager: watch: also hooks `ChatEdit_InsertLink` at PermoksAccountManager/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - PermoksAccountManager: watch: also hooks `ChatEdit_InsertLink` at PermoksAccountManager/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - PermoksAccountManager: watch: also hooks `SendChatMessage` at PermoksAccountManager/libs/AceComm-3.0/ChatThrottleLib.lua:240
- **PhoenixStyle   Core** `PhoenixStyle` (+1 folders)
  - PhoenixStyle: watch: `GameTooltip:Hide` at PhoenixStyle/PhoenixStyle.lua:5692
  - PhoenixStyle: watch: chat filter on `CHAT_MSG_CHANNEL` at PhoenixStyle/PhoenixStyle.lua:8763
- **Plater** `Plater`
  - Plater: watch: `GameTooltip:Hide` at Plater/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Plater: watch: also hooks `ChatEdit_InsertLink` at Plater/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Plater: watch: also hooks `ChatEdit_InsertLink` at Plater/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - Plater: watch: also hooks `SendChatMessage` at Plater/libs/AceComm-3.0/ChatThrottleLib.lua:240
- **Platynator** `Platynator`
  - Platynator: watch: `GameTooltip:Hide` at Platynator/Display/Auras/AurasPrev.lua:135
- **Plumber** `Plumber`
  - Plumber: watch: `GameTooltip:Hide` at Plumber/Modules/Shared/SharedWidgets.lua:345
- **Prat 3.0** `Prat-3.0`
  - Prat-3.0: watch: `GameTooltip:Hide` at Prat-3.0/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Prat-3.0: watch: also hooks `ChatEdit_InsertLink` at Prat-3.0/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Prat-3.0: watch: also hooks `ChatEdit_InsertLink` at Prat-3.0/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **Profession Shopping List** `ProfessionShoppingList`
  - ProfessionShoppingList: watch: `GameTooltip:Hide` at ProfessionShoppingList/Core.lua:278
  - ProfessionShoppingList: watch: also hooks `SendChatMessage` at ProfessionShoppingList/libs/ChatThrottleLib/ChatThrottleLib.lua:240
- **Profession Planner** `ProfPlanner`
  - ProfPlanner: watch: `GameTooltip:Hide` at ProfPlanner/ProfPlanner.lua:377
- **Quartz** `Quartz`
  - Quartz: watch: `GameTooltip:Hide` at Quartz/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Quartz: watch: also hooks `ChatEdit_InsertLink` at Quartz/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Quartz: watch: also hooks `ChatEdit_InsertLink` at Quartz/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **Quest Completist** `QuestCompletist`
  - QuestCompletist: watch: has a map pin API or provider (WorldMapFrame:AddDataProvider at QuestCompletist/qcMapPins.lua:574): adapter candidate for our dots
- **Questie v12.16.0** `Questie` (+1 folders)
  - Guidelime: watch: `GameTooltip:Hide` at Guidelime/MainWindow.lua:531
  - Guidelime: watch: has a map pin API or provider (HereBeDragons-Pins at Guidelime/Libs/HereBeDragons/HereBeDragons-Pins-2.0.lua:3): adapter candidate for our dots
  - Questie: watch: `GameTooltip:Hide` at Questie/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Questie: watch: `ItemRefTooltip:Hide` at Questie/Modules/QuestLinks/HandleSetHyperlink.lua:99
  - Questie: watch: also hooks `ChatEdit_InsertLink` at Questie/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Questie: watch: also hooks `ChatEdit_InsertLink` at Questie/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - Questie: watch: also hooks `SendChatMessage` at Questie/Libs/AceComm-3.0/ChatThrottleLib.lua:240
  - Questie: watch: chat filter on `CHAT_MSG_GUILD` at Questie/Modules/QuestLinks/ChatFilter.lua:153
  - … 3 more in the raw facts
- **QuestieDB v1.1.7** `QuestieDB` (+1 folders)
  - QuestieForeverGamepad: watch: `GameTooltip:Hide` at QuestieForeverGamepad/ControllerTrackerView.lua:875
  - QuestieForeverGamepad: watch: has a map pin API or provider (AddWorldMapIconMap at QuestieForeverGamepad/ModernMode.lua:498): adapter candidate for our dots
- **QuestieTrace v1.15.0** `QuestieTrace`
  - QuestieTrace: watch: `GameTooltip:Hide` at QuestieTrace/Modules/Export/ExportUI.lua:240
  - QuestieTrace: watch: `ItemRefTooltip:Hide` at QuestieTrace/Modules/Export/ExportReminder.lua:311
  - QuestieTrace: watch: also hooks `SetItemRef` at QuestieTrace/Modules/Export/ExportReminder.lua:309
- **QuestIT** `QuestIT`
  - QuestIT: watch: `GameTooltip:Hide` at QuestIT/Plates/Options/Widgets.lua:459
  - QuestIT: watch: also hooks `ChatFrame_AddMessageEventFilter` at QuestIT/Interface.lua:2119
  - QuestIT: watch: chat filter on `CHAT_MSG_SYSTEM` at QuestIT/Interface.lua:2103
  - QuestIT: watch: chat filter on `CHAT_MSG_SYSTEM` at QuestIT/Interface.lua:2113
- **Next** `QuestTargets`
  - QuestTargets: watch: `GameTooltip:Hide` at QuestTargets/UI.lua:409
  - QuestTargets: watch: has a map pin API or provider (HereBeDragons-Pins at QuestTargets/RareScanner.lua:699): adapter candidate for our dots
- **RaidAchievement   Main** `RaidAchievement` (+9 folders)
  - RaidAchievement: watch: `GameTooltip:Hide` at RaidAchievement/RaidAchievement.lua:1998
  - RaidAchievement_CataHeroics: watch: `GameTooltip:Hide` at RaidAchievement_CataHeroics/RaidAchievement_CataHeroics.lua:884
  - RaidAchievement_CataRaids: watch: `GameTooltip:Hide` at RaidAchievement_CataRaids/RaidAchievement_CataRaids.lua:998
  - RaidAchievement_Icecrown: watch: `GameTooltip:Hide` at RaidAchievement_Icecrown/RaidAchievement_Icecrown.lua:741
  - RaidAchievement_LegionHeroics: watch: `GameTooltip:Hide` at RaidAchievement_LegionHeroics/RaidAchievement_LegionHeroics.lua:511
  - RaidAchievement_LegionRaids: watch: `GameTooltip:Hide` at RaidAchievement_LegionRaids/RaidAchievement_LegionRaids.lua:489
  - RaidAchievement_Naxxramas: watch: `GameTooltip:Hide` at RaidAchievement_Naxxramas/RaidAchievement_Naxxramas.lua:367
  - RaidAchievement_Ulduar: watch: `GameTooltip:Hide` at RaidAchievement_Ulduar/RaidAchievement_Ulduar.lua:521
  - … 1 more in the raw facts
- **Raid Frame Auras** `RaidFrameAuras`
  - RaidFrameAuras: watch: `GameTooltip:Hide` at RaidFrameAuras/UI/Options/Shared.lua:543
- **RangeDisplay** `RangeDisplay` (+1 folders)
  - RangeDisplay: watch: `GameTooltip:Hide` at RangeDisplay/RangeDisplay.lua:543
  - RangeDisplay_Options: watch: `GameTooltip:Hide` at RangeDisplay_Options/libs/Ace3/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - RangeDisplay_Options: watch: also hooks `ChatEdit_InsertLink` at RangeDisplay_Options/libs/Ace3/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - RangeDisplay_Options: watch: also hooks `ChatEdit_InsertLink` at RangeDisplay_Options/libs/Ace3/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **RareScanner** `RareScanner`
  - RareScanner: watch: `GameTooltip:Hide` at RareScanner/ExternalLibs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - RareScanner: watch: also hooks `ChatEdit_InsertLink` at RareScanner/ExternalLibs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - RareScanner: watch: also hooks `ChatEdit_InsertLink` at RareScanner/ExternalLibs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - RareScanner: watch: also hooks `SendChatMessage` at RareScanner/ExternalLibs/AceComm-3.0/ChatThrottleLib.lua:240
  - RareScanner: watch: has a map pin API or provider (HereBeDragons-Pins at RareScanner/ExternalLibs/HereBeDragons/HereBeDragons-Pins-2.0.lua:3): adapter candidate for our dots
- **RCLootCouncil** `RCLootCouncil`
  - RCLootCouncil: watch: `GameTooltip:Hide` at RCLootCouncil/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - RCLootCouncil: watch: also hooks `ChatEdit_InsertLink` at RCLootCouncil/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - RCLootCouncil: watch: also hooks `ChatEdit_InsertLink` at RCLootCouncil/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - RCLootCouncil: watch: also hooks `SendChatMessage` at RCLootCouncil/Libs/AceComm-3.0/ChatThrottleLib.lua:240
- **Recipe Master** `RecipeMaster`
  - RecipeMaster: watch: `GameTooltip:Hide` at RecipeMaster/Source/Interface/Setup/MainFrameSetup.lua:12
  - RecipeMaster: watch: has a map pin API or provider (WorldMapFrame:AddDataProvider at RecipeMaster/Source/Interface/MapPins.lua:245): adapter candidate for our dots
- **OpenMaps: Region Icons** `RegionIcons`
  - RegionIcons: watch: has a map pin API or provider (HereBeDragons-Pins at RegionIcons/RareScannerMinimap.lua:166): adapter candidate for our dots
- **Routes** `Routes`
  - Routes: watch: `GameTooltip:Hide` at Routes/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Routes: watch: also hooks `ChatEdit_InsertLink` at Routes/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Routes: watch: also hooks `ChatEdit_InsertLink` at Routes/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - Routes: watch: has a map pin API or provider (WorldMapFrame:AddDataProvider at Routes/Routes.lua:1222): adapter candidate for our dots
- **Routine Data** `RoutineData`
  - RoutineData: watch: `GameTooltip:Hide` at RoutineData/UI/Characters.lua:76
- **[Lib] Scorpio** `Scorpio` (+1 folders)
  - EnhanceBattlefieldMinimap: watch: `Minimap:ClearAllPoints` at EnhanceBattlefieldMinimap/EnhanceBattlefieldMinimap.lua:838
  - EnhanceBattlefieldMinimap: watch: `MinimapCluster:Hide` at EnhanceBattlefieldMinimap/EnhanceBattlefieldMinimap.lua:1037
  - EnhanceBattlefieldMinimap: watch: `GameTooltip:Hide` at EnhanceBattlefieldMinimap/EBFM_PING.lua:158
  - EnhanceBattlefieldMinimap: watch: has a map pin API or provider (:AddDataProvider( at EnhanceBattlefieldMinimap/EnhanceBattlefieldMinimap.lua:642): adapter candidate for our dots
  - Scorpio: watch: `GameTooltip:Hide` at Scorpio/Modules/UI/Property.lua:3072
- **Scrap** `Scrap` (+3 folders)
  - Scrap: watch: `GameTooltip:Hide` at Scrap/addons/main/../../libs/Sushi-3.2/classes/core/Tipped.lua:51
  - Scrap_Merchant: watch: `GameTooltip:Hide` at Scrap_Merchant/../Scrap/addons/merchant/button.lua:135
- **Shortest Path Forever** `ShortestPathForever`
  - ShortestPathForever: watch: `GameTooltip:Hide` at ShortestPathForever/Libs/ForeverCore/UI/TrackerSection.lua:206
- **SilverDragon** `SilverDragon` (+3 folders)
  - SilverDragon: watch: `GameTooltip:Hide` at SilverDragon/lib/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - SilverDragon: watch: also hooks `SendChatMessage` at SilverDragon/lib/ChatThrottleLib/ChatThrottleLib.lua:240
  - SilverDragon: watch: also hooks `ChatEdit_InsertLink` at SilverDragon/lib/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - SilverDragon: watch: also hooks `ChatEdit_InsertLink` at SilverDragon/lib/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - SilverDragon: watch: has a map pin API or provider (HereBeDragons-Pins at SilverDragon/lib/HereBeDragons/HereBeDragons-Pins-2.0.lua:3): adapter candidate for our dots
  - SilverDragon_History: watch: `GameTooltip:ClearAllPoints` at SilverDragon_History/module.lua:715
  - SilverDragon_Overlay: watch: has a map pin API or provider (HereBeDragons-Pins at SilverDragon_Overlay/module.lua:9): adapter candidate for our dots
  - SilverDragon_RangeExtender: watch: `GameTooltip:Hide` at SilverDragon_RangeExtender/module.lua:216
  - … 1 more in the raw facts
- **SinStats** `SinStats`
  - SinStats: watch: `GameTooltip:Hide` at SinStats/SinStats.lua:348
- **Skada** `Skada`
  - Skada: watch: `GameTooltip:Hide` at Skada/Skada.lua:2701
- **SkillUp Forever** `SkillUpForever`
  - SkillUpForever: watch: `GameTooltip:Hide` at SkillUpForever/Libs/ForeverCore/UI/TrackerSection.lua:206
- **Skinner** `Skinner`
  - Skinner: watch: `GameTooltip:Hide` at Skinner/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Skinner: watch: also hooks `ChatEdit_InsertLink` at Skinner/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Skinner: watch: also hooks `ChatEdit_InsertLink` at Skinner/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **KDecurse (SmartDebuff)** `SmartDebuff`
  - SmartDebuff: watch: `GameTooltip:Hide` at SmartDebuff/Core/SmartDebuff.lua:4234
- **SpecBisTooltip by D4KiR** `SpecBisTooltip`
  - SpecBisTooltip: watch: `GameTooltip:Hide` at SpecBisTooltip/libs/D4Lib/D4GuildMap.lua:658
  - SpecBisTooltip: watch: also hooks `SetItemRef` at SpecBisTooltip/libs/D4Lib/D4GuildInvite.lua:56
  - SpecBisTooltip: watch: also hooks `FCF_OpenTemporaryWindow` at SpecBisTooltip/libs/D4Lib/D4SlashCmds.lua:91
  - SpecBisTooltip: watch: chat filter on `CHAT_MSG_CHANNEL` at SpecBisTooltip/libs/D4Lib/D4Lib.lua:524
- **Speedy AutoLoot** `SpeedyAutoLoot`
  - SpeedyAutoLoot: watch: `GameTooltip:Hide` at SpeedyAutoLoot/LootDisplay.lua:176
- **SpellActivationOverlay 3.1.2** `SpellActivationOverlay`
  - SpellActivationOverlay: watch: `GameTooltip:Hide` at SpellActivationOverlay/libs/LibActionButton-1.0/LibActionButton-1.0.lua:853
- **Spoken** `Spoken` (+4 folders)
  - Spoken: watch: `GameTooltip:Hide` at Spoken/UI/Layout.lua:114
  - Spoken_Places: watch: `GameTooltip:Hide` at Spoken_Places/UI/LorePage.lua:211
  - Spoken_Quests: watch: `GameTooltip:Hide` at Spoken_Quests/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Spoken_Quests: watch: also hooks `ChatEdit_InsertLink` at Spoken_Quests/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Spoken_Quests: watch: also hooks `ChatEdit_InsertLink` at Spoken_Quests/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - Spoken_Readables: watch: `GameTooltip:Hide` at Spoken_Readables/UI/PlayButton.lua:236
- **Spy** `Spy`
  - Spy: watch: `GameTooltip:Hide` at Spy/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Spy: watch: also hooks `SendChatMessage` at Spy/Libs/AceComm-3.0/ChatThrottleLib.lua:235
  - Spy: watch: also hooks `ChatEdit_InsertLink` at Spy/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:22
  - Spy: watch: also hooks `ChatEdit_InsertLink` at Spy/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:19
  - Spy: watch: chat filter on `CHAT_MSG_SYSTEM` at Spy/Spy.lua:1938
  - Spy: watch: has a map pin API or provider (HereBeDragons-Pins at Spy/Libs/HereBeDragons/HereBeDragons-Pins-2.0.lua:3): adapter candidate for our dots
- **Syndicator** `Syndicator`
  - Syndicator: watch: `GameTooltip:Hide` at Syndicator/Options/Initialize.lua:98
  - Syndicator: watch: also hooks `SendMail` at Syndicator/Tracking/MailCache.lua:58
- **Talents Forever** `TalentsForeverBook`
  - TalentsForeverBook: watch: `GameTooltip:Hide` at TalentsForeverBook/UI.lua:524
- **Talent Tree Tweaks** `TalentTreeTweaks`
  - TalentTreeTweaks: watch: `GameTooltip:Hide` at TalentTreeTweaks/Config/config.lua:1109
  - TalentTreeTweaks: watch: also hooks `SendChatMessage` at TalentTreeTweaks/libs/LibVersionCheck-1.0/Dependencies/ChatThrottleLib.lua:235
  - TalentTreeTweaks: watch: chat filter on `CHAT_MSG_SYSTEM` at TalentTreeTweaks/modules/reduceSpam.lua:38
- **TankHelper by D4KiR** `TankHelper`
  - TankHelper: watch: `GameTooltip:Hide` at TankHelper/libs/D4Lib/D4InstancePins.lua:265
  - TankHelper: watch: also hooks `SetItemRef` at TankHelper/libs/D4Lib/D4GuildInvite.lua:56
  - TankHelper: watch: also hooks `FCF_OpenTemporaryWindow` at TankHelper/libs/D4Lib/D4SlashCmds.lua:91
  - TankHelper: watch: chat filter on `CHAT_MSG_CHANNEL` at TankHelper/libs/D4Lib/D4Lib.lua:524
- **TellMeWhen** `TellMeWhen` (+1 folders)
  - TellMeWhen: watch: `GameTooltip:Hide` at TellMeWhen/Lib/LibDogTag-3.0/Help.lua:327
  - TellMeWhen: watch: also hooks `SendChatMessage` at TellMeWhen/Lib/AceComm-3.0/ChatThrottleLib.lua:240
  - TellMeWhen_Options: watch: `GameTooltip:Hide` at TellMeWhen_Options/../TellMeWhen/Options/GroupConfig.lua:359
  - TellMeWhen_Options: watch: also hooks `ChatEdit_InsertLink` at TellMeWhen_Options/../TellMeWhen/Options/TellMeWhen_Options.lua:205
- **ThreatClassic2** `ThreatClassic2`
  - ThreatClassic2: watch: `GameTooltip:Hide` at ThreatClassic2/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - ThreatClassic2: watch: also hooks `SendChatMessage` at ThreatClassic2/Libs/AceComm-3.0/ChatThrottleLib.lua:240
  - ThreatClassic2: watch: also hooks `ChatEdit_InsertLink` at ThreatClassic2/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - ThreatClassic2: watch: also hooks `ChatEdit_InsertLink` at ThreatClassic2/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **Threat Plates** `TidyPlates_ThreatPlates`
  - TidyPlates_ThreatPlates: watch: `GameTooltip:Hide` at TidyPlates_ThreatPlates/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - TidyPlates_ThreatPlates: watch: also hooks `ChatEdit_InsertLink` at TidyPlates_ThreatPlates/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - TidyPlates_ThreatPlates: watch: also hooks `ChatEdit_InsertLink` at TidyPlates_ThreatPlates/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - TidyPlates_ThreatPlates: watch: also hooks `SendChatMessage` at TidyPlates_ThreatPlates/Libs/AceComm-3.0/ChatThrottleLib.lua:240
- **TipTac** `TipTac` (+1 folders)
  - TipTac: watch: `GameTooltip:Hide` at TipTac/ttCore.lua:1600
  - TipTacOptions: watch: `GameTooltip:Hide` at TipTacOptions/libs/AzDropDown.lua:265
- **Titan Panel [_Core_] 9.3.7** `Titan` (+18 folders)
  - Titan: watch: `GameTooltip:Hide` at Titan/libs/Ace/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - Titan: watch: also hooks `ChatEdit_InsertLink` at Titan/libs/Ace/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - Titan: watch: also hooks `ChatEdit_InsertLink` at Titan/libs/Ace/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - TitanClock: watch: `GameTooltip:Hide` at TitanClock/TitanClock.lua:400
  - TitanVolume: watch: `GameTooltip:Hide` at TitanVolume/TitanVolume.lua:177
- **TomPoints TomTom/MapPin Linker** `TomPoints`
  - TomPoints: watch: also hooks `SetItemRef` at TomPoints/TomPoints.lua:135
- **TomTom** `TomTom` (+1 folders)
  - TomTom: watch: has a map pin API or provider (HereBeDragons-Pins at TomTom/libs/HereBeDragons/HereBeDragons-Pins-2.0.lua:3): adapter candidate for our dots
- **Total RP 3** `totalRP3` (+2 folders)
  - totalRP3_Extended: watch: `GameTooltip:Hide` at totalRP3_Extended/Quest/CampaignNpc.lua:128
- **Total RP 3: Data** `totalRP3_Data` (+1 folders)
  - totalRP3: watch: `GameTooltip:Hide` at totalRP3/Modules/Register/Main/RegisterTooltip.lua:1391
  - totalRP3: watch: also hooks `SendChatMessage` at totalRP3/Libs/ChatThrottleLib/ChatThrottleLib.lua:240
  - totalRP3: watch: also hooks `SetItemRef` at totalRP3/Modules/ChatLinks/ChatLinks.lua:223
  - totalRP3: watch: chat filter on `CHAT_MSG_SYSTEM` at totalRP3/Libs/Chomp/Internal.lua:481
  - totalRP3: watch: has a map pin API or provider (WorldMapFrame:AddDataProvider at totalRP3/Modules/Map/MapDataProvider.lua:53): adapter candidate for our dots
- **TotemTimers** `TotemTimers`
  - TotemTimers: watch: `GameTooltip:Hide` at TotemTimers/libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - TotemTimers: watch: also hooks `ChatEdit_InsertLink` at TotemTimers/libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - TotemTimers: watch: also hooks `ChatEdit_InsertLink` at TotemTimers/libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
- **Unitscan Hardcore** `unitscan` (+3 folders)
  - unitscan: watch: `GameTooltip:Hide` at unitscan/unitscan_mapmodule.lua:331
  - unitscan: watch: has a map pin API or provider (HereBeDragons-Pins at unitscan/libs/HereBeDragons-Pins-2.0.lua:3): adapter candidate for our dots
  - unitscanAON: watch: also hooks `SendChatMessage` at unitscanAON/Libs/AceComm-3.0/ChatThrottleLib.lua:235
- **Lib: VersionCheck-1.0** `VersionCheck-1.0`
  - Recount: watch: `GameTooltip:Hide` at Recount/Libs/LibDropDown-1.0/LibDropdown-1.0.lua:358
- **VoidFrames** `VoidFrames`
  - VoidFrames: watch: `GameTooltip:Hide` at VoidFrames/VoidMove.lua:121
- **VuhDo ['vu:du:]** `VuhDo` (+1 folders)
  - VuhDo: watch: `GameTooltip:Hide` at VuhDo/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - VuhDo: watch: also hooks `ChatEdit_InsertLink` at VuhDo/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - VuhDo: watch: also hooks `ChatEdit_InsertLink` at VuhDo/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - VuhDo: watch: also hooks `SendChatMessage` at VuhDo/Libs/AceComm-3.0/ChatThrottleLib.lua:240
  - VuhDoOptions: watch: also hooks `SendChatMessage` at VuhDoOptions/Libs/ChatThrottleLib/ChatThrottleLib.lua:240
- **Musca Auras** `WeakAuras` (+4 folders)
  - WeakAuras: watch: `GameTooltip:Hide` at WeakAuras/WeakAuras.lua:1624
  - WeakAuras: watch: `ItemRefTooltip:Hide` at WeakAuras/Transmission.lua:845
  - WeakAuras: watch: also hooks `SendChatMessage` at WeakAuras/Libs/AceComm-3.0/ChatThrottleLib.lua:240
  - WeakAuras: watch: also hooks `SetItemRef` at WeakAuras/Transmission.lua:248
  - WeakAuras: watch: chat filter on `CHAT_MSG_SYSTEM` at WeakAuras/Libs/Chomp/Internal.lua:464
  - WeakAuras: watch: chat filter on `CHAT_MSG_CHANNEL` at WeakAuras/Transmission.lua:208
  - WeakAuras: watch: chat filter on `CHAT_MSG_GUILD` at WeakAuras/Transmission.lua:210
  - WeakAurasOptions: watch: `GameTooltip:Hide` at WeakAurasOptions/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - … 3 more in the raw facts
- **What's Training?** `WhatsTraining`
  - WhatsTraining: watch: `GameTooltip:Hide` at WhatsTraining/WhatsTrainingUI.lua:205
- **WIM** `WIM`
  - WIM: watch: also hooks `ChatEdit_ParseText` at WIM/Sources/SlashHandler.lua:68
- **World of Tools** `WorldOfTools` (+2 folders)
  - WorldOfTools: watch: `GameTooltip:Hide` at WorldOfTools/Core/Core.lua:1601
  - WorldOfTools: watch: `WorldMapFrame:SetAlpha` at WorldOfTools/Modules/Map/Seamless.lua:13529
  - WorldOfTools: watch: also hooks `ShowUIPanel` at WorldOfTools/Modules/UITheme/Classic.lua:1342
  - WorldOfTools: watch: also hooks `ShowUIPanel` at WorldOfTools/Modules/UITheme/Retail.lua:108
  - WorldOfTools: watch: also hooks `ChatEdit_InsertLink` at WorldOfTools/Modules/Chat/Notes.lua:2348
- **WoW-Pro** `WoWPro` (+5 folders)
  - WoWPro: watch: `GameTooltip:Hide` at WoWPro/Libraries/Ace/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - WoWPro: watch: also hooks `ChatEdit_InsertLink` at WoWPro/Libraries/Ace/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - WoWPro: watch: also hooks `ChatEdit_InsertLink` at WoWPro/Libraries/Ace/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - WoWPro: watch: has a map pin API or provider (HereBeDragons-Pins at WoWPro/Libraries/HereBeDragons/HereBeDragons-Pins-2.0.lua:3): adapter candidate for our dots
- **WowSimsExporter** `WowSimsExporter`
  - WowSimsExporter: watch: `GameTooltip:Hide` at WowSimsExporter/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - WowSimsExporter: watch: also hooks `ChatEdit_InsertLink` at WowSimsExporter/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - WowSimsExporter: watch: also hooks `ChatEdit_InsertLink` at WowSimsExporter/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - WowSimsExporter: watch: also hooks `SendChatMessage` at WowSimsExporter/Libs/AceComm-3.0/ChatThrottleLib.lua:240
- **XLoot** `XLoot` (+6 folders)
  - XLoot: watch: `GameTooltip:Hide` at XLoot/stacks.lua:117
  - XLoot: watch: also hooks `SetItemRef` at XLoot/whatsnew.lua:519
  - XLoot_Frame: watch: `GameTooltip:Hide` at XLoot_Frame/Frame.lua:595
  - XLoot_Group: watch: `GameTooltip:Hide` at XLoot_Group/Group.lua:1031
  - XLoot_Monitor: watch: `GameTooltip:Hide` at XLoot_Monitor/Monitor.lua:514
  - XLoot_Options: watch: `GameTooltip:Hide` at XLoot_Options/Libs/AceGUI-3.0/widgets/AceGUIContainer-TabGroup.lua:137
  - XLoot_Options: watch: also hooks `ChatEdit_InsertLink` at XLoot_Options/Libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua:25
  - XLoot_Options: watch: also hooks `ChatEdit_InsertLink` at XLoot_Options/Libs/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua:22
  - … 1 more in the raw facts
- **XP Bar Text** `XPBarText`
  - XPBarText: watch: `GameTooltip:Hide` at XPBarText/Options.lua:96
- **X-Perl UnitFrames by Zek** `XPerl`
  - XPerl: watch: `GameTooltip:Hide` at XPerl/XPerl.lua:1134
- **Z-Perl** `ZPerl` (+4 folders)
  - ZPerl: watch: `GameTooltip:Hide` at ZPerl/ZPerl_Positions.lua:434
  - ZPerl: watch: also hooks `SendChatMessage` at ZPerl/Libs/LibHealComm-4.0/ChatThrottleLib.lua:212
  - ZPerl_Options: watch: `GameTooltip:Hide` at ZPerl_Options/ZPerl_OptionsControls.lua:92
  - ZPerl_RaidAdmin: watch: `GameTooltip:Hide` at ZPerl_RaidAdmin/ZPerl_Check.lua:2079

### clean (50)

`!BugGrabber`, `!Scorpio`, `AchievementsReminder`, `ArkInventoryRules`, `AutoRepair`, `Bagnon`, `Bagnonium`, `BetterBlizzPlates`, `BetterFishing`, `BetterMaps`, `CraftProfit`, `CrapAway`, `DeathlogData`, `Dejunk`, `ElvUI_BenikUI`, `FasterLoot`, `ForeverLootRollMover`, `ForeverLootSparkles`, `ForeverQuestTint`, `GlowingBars`, `Guidelime`, `idTip`, `InFlight`, `KiwiFarm`, `Leatrix_Plus`, `Leatrix_Sounds`, `LibDBIcon-1.0`, `LibSharedMedia-3.0`, `LUIOptions`, `MapCoords`, `MiniCC`, `MinimapButtonButton`, `Molinari`, `NKThreat`, `OribosExchange`, `SharedMedia`, `SimpleItemLevel`, `Simulationcraft`, `SpokenContributions`, `SpokenQuestsAudioAlliance`, `SpokenQuestsAudioGossip`, `SpokenQuestsAudioHorde`, `SpokenQuestsAudioShared`, `TipTacItemRef`, `TipTacTalents`, `Transcriptor`, `tullaRange`, `VendorPricePlus`, `WeaponSwingTimer`, `WoWDBProfiler`

## Part 3: the "likely" ones, read by hand (2026-11-30)

The scan's 23 "likely" projects, each opened at the flagged line. (A first run flagged 70: 47 were ChatThrottleLib
putting back the game's own `SendChatMessage` while it upgrades itself, and sandbox tables such as WeakAuras'
`SendMail = true,`. The scanner now skips both.)

| Verdict | Addons | What happens | Handling |
|---|---|---|---|
| **changed on our side** | Baganator, ArkInventory, Bagnon (Bagnon_GuildBank) | They replace the guild bank window by moving Blizzard's `GuildBankFrame` into a hidden parent (Baganator/SingleViews/GuildView.lua:122-126). `IsShown()` stays true while it is unseen, so our bank bars anchored to an invisible window | Fixed: the three anchors in Features/Bank/GuildBankPanel.lua ask `IsVisible()` (tools/rebrand-hub.py). Our bars then stand free. Test in set S5 |
| **same job (class H)** | ClassicUI Forever | Takes the guild key: replaces `ToggleGuildFrame` while its social window is on (ClassicUIForever/Social/GuildOpeners.lua:262) and binds the key to its own button (:280-290). Our post-hook then never runs: no error, the key opens their window | None needed; the hub opens by `/amazing`, its key binding and the minimap button. Decision D2 (step back while another guild addon owns the key) covers it in K4 |
| **works, verified** | Altoholic (`ChatEdit_InsertLink`, Main.lua:11), TwitchEmotes (`SendMail`, TwitchEmotes.lua:154), TradeSkillMaster (`HandleModifiedItemClick`, `ChatEdit_InsertLink`, `SendMail`, LibTSMWoW/Source/API/Item.lua:199-205, Inbox.lua:282), Chattynator (`FCF_OpenTemporaryWindow`, Core/Overrides.lua:46) | They replace a game function we hook, but every one calls the original (Chattynator only for its own whisper tabs), so our hooks still run | None |
| **expected, watch** | Minimap: FarmHud, SexyMap, LUI, SpartanUI, Mappy, Edit Mode Expanded, BlizzHUDTweaks, Dialogue UI, SkillCapped, !WilduTools, Forever Dual Gathering, Waypoint UI | They hide, fade, re-parent or script the minimap. Our button is a child of `Minimap`, so it hides and moves with it, as every minimap button does | A launcher through LibDataBroker (already loaded by 10 corpus addons) and LibDBIcon, so panel and button-collector addons can show the hub (F6, K3a). Test set S3 |
| **expected, watch** | World map: Mapster (`WorldMapFrame:SetScript`), Attune and RestedXP (`WorldMapFrame:Hide`) | Mapster changes the map window; the others close the map | GuildLedger's dots are on the map's canvas: test in set S2 |

Not a "likely", but worth knowing from the "watch" list: 9 projects also filter guild chat (`CHAT_MSG_GUILD`), so the
chat tag meets their changes (set S4); 147 hook `ChatEdit_InsertLink` and 33 `SetItemRef` like we do (normal); 19
use HereBeDragons-Pins and 16 a map data provider, a possible way for our map dots into map addons later (F5).
