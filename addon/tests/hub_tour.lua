-- The tour (addon/AmazingHub/Features/Tour/Tour.lua): a guided first look the player has to go through. Its steps and their
-- order, the gold frame on the step's feature and the box jumping beside it, the steps the player does
-- themselves (search, tabs, My sign-up), no close button the first time, pause and resume with the window,
-- the way out of a stuck step, once per account, /amazing tour and /amazing tour skip. Fake frames.
ADDON = ADDON or "."
local function check(cond, what) if not cond then error("FAIL: " .. tostring(what), 0) end end
local NOOP = { __index = function() return function() end end }
local named = {}
local function obj(kind, rect)
  local o = setmetatable({ kind = kind, shown = true, scripts = {}, hooks = {}, text = "", points = {}, rect = rect }, NOOP)
  function o:Show()
    local was = self.shown
    self.shown = true
    if not was and self.hooks.OnShow then self.hooks.OnShow(self) end
  end
  function o:Hide() self.shown = false end
  function o:SetShown(v) if v then self:Show() else self:Hide() end end
  function o:IsShown() return self.shown end
  function o:IsVisible() return self.shown end
  function o:SetText(t) self.text = t end
  function o:GetText() return self.text end
  function o:SetScript(k, fn) self.scripts[k] = fn end
  function o:HookScript(k, fn) self.hooks[k] = fn end
  function o:SetSize(w, h) self.w, self.h = w, h end
  function o:SetWidth(w) self.w = w end
  function o:SetHeight(h) self.h = h end
  function o:GetWidth() return self.w or 250 end
  function o:GetHeight() return self.h or 100 end
  function o:GetStringHeight() return 14 end
  function o:GetEffectiveScale() return 1 end
  function o:ClearAllPoints() self.points = {} end
  function o:SetPoint(...) self.points[#self.points + 1] = { ... } end
  function o:SetAllPoints(rel) self.points = { { "TOPLEFT", rel } } end
  function o:SetEnabled(v) self.enabled = v and true or false end
  function o:CreateTexture() return obj("Texture") end
  -- a frame anchored to another one has that one's place (the gold frame, the dimming)
  local function place(self)
    if rawget(self, "rect") then return rawget(self, "rect") end
    local rel = self.points[1] and self.points[1][2]
    return type(rel) == "table" and rawget(rel, "rect") or nil
  end
  function o:GetLeft() local r = place(self); return r and r.l end
  function o:GetRight() local r = place(self); return r and r.r end
  function o:GetTop() local r = place(self); return r and r.t end
  function o:GetBottom() local r = place(self); return r and r.b end
  return o
end
function CreateFrame(kind, name) local o = obj(kind); if name then named[name] = o end; return o end
UIParent = obj("Frame")
UIParent.w, UIParent.h = 1920, 1080
function IsInGuild() return true end
local combat = false
function InCombatLockdown() return combat end
local now = 100
function GetTime() return now end

-- The hub window: tabs, their panels, the search box, the footer link.
local win = obj("Window", { l = 400, r = 1400, t = 900, b = 200 })
win.shown = false
local function tab(key, l) local t = obj("Tab", { l = l, r = l + 80, t = 860, b = 838 }); t.key = key; return t end
win.tabs = { tab("home", 410), tab("recipes", 500), tab("raids", 590), tab("settings", 680) }
local function panel() return obj("Panel", { l = 410, r = 1390, t = 830, b = 230 }) end
win.tabPanels = { home = panel(), recipes = panel(), raids = panel(), settings = panel() }
win.tabPanels.home.scroll = obj("Scroll", { l = 410, r = 1390, t = 830, b = 230 })
win.tabPanels.home.widgets = { adjust = obj("Card", { l = 420, r = 660, t = 820, b = 670 }) }
win.packSearchBox = obj("EditBox", { l = 1100, r = 1325, t = 895, b = 875 })
win.footItems = { blizzard = obj("Link", { l = 420, r = 520, t = 225, b = 207 }) }
function win:SetActiveTab(key) self.activeTab = key; return true end

local opened = {}
local features = { home = { label = "Now" }, roster = {}, recipes = { label = "Crafts" }, raids = { label = "Raids" },
  loot = {}, guild = {}, settings = { label = "Settings" } }
local UI = { features = features }
function UI:OpenWindow(id, sub)
  opened[#opened + 1] = id .. "/" .. tostring(sub)
  win.activeTab = id
  win:Show()
  return true
end
function UI:GetMainWindow() return win end
-- The window is already made here: a step registered for it runs at once, as UI/Window.lua's does.
function UI:OnMainWindow(fn) fn(win) end
function UI:CreatePanel(_, name) local o = obj("Panel"); if name then named[name] = o end; return o end
function UI:CreateText() return obj("FontString") end
function UI:CreateButton(_, text) local b = obj("Button"); b.label = obj("FontString"); b.label.text = text; return b end
local onboarded = true
AmazingHub = { UI = UI, Colors = {}, Compat = {}, RosterFrame = win }
local broken = 0
function AmazingHub:SafeCall(fn, ...) local ok, err = pcall(fn, ...); if not ok then broken = broken + 1 end; return ok, err end
function AmazingHub:GetSetting(k) if k == "onboarded" then return onboarded end end
local craftsOn = true
AmazingHub.PackSearch = { TabShown = function(def) return def ~= features.loot and (craftsOn or def ~= features.recipes) end,
  drop = obj("Drop", { l = 1100, r = 1480, t = 873, b = 700 }) }
AmazingHub.PackSearch.drop.shown = false
local adjustOn = true
AmazingHub.NowWidgets = { IsOn = function(id) return id ~= "adjust" or adjustOn end }
-- Raids > Organisation as OrgPanel.lua exposes it
local view = "mine"
AmazingHub.CreateOrgPanel = function() end
AmazingHub.OrgPanelFrame = {
  views = { mine = { button = obj("Button", { l = 414, r = 524, t = 826, b = 804 }), frame = panel() },
            week = { button = obj("Button", { l = 530, r = 640, t = 826, b = 804 }), frame = panel() } },
  SelectView = function(k) view = k end,
  ActiveView = function() return view end,
}
local level = 60
AmazingHub.Org = { Cfg = function() return { minLevel = 58 } end, MyLevel = function() return level end }
local cmd = {}
-- The /amazing command as Core/Commands.lua starts: the tour's words first.
SlashCmdList = { AMAZINGHUB = function(msg)
  if AmazingHub.PackTour and AmazingHub.PackTour.Command(msg) then return end
  cmd[#cmd + 1] = msg
end }
AmazingHubDB = {}

local Tour = dofile(ADDON .. "/Features/Tour/Tour.lua")
local function ids()
  local out = {}
  for _, s in ipairs(Tour.Steps()) do out[#out + 1] = s.id end
  return table.concat(out, ",")
end

-- the steps: widgets first, then search, Classic Guild UI, Crafts, Settings, and Raids with the sign-up last
local ALL = "welcome,widgets,adjust,search,results,classic,crafts-tab,crafts,settings-tab,settings,raids-tab,week,signup-tab,signup"
check(ids() == ALL, "the steps in order: " .. ids())
craftsOn = false
check(not ids():find("crafts"), "no Crafts steps for a player without the tab: " .. ids())
craftsOn, adjustOn = true, false
check(not ids():find("adjust") and ids():find("widgets"), "no step for a widget that is switched off")
adjustOn = true
for _, s in ipairs(Tour.STEPS) do
  local text = type(s.text) == "function" and s.text() or s.text
  check(#text <= 70, "a few words: " .. s.id .. " has " .. #text)
end

-- the first time the window opens: the tour starts on the Now page
UI:GetMainWindow()
UI:OpenWindow("roster")
check(Tour.running and opened[#opened] == "home/nil", "the tour opened the first step's tab")
local box, mark = named.AmazingHubTour, named.AmazingHubTourMark
check(box and box.shown and mark and mark.shown, "the box and the gold frame show")
check(box.count.text == "1 / 14", "the count: " .. tostring(box.count.text))
check(rawget(box, "close") == nil, "no close button (also on a replay: admin, 2026-12-05)")
check(box.text.w == Tour.BOX_W - 24, "the text has a fixed width, so it wraps (0.9.1 cut it to one line)")
check(not box.back.shown, "no Back on the first step")
local function tick(dt) now = now + (dt or 0.1); Tour.Tick() end
local function step() return (box.count.text:match("^(%d+)")) + 0 end
local function spot() local p = box.points[1]; return p and (tostring(p[4]) .. "," .. tostring(p[5])) end
local function framed() return mark.points[1] and mark.points[1][2] end
local function next() box.next.scripts.OnClick(box.next) end

-- Next takes no press at once: nobody clicks through blind
tick(0.1)
check(box.next.shown and box.next.enabled == false, "Next waits")
next()
check(step() == 1, "a press before the wait does nothing")
tick(Tour.NEXT_DELAY)
check(box.next.enabled == true, "Next is ready after the wait")
check(framed() == win, "the welcome frames the window")
local spots = { [spot()] = true }
next()
check(step() == 2 and framed() == win.tabPanels.home.scroll, "step 2 frames the widgets")
check(named.AmazingHubTourShade.shown, "the rest of the window is dimmed")
check(spot() == "1410,830", "the box sits to the right of the window, outside its frame: " .. tostring(spot()))
spots[spot()] = true
tick(Tour.NEXT_DELAY); next()
check(step() == 3 and framed() == win.tabPanels.home.widgets.adjust, "step 3 frames the Adjust widgets card")
check(spot() == "420,660", "the box jumped under the card: " .. tostring(spot()))
spots[spot()] = true
check(box.back.shown, "Back from the second step on")

-- the search: the player types, the step moves on by itself
tick(Tour.NEXT_DELAY); next()
check(step() == 4 and framed() == win.packSearchBox, "step 4 frames the search box")
check(box.hint.shown and box.hint.text == "Type two letters.", "it says what to do")
tick(0.1)
check(not box.next.shown, "no Next on a step the player does themselves")
win.packSearchBox:SetText("m")
tick(0.1)
check(step() == 4, "one letter is not enough")
win.packSearchBox:SetText("ma")
AmazingHub.PackSearch.drop.shown = true
tick(0.1)
check(step() == 5 and framed() == AmazingHub.PackSearch.drop, "two letters: on to the results, which are framed")
tick(Tour.NEXT_DELAY); next()
check(step() == 6 and win.packSearchBox.text == "", "leaving the results empties the search box")
check(framed() == win.footItems.blizzard, "step 6 frames the Classic Guild UI link")
spots[spot()] = true

-- a tab: the player clicks it
tick(Tour.NEXT_DELAY); next()
check(step() == 7 and framed() == win.tabs[2] and box.hint.text == "Click the Crafts tab.", "step 7 frames the Crafts tab")
check(win.activeTab ~= "recipes", "the tour did not open Crafts itself")
tick(5)
check(step() == 7 and not box.next.shown, "it waits for the click")
win:SetActiveTab("recipes")
tick(0.1)
check(step() == 8 and framed() == win.tabPanels.recipes, "the click moves on to what Crafts is for")
spots[spot()] = true

-- the hub closed: the tour waits, unseen, and is back on the same step when the hub opens again
win:Hide()
tick(0.1)
check(not box.shown and not mark.shown and Tour.running and AmazingHubDB.packTour == nil, "closing the hub pauses the tour")
win:Show()
check(Tour.running, "opening the hub does not start a second tour")
tick(0.1)
check(box.shown and step() == 8 and opened[#opened] == "recipes/nil", "back on the same step")
combat = true
tick(0.1)
check(not box.shown, "hidden in combat")
combat = false
tick(0.1)
check(box.shown and step() == 8, "and back after it")
-- the player wanders to another tab on a step that shows one: brought back
win.activeTab = "home"
win.tabPanels.recipes.shown = false
tick(1.1)
check(win.activeTab == "recipes", "brought back to the step's tab")
win.tabPanels.recipes.shown = true

-- a stuck step: after a while Next is offered and does the click
tick(Tour.NEXT_DELAY); next()
check(step() == 9 and win.activeTab ~= "settings", "step 9: the Settings tab, not opened by the tour")
tick(Tour.STUCK_AFTER + 1)
check(box.next.shown and step() == 9, "Next is offered after a long wait")
next()
check(step() == 10 and win.activeTab == "settings", "and it clicks the tab for the player")
-- a tab the window has no room for: Next is there at once
tick(Tour.NEXT_DELAY); next()
check(step() == 11, "step 11: the Raids tab")
win.tabs[3].shown = false
tick(0.1)
check(box.next.shown and framed() == win, "a hidden tab: the window is framed and Next offered")
win.tabs[3].shown = true
win:SetActiveTab("raids")
tick(0.1)

-- Raids last: this week, then My sign-up, then "sign up"
check(step() == 12 and opened[#opened] == "raids/organisation" and view == "week", "step 12 shows This week")
check(framed() == AmazingHub.OrgPanelFrame.views.week.frame, "and frames it")
tick(Tour.NEXT_DELAY); next()
check(step() == 13 and framed() == AmazingHub.OrgPanelFrame.views.mine.button, "step 13 frames the My sign-up button")
tick(0.1)
check(not box.next.shown, "the player clicks it")
view = "mine"
tick(0.1)
check(step() == 14 and box.title.text == "Sign up!" and box.text.text == "Roles, nights, Save. Do it now.", "the last step: sign up")
check(box.next.label.text == "Done", "Done on the last step")
local n = 0
for _ in pairs(spots) do n = n + 1 end
check(n >= 5, "the box jumps around: " .. n .. " places")
tick(Tour.NEXT_DELAY); next()
check(AmazingHubDB.packTour == Tour.VERSION and not Tour.running and not box.shown and not mark.shown, "done: seen")
check(view == "mine" and win.activeTab == "raids", "the player is left on the sign-up")
local before = #opened
win:Hide(); win:Show()
check(#opened == before and not Tour.running, "not again")

-- below the sign-up level the last step says when
level = 30
for _, s in ipairs(Tour.STEPS) do
  if s.id == "signup" then check(s.text() == "Opens at level 58. Come back then and sign up.", "the level line") end
end
level = 60

-- /amazing tour shows it again from the first step, without a close button; /amazing tour skip ends it;
-- other commands pass
SlashCmdList.AMAZINGHUB("tour")
check(Tour.running and step() == 1 and rawget(box, "close") == nil, "/amazing tour: a replay, also without a close button")
SlashCmdList.AMAZINGHUB("tour skip")
check(not Tour.running and AmazingHubDB.packTour == Tour.VERSION, "/amazing tour skip")
SlashCmdList.AMAZINGHUB("help")
check(cmd[#cmd] == "help", "other commands pass")

-- a card scrolled out of the window is not framed there
AmazingHubDB.packTour = nil
SlashCmdList.AMAZINGHUB("tour")
win.tabPanels.home.widgets.adjust.rect = { l = 420, r = 660, t = 150, b = 0 }
tick(Tour.NEXT_DELAY); next(); tick(Tour.NEXT_DELAY); next()
check(step() == 3 and framed() == win, "a card out of sight: the window is framed instead")

-- three errors in a row end the tour instead of leaving it stuck
local tickFn = Tour.Tick
Tour.Tick = function() error("boom") end
local update = Tour.driver.scripts.OnUpdate
for _ = 1, 3 do update(Tour.driver, 1) end
check(not Tour.running and broken == 3 and AmazingHubDB.packTour == Tour.VERSION, "three errors end it")
Tour.Tick = tickFn

-- not before the hub's first-run wizard is done
AmazingHubDB.packTour = nil
onboarded = false
Tour.MaybeStart()
check(not Tour.running, "the wizard first")

-- 0.9.2: everybody does the tour again, also those who finished the 0.9.1 one
AmazingHubDB.packTour = 2
check(Tour.VERSION == 3 and not Tour.Seen(), "a player who saw the 0.9.1 tour gets it again")
print("ok")
