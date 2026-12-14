# Guest mode audit (G0, 2026-12-06)

Plan: `docs/dev/archive/guest-instructions.md`. Decisions: `docs/dev/DECISIONS.md` (2026-12-05, "Guest mode").
Read from the code only; nothing run in game. Part A: the hub and GuildLedger outside the guild. Part B: sign-ups,
transport, solver, loot, archive. Key claims were checked again against the code (CommSystem.lua:558,
SyncService.lua:191, Core.lua:819) and `UnitIsInMyGuild` against Blizzard's UnitDocumentation.lua.

## Summary

**Works already**
- The hub starts without a guild (a shared `_noguild-<realm>` database); every module guards itself. GuildLedger
  stays idle without a guild club (one harmless refused map message, Map.lua:387).
- J goes to the game for a guildless player. PARTY/RAID addon messages are allowed by the outbound guard.
- Loot: the outsider floor (0) already applies at roll time; boss kills already pay guests; unknown accounts start
  at 30.
- A guest's sign-up record has the same shape as a member's; `Org.Validate` does not look at the key.

**Blocks guest mode today**
1. Every way into the hub (minimap, compartment, key) calls `ToggleRoster`, which opens the guild finder without a
   guild (Core.lua:819). One wrap fixes all of them.
2. `SyncService:Publish` sends nothing outside a guild (SyncService.lua:191); `org` is an officer domain accepted
   over GUILD only; `relay` is not a member action; addon whispers reach guild members only.
3. `OrgPool.Build` drops keys that are not on the roster ("gone"), so a guest never reaches the solver.
4. The solver counts every seat toward the publish minimum (Raids 10), so guests must come in a separate pass after
   members: open seats only, never a lead, never the reason a raid starts. No guests: identical plans (the 30
   parity fixtures stay valid); `tools/roster-sim/solver.py` gets the same pass.

**Traps for G1**
- With the Now tab hidden the window opens empty (UI/Window.lua:451, 663 fall back to Now): needs a patch.
- Hiding Loot > Rules crashes the Loot tab (LootWindow.lua:1298, 1332 fall back to it): keep Rules visible.
- `Tour.Restart` (search, Settings, `/amazing tour`) has no guild check and the tour has no close button: a guest
  must get its own short tour or none.
- No test boots the whole hub with `IsInGuild()` false: G1 adds one.

**Security gap found on the way (before guest mode, independent of it)**
- `CommSystem:HandleBroadcast` stores member data, and with it sign-ups, from any sender on any channel,
  whispers included (CommSystem.lua:558-578, called from 399 and 788). A player outside the guild can whisper a
  fake sign-up for a member's key. Fix: store broadcast data only from GUILD, or from a whisper sender who is a
  guild member. Proposed as the first step of G1.

**Proposed shape**
- A small `OrgGuest.lua` with its own non-officer domain: guest → PARTY/RAID → member hub (sender checked with
  `UnitIsInMyGuild`) → new member action `org/guest` over GUILD → officers. Officers answer the guest (receipt,
  their raids, their points) by addon whisper through a narrow allow-list of accepted guests, separate from chat
  whispers.
- An officers' `guests` document like `leads` (DocNewer/WriteDoc): accepted guests; onDoc needs its own branch
  (today every unknown kind is read as `leads`).
- The guest's own data in its own store, never in a guild's `db.org`.
- Archive: guest rows archive unchanged but unmarked; a guest mark needs `shared/schema.md` first.

## Questions for the admin (before G1)

1. **Which guild is "ours"?** Nothing in the pack names the guild, so a player in *another* guild is treated as a
   member of "the guild" (roster, officer state, J, tour, sync, and GuildLedger stores that guild's chat on their
   PC). Options: the guild's name fixed in the pack, or learned when an officer accepts the guest. Are players
   from other guilds allowed as guests at all?
2. May a guest name a buddy (and a member name a guest)?
3. Guests never raid lead, and do not count toward "six classes in a 10" (Raids 12)? (proposed: yes, both)
4. "Guest, waiting" sign-ups expire after 14 days without an accept; officers can remove a guest? (proposed)
5. Trust: a guest believes "these are officers" from a member's hub in the group, or only officers who sent it a
   receipt? (proposed: only after a receipt)
6. Guest points per character, same prices, boss-kill points as today? (proposed: yes)
7. Guests get no game-calendar invite until tested in game (a guild sign-up event may refuse non-members).
8. Can guests come from other realms on Forever? Keys drop the realm, so same names on two realms would collide.
9. Discord and archive: guest sign-ups and seats posted/archived like members', marked "guest"? Guests should be
   told their sign-up is stored by our officers.

## Part A: the hub and GuildLedger outside the guild
Read-only. Everything below is from static reading; nothing was run in game or under lupa.
There is no lupa harness that boots the whole hub. The tests in `addon/tests/hub_*.lua` load single files with
`IsInGuild() return true` stubbed (e.g. `addon/tests/hub_org.lua:18`, `hub_tour.lua:51`). Upstream's
`addon/tests/hub-checks/startup-isolation.lua` boots Core/Compat/FeatureRegistry only. A "no guild" boot test
is still owed (G1).

API check (vendor-ref/wow-ui-source, forever): `IsInGuild` (PlayerScriptDocumentation.lua:1324),
`C_GuildInfo.MemberExistsByName` (GuildInfoDocumentation.lua:236, SecretArguments AllowedWhenUntainted),
`C_ChatInfo.SendAddonMessage` (ChatInfoDocumentation.lua:516) with `Enum.SendAddonMessageResult` incl.
`NotInGroup=5`, `NotInGuild=10`, `AddOnMessageLockdown=11`, `TargetOffline=12` (ChatConstantsDocumentation.lua:154-166),
`UnitIsGroupLeader` (UnitDocumentation.lua:2039), `InCombatLockdown` (RestrictedActionsDocumentation.lua:45).
`GetGuildInfo`, `IsInRaid`, `IsInGroup` are not in the generated docs; they are used by Blizzard's own code in the
forever branch (`Blizzard_UIPanels_Game/Mainline/TabardFrame.lua:91`; `Blizzard_GroupFinder_VanillaStyle/*`) and
by the hub already (`Core/Compat.lua:1686`). Treat as present but not documented.

---

### 1. Start-up with no guild

#### AmazingHub (all paths under addon/AmazingHub)

- `ADDON_LOADED` -> `AmazingHub:Initialize` (Core/Core.lua:146): creates `AmazingHubDB`, style, registers the
  prefix. No guild use.
- `PLAYER_LOGIN` -> `OnLogin` (Core/Core.lua:246) -> `ResolveGuildDB` (Core/Core.lua:169).
  - Not in a guild: key `"_noguild-" .. realm` (Core/Core.lua:176-183), `isGuilded = false`, returns true at once,
    so `InitModules` runs in the same frame. Defaults are applied to that table (Core/Core.lua:213-223);
    `guildRecruitment` is cleared (Core/Core.lua:229). Upstream designed this: "Boots whether or not we're in a
    guild" (Core/Core.lua:247-249).
  - The `_noguild-<realm>` table is shared by every guildless character of the account on that realm
    (comment Core/Core.lua:226-228). `db.org.mine` is keyed per character (hub-extra/Org.lua:298), so sign-ups
    do not mix, but settings (window, tab, hijack switch, tour) are shared.
  - In a guild but name not ready: retries 5 x 2 s (Core/Core.lua:250-263).
- `InitModules` (Core/Core.lua:444) starts every entry of `MODULE_START` (Core/Core.lua:281-392) through
  `StartModule`/`RunStartup` (xpcall, failures recorded, never fatal; Core/Core.lua:515-545). There is **no guild
  gate on the list**: every module starts. Modules gate themselves, mostly with `IsInGuild()` inside timers, e.g.
  CommSystem (Core/CommSystem.lua:66, 112-138; `BroadcastMyData` returns at :534), SyncService
  (`Publish` returns nil when not in a guild, Core/SyncService.lua:191).
- `IsInGuild()` gates the roster request (Core/Core.lua:487). `OfficerModules`: `rankKnown()` is true when not in
  a guild (Core/Core.lua:417), `IsOfficer()` is false (Core/Core.lua:1088-1089), so no officer module starts.
- Onboarding wizard: `MaybeShowOnboarding` returns when not in a guild (Features/Tour/Onboarding.lua:260-261).
- `OnEnterWorld` collects own data (Core/Core.lua:602-631); harmless.
- `GuildFrameHook` installs the `ToggleGuildFrame` hook; it returns early when not in a guild (Core/Core.lua:679).
- Upstream's `GetGuildInfo("player")` uses are nil-safe or behind `IsInGuild` (grep of Modules/, UI/, Core/:
  each is `or ""`, a nil check, or a `select(3, ...) == nil` bail, e.g. Features/Leadership/TrialTracker.lua:452,
  Features/Roster/MemberHistory.lua:651). I found no spot that concatenates a nil guild name.
- Roster scans: `rosterPass` (Core/Core.lua:635) only runs on `GUILD_ROSTER_UPDATE` / `PLAYER_GUILD_UPDATE`;
  with no guild the loops see `GetNumGuildMembers() == 0`. `Org.Roster()` returns `{}` (hub-extra/Org.lua:411-416).
- Misbehaviour to expect (not errors):
  - `ToggleRoster` (Core/Core.lua:814) opens the **guild finder** for a guildless player (Core/Core.lua:819-824,
    `OpenGuildFinder` at :805), never the main window. Every way in uses it: minimap left click
    (UI/Minimap.lua:181), addon compartment and LDB launcher (hub-extra/CompatLauncher.lua:18-25), key binding
    (Bindings.xml). So today a guest cannot reach Raids at all except via `/amazing open raids` or the minimap
    right-click menu.
  - `GuildFinder` lights the minimap button when a guildless client hears a guild ad (Modules/GuildFinder.lua:563-577).
    A guest raiding with hub users could see it light up.
  - The Window title shows `GetGuildInfo("player") or "Amazing Hub"` (UI/Window.lua:574): fine.
  - `Org.Save` checks a buddy against the guild roster (hub-extra/Org.lua:496-498): a guest can never name a buddy.
  - Sign-ups saved while guildless stay in `_noguild-<realm>`; if the guest later joins, they are not carried over.
- Timing risk (unverified): if `IsInGuild()` is briefly false at `PLAYER_LOGIN` for a real member, the hub boots
  that whole session on the guildless db. Upstream accepted this. A guest test built on `IsInGuild()` at login
  inherits it; re-check on `PLAYER_GUILD_UPDATE` or decide after a delay.

#### A player in ANOTHER guild

- `ResolveGuildDB` keys the db by **whatever guild** the player is in (Core/Core.lua:172-175). Nothing in the hub,
  hub-extra or GuildLedger names "our" guild (grep for a guild-name constant found none). So that guild is "the
  guild": roster, officer checks (`IsOfficer` by rank, Core/Core.lua:1088), guild-key takeover, wizard, tour, sync
  on that guild's channel, `InOurGuild` = that guild's roster (Core/Compat.lua:2340).
- An officer of the other guild has `IsOfficer() == true`: in Raids > Organisation they would see Planning, Draft,
  Raid night (hub-extra/OrgPanel.lua:409-414, 450-451) and act as an officer for that guild's own hub users.

#### GuildLedger: see section 5.

#### Proposed hook
- One predicate `AmazingHub:IsGuest()` in a new hub-extra file (e.g. `hub-extra/Guest.lua`, loaded after Org.lua):
  true when `not IsInGuild()`, or (needs an admin decision) when the guild is not ours. "Ours" needs an identity:
  either a pack constant (guild name; repo is public) or a learned value (first accepted officer's guild, per
  the plan). Cache it after login and re-evaluate on `PLAYER_GUILD_UPDATE`.
- Wrap `AmazingHub:ToggleRoster` (Core/Core.lua:814) in hub-extra: guest -> `UI:OpenWindow("raids", "organisation")`
  / toggle main; no guild finder. One wrap covers minimap, compartment, LDB and key binding.
- Wrap `AmazingHub:IsOfficer` (Core/Core.lua:1088) to return false for a guest (covers OrgPanel views,
  OrgWeek:88, officer modules). Risk: it also switches off officer behaviour of another guild's hub; that is the
  point, but needs the admin's yes.
- Add a lupa boot test with `IsInGuild() return false` that runs `OnLogin` -> `InitModules` and builds the
  Raids and Loot tabs.

---

### 2. Tabs and features

- Registry: `UI.features` / `UI.featureOrder` (UI/FeatureRegistry.lua:10-36). Entries in UI/Features.lua
  (home, roster, raids, loot, recipes, guild, bank, groups, alliance, recruitment, management, web, settings) and
  Features/Ledger/LedgerPanel.lua:195.
- The single gate is `UI:IsFeatureAllowed(def)` (UI/FeatureRegistry.lua:92-106): absent -> enabled -> start
  failure -> host of a sub-feature -> `def.condition()` (overrides `officerOnly`) -> `officerOnly`.
  It is used by the window's tabs (UI/Window.lua:65-67, 317, 418, 444, 461), the Now widgets
  (hub-extra/NowWidgets.lua:196), the Guild hub's sub-tabs (Features/Roster/RosterFrame.lua:2957), the search
  (hub-extra/SearchBox.lua:217-223, `S.TabShown`), `UI:OpenWindow` (UI/Window.lua:775). The minimap menu uses
  `VisibleFeatures("tab")` -> `AllFeatures` which reads `def.condition` too (UI/FeatureRegistry.lua:53-74,
  UI/Minimap.lua:101).
- Pack precedent: `PackTweaks.lua` hides features by setting `def.condition = never`
  (hub-extra/PackTweaks.lua:16-25). `core = true` (home, roster, settings) only makes `IsFeatureEnabled` true
  (Core/Core.lua:1352); `condition` still hides them.
- Window fallback: when the open tab is not allowed, `UpdateTabVisibility` falls back to `"home"`
  (UI/Window.lua:443-454); the narrow "watch" band also forces `"home"` (UI/Window.lua:662-671). With `home`
  hidden, `SetActiveTab("home")` returns false (UI/Window.lua:418) and the window shows **no panel**. That needs a
  patch (or keep `home` for guests).
- Raids sub-tabs: built in `CreateRaidHubPanel` with the Organisation patch (tools/rebrand-hub.py section 10,
  lines ~1032-1080; output Features/Roster/RosterFrame.lua:479-560). Hidden keys come from `AmazingHub.RaidSubsHidden()`
  (hub-extra/Org.lua:1041-1046), read once when the tab is built (Features/Roster/RosterFrame.lua:493-496). Default is
  "organisation" (Features/Roster/RosterFrame.lua:553-557). Note: all sub-panels are still **built** before filtering
  (Features/Roster/RosterFrame.lua:471-476); with no guild they should be empty, unverified.
- Organisation views: My sign-up, This week, and officer-only Planning, Draft, Raid night
  (hub-extra/OrgPanel.lua:409-414), shown by `IsOfficer()` (:431, :450-451).
- Loot: sub-tabs rule/accounts/lists/history (Features/Loot/LootWindow.lua:1256-1261), hidden through
  `AmazingHub.LootHidden("sub:<key>")` (patch tools/rebrand-hub.py:1088-1098; hub-extra/LootPack.lua:317-320).
  **Trap:** `select()` falls back to `"rule"` when the key is absent, and `select("rule")` runs at build
  (Features/Loot/LootWindow.lua:1294-1298, 1331-1332). Hiding "rule" makes `panels.rule` nil -> error in
  `builders.rule(nil)` / `p:Show()`. Either keep Rules for guests (read-only, useful) or patch the fallback to the
  first non-absent sub-tab.
- Points list: `AmazingHub:BuildLootAccounts` (Features/Loot/PointsPanel.lua:72) reads `Points:GetStandings()`
  (Features/Loot/Points.lua:260-280) = everybody. A guest gets no points data today: the points domain is an
  officer domain over GUILD only (Core/SyncService.lua:33, 304-306).
- Now page: every widget asks `allowed(...)` (hub-extra/NowWidgets.lua:196, 332, 364, 505, 537); with tabs hidden
  most disappear, but upstream cards (event, pulse, chat, ready) are placed regardless.
- Search box: tab and place rows go through `S.TabShown` (hub-extra/SearchBox.lua:200-212); member rows read the
  guild roster (:63-66, empty for a guildless guest; another guild's members for a guest in another guild).
  The "Guided tour" place row has its own action (:193-195) and starts the full tour.
- Minimap: left click = `ToggleRoster` (guild finder for guildless, see 1); right click lists visible tabs plus
  fixed entries "Guild Map", "Do I know this pug?", "Hide minimap button" (UI/Minimap.lua:101-130).
- First-run wizard: none for guildless (Features/Tour/Onboarding.lua:261); shown for a player in another guild.
- Our tour: `Tour.MaybeStart` needs `IsInGuild()` (hub-extra/Tour.lua:617-619), so no auto start for a guildless
  guest. But `Tour.Restart` (Tour.lua:660-663) via `/amazing tour`, the search row, or the Settings button has
  no guild check. The tour has no close button and steps wait for the player to click tabs
  (`done = activeTab == key`, Tour.lua:74). With those tabs hidden a guest is **stuck** until `/amazing tour skip`.
  `Tour.Seen` is account-wide (`AmazingHubDB.packTour`, Tour.lua:214-219).

#### Proposed hook
- In `hub-extra/Guest.lua`: for every feature except `raids` and `loot`, wrap `def.condition` as
  `function() if guest() then return false end return old == nil or old() end` (same pattern as
  PackTweaks.lua:22-25; applies to tabs, minimap menu, search, Now widgets in one go).
- Window: one rebrand patch so the fallback tab is `AmazingHub.HomeTab and AmazingHub.HomeTab() or HOME`
  (UI/Window.lua:451 and :663-666); guest -> "raids". Alternative without a patch: keep `home` for guests and give
  them only the "myraids" and "loot" widgets.
- Raids: extend `AmazingHub.RaidSubsHidden` (hub-extra/Org.lua:1041) to also hide sessions, audit, raidtools for a
  guest. No rebrand patch.
- Organisation: with `IsOfficer` false for guests (section 1), only My sign-up and This week show. No patch.
- Loot: extend `AmazingHub.LootHidden` for a guest: `sub:history` and `sub:lists` hidden; keep `sub:rule`
  (or patch the "rule" fallback first). Wrap `Points:GetStandings` to return only the guest's own key.
- Tour: guest -> `Tour.Restart`/`MaybeStart` run a short guest tour or do nothing; never the member tour.
- Minimap right-click: the fixed entries need a guest check (one rebrand patch or wrap of the menu init).

---

### 3. The guild key (J)

- No binding or override is set: no `SetOverrideBinding`, no `GuildMicroButton` hook (grep of AmazingHub,
  hub-extra, GuildLedger). The only key binding is the unbound `AMAZINGHUB_TOGGLE` (Bindings.xml).
- Takeover = `hooksecurefunc("ToggleGuildFrame", ...)` (Core/Core.lua:672-707). After Blizzard's toggle runs,
  it hides `GuildFrame`/`CommunitiesFrame` with `HideUIPanel` and opens the hub. It never replaces a Blizzard
  global (comment Core/Core.lua:662-671), so no taint.
- Gates inside the hook: `_suppressGuildHijack`, `InCombatLockdown()`, and
  `IsInGuild() and self:IsGuildButtonHijacked()` (Core/Core.lua:676-679).
- Setting: `settings.hijackGuildButton`, default true (Core/Core.lua:50), read by `IsGuildButtonHijacked`
  (Core/Core.lua:726-728), per guild db (`GetSetting`, Core/Core.lua:1277). Toggles: Settings
  (UI/SettingsPanel.lua:467-468), wizard (Features/Tour/Onboarding.lua:92), `/amazing guildbutton` (Core/Commands.lua:382-383).
- Guildless guest: J already goes to the game (IsInGuild false).
- Guest in another guild: J is taken over (default true in that guild's db).
- Also: an "Amazing Hub" button is attached to Blizzard's `GuildFrame` and `CommunitiesFrame`
  (Core/Core.lua:747-794). It opens the hub (`ToggleRoster`).

#### Proposed hook
- Wrap `AmazingHub:IsGuildButtonHijacked` in hub-extra: `if guest() then return false end`. The hook already
  calls it per press (Core/Core.lua:679), so no rebrand patch and no Blizzard code touched. No taint: only our
  own table is changed and the `hooksecurefunc` stays as it is.
- Optional: hide the "Amazing Hub" button on Blizzard's frames for a guest (it is ours; `:Hide()` on our own
  child button is fine, but it is created lazily in `AttachAmazingHubButton`, Core/Core.lua:747; needs a patch
  or leave it, since it opens the guest view anyway).
- Do not write `hijackGuildButton = false` into the db: the db of a guildless guest is shared by all guildless
  characters on the realm, and of a guest in another guild it is that guild's.

---

### 4. Outbound restrictions

#### What exists
- Patch "outbound guard" (tools/rebrand-hub.py:59-112) creates in Core/Compat.lua:
  - `GUILD_ONLY = { GUILD, OFFICER, PARTY, RAID, RAID_WARNING, INSTANCE_CHAT }` (Core/Compat.lua:2313-2314).
  - `InOurGuild(name)` (Core/Compat.lua:2340-2350): `C_GuildInfo.MemberExistsByName`, then `IsGuildmate`, then a
    cached roster set.
  - `AllowedOutbound(channel, target)` (Core/Compat.lua:2351-2354): any GUILD_ONLY channel, or WHISPER to
    `InOurGuild(target)`.
  - Used by `GuardedChat` (:2356-2360), `SendAddonMessage` (:2363-2364), `SendAddonMessageNow` (:2372-2373),
    `SendChatMessage` (:1492), chat whisper (:1502), and separately the mesh guard
    (Libs/LibAmzHubMesh.lua:~410-420, patch tools/rebrand-hub.py:126-139; the mesh went in cleanup C3 step 3f) and
    WhisperBox (Features/Pack/WhisperBox.lua:45-47).
- So **PARTY and RAID addon messages are already allowed outbound**. What blocks the group route is higher up:
  - `SyncService:Publish` returns nil when not in a guild (Core/SyncService.lua:191) and only sends on GUILD
    or WHISPER (`opts.target`), never PARTY/RAID (:239-240; `CommSystem:SendRaw` defaults to GUILD,
    Core/CommSystem.lua:276-277).
  - Org is registered as an **officer domain** (hub-extra/Org.lua:990), so `Validate` drops any org envelope
    not on GUILD, and from a non-officer except `answer`/`want` (Core/SyncService.lua:300-313;
    hub-extra/Org.lua:991).
  - `IsOfficerByName` reads our guild roster (Core/Core.lua:1238-1260): a guest can never verify an officer.
  - The member's own sign-up rides in the member BROADCAST (hub-extra/Org.lua:996-1012), sent only on GUILD and
    only when in a guild (Core/CommSystem.lua:533-534).
- Inbound note (existing gap): `HandleBroadcast` stores a BROADCAST from any sender on **any channel**,
  including WHISPER and PARTY (Core/CommSystem.lua:558-578), and the Org wrap then stores its `org` sign-up as
  "own" (hub-extra/Org.lua:1004-1011). Nobody sends BROADCAST outside GUILD today, but a guest route must not
  rely on it, and it should be closed.

#### (a) Guest: PARTY/RAID out, addon WHISPER to learned officers
- Group channel: allowed already by `AllowedOutbound`. Needs a send path that does not go through
  `Publish`'s `IsInGuild` bail: e.g. `SyncService:Publish(..., { channel = "PARTY"|"RAID" })` (patch: honour
  `opts.channel`, skip the guild bail for one guest domain) or a small `Org` sender calling
  `CommSystem:SendMessage(type, data, nil, prio, kind, channel)`.
- Whisper: add an allow-list for **addon** messages only. Patch `Compat.SendAddonMessage`/`SendAddonMessageNow`
  (Core/Compat.lua:2364, 2373) to `AllowedOutbound(...) or Compat.AddonWhisperAllowed(channel, target)`, where
  `AddonWhisperAllowed` is true for WHISPER to a name in a small set filled by hub-extra (officers seen in the
  group, capped, saved per guest). Do **not** widen `AllowedOutbound` itself: it also guards chat whispers
  (`GuardedChat`, Compat.lua:1502) and the WhisperBox.
- The mesh guard (Libs/LibAmzHubMesh.lua) stays as it is; the org route does not use the mesh. (The mesh itself was
  removed in cleanup C3 step 3f, 2026-12-13.)

#### (b) Member: send and receive org on PARTY/RAID
- Outbound: allowed already; needs the same `opts.channel` in Publish.
- Inbound: a new domain (e.g. `orgguest`) that is **not** an officer domain and not in `GUILD_ONLY_DOMAINS`, so
  `Validate` lets it through on PARTY/RAID/WHISPER; its handler checks the rules itself: a sign-up is accepted
  only for the sender's own key; officer-only actions (receipts, accept, points) only from a sender the
  receiver can verify (member side: `IsOfficerByName` over its roster; guest side: the learned officer set).
- The member's hub then passes it on over GUILD through the existing `relay` (hub-extra/Org.lua:963-983,
  `publish` :580-586).
- Officer -> guest replies (receipts, the guest's raids and points): the officer's hub needs the reverse allow:
  addon WHISPER to accepted guests (from `db.org`), through the same `AddonWhisperAllowed`.

#### Risks
- "Nothing leaves our guild" (HUB_AUDIT section 1) gets two holes: group channels carrying org data, and addon
  whispers to non-members. Keep them to the org guest domain and addon messages only; never chat lines.
- Spoofing: a non-guild sender on PARTY can claim anything. Accept only the sender's own sign-up; never accept
  officer actions from a sender not verified on the receiver's own roster.
- Privacy: points and plans of members must not go to guests. Send a guest only its own line and its own raids.
- Data pollution: do not use BROADCAST for guests; members' `db.members` would get non-members, and roster
  tools may then list them.
- Forever whisper throttle (issue #393, Core/WhisperQueue.lua) and `TargetOffline`/`NotInGroup` results; boss
  fight `AddOnMessageLockdown` (11). Budgets must go into `shared/schema.md` 5b (plan G2).
- Raid channel load: every hub in a 40-man raid hears every guest message; keep them small and rare.
- `IsInRaid`/`IsInGroup` are undocumented in the generated docs (see top); pick the channel as the hub does
  today (Core/Compat.lua:1686).

#### Proposed hook
- Patch 1 (Core/Compat.lua via rebrand-hub.py section 1): `Compat.AddonWhisperAllowed` hook in the two addon
  send functions only.
- Patch 2 (Core/SyncService.lua): `Publish` honours `opts.channel` (PARTY/RAID/INSTANCE_CHAT only) and lets
  one domain list (`SyncService.GROUP_DOMAINS`, filled by hub-extra) through without `IsInGuild`.
- Patch 3 (Core/CommSystem.lua:558): `HandleBroadcast` stores only when `channel == "GUILD"` (or the sender is
  `InOurGuild`). Closes the existing hole before the guest route opens.
- Everything else (domain, handlers, allow-list contents, budgets) in hub-extra/Org*.lua.

---

### 5. GuildLedger outside a guild (addon/GuildLedger)

- Load order: GuildLedger loads before the hub (`OptionalDeps: GuildLedger`, AmazingHub.toc).
  `ADDON_LOADED` -> `Store.Init`, role (member by default), every module's `OnInit` (Core.lua:207-217), each in
  `ns.Safe`.
- Comms (Comms.lua): one paced queue; sends only on GUILD via `C.SendGuild` (Compat.lua:325-331). Receives only
  `channel == "GUILD"` (Comms.lua:143-145). Not in a guild: the game answers `NotInGuild` (10); the item is
  dropped once, not retried (Comms.lua:121-126); `ns.Debug` prints only with debug on. `/gl status` would show
  "refused by the game (code 10)".
- Chat (Chat.lua:398-436): `tryInit` needs `C.GuildClubId()` (Compat.lua:104-109); with no guild it returns false
  and retries every 5 s up to `INIT_TRIES`, then stops. Periodic ticker runs `M.Sync` but `ready` stays false.
  Idle.
- Roster (Roster.lua:348-380): same pattern; idle (collectors only anyway).
- Relay (Relay.lua:478-489): tickers run; `hello` returns when `club()` is nil (Relay.lua:88-89); `sendNeeds`
  is collector-only. Idle.
- Map (Map.lua:408-413): ticker every TICK. `share` needs `club()` (Map.lua:222). **`view` does not**: with the
  world map open it queues `"V"` (Map.lua:380-390) every WATCH_EVERY; the game refuses it (NotInGuild). Harmless,
  silent, but it counts as dropped.
- Link (Link.lua:157-170): sends only when a link was requested and `club()` is set. Idle.
- Beacon (Beacon.lua:72-87): reports the hub's errors on GUILD; refused when guildless.
- Welcome (Welcome.lua): on by default; prints "Maupa's sprite wishes you ..." to **every** player 30 s after login,
  guest included, plus the MOTD if `GUILD_MOTD` fired (Welcome.lua:23-52). Not an error; a product choice.
- Kudos: only for one named character. Idle.
- Errors: none found for the guildless case.
- **Guest in another guild**: GuildLedger runs fully for that guild: the member role captures that guild's live
  chat into `GuildLedgerDB` (up to 2 000 lines / 3 days, CLAUDE.md 5.7), says hello, shares map positions and
  error reports on that guild's addon channel (prefix "GuildLedger"). Nothing reaches our collectors, but it
  stores a foreign guild's chat on the guest's PC and talks on its channel.

#### Proposed hook
- GuildLedger needs the same "guest" answer, and it loads first. Put the "our guild" identity where both can read
  it: e.g. `ns.Store` keeps the accepted guild (or a pack constant), exposed through `GuildLedgerAPI`
  (API.lua) for the hub.
- When guest: `Chat`, `Relay`, `Map`, `Link`, `Beacon` do nothing (one early return in each `OnInit` or in
  `Comms.OnInit` plus `Chat.tryInit`), and `Welcome` says nothing (admin's choice).
- Guildless needs no change for correctness; only `Map.view`'s refused "V" (Map.lua:387) is worth a `club()` check.

## Part B: sign-ups, transport, solver, loot, archive
Read-only audit, 2026-12-06. Paths are relative to the repo root. `hub-extra/X.lua` is copied to
`addon/AmazingHub/UI/X.lua` by `tools/rebrand-hub.py`; line numbers below are from `addon/hub-extra/`.

API marks: **[doc]** = in `vendor-ref/wow-ui-source` (forever) `Blizzard_APIDocumentationGenerated`;
**[ui]** = not documented, but called by Blizzard's own UI code in vendor-ref; **[hub]** = already called by
the hub in game; **[unverified]** = none of these. Only [doc] items are safe by CLAUDE.md rule 10.1.

---

### 1. Sign-up record and keys

**Key.** A sign-up is keyed by a member key `"<Name>-<Realm>"`.
- Own key: `Org.MyKey()` = `GetPlayerKey(Compat.PlayerName(), GetRealmName())` (Org.lua:394-399).
- On Forever `GetPlayerKey` puts this client's realm on any name (Core/Utils.lua:320-328), and
  `LocalMemberKey` rebuilds every key that arrives in a payload from the name before the first hyphen
  (Core/Utils.lua:492-497). So a guest key looks exactly like a member key. Nothing in the key says "guest".
- Roster keys: `Org.Roster()` reads `GetGuildRosterInfo` and keys by `KeyOfRosterName` (Org.lua:409-434).
- `guildDbKey()` (Org.lua:319-324) finds the key of `AmazingHub.db` inside `AmazingHubDB`. It is used only to
  mirror the account's own sign-ups into `AmazingHubDB.orgMine[<guild db key>]` (Org.lua:325-347).

**Where `AmazingHub.db` comes from.** `ResolveGuildDB` (addon/AmazingHub/Core/Core.lua:169-235):
in a guild, `"<Guild>-<Realm>"`; with no guild, `"_noguild-<Realm>"`, shared by every guildless character on
the account and realm. So:
- A guildless guest gets `db.org` inside `_noguild-<Realm>`. `Org.DB()` works (Org.lua:289-307).
- A guest who is in **another guild** writes into that guild's `db.org`. If that guild also runs the pack, its
  own officers would get the sign-up through the member broadcast (`Org.Outgoing`, Org.lua:545-552, wired into
  `DataCollector:GetBroadcastData`, Org.lua:996-1006). That is a leak into the wrong guild.

**Validation.** `Org.Validate(rec)` (Org.lua:135-176) checks only the record's fields: `v, at, ok, r, l, s, n,
w, d, b, off`. It does not look at the key or the roster. Unknown plain fields (≤ 8, text ≤ 60) are kept
(`keepFuture`, Org.lua:117-133). So a guest flag inside the record (e.g. `g = true`) would pass through older
clients untouched.

**Saving (own).** `Org.Save(fields)` (Org.lua:480-520):
- needs `Org.DB()` and `Org.MyKey()`; checks `UnitLevel("player")` against `cfg.minLevel`;
- the buddy `b` must be on the guild roster: `Org.FindMember` (Org.lua:437-448). **A guest can never name a
  buddy** (the roster is empty or the wrong guild's).
- stores into `db.mine`, mirrors, calls `Org.Store(key, rec, "own", …)`, then rebroadcasts member data
  (`SetMyRoles` / `BroadcastMyData`). `BroadcastMyData` returns at once when `not IsInGuild()`
  (Core/CommSystem.lua:533-534), so a guildless guest's sign-up goes nowhere today.
- `Cfg()` uses the officers' `cfgDoc` (Org.lua:274-285). A guest never gets it, so it uses defaults
  (`minLevel` default). Fine for G1, but the level rule may drift from the guild's.

**Storing and receiving.**
- `Org.Store(key, rec, src, by)` (Org.lua:462-477): validate, `Org.Newer` (Org.lua:240-244), keep
  `{ rec, src, by, got }` in `db.signups[key]`. An officer queues a receipt (`pendingSeen`) for each fresh one.
- `Org.ReceiveOwn(key, rec, level)` (Org.lua:571-579): from a member broadcast (`BC`, GUILD). Level from
  `Org.Roster()[key]`, else the broadcast's own `level`.
- `onRelay` (Org.lua:589-606): officers only; up to `RELAY_MAX` = 60 entries `{ k, r }`; key via
  `LocalMemberKey`; a key **not on the roster passes** (the level check only runs when `m` exists). So once a
  guest sign-up is in one officer's `db.signups`, the existing officer relay (`SendRelay`, Org.lua:963-984;
  `SendAllSignups`, Org.lua:849-861) spreads it to every officer with no change.
- `onSeen` (Org.lua:608-626): receipts `{ k, a }`, ≤ 20 per message, over GUILD. A guest never hears them.
- `Org.StatusLine` (Org.lua:555-566) reads `db.receipts[key]`.

**What breaks for a key not on the roster.**
| Place | Today | Effect for a guest |
|---|---|---|
| `OrgPool.Build` (OrgPool.lua:54-55) | `not m` → `gone`, "not in the guild" | never in the pool; counted as "gone from the guild" (OrgPlanning.lua:241-242) |
| `Org.IsStale` via `m.seen` (OrgPool.lua:58) | roster last-seen | no `seen`: needs `e.got` instead |
| class, level (OrgPool.lua:67-69) | from roster | no class/level: the relay must carry them |
| ilvl (OrgPool.lua:65-69) | `db.members[key].avgIlvl` | 0 (only affects `balance`) |
| buddy (`FindMember`, `nameToKey`) | roster only | a guest cannot name one; a member cannot name a guest |
| `Night.Missing` (OrgNight.lua:52-65) | `online` from roster | a guest is always "offline", so `ToInvite` (OrgNight.lua:68-72) never asks them |
| `LP.InGuild` (LootPack.lua:124-131) | roster | correctly says "outsider" (wanted) |
| hubdata `member_of(key)` | name before the hyphen | works; no guest marker (section 5) |

**Where a guest flag and an accepted list can live.** The officers' documents are the model:
`{ rev, at, by, v }`, newest wins by `Org.DocNewer` (Org.lua:645-652), written by `Org.WriteDoc`
(Org.lua:712-723), received by `onDoc` (Org.lua:743-766, officer sender only), asked for with `digest`/`want`
(Org.lua:793-846, 895-915). `leads` (a set of keys, `ValidateLeads` Org.lua:679-688, `LEADS_MAX` 200) is the
closest fit.
- Careful: `onDoc` treats every kind that is not `cfg` or `stats` as `leads` (Org.lua:753-760). A new kind needs
  its own branch.
- The "waiting" state need not be a document: a guest sign-up held by an officer whose key is not on the roster
  and not in the accepted list is "guest, waiting". The source can be marked in the held entry (`src = "guest"`,
  `via = <member who bridged>`), next to `src = "own"|"relay"`.

**Sizes and budgets (shared/schema.md 5b).** `org` field in `BC`: about 75 B on the wire. `relay`: 60 sign-ups ≈
2 KB ≈ 9 chunks. `seen`: ≤ 20 keys, ≤ 1/min per officer. `digest`: 1 message. `want`: ≤ 1 per 5 min per
client per kind. `cfg`/`leads`: 1-2 messages. SyncService chunks are 230-byte parts, 0.1 s apart, through
ChatThrottleLib. A single guest sign-up in an SV envelope (id, av, dom, act, ts, pv, src + record + class +
level) should compress to one or two chunks (estimate, not measured).

#### Proposed hook
- Keep a guest's own sign-up **outside** `db.org`: e.g. `AmazingHubDB.guest[<our guild name>] = { mine, receipts,
  officers, plan, points }`. Never add it to `Org.Outgoing` (no leak into the guest's own guild).
- Guest save: a `Org.SaveGuest` beside `Org.Save` that skips `FindMember` (no buddy, or free text not checked)
  and does not broadcast `BC`.
- Officers: store a bridged guest sign-up with `Org.Store(key, rec, "guest", via)` plus `cls`, `level` in the
  held entry (not in `rec`), so `onRelay` and `SendAllSignups` carry it on unchanged. Relay entries `{ k, r }`
  would need `c`/`lv` added for other officers to know class and level.
- New officers' document `guests` (`Org.KINDS.guests`, its own `onDoc` branch, `ValidateGuests`, `rev("guests")`
  in `Org.Digest` and `onDigest`). `v = { [key] = { c = class, by = officer } }` or simply `[key] = true`.
- `OrgPool.Build`: `not m` and accepted → a guest pool entry (`guest = true`, class/level from the held entry,
  stale by `e.got`); `not m`, not accepted, `src == "guest"` → a new list `waiting` ("guest, waiting").

---

### 2. Transport

**Layers.**
1. `Compat.SendAddonMessage(prefix, text, channel, target, prio)` (Core/Compat.lua:2363-2367): first
   `Compat.AllowedOutbound`, then a queue through ChatThrottleLib (Compat.lua:2213-2224). In a chat lockdown
   (`C_ChatInfo.InChatMessagingLockdown`, Compat.lua:2164-2166) or result 11 the message is **held** (max 200,
   2 s poll, Compat.lua:2160-2211); channel throttle → retries 1/2/4/8 s; secret arguments refused
   (Compat.lua:2227-2238).
2. `Compat.AllowedOutbound` (Compat.lua:2351-2354): GUILD, OFFICER, PARTY, RAID, RAID_WARNING, INSTANCE_CHAT
   always pass (`GUILD_ONLY`, Compat.lua:2313). WHISPER only to `Compat.InOurGuild(target)` (Compat.lua:2340-2350:
   `C_GuildInfo.MemberExistsByName` [doc], `IsGuildmate`, roster names). **A guest cannot whisper an officer and
   an officer cannot whisper a guest**: the call returns silently.
3. `CommSystem:SendMessage(msgType, data, target, priority, kind, channel)` (Core/CommSystem.lua:210-251):
   `"<type>:<data>"` → LibDeflate → `S:` single (≤ 250) or `M:<id>:<i>:<n>:` chunks; with `target`, a WHISPER
   through `WhisperQueue` (Core/WhisperQueue.lua; on Forever ~15 parts/min, all parts of a message together,
   CommSystem.lua:236-241, 254-263); else `channel or "GUILD"` (CommSystem.lua:265-279). A `channel` argument of
   `"PARTY"`/`"RAID"` already works through `SendRaw`.
4. `SyncService:Publish(domain, action, data, opts)` (Core/SyncService.lua:190-244): envelope
   `{ v=2, id, av, dom, act, ts, rev, pv, src, data }`, LibSerialize, CommSystem type `SV`; `opts.target` →
   WHISPER. **Returns nil at once when `not IsInGuild()`** (SyncService.lua:191): a guildless guest cannot
   publish anything. A guest in another guild would publish to **that** guild.
5. Receive: one `CHAT_MSG_ADDON` frame (CommSystem.lua:50-61) for prefix `AmazingHub.PREFIX`;
   `OnMessageReceived(msg, channel, sender)` (CommSystem.lua:323-…) reassembles and dispatches with the channel.
   `SV` → `SyncService:OnEnvelope(sender, raw, channel)` (SyncService.lua:267-294) → `Validate`
   (SyncService.lua:300-317): an `OFFICER_DOMAINS` domain (`org` is added there by Org.lua:990) is accepted
   **only over GUILD** and only from `IsOfficerByName(sender)`, unless the action is in `MEMBER_ACTIONS[dom]`
   (`org = { answer, want }`, Org.lua:991) or `RANKED_ACTIONS`. `IsOfficerByName` →
   `HasRankUpToByName` returns false when `not IsInGuild()` (Core/Core.lua:1238-1246).

**Sender checks in Org.** `officerSender(sender)` = `IsOfficerByName` (Org.lua:692-694), used by `onDoc` and
`onDigest`. `onRelay` and `Org.Store`'s receipt queue check `IsOfficer()` of this client. Handlers never see
the channel; the GUILD rule lives in `SyncService:Validate`.

**Consequences for the plan.**
- A member's hub cannot simply re-publish the guest's record as `org/relay`: `relay` is not a member action, so
  every officer's `Validate` drops it (SyncService.lua:305-311).
- Nothing guest-facing can use domain `org`: a guest's client drops any `org` envelope that is not over GUILD,
  and drops officer actions because it has no roster.
- Existing precedent for the group channel: LootMaster sends on prefix `AmazingHubLM` over `"RAID"`
  (Features/Loot/LootMaster.lua:43, 1929-1933) and accepts only `RAID`/`RAID_LEADER` (LootMaster.lua:1456).
- Existing exposure (not new): `HandleBroadcast` (CommSystem.lua:558-578) stores a `BC` from **any** channel;
  `DataCollector:StoreReceivedData` checks only name and class. A stranger in the group or a whisperer can
  already put a member record in. A guest bridge on the same prefix would make PARTY/RAID traffic on that prefix
  normal; a **separate prefix** keeps the legacy dispatch out of it.

**Telling who is in our guild (verified only).**
- `UnitIsInMyGuild(unit)` → bool **[doc]** (UnitDocumentation.lua:2087). On a member's hub: for each
  `party1..4` / `raid1..40`, false = not in my guild = a possible guest. Arguments `AllowedWhenUntainted`.
- `C_GuildInfo.MemberExistsByName(name)` → bool **[doc]** (GuildInfoDocumentation.lua:236), already used by
  `Compat.InOurGuild`.
- `IsPlayerInGuildFromGUID(playerGUID)` → `IsInGuild` **[doc]** (UnitDocumentation.lua:435). The doc does not
  say "my guild" or "any guild": **meaning unverified**.
- `UnitGUID`, `UnitClass`, `UnitLevel` **[doc]**; `Compat.UnitIdentity(unit)` **[hub]**; `Compat.GroupRoster`
  (Compat.lua:1682-1706) uses `GetNumGroupMembers` and `IsInRaid` **[ui]** (Blizzard_LFGVanilla_Listing.lua,
  GroupLootFrame.lua). `IsInGroup` **[ui]**. `GetRaidRosterInfo`: **not found** in vendor-ref; the hub does not
  need it.
- `GetGuildInfo(unit)`: Blizzard calls `GetGuildInfo("player")` (TabardFrame.lua) **[ui]**; for another unit
  (`"party1"`) it is **unverified**. If it works it would let a guest read the member's guild name and rank
  index; until tested, a guest can only take the guild name from what the member's hub says.
- `CHAT_MSG_ADDON(prefix, text, channel, sender, …)` **[doc]** (ChatInfoDocumentation.lua:803-810), not secret.
- `C_ChatInfo.SendAddonMessage(prefix, message, chatType?, target?)` **[doc]** (ChatInfoDocumentation.lua:516-533):
  `chatType` is a cstring "ChatType, defaults to SLASH_CMD_PARTY"; the doc does not list the values. GUILD and
  WHISPER are measured in game by the hub; RAID by LootMaster **[hub]**; PARTY: **not yet measured on Forever**.

**How a guest learns officer names.** No API tells a guest another guild's ranks. Options:
1. The member's hub answers the guest's hello on the group channel with its guild name and the officers it sees
   online (roster rank ≤ `officerMaxRank`, `IsOfficerByName`). Trust = trust in that member.
2. An officer's receipt arrives by WHISPER; the server sets `sender`, so the name is real. The guest keeps
   every officer that answered it ("officers seen").
Both are trust-on-first-use. A false "officer" can only receive the guest's own sign-up and send the guest a
fake receipt; an officer still has to accept the guest.

**Minimal group bridge (sketch).**
- New prefix, e.g. `AmazingHubGst` (≤ 16 chars; `C_ChatInfo.RegisterAddonMessagePrefix`, verified in CLAUDE.md
  5.7), its own small module; messages are SV-style serialized tables through `CommSystem:SendMessage` with
  `channel = "PARTY"|"RAID"` or `target` (or a tiny copy of its framing). Accepted channels: PARTY, RAID,
  WHISPER only; never GUILD.
- Guest → group (`gsu`): `{ g = <our guild name as learned>, rec, c = class, lv = level }` on save, on joining a
  group, and on a member's hello; ≤ 1 per 5 min unchanged. `IsInGroup()`/`IsInRaid()` pick PARTY or RAID.
- Member's hub (in guild, any rank) on `gsu` over PARTY/RAID: check the sender's unit is in my group and
  `UnitIsInMyGuild(unit) == false`; check `g` is my guild; forward over GUILD as a new member action
  `org/guest` (`MEMBER_ACTIONS.org.guest = true`): `{ k = <guest key>, r = rec, c, lv }`. One member forwards
  (random 1-5 s wait, stand down if another member's forward is heard, as `FireWant`/`QueueAnswer` do).
  Then answer the guest on the group channel: `{ g = guild, o = { officers online } }`.
- Officers on `org/guest`: `Org.Store(key, rec, "guest", sender)` with class/level; it then rides the normal
  officer relay.
- Officer → guest by WHISPER (one officer: the one who stored it fresh from `org/guest`, or the one the guest
  whispered): receipt `{ k, a = rec.at }`, the guest's seats of the published week(s) and answers, the guest's
  points (section 4). ≤ 1 per guest per 10 min, plus on change.
- Guest → officer by WHISPER: later changes, raid answers ("I'll be there"/"Can't make it"), "what is my plan".
  The officer handles an answer with `Plan.TakeAnswer(week, raidId, key, a, t)` (OrgPlan.lua:503-514) for
  `key = LocalMemberKey(sender)` and republishes as its own action, since `onAnswer` keys by the GUILD sender
  (OrgPlan.lua:539-544).
- `Compat.AllowedOutbound`: a narrow exception for WHISPER on the guest prefix only: guest → names in its
  learned officer list; officer → keys in `db.signups` with `src == "guest"` or in the `guests` document.
  Nothing else changes (chat lines stay guild-only).
- `SyncService:Publish` must not be used by a guest (it returns nil when guildless, and posts to the wrong guild
  when in another). The bridge sends with `CommSystem:SendMessage(..., channel)` or its own send.

**Throttling and lockdown.** Every path ends in `Compat.SendAddonMessage` → held during a chat lockdown (a boss
fight), ChatThrottleLib for GUILD/PARTY/RAID, `WhisperQueue` for whispers on Forever (about 15 parts a minute,
shared with all hub whispers). A guest message of 1-3 chunks is cheap; the risk is officer fan-out to many
guests by whisper: keep it to answers and changes, never periodic for all guests.

#### Proposed hook
- New file `hub-extra/OrgGuest.lua`: prefix, `CHAT_MSG_ADDON` frame, the three handlers (guest side,
  member bridge, officer side), its own budgets.
- `Org.lua` `wire()`: `SS.MEMBER_ACTIONS.org.guest = true`; `Org.Handlers.guest = onGuest` (officers only act).
- `Compat.AllowedOutbound(channel, target, prefix)`: allow WHISPER for the guest prefix to a list that
  `OrgGuest` owns (`Compat.GuestPeers`). Patch in `rebrand-hub.py`/hub-extra, not by hand in AmazingHub.
- New rows in `shared/schema.md` 5b before code: `gsu`, bridge answer, `org/guest`, officer→guest `gme`,
  guest→officer `gans`/`gask`, with sender, when, priority, worst case.

---

### 3. Solver

**Flow.** `Plan.PoolFor(week)` (OrgDraft.lua:31-40) → `Pool.Build(signups, Org.Roster(), db.members,
Org.Leads(), cfg, keys, now)` (OrgPool.lua:37-77) → pool entries `{ id, name, cls, roles, lead, offered, sizes,
max_nights, avail, ilvl, level, satout, buddy, rec }` → `Pool.SolverSettings(cfg)` (OrgPool.lua:151-164) +
`players`, `mode`, `last`, `pins`, `seed` → `Solver.Start(input)` (OrgDraft.lua:43-60; OrgSolver.lua:632-667).

**How seats are assigned.** `prepare` (OrgSolver.lua:462-523) makes players; `solve` (525-536) goes size by
size (40, 20, 10); `solve_size` (296-334) builds a roster for each night and keeps the best `viable()` one
until none is viable; `build_roster` (197-268): lead first, tanks to minimum, healers, then the rest by
`seat_score` (176-195). `Roster:viable()` (156-159) = has a lead, `#members ≥ minFill × size`, ≥ 1 tank and ≥ 1
healer. `balance` (357-414) swaps same-role players between same-size raids by ilvl. `plan_value` (440-458)
picks the best of the tries. `solve_repair` (538-560) for "keep groups".

**The rule to keep.** Raids 10: a raid is published only with the minimum filled **from the guild**; Raids 11:
guests only fill what the guild cannot. Today `viable()` counts every member of the roster, so if guests were
just added to the pool, a guest could (a) take a seat a member wanted, (b) make a raid viable that the guild
alone could not, (c) be chosen as lead, (d) be swapped by `balance`.

**Smallest change: a second pass after the members' plan.**
- `prepare`: split `input.players` into members and `input.guests` (or `p.guest = true`).
- `solve` / `solve_repair`: unchanged, members only. Then, per size, for each raid built, a new
  `fill_guests(ctx, guests, r)`: while `r:room(role)` for a role a guest has, add the guest with the best
  `seat_score` (same `eligible`: size, night, max nights; not as lead). No new raids from guests.
- Run it after `balance` so guests are never swapped; `plan_value` counts guest seats (or not; either way
  identical for guest-free fixtures).
- `result` (581-621): mark guest seats (`seats[i].guest = true`); `why_not` for a guest can say "only seats the
  guild cannot fill"; `backups` (606-619) lists members only, guests in a list of their own (so a "Put in" of a
  backup prefers members).
- With no guests in the input the pass does nothing, so the 30 parity fixtures stay identical
  (`addon/tests/test_hub.py:1178-1190`, `tools/roster-sim/sim.py fixtures`). The Python prototype
  `tools/roster-sim/solver.py` needs the same `fill_guests` after `solve()` (line 305) and in `solve_repair`
  (line 355), plus guest players in `sim.py` and fixtures with guests so the parity test covers the pass.
- A "large penalty" instead (e.g. `seat_score - 1000` for a guest) is smaller in lines but wrong: `viable()`
  and `minFill` would still count guests, and a guest lead could open a raid. Not recommended.

**OrgPlan / OrgNight with guests.**
- `Plan.Check` (OrgPlan.lua:89-…), `Plan.Candidates` (316-361), `Plan.Mine` (588-…) work on keys; they need the
  guest entries from `PoolFor`, and `Plan.Check` should count the fill percentage without guests.
- `Night.Missing` (OrgNight.lua:52-65): `online` from `Org.Roster()`, so a guest is never in `ToInvite`. Fix:
  online = in my group, or heard on the guest channel in the last N minutes; or always list guests for a click.
- `Night.Close` (OrgNight.lua:169-185): `came` by `Compat.InGroup(GroupRoster(), key)`; works for guests (keys
  built the same way, Compat.lua:1682-1706).
- `Night.Roster` (OrgNight.lua:37-48) builds the stepper's roster by name; the hub's stepper may check guild
  membership before inviting (`CompanionImport:CanInvite`, wrapped at OrgNight.lua:206-219): **not checked**.
- Calendar: `Plan.Publish` → `Plan.SyncEvents` (OrgPlan.lua:410-436) creates **the hub's own** events
  (`AmazingHub.Calendar:Create`, Features/Raids/Calendar.lua:482), synced in domain `event` over GUILD; a guest never
  receives them. The game's calendar event is made from a click through `GameCalendar` →
  `Compat.CalendarCreateGuildEvent` (Compat.lua:2546-2560: `C_Calendar.CreateGuildSignUpEvent`, `AddEvent`).
  API: `C_Calendar.EventInvite(name)` **[doc]** (CalendarDocumentation.lua:365-373), `CanSendInvite` **[doc]**,
  `CreatePlayerEvent` **[doc]**, `MassInviteGuild` **[doc]**. Whether a non-member can be invited to a **guild
  sign-up** event is **not documented**; `CalendarErrorType.NotInGuild = 9` exists (CalendarConstants…:44) and
  may be the answer. **Unverified; needs a game test.** Do not plan on calendar invites for guests; show their
  raids in the guest hub.

#### Proposed hook
- `OrgPool.Build`: guests into `out.guests` (or `pool` with `guest = true`); `out.waiting` for not accepted.
- `OrgSolver`: `fill_guests` after `balance`; `ctx.guests` separate from `ctx.players`; mark guest seats;
  guests never lead; no effect when there are no guests.
- `tools/roster-sim/solver.py`: the same function; `sim.py` fixtures with guests; extend the parity test.
- `Plan.Check`: fill percentage from member seats only. `Night.Missing`: guest online from the group.

---

### 4. Loot

**Outsiders today.**
- Pack defaults (LootPack.lua:15-30): `floor = -30` members, `floorOutside = 0` outsiders, `startingPoints = 30`.
- Members' floor: a `points` filter on the pack rule, `min = floor + 1` (LootPack.lua:108-116).
- Outsiders: `LP.InGuild(name)` (LootPack.lua:124-131) = key on `Org.Roster()`; while the roster is empty it says
  "member" (milder). `LootRule:AnswerFor` is wrapped (LootPack.lua:185-198): an outsider below
  `floorOutside + 1` is blocked. `LootMaster:RegisterRollNow` names the candidate (LootPack.lua:176-184).
  This already works for a guest **at roll time on the loot master's client**; nothing on the guest's side.
- Loot messages already use the group channel (prefix `AmazingHubLM`, RAID, LootMaster.lua:1929-1933, 1456), so a
  guest with the pack can answer rolls today (not checked in game).

**Points accounts.** `Points:KeyOf(name)` = `GetPlayerKey(name, GetRealmName())` (Features/Loot/Points.lua:249-252);
`Points:Get(key)` = `standings[key].current` or `startingPoints` (Points.lua:254-257). So a guest with no entry
shows 30. `Points:OnBossKill` (Points.lua:653-677) and `AwardRaidGroup` (585-609) pay **everyone in the raid**,
guests included (key from `UnitIdentity`). Points sync is domain `points` (an officer domain, GUILD only,
`publishDelta`, Points.lua:376). Loot 7 (one balance per player through alt links, L5) does not reach guests:
no alt links, so a guest's balance is per character.

**What a guest needs to see own points.** Officer → guest (WHISPER, on the guest prefix):
`{ k = key, p = Points:Get(key), at = server time, last = up to 5 recent entries { t, d (delta), r (reason) } }`
from `Points:GetLog` filtered to the key, ≤ 1 chunk or 2. Sent with the receipt, after a raid night the guest
was in, and on the guest's ask (≤ 1 per 10 min). The guest shows it read-only with its time ("as of …").

#### Proposed hook
- `OrgGuest` officer side: a `PointsFor(key)` that reads `Points:Get` and the log; sent with the weekly plan
  answer.
- Guest hub: Loot > Points shows only that line (G1).
- Consider `LP.InGuild` true while a guest's own roster is empty: on a **guest's** client the "unknown = member"
  default is wrong only for display, not for rolls (the loot master decides).

---

### 5. Archive (companion and bot)

- `companion/guildledger/hubdata.py`: `rows_from_hub` (lines 128-200) reads `org.signups` of every hub guild DB
  that `match_guild` maps to our guild (`import_hub`, 326-337). Sign-up rows: `member = name_of(key).lower()`,
  `name`, `at`, `off`, `rec` whole (183-188). Table `raid_signups(guild, member, name, at, off, rec, uploaded,
  PRIMARY KEY(guild, member))` (50-53); `_merge_signup` newer `at` wins (287-297).
- A guest held by an officer is simply another row: it archives with no change. Nothing marks it as a guest,
  and a guest and a member with the same first part of the name (cross-realm namesakes) would share a row.
- `_noguild-<Realm>` DBs are not matched to our guild, so a guest collector's own data is skipped (fine).
- Plans (`raidplan`) and stats (`raidstats`) carry keys only; guest seats archive as they are. A `guest` mark on
  seats (section 3) would be kept, since plans are stored whole.
- The bot's Discord sign-up (`bot/guildledger_bot/community/signup.py:166-260`) is for `members.in_guild = 1`
  only: guests cannot sign up from Discord (matches the plan; say so in the guides).
- Loot rows: points by key; guests already appear as any key.

#### Proposed hook
- No schema bump needed if the guest mark rides in data kept whole: e.g. held entry `src = "guest"` copied into
  the row, or the `guests` document as a new row type `raidguests` (`rev, at, by, guests JSON`, one per guild,
  higher `(rev, at)` wins), like `raidstats`. A new row type needs a row in shared/schema.md 8, `ROW_TYPES`,
  `ensure`, `pending`, `mark_uploaded`, the bot's ingest, and "deploy the bot first".
- Optional: `raid_signups.guest INTEGER` (from `src == "guest"` or not in `members`); that is a table change, so
  shared/schema.md first.

---

### Open questions for the admin

1. A guest who is in **another guild**: allowed? If yes, the guest store must live outside that guild's DB
   (proposed), and the guest's hub must never publish to its own guild.
2. Guest buddy: may a guest name a buddy (free text, not checked), and may a member name a guest?
3. May a guest be a raid lead? (Proposed: never.)
4. Do guests count toward Raids 12 (six classes in a 10)? Proposed: no; class balance from members only.
5. Should "guest, waiting" sign-ups expire if no officer accepts them (e.g. 14 days)? And can an officer
   reject/remove a guest (a tombstone in the `guests` document)?
6. Trust: is "the member's hub says these are officers" enough for a guest, or should guests only trust
   officers who whispered them a receipt?
7. Points for guests: per character (no alt links). OK? Should guests earn boss-kill points automatically
   (they do today) and pay the same price?
8. Calendar: is it fine that guests get no game-calendar invite until we test whether a guild sign-up event
   takes a non-member (`C_Calendar.EventInvite`, error `NotInGuild`)?
9. Cross-realm: can a guest come from another realm on Forever? Keys drop the realm (`LocalMemberKey`), so two
   players with the same name on two realms would collide.
10. Archive and Discord: should guest sign-ups and guest seats be posted/archived like members', marked
    "guest"? Privacy note for guests (their sign-up is stored by our officers and collectors).

### Things to measure in game (G2)
- `C_ChatInfo.SendAddonMessage` with `"PARTY"` on Forever (RAID is used by LootMaster).
- `GetGuildInfo("party1")` / `("raid1")` on Forever: guild name and rank index of another unit?
- `IsPlayerInGuildFromGUID`: "my guild" or "any guild"?
- Addon WHISPER between two characters of different guilds (and guildless) on Forever: delivered? same
  WhisperQueue pacing?
- `C_Calendar.EventInvite(<non-member>)` on a guild sign-up event.
