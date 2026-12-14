-- Other addons, K3/K4 (docs/dev/archive/compat-instructions.md 9): the guards in the real Core/Core.lua and
-- Core/Compat.lua
-- (our patches, docs/dev/archive/HUB_PATCHES.md), the black box (Features/Compat/CompatGuard.lua), the self-repair ladder
-- (Features/Compat/CompatLadder.lua) and the launcher (Features/Compat/CompatLauncher.lua), on a stubbed client.
-- Run by addon/tests/test_hub_compat.py with ADDON = the AmazingHub folder.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

-- ── The client ───────────────────────────────────────────────────────────
local clock, timers = 1000, {}
function GetTime() return clock end
function GetServerTime() return 1794500000 + clock end
function time() return GetServerTime() end
C_Timer = {
  After = function(delay, fn) timers[#timers + 1] = fn end,
  NewTicker = function(_, fn) timers[#timers + 1] = fn; return { Cancel = function() end } end,
}
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
local frames = {}
function CreateFrame()
  local f = { scripts = {} }
  function f:RegisterEvent() end
  function f:SetScript(k, fn) self.scripts[k] = fn end
  function f:GetScript(k) return self.scripts[k] end
  frames[#frames + 1] = f
  return f
end
local hooks = {}
function hooksecurefunc(name, fn) hooks[name] = hooks[name] or {}; table.insert(hooks[name], fn) end
function HandleModifiedItemClick() end
function GetBuildInfo() return "1.60.1", "71139", "", 16001 end
WOW_PROJECT_BURNING_CRUSADE_CLASSIC, WOW_PROJECT_ID = 5, 99
function UnitFullName() return "Tester", "Realm" end
C_PlayerInfo = { ShouldDisplaySurname = function() return true end }
function GetRealmName() return "Realm" end
Enum = { SendAddonMessageResult = {} }
function IsInGuild() return true end
function GetGuildInfo() return "Guild", "Officer", 1 end
function InCombatLockdown() return false end
function GetLocale() return "enUS" end
date = os.date
local stackText = "Interface/AddOns/AmazingHub/UI/Minimap.lua:120: in function <x>\nInterface/AddOns/FarmHud/FarmHud.lua:803: in function <y>"
function debugstack() return stackText end
local secretValue = {}
function issecretvalue(v) return v == secretValue end
local handled = {}
function geterrorhandler() return function(m) handled[#handled + 1] = m end end
local loadedAddons = { "AmazingHub", "GuildLedger", "FarmHud" }
C_AddOns = {
  GetNumAddOns = function() return #loadedAddons end,
  GetAddOnInfo = function(i) return loadedAddons[i] end,
  IsAddOnLoaded = function(i)
    if type(i) == "number" then return loadedAddons[i] ~= nil end
    for _, n in ipairs(loadedAddons) do if n == i then return true end end
    return false
  end,
  GetAddOnMetadata = function() return "1.0" end,
}
local gamepad = false
InputUtil = { IsGamepadUIEnabled = function() return gamepad end }
Minimap = {}
local reported = {}
GuildLedgerAPI = { ReportError = function(sig, feature, foreign) reported[#reported + 1] = { sig, feature, foreign } end,
  Version = function() return "0.8.0" end }

local registry = {}
LibStub = setmetatable({ NewLibrary = function(_, n) registry[n] = registry[n] or {}; return registry[n] end,
  GetLibrary = function(_, n) return registry[n] end },
  { __call = function(_, n, silent) if silent then return registry[n] end; registry[n] = registry[n] or {}; return registry[n] end })
local LD = LibStub("LibDeflate")
LD.CompressDeflate = function(_, s) return s end
LD.EncodeForWoWAddonChannel = function(_, s) return s end

AmazingHub = { L = setmetatable({}, { __index = function(_, k) return k end }), VERSION = "0.8.0",
  UI = { GetMainWindow = function() return nil end } }
dofile(ADDON .. "/Core/Core.lua")
dofile(ADDON .. "/Core/Compat.lua")
AmazingHub.State = AmazingHub.State or {}
AmazingHub.State.errors = AmazingHub.State.errors or {}
local printed = {}
function AmazingHub:Print(m) printed[#printed + 1] = m end
dofile(ADDON .. "/Features/Compat/CompatGuard.lua")
dofile(ADDON .. "/Features/Compat/CompatLadder.lua")
dofile(ADDON .. "/Features/Compat/CompatLauncher.lua")
local G, Ladder = AmazingHub.CompatGuard, AmazingHub.Ladder
AmazingHubDB = {}

local function has(text)
  for _, r in ipairs(AmazingHubDB.compat and AmazingHubDB.compat.errors or {}) do
    if r.msg:find(text, 1, true) then return r end
  end
end

-- ── 0. Which hub file failed: its name, at any depth of folders (cleanup C4a moved files one or two folders down) ──
check(G.FeatureOf("[Interface/AddOns/AmazingHub/UI/Window.lua]:9: in function <x>") == "Window", "a file in UI/")
check(G.FeatureOf("[Interface/AddOns/AmazingHub/Features/Raids/AuditPanel.lua]:68: in function "
  .. "<Interface/AddOns/AmazingHub/Features/Raids/AuditPanel.lua:67>") == "AuditPanel", "a file in Features/<Name>/")
check(G.FeatureOf("Interface\\AddOns\\AmazingHub\\Features\\Loot\\UI\\LootCouncil.lua:5: oops") == "LootCouncil",
  "a panel one folder further down, with backslashes")
check(G.FeatureOf(nil, "Interface/AddOns/AmazingHub/UI/Style/StyleKit.lua:3: x") == "StyleKit", "from the message")
check(G.FeatureOf("[Interface/AddOns/FarmHud/FarmHud.lua]:803: in function <y>\n"
  .. "[Interface/AddOns/AmazingHub/Core/Utils.lua]:1: in function <z>") == "Utils", "the first hub line, not another addon")
check(G.FeatureOf("[Interface/AddOns/FarmHud/FarmHud.lua]:803") == "unknown", "no hub file: unknown")
check(G.FeatureOf("[Interface/AddOns/AmazingHubDev/Kit.lua]:1") == "unknown", "the developer addon is not the hub")

-- ── 1. SafeCall keeps the stack and saves the record ───────────────────
local ok, err = AmazingHub:SafeCall(function() error("boom 42 at \"Bob\"") end)
check(ok == false and type(err) == "string" and err:find("boom", 1, true), "SafeCall returns false and the message")
local ring = AmazingHubDB.compat.errors
check(#ring == 1 and ring[1].stack == stackText and ring[1].feature == "Minimap", "saved with stack and feature")
check(ring[1].foreign[1] == "FarmHud" and #ring[1].foreign == 1, "the other addon in the stack is named")
check(ring[1].ver == "0.8.0" and ring[1].build == "1.60.1.71139" and #ring[1].set == 8, "version, build, addon set")
check(#reported == 1 and reported[1][1] == ring[1].sig and reported[1][2] == "Minimap", "GuildLedger is told once")
AmazingHub:SafeCall(function() error("boom 43 at \"Ann\"") end)
check(#ring == 1 and ring[1].n == 2 and #reported == 1, "numbers and names do not make a new signature")
check(AmazingHub:SafeCall(function(a, b) return a + b end, 2, 3) == true, "arguments still reach the function")
local _, sum = AmazingHub:SafeCall(function(a, b) return a + b end, 2, 3)
check(sum == 5, "the first result comes back")

-- secret values never reach tostring
AmazingHub:RecordError(secretValue)
check(has("an error with a secret value"), "a secret error message")

-- blocked actions of other addons stay out of the saved data, ours stay in
local before = #ring
AmazingHub:RecordError("ADDON_ACTION_BLOCKED: FarmHud tried Minimap:Hide")
check(#ring == before, "another addon's blocked action is not saved")
AmazingHub:RecordError("ADDON_ACTION_BLOCKED: AmazingHub tried HideUIPanel")
check(#ring == before + 1, "our blocked action is saved")

-- debug mode hands the error to the client's handler too
AmazingHub.Logger.debug = true
AmazingHub:SafeCall(function() error("seen by BugSack") end)
check(#handled == 1 and handled[1]:find("seen by BugSack", 1, true), "debug: re-raised to the error handler")
AmazingHub.Logger.debug = false

-- ── 2. Timers and the core events are guarded ──────────────────────────
AmazingHub.Compat.After(1, function() error("timer failed") end)
timers[#timers]()   -- must not raise
check(has("timer failed"), "a failing timer is recorded, not raised")
-- The core frame's PLAYER_LOGIN calls AmazingHub:OnLogin: broken, it is recorded and nothing raises.
local savedLogin = AmazingHub.OnLogin
AmazingHub.OnLogin = function() error("login broke") end
local raised = 0
for _, f in ipairs(frames) do
  if f.scripts.OnEvent and not pcall(f.scripts.OnEvent, f, "PLAYER_LOGIN") then raised = raised + 1 end
end
check(has("login broke"), "the core event frame records a failure")
AmazingHub.OnLogin = savedLogin

-- ── 3. One shift-click hook, guarded, skips secret values ──────────────
local got = {}
AmazingHub:OnShiftClick(function(link) got[#got + 1] = link end)
AmazingHub:OnShiftClick(function() error("listener broke") end)
AmazingHub:OnShiftClick(function(link) got[#got + 1] = "2:" .. tostring(link) end)
check(#hooks.HandleModifiedItemClick == 1, "one hook for every listener")
hooks.HandleModifiedItemClick[1]("[Linen]")
check(got[1] == "[Linen]" and got[2] == "2:[Linen]", "a broken listener does not stop the next")
hooks.HandleModifiedItemClick[1](secretValue)
check(#got == 2, "a secret value never reaches a listener")

-- ── 4. Chat filters: guarded, return their values, step back ───────────
local filter = AmazingHub.GuardFilter(function(_, _, msg) return false, "[M] " .. msg, "Author" end)
local blocked, msg2, author = filter(nil, "CHAT_MSG_GUILD", "hi")
check(blocked == false and msg2 == "[M] hi" and author == "Author", "the filter's values come back")
local badFilter = AmazingHub.GuardFilter(function() error("filter broke") end)
check(badFilter(nil, "CHAT_MSG_GUILD", "hi") == false, "a broken filter lets the line through")

-- ── 5. The breaker: three errors in a minute step a feature back, silently ──
check(Ladder:On("chattag"), "the chat tag starts on")
printed = {}
for _ = 1, 2 do badFilter(nil, "CHAT_MSG_GUILD", "hi") end
check(not Ladder:On("chattag") and #printed == 0, "the third error steps it back, without a chat line")
check(filter(nil, "CHAT_MSG_GUILD", "hi") == false, "a stepped-back filter leaves lines alone")
check(#AmazingHubDB.compat.strikes.chattag == 1, "the trip is saved")
local lines = Ladder:ReportLines()
check(lines[1]:find("Tag in front of guild chat lines", 1, true), "the report says what stepped back")
Ladder.OnOpen()
check(#printed == 1 and printed[1]:find("/amazing compat", 1, true), "one line on the next open")
Ladder.OnOpen()
check(#printed == 1, "and only once")

-- ── 6. Probation: two sessions in a row with the same addons hold it back ──
Ladder:Reset()
check(Ladder:On("chattag") and next(AmazingHubDB.compat.strikes) == nil, "Try again restores it")
local function session(trip)
  Ladder.state.step, Ladder.state.times, Ladder.state.count = {}, {}, {}
  Ladder.Start()
  if trip then for _ = 1, 3 do badFilter(nil, "CHAT_MSG_GUILD", "hi") end end
end
session(true)
session(true)
session(false)
check(not Ladder:On("chattag"), "tripped in the two sessions before: held back")
loadedAddons[#loadedAddons + 1] = "NewAddon"
session(false)
check(Ladder:On("chattag"), "a changed addon set gets a new chance")
loadedAddons[#loadedAddons] = nil

-- ── 7. D2: the guild key steps back with the gamepad UI or a known addon ──
Ladder:Reset()
check(Ladder:On("guildkey"), "the guild key swap starts on")
gamepad = true
check(not Ladder:On("guildkey"), "gamepad UI on: the swap is off")
check(Ladder.state.why.guildkey:find("gamepad", 1, true), "and says why")
gamepad = false
Ladder:Reset()
loadedAddons[#loadedAddons + 1] = "EllesmereUIBlizzardSkin"
check(not Ladder:On("guildkey"), "EllesmereUI's skin: the swap is off")
check(Ladder.state.why.guildkey:find("/eui", 1, true), "and says where to switch the skin off")
local guildStyle = "off"
EllesmereUI = { GetBlizzWindowStyle = function(key) assert(key == "guild"); return guildStyle end }
Ladder:Reset()
check(Ladder:On("guildkey"), "its guild skin switched off in EllesmereUI: the swap is on again")
guildStyle = "eui"
Ladder:Reset()
check(not Ladder:On("guildkey"), "its guild skin on: the swap is off")
EllesmereUI.GetBlizzWindowStyle = function() error("broken getter") end
Ladder:Reset()
check(not Ladder:On("guildkey"), "a failing getter counts as on")
EllesmereUI = nil
loadedAddons[#loadedAddons] = nil
Ladder:Reset()
loadedAddons[#loadedAddons + 1] = "Guild" .. "OS"
check(not Ladder:On("guildkey"), "the hub's upstream: the swap is off")
check(not Ladder.state.why.guildkey:find("Guild" .. "OS", 1, true), "its name is not shown")
loadedAddons[#loadedAddons] = nil
Ladder:Reset()
local swapped = 0
local guarded = AmazingHub.GuardFeature("guildkey", function() swapped = swapped + 1 end)
guarded()
check(swapped == 1, "the guarded guild-key hook runs while on")
gamepad = true
guarded()
check(swapped == 1, "and not while stepped back")
gamepad = false
Ladder:Reset()

-- ── 8. The launcher: only with a LibDataBroker another addon loaded ─────
check(AmazingHub.Launcher.Register() == nil, "no LibDataBroker: no launcher")
local made
registry["LibDataBroker-1.1"] = { NewDataObject = function(_, name, obj) made = { name = name, obj = obj }; return obj end }
local toggled = 0
AmazingHub.ToggleRoster = function() toggled = toggled + 1 end
check(AmazingHub.Launcher.Register() ~= nil and made.name == "Amazing Hub" and made.obj.type == "launcher", "a launcher")
made.obj.OnClick()
AmazingHub_OnAddonCompartmentClick()
check(toggled == 2, "the launcher and the compartment open the hub")

-- ── 9. The report ──────────────────────────────────────────────────────
local report = G.Report()
check(report:find("Amazing Hub 0.8.0, GuildLedger 0.8.0", 1, true) and report:find("FarmHud 1.0", 1, true)
  and report:find("Errors recorded:", 1, true), "the report: versions, addons, errors")
check(not report:find("Bob", 1, true) and not report:find("Ann", 1, true), "no names from error texts in the signature lines")

print("ok")
