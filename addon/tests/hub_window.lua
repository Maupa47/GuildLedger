-- The main window as UI/Window.lua builds it (with the real UI/Layout.lua), and what the self-repair ladder
-- (Features/Compat/CompatLadder.lua) adds to it when it is made: the footer mark "N off" and the one line on the
-- first open (cleanup C4b, Compat); section 4: the Classic frame (UI/Style/) and the search field together, and the
-- title row they leave (cleanup C4b, Style). On a client that answers every other call: a frame records its texts,
-- scripts, hooks, sizes and last anchor and does nothing else. The original hub's own window check
-- (hub-checks/window-shell.lua) stops before it builds a window, so this is the net for "the window is made". Run by
-- addon/tests/test_hub_compat.py with ADDON = the AmazingHub folder.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

-- ── The client ───────────────────────────────────────────────────────────
-- A frame: what the tests read (text, scripts, hooks, sizes, the last anchor, shown) is real; every other method does
-- nothing, a size never set is 1, a text is 6 px a letter, and a few child fields that the hub's own widget helpers
-- would make (x, text, label, icon) appear when first read.
local CHILDREN = { x = true, text = true, label = true, icon = true }
local widget
local methods = {
  SetText = function(self, s) rawset(self, "__text", s) end,
  GetText = function(self) return rawget(self, "__text") end,
  SetScript = function(self, event, fn) self.__scripts[event] = fn end,
  GetScript = function(self, event) return self.__scripts[event] end,
  HookScript = function(self, event, fn)
    local list = self.__hooks[event] or {}
    list[#list + 1] = fn
    self.__hooks[event] = list
  end,
  SetWidth = function(self, w) rawset(self, "__w", w) end,
  SetHeight = function(self, h) rawset(self, "__h", h) end,
  SetSize = function(self, w, h) rawset(self, "__w", w); rawset(self, "__h", h) end,
  GetWidth = function(self) return rawget(self, "__w") or 1 end,
  GetHeight = function(self) return rawget(self, "__h") or 1 end,
  GetStringWidth = function(self) return #(rawget(self, "__text") or "") * 6 end,
  SetPoint = function(self, ...) rawset(self, "__point", { ... }) end,
  ClearAllPoints = function(self) rawset(self, "__point", nil) end,
  Show = function(self) rawset(self, "__hidden", false) end,
  Hide = function(self) rawset(self, "__hidden", true) end,
  SetShown = function(self, v) rawset(self, "__hidden", not v) end,
  IsShown = function(self) return not rawget(self, "__hidden") end,
}
function widget()
  return setmetatable({ __scripts = {}, __hooks = {} }, { __index = function(t, k)
    if type(k) ~= "string" then return nil end
    if CHILDREN[k] then local w = widget(); rawset(t, k, w); return w end
    if methods[k] then return methods[k] end
    if not k:match("^%u") then return nil end -- a field: not set
    if k:match("^Create") then return widget end
    if k:match("Width$") or k:match("Height$") or k:match("Scale$") or k:match("Level$") then
      return function() return 1 end
    end
    return function() end
  end })
end
local function hooks(f, event) return f.__hooks[event] or {} end

CreateFrame, UIParent = function() return widget() end, widget()
C_Timer = { After = function() end, NewTicker = function() return { Cancel = function() end } end }
UISpecialFrames = {}
function GetTime() return 1000 end
function GetServerTime() return 1794500000 end
function GetBuildInfo() return "1.60.1", "71309", "", 16001 end

-- ── The hub around the window ────────────────────────────────────────────
local printed = {}
AmazingHub = {
  VERSION = "9.9.9", ROSTER_GAP = 4,
  L = setmetatable({}, { __index = function(_, k) return k end }),
  Colors = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1, a = 1 } end }),
  -- The widget helpers (UI/Helpers.lua and the style files): each makes a frame. The window's own functions, the
  -- layout's and the ways in ("On...") are the real ones.
  UI = setmetatable({}, { __index = function(_, k)
    if type(k) == "string" and k:match("^%u") and not k:match("^On") then return function() return widget() end end
  end }),
  Style = setmetatable({
    After = function(_, name, ...)   -- Core/Style.lua's: the Classic look's step after the window's layout
      local SF = AmazingHub.StyleForever
      local step = SF and SF.Wire and SF.Wire.After and SF.Wire.After[name]
      if step then step(...) end
    end,
  }, { __index = function(_, k)
    if type(k) == "string" and k:match("^%u") then return function() return widget() end end
  end }),
  Compat = { RegisterEvent = function() end },
}
rawset(AmazingHub.UI, "featureOrder", {})
rawset(AmazingHub.UI, "features", {})
for _, name in ipairs({ "ApplyFont", "Coalesce", "FeatureStartFailed", "GetSetting", "IsFeatureEnabled", "IsOfficer",
  "RunStartup", "SetSetting", "TimeAgo" }) do
  AmazingHub[name] = function() end
end
function AmazingHub:Print(m) printed[#printed + 1] = m end
-- The guard and the error log, as Core/Core.lua's (tested with the real ones in hub_compat.lua): what failed is kept.
local caught, recorded = {}, {}
function AmazingHub:SafeCall(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then caught[#caught + 1] = tostring(err) end
  return ok, err
end
function AmazingHub:RecordError(msg, stack) recorded[#recorded + 1] = { msg = msg, stack = stack } end

dofile(ADDON .. "/UI/Layout.lua")
dofile(ADDON .. "/UI/Window.lua")
local UI = AmazingHub.UI

-- ── 1. The window itself ─────────────────────────────────────────────────
check(UI:GetMainWindow() == nil, "no window before the saved data is loaded")
AmazingHub.db = { settings = {} }
local plain = UI:GetMainWindow()
check(type(plain) == "table" and AmazingHub.RosterFrame == plain, "the window is made on first use")
check(UI:GetMainWindow() == plain, "and the same window comes back")
check(plain.versionText and plain.versionText:GetText() == "v9.9.9", "the footer says the version")
local ownHooks = #hooks(plain, "OnShow")   -- the window's own (the layout's)

-- ── 2. The ladder's mark and line, when the window is made ───────────────
dofile(ADDON .. "/Features/Compat/CompatLadder.lua")
local Ladder = AmazingHub.Ladder
Ladder:Down("chattag", "a test", true)   -- stepped back by a check: nothing saved
check(#Ladder.Off() == 1, "one feature stepped back")

AmazingHub.RosterFrame = nil   -- as after /reload
local win = UI:GetMainWindow()
check(win ~= plain and AmazingHub.RosterFrame == win, "a new window")
check(win.versionText:GetText() == "v9.9.9  ·  1 off (/amazing compat)", "its footer says what is off, at once: "
  .. tostring(win.versionText:GetText()))
local added = #hooks(win, "OnShow") - ownHooks
check(added == 1, "the ladder hooks the window's OnShow once (" .. added .. ")")
check(UI:GetMainWindow() == win and #hooks(win, "OnShow") == ownHooks + 1, "and not again on the next call")

local function show(f)
  local list = hooks(f, "OnShow")
  for i = ownHooks + 1, #list do list[i](f) end
end
printed = {}
show(win)
check(#printed == 1 and printed[1]:find("Tag in front of guild chat lines", 1, true)
  and printed[1]:find("/amazing compat", 1, true), "the first open says once what is off")
show(win)
check(#printed == 1, "and only once")

Ladder:Reset()
check(win.versionText:GetText() == "v9.9.9", "Try every feature again: the footer has no 'off'")

-- Each window gets the hook (in the game there is one per session; here the window is made again).
AmazingHub.RosterFrame = nil
local again = UI:GetMainWindow()
check(again ~= win and #hooks(again, "OnShow") == ownHooks + 1, "a new window is hooked as well")
check(again.versionText:GetText() == "v9.9.9", "with nothing off, the footer says the version only")

-- ── 3. UI:OnMainWindow: what a feature adds to the window once it is made ──
check(type(UI.OnMainWindow) == "function", "the window offers the hook")
UI:OnMainWindow(nil)   -- not a function (UI.OnMainWindow(fn) with a dot): kept out, and said in the error log
check(#recorded == 1 and recorded[1].msg == "UI:OnMainWindow needs a function", "a wrong call goes to the error log")
local ran = {}
UI:OnMainWindow(function(w) ran[#ran + 1] = { "a", w } end)
check(#ran == 1 and ran[1][2] == again, "registered when the window is there: runs at once, with it")
UI:OnMainWindow(function() error("a broken feature") end)
UI:OnMainWindow(function(w) ran[#ran + 1] = { "c", w } end)
check(#ran == 2 and ran[2][1] == "c", "one that fails stops none after it")
check(#caught == 1 and caught[1]:find("a broken feature", 1, true), "its failure goes through the guard")
ran = {}
AmazingHub.RosterFrame = nil
local made = UI:GetMainWindow()
check(type(made) == "table" and AmazingHub.RosterFrame == made, "a feature that fails does not stop the window")
check(#ran == 2 and ran[1][1] == "a" and ran[2][1] == "c" and ran[1][2] == made and ran[2][2] == made,
  "each runs once, in the order registered, with the new window")
check(#caught == 2, "the broken one failed again, through the guard, and stopped nothing")
check(#hooks(made, "OnShow") == ownHooks + 1, "the ladder's, registered first, ran as well")
UI:GetMainWindow()
check(#ran == 2, "and none runs again on the next call")

-- ── 4. The Classic window with the search box ──────────────────────────────────────────────────────────
-- Two steps act on the title row once the window is made: the search box (Features/Search/SearchBox.lua, TOC #157)
-- widens the search button into a field and lays the title out again; the Classic frame (UI/Style/StyleForever.lua,
-- #162) builds the metal frame, lays the window out and moves the title's left edge. Whichever runs first, the title row
-- comes out the same, and after every later layout the frame's step runs again.
UIParent:SetSize(1920, 1080)   -- the window's own size, 1000 x 620, fits
local applied = 0
NineSliceUtil = { GetLayout = function() return {} end, ApplyLayout = function() applied = applied + 1 end }
rawset(AmazingHub.Style, "current", "forever")
rawset(AmazingHub.Style, "FOREVER", { window = {} })
rawset(AmazingHub.Style, "_HasArt", function() return true end)
-- The roster the title reads (Features/Now/Agora.lua, not loaded here), so only the frame's and the field's own failures count.
rawset(AmazingHub.UI, "Agora", { RosterLoading = function() return false end, OnlineCount = function() return 3 end,
  LastSync = function() return nil end, BarText = function() return "" end })
GetGuildInfo = GetGuildInfo or function() return "Test Guild" end
dofile(ADDON .. "/Features/Search/SearchBox.lua")
dofile(ADDON .. "/UI/Style/StyleForever.lua")
dofile(ADDON .. "/UI/Style/StyleKit.lua")
dofile(ADDON .. "/UI/Style/StyleWire.lua")
local SF = AmazingHub.StyleForever
AmazingHub.RosterFrame = nil
local cw = UI:GetMainWindow()
check(cw:GetWidth() == 1000, "the window has its own width")
local ch = cw.__amzChrome
check(SF.error == nil, "the Classic frame failed: " .. tostring(SF.error))
check(ch and ch.done and ch.art ~= nil and applied == 1, "the Classic frame is built once, when the window is made")
check(cw.__packSearch and cw.packSearchBox ~= nil, "the search field is in the title row")
-- The title row as both steps leave it (read on the build before cleanup C4b Style, when the frame's step ran after the
-- search box's; from Style to Search it ran before it; since C4b Search both register with UI:OnMainWindow in TOC
-- order, the search box first again): the field 225 px wide, the sync button after it, the title from 12 px.
local function at(b) local p = rawget(b, "__point"); return b:IsShown() and p and p[4] end
check(cw.searchButton:GetWidth() == 225 and at(cw.searchButton) == 655, "the search field: "
  .. tostring(cw.searchButton:GetWidth()) .. " px at " .. tostring(at(cw.searchButton)))
check(cw.syncButton:GetWidth() == 40 and at(cw.syncButton) == 888, "the sync button at " .. tostring(at(cw.syncButton)))
check(cw.titleLeft == 12 and cw.wordmark:GetText() == "", "the title starts beside the frame's corner, no wordmark")
-- After any later layout the frame's step runs again (it puts back what the layout does not know of).
cw.wordmark:SetText("AmazingHub")
cw:Layout(1000)
check(cw.wordmark:GetText() == "" and at(cw.searchButton) == 655, "after a layout the frame's step ran again")
check(UI:GetMainWindow() == cw and applied == 1, "and the frame is not built again")
-- Section 3's broken stand-in runs again for this new window; nothing else may have failed through the guard.
for _, err in ipairs(caught) do
  check(err:find("a broken feature", 1, true), "nothing failed quietly in the frame's steps: " .. err)
end

print("ok")
