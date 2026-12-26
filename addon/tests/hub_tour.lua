-- The lesson player (addon/AmazingHub/Features/Tour/Tour.lua): the gold frame on the step's feature and the box jumping
-- beside it, the steps the player does themselves, Later, the X, the closed hub, combat, the way out of a stuck step,
-- /amazing tour and /amazing tour skip. A made-up lesson and fake frames; the real lessons: hub_tour_hooks.lua.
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
function UI:CreateCloseButton() return obj("Button") end
AmazingHub = { UI = UI, Colors = {}, Compat = {}, RosterFrame = win }
local cmd = {}
-- The /amazing command as Core/Commands.lua starts: the tour's words first.
SlashCmdList = { AMAZINGHUB = function(msg)
  if AmazingHub.PackTour and AmazingHub.PackTour.Command(msg) then return end
  cmd[#cmd + 1] = msg
end }
local broken = 0
function AmazingHub:SafeCall(fn, ...) local ok, err = pcall(fn, ...); if not ok then broken = broken + 1 end; return ok, err end
local craftsOn = true
AmazingHub.PackSearch = { TabShown = function(def) return craftsOn or def ~= features.recipes end }
local list = {}
AmazingHub.StartHere = { Open = function() list[#list + 1] = "open" end, PutAway = function() list[#list + 1] = "away" end }

local Tour = dofile(ADDON .. "/Features/Tour/Tour.lua")
local did, ended, lost, left = false, {}, false, 0
local LESSON = { id = "test", steps = {
  { id = "look", title = "Now", text = "Look at this.", tab = "home",
    target = function(w) return w.tabPanels.home.widgets.adjust end, at = { "below", "right" },
    leave = function() left = left + 1 end },
  Tour.TabStep("recipes", "Recipes and crafters."),
  { id = "do", title = "Do it", text = "Now you.", hint = "Click it.", later = true, tab = "recipes", needs = "recipes",
    target = function(w) return w.tabPanels.recipes end, done = function() return did end,
    lost = function() return lost end, at = { "right", "left", "inside" } },
  { id = "end", title = "Done", text = "That was it.", tab = "recipes", at = { "inside" } },
}, onEnd = function(finished) ended[#ended + 1] = finished end }

check(#Tour.Steps(LESSON) == 4, "all steps")
craftsOn = false
check(#Tour.Steps(LESSON) == 2, "no step for a tab the player does not have")
craftsOn = true

check(Tour.Start(nil) == false and not Tour.running, "nothing to play")
check(Tour.Start(LESSON) and Tour.running and opened[#opened] == "home/nil", "the first step's tab opens")
local box, mark = named.AmazingHubTour, named.AmazingHubTourMark
check(box.shown and mark.shown and box.count.text == "1 / 4", "the box, the gold frame and the count")
check(box.text.w == Tour.BOX_W - 24, "the text has a fixed width, so it wraps (0.9.1 cut it to one line)")
check(not box.back.shown, "no Back on the first step")
local function tick(dt) now = now + (dt or 0.1); Tour.Tick() end
local function step() return (box.count.text:match("^(%d+)")) + 0 end
local function framed() return mark.points[1] and mark.points[1][2] end
local function press(b) b.scripts.OnClick(b) end
local function spot() local q = box.points[1]; return q[4] .. "," .. q[5] end

-- a step to look at: Next after a moment, so nobody clicks through blind
tick(0.1)
check(box.next.shown and box.next.enabled == false, "Next waits")
press(box.next)
check(step() == 1, "a press before the wait does nothing")
check(framed() == win.tabPanels.home.widgets.adjust and spot() == "420,660", "the card is framed, the box under it: " .. spot())
check(named.AmazingHubTourShade.shown, "the rest of the window is dimmed")
tick(Tour.NEXT_DELAY); press(box.next)
check(step() == 2 and left == 1, "on, and the step tidied up")

-- a tab: the player clicks it; after a long wait Next does
check(framed() == win.tabs[2] and box.hint.text == "Click the Crafts tab.", "the tab is framed")
tick(5)
check(step() == 2 and not box.next.shown and win.activeTab ~= "recipes", "it waits for the click")
win.tabs[2].shown = false
tick()
check(box.next.shown and framed() == win, "a tab the window has no room for: Next is there at once")
win.tabs[2].shown = true
tick(Tour.STUCK_AFTER)
check(box.next.shown, "Next is offered after a long wait")
press(box.next)
check(step() == 3 and win.activeTab == "recipes", "and clicks the tab for the player")

-- a step only the player can do: Later from the start; hidden in combat; brought back from another tab
check(box.next.shown and box.next.label.text == "Later" and box.next.enabled, "Later is there at once")
combat = true; tick()
check(not box.shown and Tour.running, "hidden in combat")
combat = false; tick()
check(box.shown and step() == 3, "and back after it")
win.activeTab = "home"; win.tabPanels.recipes.shown = false
tick(1.1)
check(win.activeTab == "recipes", "brought back to the step's tab")
win.tabPanels.recipes.shown = true
press(box.next)
check(not Tour.running and not box.shown and ended[1] == false, "Later ends the lesson, not finished")

-- done by the player: on by itself, to the end
Tour.Start(LESSON); tick(Tour.NEXT_DELAY); press(box.next); win:SetActiveTab("recipes"); tick()
check(step() == 3, "the click on the tab moves on")
did = true; tick()
check(step() == 4 and box.next.label.text == "Done", "done: the last step")
tick(Tour.NEXT_DELAY); press(box.next)
check(not Tour.running and ended[2] == true and not mark.shown, "finished")

-- the ways out: the X, the closed hub, what the step is about gone
Tour.Start(LESSON); press(box.close)
check(not Tour.running and ended[3] == false, "the X ends it")
Tour.Start(LESSON); win:Hide(); tick()
check(not Tour.running and ended[4] == false and not box.shown, "closing the hub ends it")
win:Show()
check(not Tour.running, "opening the hub starts nothing")
did = false
Tour.Start(LESSON); tick(Tour.NEXT_DELAY); press(box.next); win:SetActiveTab("recipes"); tick()
lost = true; tick()
check(not Tour.running and ended[5] == false, "nothing left to show: ended")
lost, combat = false, true
check(Tour.Start(LESSON) == false, "none starts in combat")
combat = false

-- one lesson at a time
Tour.Start(LESSON); Tour.Start(LESSON)
check(#ended == 6 and Tour.running and step() == 1, "a second start ends the first")

-- a card scrolled out of the window is not framed there
win.tabPanels.home.widgets.adjust.rect = { l = 420, r = 660, t = 150, b = 0 }
tick()
check(framed() == win, "a card out of sight: the window is framed instead")

-- /amazing tour opens the list, /amazing tour skip ends the lesson and puts the list away; other commands pass
SlashCmdList.AMAZINGHUB("tour skip")
check(not Tour.running and list[1] == "away", "/amazing tour skip")
SlashCmdList.AMAZINGHUB("tour")
check(list[2] == "open" and not Tour.running, "/amazing tour")
SlashCmdList.AMAZINGHUB("help")
check(cmd[#cmd] == "help" and #list == 2, "other commands pass")

-- three errors in a row end a lesson instead of leaving it stuck
Tour.Start(LESSON)
local tickFn = Tour.Tick
Tour.Tick = function() error("boom") end
local update = Tour.driver.scripts.OnUpdate
for _ = 1, 3 do update(Tour.driver, 1) end
check(not Tour.running and broken == 3, "three errors end it")
Tour.Tick = tickFn
print("ok")
