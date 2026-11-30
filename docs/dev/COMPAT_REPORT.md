# Compatibility report

What touches what between the pack and other addons, most severe first (docs/dev/compat-instructions.md). Part 1 is
our own code (phase K1, 2026-11-30); part 2, the corpus crossed with it, comes with phase K2.

Tools: `tools/compat-scan.py --self` (our surface: [COMPAT_SURFACE.md](COMPAT_SURFACE.md)),
`tools/snapshot-addons.ps1` (the other addons' code, git-ignored; manifest: [COMPAT_CORPUS.md](COMPAT_CORPUS.md)),
`addon/tests/test_compat.py` (every global read and write, from the compiled code).

## Part 1: our own code (K1)

The guide's findings F1 to F9, checked against the code at `a39f6a9` plus this phase.

| # | Verdict | Where | Notes |
|---|---|---|---|
| F1 | **closed by decision** | folder `GuildLedger`, `GuildLedgerDB`, `/guildledger`, prefix `GuildLedger` | The other *Guild Ledger* is not looked at: nobody in the guild uses it (admin, D1, 2026-11-30). Our names stay |
| F2 | confirmed, larger than listed | `UIDropDownMenuTemplate`: UI/GuildFinder.lua:96, UI/Minimap.lua:136, UI/RosterFrame.lua:1939, UI/Window.lua:146. `UISpecialFrames`: **27 places** (COMPAT_SURFACE 7), not 4. `HideUIPanel(GuildFrame / CommunitiesFrame)`: Core/Core.lua:692-693. `ShowUIPanel` / `ToggleWorldMap`: Core/Compat.lua:359-368; GuildLedger/Compat.lua:360 | Shows as a frozen controller with the native gamepad UI on, not as a Lua error. K3a and decision D2 |
| F3 | confirmed | Core/Core.lua:118-135: the hub's event frame calls `Initialize`, `OnLogin`, `OnEnterWorld`, `OnGuildRosterUpdate` without a guard. Core/Compat.lua:206 and 213: `Compat.After` / `Compat.NewTicker` hand callbacks to `C_Timer` unwrapped. COMPAT_SURFACE 8 lists every frame script, timer and hook body not visibly guarded | An error there reaches the player as a Lua error and is not in our ring. GuildLedger's dispatcher (`ns.On`) is guarded. K3b |
| F4 | confirmed | Core/Core.lua:878: `RecordError` keeps `{ msg, when }` in `State.errors`, session only; `SafeCall` (:889) uses `pcall`, no stack | K3b |
| F5 | confirmed | GuildLedger/Map.lua:322: the dots are frames on `WorldMapFrame:GetCanvas()` only | OpenMap is in the corpus (MIT): K2 looks for a pin API |
| F6 | confirmed | UI/Minimap.lua: own button `AmazingHubMinimapButton`, no LibDataBroker, no LibDBIcon, no compartment entry | LibDataBroker-1.1 is already loaded by 10 corpus folders, LibDBIcon-1.0 by 9: a launcher through an existing copy is practical (9.1). The compartment TOC fields are not in our `vendor-ref` checkout yet (verify) |
| F7 | confirmed, one real risk | Six `HandleModifiedItemClick` hooks: Modules/LootMaster.lua:366, UI/CraftFinder.lua:269, UI/CraftOrdersPanel.lua:905 and :1111, UI/GuildBankPanel.lua:99, UI/Links.lua:58 | UI/CraftFinder.lua:270 calls `link:match` after only `not link`: a non-string or a secret value from another addon's caller raises there. The others check `type(link)` or the item location first |
| F8 | **resolved** | `addon/tests/test_compat.py` | Every global write and read now comes from the compiled code of every file, inside functions too: the pack writes only the 16 allowed names, the bundled libraries only `LibStub`, `ChatThrottleLib` (and `_ENV` in LibSerialize, only where `require` exists, never in WoW), and no file reads any of 30 names a careless addon could leave behind as a global |
| F9 | checked | ours: LibStub 2, CallbackHandler-1.0 8, AceComm-3.0 14, ChatThrottleLib 31, LibDeflate, LibSerialize private | Corpus: LibStub 2 everywhere; CallbackHandler 8 (two copies of 7, ours wins over them); AceComm 14 (same); **ChatThrottleLib 32** in two folders: theirs replaces ours for everyone, as designed. Watch in S6 (combat set) |

How the guide's runtime traps were done instead: the "runtime global trap" and the "foreign-global tolerance" of
section 7 read the compiled code rather than run the addons on a fake client. That covers every line, not only the
ones a test happens to run, and needs no stub of the whole game.

### What I would change before any in-game test

1. **Guard the central entry points** (F3): the hub's event frame, `Compat.After`, `Compat.NewTicker`, and the frame
   scripts the Helpers factories set. A few central wraps cover most of the 200 call sites. (K3b)
2. **Save what the guards catch** (F4): signature, short stack, feature, pack version, client build, the loaded addon
   set; shown in `/amazing compat`. (K3b)
3. **One shift-click hook** (F7) that checks its argument's type and `IsSecret` once, with the six features as
   listeners; fixes UI/CraftFinder.lua:270 on the way. (K3a)
4. **Gamepad**: leave Blizzard's guild window alone while the native gamepad UI is on, and one menu path for the
   four dropdowns. Needs decision D2 and a verified gamepad check. (K3a)

Map dots in OpenMap (F5) and the minimap launcher (F6) wait for K2, which reads those addons.
