-- Settings that only a slash command could change get a screen (issue #59), run against the
-- real Core/Core.lua, Core/Compat.lua and Features/Guild/Mentions.lua.
--
-- The screen and the slash commands write through the same functions, so they hold the same rules. (The
-- Recruitment screen's auto-invite and channel rules went with the recruiting network in cleanup C3 step 3d.)
--
--   luajit -e 'ADDON="."' ../tests/hub-checks/command-settings.lua
--
-- Exits 1 on the first failed check.
ADDON = ADDON or "."

local checks = 0
local function check(cond, what)
  checks = checks + 1
  if not cond then
    io.stderr:write("FAIL: " .. what .. "\n")
    os.exit(1)
  end
end

-- ── The client the files need while they load ───────────────────────────
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
function CreateFrame()
  local f = {}
  function f:RegisterEvent() end
  function f:SetScript() end
  return f
end
function hooksecurefunc() end
function GetBuildInfo() return "2.5.6", "60000", "", 20506 end
WOW_PROJECT_BURNING_CRUSADE_CLASSIC, WOW_PROJECT_ID = 5, 5
function GetRealmName() return "Realm" end
function GetServerTime() return 1790000000 end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
Enum = { SendAddonMessageResult = {} }
StaticPopupDialogs = {}
C_Timer = { After = function() end, NewTicker = function() end }
AmazingHub = { L = setmetatable({}, { __index = function(_, k) return k end }), VERSION = "test" }

dofile(ADDON .. "/Core/Core.lua")
dofile(ADDON .. "/Core/Compat.lua")
dofile(ADDON .. "/Core/Utils.lua")
dofile(ADDON .. "/Features/Guild/Mentions.lua")
local M = AmazingHub.Mentions
local printed = {}
function AmazingHub:Print(msg) printed[#printed + 1] = tostring(msg) end

-- ── A chip stays inside its slot ────────────────────────────────────────
check(AmazingHub:ChipLabel("Trade") == "Trade  x", "a short name is shown whole")
check(AmazingHub:ChipLabel("need  heals") == "need heals  x", "text only tidied is not marked as cut")
check(AmazingHub:ChipLabel("a very long watch phrase") == "a very long wa..  x", "a long one is cut, and says so")
check(AmazingHub:ChipLabel("abcdefghijklmçao") == "abcdefghijklm..  x", "and never inside a character")

-- ── Mentions: a watch-word comes off the list the way it went on ─────────
local words = {}
M:_AddWatchWord(words, "Need Heals")
check(M:_RemoveWatchWord(words, "  need heals ") == 1 and #words == 0, "a watch-word is removed whatever the case and spaces")
check(M:_RemoveWatchWord(words, "nope") == 0, "and removing one that is not there removes nothing")

print(("command-settings: %d checks passed"):format(checks))
