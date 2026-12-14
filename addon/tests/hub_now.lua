-- The Now page as widgets (addon/AmazingHub/Features/Now/NowWidgets.lua): the page is
-- built on fake frames, with a fake of upstream's cards (Features/Now/Dashboard.lua) and of the data it reads.
-- Run by addon/tests/test_hub_now.py with ADDON = the AmazingHub folder.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

local NOOP = { __index = function() return function() end end }
local function obj(parent, kind)
  local o = setmetatable({ parent = parent, kind = kind, shown = true, points = {}, scripts = {}, hooks = {}, text = "" }, NOOP)
  function o:SetPoint(...) self.points[#self.points + 1] = { ... } end
  function o:ClearAllPoints() self.points = {} end
  function o:SetShown(v) self.shown = v and true or false end
  function o:Show() self.shown = true end
  function o:Hide() self.shown = false end
  function o:IsShown() return self.shown end
  function o:IsVisible() return self.shown end
  function o:SetText(t) self.text = t end
  function o:GetText() return self.text end
  function o:SetSize(w, h) self.w, self.h = w, h end
  function o:SetHeight(h) self.h = h end
  function o:SetWidth(w) self.w = w end
  function o:GetFrameLevel() return 1 end
  function o:GetStringWidth() return 30 end
  function o:SetScript(k, fn) self.scripts[k] = fn end
  function o:HookScript(k, fn) self.hooks[k] = fn end
  function o:CreateTexture() return obj(self, "Texture") end
  function o:CreateFontString() return obj(self, "FontString") end
  return o
end
function CreateFrame(kind, _, parent) return obj(parent, kind) end
function GetServerTime() return 1790000000 end
function date() return "12:00" end
local ticker
C_Timer = { NewTicker = function(_, fn) ticker = fn; return { Cancel = function() ticker = nil end } end }

local settings, opened, responsive = {}, {}, nil
local UI = { SCROLL_GUTTER = 14 }
function UI:CreatePanel(parent) return obj(parent, "Panel") end
function UI:CreateHeaderText(parent, text) local t = obj(parent, "FontString"); t.text = text; return t end
function UI:CreateButton(parent, text) local b = obj(parent, "Button"); b.text = text; return b end
function UI:CreateText(parent, text) local t = obj(parent, "FontString"); t.text = text; return t end
function UI:CreateScrollFrame(parent) return obj(parent, "Scroll"), obj(parent, "Content") end
function UI:BindScrollChildWidth() end
function UI:MakeResponsive(_, fn) responsive = fn end
function UI:IsFeatureAllowed() return true end
function UI:GetFeature(id) return id end
function UI:OpenWindow(id, sub) opened[#opened + 1] = id .. "/" .. tostring(sub) end
UI.Agora = {
  Clock = function(dt) return "in " .. dt end,
  Gutter = function() return 12 end,
  RosterLoading = function() return false end,
  NextRaid = function() return { title = "Test raid", when = 1790003600 } end,
  NeedsMe = function() return { { text = "2 trial(s) ready to review", urgent = true, id = "trials" } } end,
  Activity = function() return { { ts = 1789999000, text = "Somebody joined the guild", id = "roster" } } end,
  Notices = function() return {} end,
}

AmazingHub = {
  UI = UI, db = {}, ROSTER_GAP = 5,
  Colors = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1 } end }),
  Compat = { RegisterEvent = function() end },
  Calendar = { GetComposition = function() return { yes = 7 } end },
  GuildBank = {
    Store = function() return { moneyNow = 1234567, requests = { x = { st = "open" }, y = { st = "filled" } } } end,
    Newest = function() return 1789990000, "Banker" end,
    Fill = function() return 40, 98 end,
  },
  CraftOrders = {
    IsActive = function() return true end, StateOf = function(o) return o.st end, NameOf = function(k) return k end,
    ItemText = function(item) return "[item " .. item .. "]" end, InboxCount = function() return 1 end,
    Rows = function(_, view) return view == "forme" and { { id = "a", item = 5, n = 3, who = "Buyer", st = "open" } } or {} end,
  },
}
function AmazingHub:GetSetting(k) return settings[k] end
function AmazingHub:SetSetting(k, v) settings[k] = v end
function AmazingHub:ApplyFont() end
function AmazingHub:LocalDate() return "Mon 1 Jan, 20:00" end
function AmazingHub:TimeAgo() return "2 h ago" end
function AmazingHub:Coalesce(_, _, fn) fn() end
-- Unlike the game's, this one lets an error through: a mistake in the page must fail the test.
function AmazingHub:SafeCall(fn, ...) return true, fn(...) end

-- Upstream's cards: six, and a fill that lays its grid out first, as Features/Now/Dashboard.lua does.
local upstreamFills = 0
function AmazingHub:CreateDashboardPanel(home)
  local cards = {}
  for i = 1, 6 do cards[i] = obj(home, "Card") end
  home.dash = { cards = cards, setup = obj(home, "Card") }
  return function()
    home.Layout(640, 400, true, 12)
    upstreamFills = upstreamFills + 1
  end
end
-- as the real one (Features/Now/Agora.lua, cleanup C4b): hands over to the pack's page, never builds its own
function AmazingHub:CreateNowPanel(panel, win)
  if AmazingHub.NowWidgets and AmazingHub.NowWidgets.Panel and AmazingHub.UI.Agora and AmazingHub.CreateDashboardPanel then
    return AmazingHub.NowWidgets.Panel(panel, win)
  end
  error("upstream's Now tab was built")
end

dofile(ADDON .. "/Features/Now/NowWidgets.lua")
local N = AmazingHub.NowWidgets

local panel = obj(nil, "Panel")
panel.ticker = false   -- the fake answers every unknown field with a function
AmazingHub:CreateNowPanel(panel, nil)
check(responsive and panel.Refresh and panel.widgets, "the page was not built")
responsive(panel, 1000, 600)
panel.hooks.OnShow()

local W = panel.widgets
local function shownIds()
  local t = {}
  for _, w in ipairs(N.WIDGETS) do
    if W[w.id] and W[w.id].shown then t[#t + 1] = w.id end
  end
  return table.concat(t, ",")
end
check(shownIds() == "adjust,needs,raid,orders,chat,activity,event,pulse,bank,ready", "default widgets: " .. shownIds())
check(not panel.home.dash.setup.shown, "the website's setup card shows")
check(upstreamFills == 1, "upstream's cards were filled " .. upstreamFills .. " times")

-- three in a row, 190 high, across 986 px (the scroll bar keeps 14)
local cw = math.floor((986 - 24) / 3)
check(W.raid.w == cw and W.raid.h == 190, "widget size " .. tostring(W.raid.w) .. "x" .. tostring(W.raid.h))
local p = W.orders.points[1]   -- the fourth widget starts the second row
check(p[2] == 0 and p[3] == -(190 + 12), "fourth widget at " .. tostring(p[2]) .. "," .. tostring(p[3]))
-- three in a row, the second 2 high: it takes places 2 and 5, the fifth widget moves to place 6
local places, prow = N.Place(3, { 1, 2, 1, 1, 1 })
check(places[2].col == 1 and places[2].row == 0 and places[4].col == 0 and places[4].row == 1
  and places[5].col == 2 and places[5].row == 1 and prow == 2, "a 2-high widget takes the place below it")
check(panel.content.h == 4 * 190 + 3 * 12, "page height " .. tostring(panel.content.h))

-- what our own widgets say
local function rowText(card, i) return card.rows[i] and card.rows[i].shown and card.rows[i].text.text or nil end
check(rowText(W.needs, 1) == "2 trial(s) ready to review", "needs me: " .. tostring(rowText(W.needs, 1)))
check(rowText(W.activity, 1) == "Somebody joined the guild", "activity")
check(rowText(W.orders, 1):find("[item 5] x3", 1, true) and rowText(W.orders, 1):find("from Buyer", 1, true), "orders: " .. rowText(W.orders, 1))
check(rowText(W.bank, 1) == "40 of 98 slots used", "bank slots: " .. tostring(rowText(W.bank, 1)))
check(rowText(W.bank, 2) == "1 request(s) waiting", "bank requests: " .. tostring(rowText(W.bank, 2)))
check(rowText(W.bank, 3) == "Read 2 h ago by Banker", "bank read: " .. tostring(rowText(W.bank, 3)))
W.needs.rows[1].scripts.OnClick(W.needs.rows[1])
W.bank.rows[2].scripts.OnClick(W.bank.rows[2])
check(opened[1] == "trials/nil" and opened[2] == "bank/requests", "rows open their screen: " .. table.concat(opened, " "))

-- the countdown ticks without a full refresh
ticker()
check(upstreamFills == 1, "a tick refilled everything")

-- settings repaint the page at once
N.SetOn("event", false); N.SetOn("ready", false); N.SetOn("pulse", false); N.SetOn("chat", false)
check(shownIds() == "adjust,needs,raid,orders,activity,bank", "after switching upstream's cards off: " .. shownIds())
local fills = upstreamFills
panel.Refresh()
check(upstreamFills == fills, "upstream's fill ran with none of its cards shown")
N.SetPerRow(2); N.SetSize("small")
check(W.raid.w == math.floor((986 - 12) / 2) and W.raid.h == 150, "two in a row, small")
check(panel.content.h == 3 * 150 + 2 * 12, "page height after the change " .. tostring(panel.content.h))

print("ok")
