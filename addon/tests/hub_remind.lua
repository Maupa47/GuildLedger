-- "Can you still raid on these days?" (addon/AmazingHub/Features/Raids/OrgRemind.lua) with the real Org.lua, OrgForm.lua and
-- RaidNews.lua on fake frames. Synthetic names only. Run by addon/tests/test_hub_raids.py.
local function check(c, what) if not c then error("FAIL: " .. what, 0) end end
local NOOP = { __index = function(_, k) if type(k) == "string" and k:match("^%u") then return function() end end end }
local function obj()
  local o = setmetatable({ shown = true, scripts = {}, text = "" }, NOOP)
  function o:SetShown(v) self.shown = v and true or false end
  function o:Show() self.shown = true end
  function o:Hide() self.shown = false end
  function o:IsShown() return self.shown end
  function o:SetText(t) self.text = t end
  function o:SetScript(k, fn) self.scripts[k] = fn end
  function o:GetHeight() return 26 end
  return o
end
function CreateFrame() return obj() end
UIParent = obj()
local clock, level, fight, inside, setting = 1796900000, 60, false, false, nil
function GetServerTime() return clock end
function GetTime() return clock end
function time() return clock end
function UnitLevel() return level end
function GetRealmName() return "Realm" end
function InCombatLockdown() return fight end
function IsInInstance() return inside end
local UI = {}
function UI:CreateText(_, t) local o = obj(); o.text = t; return o end
function UI:CreateButton(_, t) local o = obj(); o.label = obj(); o.label.text = t; return o end
function UI:SetSelected() end
function UI:SetStateLine(b, s) b.state = s end
function UI:Edge() return 1 end
function UI:StylePopup() end
local opened
function UI:OpenWindow(tab) opened = tab end
AmazingHub = { UI = UI, Colors = { popup = { r = 0, g = 0, b = 0 } }, db = { profile = {}, members = {} },
  Compat = { PlayerName = function() return "Me Myself" end, RealmOffset = function() return 3600 end },
  SyncService = { OFFICER_DOMAINS = {}, MEMBER_ACTIONS = {}, On = function() end, Publish = function() end } }
function AmazingHub:GetPlayerKey(n) return n .. "-Realm" end
function AmazingHub:IsOfficer() return false end
function AmazingHub:GetSetting() return setting end
function AmazingHub:SafeCall(fn, ...) return fn(...) end
local published = {}
AmazingHub.OrgPlan = { Published = function(w) return published[w] end, WeeksNow = function() return { 1 } end }
dofile(ADDON .. "/Features/Raids/Org.lua")
dofile(ADDON .. "/Features/Raids/OrgForm.lua")
dofile(ADDON .. "/Features/Raids/RaidNews.lua")
local R = dofile(ADDON .. "/Features/Raids/OrgRemind.lua")
local Org, F, News = AmazingHub.Org, AmazingHub.OrgForm, AmazingHub.RaidNews
local DAY = 86400

check(not R.Check(), "not signed up: not this window")
local rec = assert(Org.Save({ r = "TD", s = 3, n = 2, w = "WNCBWNN" }))
check(not R.Check(), "just saved")
clock = clock + 2 * DAY - 1
check(not R.Check(), "not before two days")
clock = clock + 1
fight = true; check(not R.Check(), "not in a fight"); fight = false
inside = true; check(not R.Check(), "not in an instance"); inside = false
level = 59; check(not R.Check(), "not below the seat level"); level = 60
setting = false; check(not R.Check(), "not when the raid cards are off"); setting = nil
News.card = obj(); check(not R.Check(), "not over the raid news card"); News.card = nil
AmazingHub.PackTour = { running = true }; check(not R.Check(), "not in the tour"); AmazingHub.PackTour = nil
AmazingHub.OrgSteps = { S = { panel = { IsVisible = function() return true end } } }
check(not R.Check(), "not while they look at their sign-up"); AmazingHub.OrgSteps = nil
AmazingHub.Guest = { Is = function() return true end, DB = function() return AmazingHub.db.org end }
check(not R.Check(), "not for guests"); AmazingHub.Guest = nil
check(R.Check() and R.card.shown, "two days after the last answer")
local c, week = R.card, Org.WeekNum(clock) + 1
check(c.week == week and c.days[1].dateKey == Org.WeekKeys(week)[1] and c.days[1].answer.text == "Want" and c.days[2].answer.text == "No",
  "next week, as signed up")
check(c.yes.label.text == "Yes, still right" and c.line.text == "Me Myself: Barrow Deeps and Hyjal Summit, 2 nights a week at most.", c.line.text)
c.yes.scripts.OnClick()
check(not c.shown and Org.Mine().ok == clock and Org.Mine().f == rec.f and not R.Check(), "confirmed, the place kept, quiet again")

clock = clock + 2 * DAY
published[Org.WeekNum(clock) + 1] = {}
check(R.Check() and c.week == Org.WeekNum(clock) + 2, "a published week is not asked about")
c.days[1].scripts.OnClick(c.days[1])
c.menu.buttons.N.scripts.OnClick()
check(c.yes.label.text == "Save" and c.days[1].answer.text == "No" and Org.Mine().d == nil, "a day changed, not saved yet")
check(R.Check() and c.dirty, "the timer leaves an open window alone")
c.yes.scripts.OnClick()
check(Org.Mine().d[Org.WeekKeys(c.week)[1]] == "N" and Org.Mine().w == "WNCBWNN", "saved for that date only")

clock = clock + 2 * DAY
check(R.Check(), "asks again")
c.later.scripts.OnClick()
check(not c.shown and not R.Check(), "Later")
clock = clock + R.LATER
check(R.Check(), "is not forever")
fight = true; check(not R.Check() and not c.shown, "a fight hides it"); fight = false
check(R.Check(), "back after it")
AmazingHub.OrgPanelFrame = { SelectView = function(v) opened = opened .. v end }
c.open.scripts.OnClick()
check(opened == "raidsmine" and not c.shown, "Open my sign-up: " .. tostring(opened))
clock = clock + R.LATER
AmazingHub.db.org.cfgDoc = { rev = 1, at = clock, by = "x", v = { remindDays = 0 } }
check(not R.Check(), "0 switches it off for the guild")
AmazingHub.db.org.cfgDoc.v.remindDays = 7
check(not R.Check(), "or another number of days")
check(Org.ValidateCfg({ remindDays = 7 }).remindDays == 7 and not Org.ValidateCfg({ remindDays = 99 }), "in its range")
do   -- a changed day counts, however the window closes (admin, 2026-12-28)
  AmazingHub.db.org.cfgDoc.v.remindDays = 2
  clock = clock + 2 * DAY
  check(R.Check(), "asks")
  local key = Org.WeekKeys(c.week)[2]
  c.days[2].scripts.OnClick(c.days[2]); c.menu.buttons.B.scripts.OnClick()
  c.later.scripts.OnClick()
  check(not c.shown and Org.Mine().d[key] == "B", "Later keeps a changed day")
  clock = clock + 2 * DAY
  check(R.Check(), "asks again")
  c.days[2].scripts.OnClick(c.days[2]); c.menu.buttons.W.scripts.OnClick()
  local newest = Org.Mine()
  newest.at = newest.at + 1
  fight = true; R.Check(); fight = false
  check(not c.shown and Org.Mine() == newest, "not over a sign-up saved elsewhere")
end
-- The wishlist's line (admin, 2027-01-01)
check(R.WishText() == nil, "no wishlists here: no line")
local mine, soft = {}, true
AmazingHub.Wishes = { Raids = function() return { {} } end, Mine = function() return mine end, MyKey = function() return "me" end }
AmazingHub.Reserves = { Of = function() return { [1] = 5 } end, Enabled = function() return soft end }
check(R.WishText():find("is empty", 1, true), "an empty list")
mine = { 1, 2, 3 }
check(R.WishText() == "Your wishlist: 3 items, 1 reserved. Anything to change?", "what is on it: " .. R.WishText())
soft = false
check(R.WishText() == "Your wishlist: 3 items. Anything to change?", "reserves are off")
clock = clock + 30 * DAY
assert(Org.Save({ r = "TD", s = 3, n = 2, w = "WNCBWNN" }))
clock = clock + 2 * DAY
check(R.Check() and R.card.wishes.shown and R.card.wish.text:find("3 items", 1, true), "in the window")
opened = nil
R.card.wishes.scripts.OnClick()
check(opened == "raids" and not R.card:IsShown(), "the button opens the page")
check(not R.Check(), "and the window waits as after Later")
return "ok"
