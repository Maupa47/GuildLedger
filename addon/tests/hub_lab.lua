-- The compatibility lab (addon/AmazingHubDev/Lab.lua, compat-instructions.md 10) on a fake addon list:
-- a run switches on exactly the pack, BugSack and the set with dependencies; the smoke run records what each
-- step left; done gives a verdict; bisect halves a bad set; restore brings the admin's list back exactly.
-- Run by addon/tests/test_hub_compat.py with ADDON = the AmazingHub folder.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

-- ── the fake client ──
local list = { "AmazingHub", "AmazingHubDev", "GuildLedger", "!BugGrabber", "BugSack", "LibThing",
  "EllesmereUI", "EllesmereUIBlizzardSkin", "EllesmereUIOptions", "Mapster", "Questie", "QuestieDB", "Blizzard_Foo" }
local deps = { EllesmereUIBlizzardSkin = { "EllesmereUI" }, EllesmereUIOptions = { "EllesmereUI" }, Mapster = { "LibThing" },
  Questie = { "QuestieDB" } }
local state = {}
for _, n in ipairs(list) do state[n] = true end
state.Mapster, state.Questie = false, false            -- the admin's own list: two addons off
local original = {}
for k, v in pairs(state) do original[k] = v end
local saves, reloads = 0, 0
C_AddOns = {
  GetNumAddOns = function() return #list end,
  GetAddOnInfo = function(i)
    local n = list[i]
    return n, n, "", true, "", n:find("^Blizzard_") and "SECURE" or "INSECURE"
  end,
  GetAddOnDependencies = function(n) return unpack(deps[n] or {}) end,
  DoesAddOnExist = function(n) for _, x in ipairs(list) do if x == n then return true end end return false end,
  GetAddOnEnableState = function(n, who) assert(who == "Player-1-0001"); return state[n] and 2 or 0 end,
  EnableAddOn = function(n, who) assert(who == "Player-1-0001"); state[n] = true end,
  DisableAddOn = function(n, who) assert(who == "Player-1-0001"); state[n] = false end,
  SaveAddOns = function() saves = saves + 1 end,
  IsAddOnLoaded = function(n) return state[n] end,
  GetAddOnMetadata = function() return "1.0" end,
}
UnitGUID = function() return "Player-1-0001" end
date, time = os.date, os.time
InCombatLockdown = function() return false end
ReloadUI = function() reloads = reloads + 1 end
GetBuildInfo = function() return "1.60.1", "70888" end
local printed = {}
print = function(s) printed[#printed + 1] = s end
C_Timer = { After = function(_, fn) fn() end }
local cvars = {}
C_CVar = { SetCVar = function(k, v) cvars[k] = v end }
local handlers
CreateFrame = function()
  return { RegisterEvent = function() end, SetScript = function(_, _, fn) handlers = fn end }
end

-- A tiny hub: two tabs, one of them with sub-tabs; the guild-chat tab breaks when opened.
local opened = {}
local hubErrors = {}
AmazingHubDB = { style = "forever", compat = { errors = hubErrors } }
local win = { shown = false }
function win:Show() self.shown = true end
function win:Hide() self.shown = false end
AmazingHub = {
  UI = {
    GetMainWindow = function() return win end,
    VisibleFeatures = function() return { { id = "now" }, { id = "guild", subs = { "calendar", "chat" } } } end,
    OpenWindow = function(_, id, sub)
      opened[#opened + 1] = id .. (sub and ("/" .. sub) or "")
      if sub == "chat" then hubErrors[#hubErrors + 1] = { sig = "0a1b2c3d", n = 1 } end
    end,
  },
  Search = { Show = function() end },
  PackSearch = { Fill = function() end },
  SelfTest = { Run = function() end },
  Style = { current = "forever", Choose = function(_, id) AmazingHubDB.style = id; return true end },
  ShowMemberContextMenu = function() end,
  ShowMemberDetail = function() end,
}
SlashCmdList = { GUILDLEDGER = function() end }

dofile(ADDON .. "/../AmazingHubDev/Lab.lua")
local Lab = AmazingHubDevLab
check(type(Lab) == "table" and type(Lab.Command) == "function", "the lab is there")

-- ── pure helpers ──
local inst = Lab.Installed()
check(#inst == 12 and not table.concat(inst, ","):find("Blizzard_"), "the list without Blizzard's own")
local r = Lab.Resolve({ "EllesmereUI*", "Mapster", "Nope" }, inst)
check(#r == 4, "a pattern takes every folder that starts with it")
local c = Lab.Closure({ "Mapster" }, function(n) return deps[n] end)
check(#c == 2 and c[2] == "LibThing", "dependencies come along")
local a, b = Lab.Halves({ 1, 2, 3, 4, 5 })
check(#a == 3 and #b == 2, "halves")
check(Lab.Clean('x "Somebody" y\nstack') == 'x "…" y', "quoted text blanked, first line only")
check(Lab.Clean("bad Player-1234-0ABC") == "bad Player-…", "no GUIDs")

-- ── a run ──
Lab.Command("run s2c")
check(reloads == 1 and saves == 1, "run saves the list and reloads")
check(state.Mapster and state.LibThing, "the set and its dependency are on")
check(state.AmazingHub and state.GuildLedger and state.BugSack and state["!BugGrabber"] and state.AmazingHubDev, "the base is on")
check(not state.EllesmereUI and not state.QuestieDB, "everything else is off")
check(AmazingHubDevDB.lab.saved.Mapster == false and AmazingHubDevDB.lab.saved.EllesmereUI == true, "the admin's list is kept")

handlers(nil, "PLAYER_LOGIN")                              -- after the reload: the smoke run, synchronous here
local L = AmazingHubDevDB.lab
local run = L.runs[L.current]
check(run and run.smokeDone, "the smoke run ran")
check(cvars.taintLog == "1", "the taint log is on")
check(table.concat(opened, ","):find("guild/chat", 1, true), "every sub-tab is opened")
local bad
for _, s in ipairs(run.steps) do if #s.records > 0 then bad = s end end
check(bad and bad.name == "tab guild > chat" and bad.records[1].kind == "hub", "the step that broke is named")
handlers(nil, "ADDON_ACTION_BLOCKED", "SomeAddon", "CastSpellByName()")   -- during the manual part
Lab.Command("done")
check(run.verdict == "bad" and run.manual.records[1].kind == "blocked" and run.manual.records[1].who == "SomeAddon",
  "done: a blocked action during the manual steps counts")

-- a second run with a style; the admin's list is still the first one
Lab.Command("run S1a modern")
check(AmazingHubDB.style == "modern" and state.EllesmereUIBlizzardSkin and not state.Mapster, "next set, with a style")
check(L.saved.Mapster == false, "the saved list is not overwritten")
handlers(nil, "PLAYER_LOGIN")
hubErrors[1] = nil                                         -- nothing breaks this time
Lab.Command("done good")
check(L.runs[L.current or ""] == nil, "closed")

-- ── bisect the bad EllesmereUI run ──
Lab.Command("run S1a")
handlers(nil, "PLAYER_LOGIN")
Lab.Command("done bad")
Lab.Command("bisect")
check(AmazingHubDevDB.lab.bisectState and #AmazingHubDevDB.lab.bisectState.left == 3, "bisect starts from the bad set")
local pend = AmazingHubDevDB.lab.pending
check(pend and pend.bisect and #pend.chosen == 2, "first half")
handlers(nil, "PLAYER_LOGIN")
Lab.Command("done good")                                   -- the first half is fine: the rest is left
check(AmazingHubDevDB.lab.bisectState == nil, "one addon left: finished")
local found = false
for _, s in ipairs(printed) do if s:find("bisect finished: EllesmereUIOptions", 1, true) then found = true end end
check(found, "the culprit is named")

-- ── restore ──
Lab.Command("restore")
for k, v in pairs(original) do
  if not k:find("^Blizzard_") then check(state[k] == v, "restored exactly: " .. k) end
end
check(AmazingHubDB.style == "forever" and AmazingHubDevDB.lab.saved == nil, "style back, nothing left to restore")

-- in combat nothing happens
InCombatLockdown = function() return true end
local before = reloads
Lab.Command("run S0")
check(reloads == before, "never reloads in combat")
os.exit(0)
