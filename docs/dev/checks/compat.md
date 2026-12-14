# In-game checks: Hub, other addons (Compat)

Run these and paste the results back to Claude Code. Use BugSack/BugGrabber (or `/console scriptErrors 1`) so
Lua errors are visible. When every check of a round has passed, the round moves to
[archive/checks-done-2026.md](../archive/checks-done-2026.md); the list of all check files is
[README.md](README.md). Check ids are not unique across files: name the round with the id.

## Other addons K3 and K4: guards, black box, self-repair, error reports (2026-11-30) — with the lab round

Install as usual (`.\tools\install.ps1 -Copy`, `/reload`). Turn on the developer addon for K-2 and K-3.

| # | Do | Expect |
|---|---|---|
| K-1 | `/amazing compat` (or Settings > Data > Other addons > Report for Discord) | a window with a copy box: versions, the loaded addons with versions, "Stepped back: nothing", errors recorded | yes
| K-2 | `/amazing compat test chattag` three times within a minute (developer addon), then open the hub | no chat line at the moment it happens; the footer says "1 off"; one line on opening the hub; `/amazing compat` says "Tag in front of guild chat lines ... failed 3 times"; guild chat lines have no tag | yes
| K-3 | Settings > Data > Other addons > Try every feature again | the tag is back; the footer has no "off" |yes
| K-4 | with EllesmereUI (its Blizzard skins) or ClassicUI Forever loaded: press the guild key | Blizzard's (or their) guild window opens and stays; no error; `/amazing compat` names the reason; the hub opens by `/amazing`, its key binding, the minimap button and the addon compartment (the list under the minimap's addon button) | it works Amazing Hub 0.7.0, GuildLedger 0.7.0, client 1.60.1.71139, enUS
Addons loaded (31, set 05e9abdb): !BugGrabber v12.1.1, AmazingHub 0.7.0, AmazingHubDev 1, AtlasBIStooltips 1.0.1, AtlasLootClassic Forever 1.60.1, AtlasLootClassic_Data Forever 1.60.1, AtlasLootClassic_DungeonsAndRaids Forever 1.60.1, BugSack v12.1.9, CraftersJournal 0.73.0, Details #Details.20261124.15450.172, DungeonNav 1.9.1, EllesmereUI 9.9.6, EllesmereUIActionBars 9.9.6, EllesmereUIAuraBuffReminders 9.9.6, EllesmereUIBags 9.9.6, EllesmereUIBlizzardSkin 9.9.6, EllesmereUIChat 9.9.6, EllesmereUICooldownManager 9.9.6, EllesmereUIDamageMeters 9.9.6, EllesmereUIDataBars 9.9.6, EllesmereUIForeverEssentials 9.9.6, EllesmereUIMinimap 9.9.6, EllesmereUINameplates 9.9.6, EllesmereUIQoL 9.9.6, EllesmereUIQuestTracker 9.9.6, EllesmereUIQuickdraw 9.9.6, EllesmereUIRaidFrames 9.9.6, EllesmereUIResourceBars 9.9.6, EllesmereUIUnitFrames 9.9.6, ForeverDungeonJournal 2.1.9, GuildLedger 0.7.0
Stepped back: Guild key opens Amazing Hub (now: off), because EllesmereUI restyles Blizzard's guild window: it is left alone instead of being swapped
Errors recorded: 1 kinds
[ffba9e30] chattag ×3, 0.7.0, last 2026-11-30 23:10
  compat test: a made-up error in chattag
    [Interface/AddOns/AmazingHub/UI/CompatGuard.lua]:289: in function 'Command'
    [Interface/AddOns/AmazingHub/Core/Commands.lua]:403: in function <Interface/AddOns/AmazingHub/Core/Commands.lua:213>
    [tail call]: ?
    [Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua]:271: in function 'ParseText'
GuildLedger: 0 error(s) this session; heard from members: 0
| K-5 | with a panel addon that shows LibDataBroker launchers (e.g. an info bar) | an "Amazing Hub" entry that opens the hub | what do you mean with that?
| K-6 | as a member with an error (K-2 on a second account), wait 5 minutes; on the collector `/gl status` | "Addon error reports: ... heard 1 from members, kept 1 for the Discord report"; after the companion's upload the next daily `#gl-ops` report lists the signature with "1 member" | ill test that later with others
| K-7 | with `/amazing debug` on, K-2 again | BugSack (or the game's error window) shows the error as well | 5x LUA_WARNING: AtlasLootClassic_Data/AtlasLootClassic_Data_Forever.toc:35 Error loading AtlasLootClassic_Data/source-tbc.lua
from bugsack

Result: (pending)
