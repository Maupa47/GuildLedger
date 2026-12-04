-- The tour (addon/hub-extra/Tour.lua): its steps, once per account, again with /amazing tour. Fake frames.
ADDON = ADDON or "."
local function check(cond, what) if not cond then error("FAIL: " .. what, 0) end end
local NOOP = { __index = function() return function() end end }
local function obj(kind)
  local o = setmetatable({ kind = kind, shown = false, scripts = {}, hooks = {}, text = "" }, NOOP)
  function o:Show() self.shown = true end
  function o:Hide() self.shown = false; if self.hooks.OnHide then self.hooks.OnHide(self) end end
  function o:IsShown() return self.shown end
  function o:SetText(t) self.text = t end
  function o:SetScript(k, fn) self.scripts[k] = fn end
  function o:HookScript(k, fn) self.hooks[k] = fn end
  function o:GetWidth() return 340 end
  function o:GetStringHeight() return 40 end
  return o
end
function CreateFrame(kind) return obj(kind) end
UIParent = obj("Frame")
function IsInGuild() return true end
function InCombatLockdown() return false end
local opened = {}
local win = obj("Window")
local UI = { features = { home = {}, roster = {}, recipes = {}, raids = {}, loot = {}, guild = {}, settings = {} } }
function UI:OpenWindow(id, sub) opened[#opened + 1] = id .. "/" .. tostring(sub); win:Show(); if win.hooks.OnShow then win.hooks.OnShow(win) end; return true end
function UI:GetMainWindow() return win end
function UI:CreatePanel() return obj("Panel") end
function UI:CreateText() return obj("FontString") end
function UI:CreateButton(_, text) local b = obj("Button"); b.label = obj("FontString"); b.label.text = text; return b end
local onboarded = true
AmazingHub = { UI = UI, Colors = {}, Compat = {} }
function AmazingHub:SafeCall(fn, ...) return pcall(fn, ...) end
function AmazingHub:GetSetting(k) if k == "onboarded" then return onboarded end end
AmazingHub.PackSearch = { TabShown = function(def) return def ~= UI.features.loot end }   -- Loot switched off here
local cmd = {}
SlashCmdList = { AMAZINGHUB = function(msg) cmd[#cmd + 1] = msg end }
AmazingHubDB = {}

local Tour = dofile(ADDON .. "/UI/Tour.lua")
local steps = Tour.Steps()
local tabs = {}
for _, s in ipairs(steps) do tabs[#tabs + 1] = s[3] end
check(table.concat(tabs, ","):find("loot") == nil and table.concat(tabs, ","):find("ledger") == nil, "steps for tabs this player has: " .. table.concat(tabs, ","))
check(steps[1][3] == "home" and steps[#steps][3] == "settings", "from Now to Settings")

-- the first time the window opens: the tour starts, step by step, and is not shown again
UI:GetMainWindow()
UI:OpenWindow("roster")
check(Tour.running and opened[#opened] == "home/nil", "the tour opened the first step's tab")
local f = AmazingHub.PackTour and _G.AmazingHubTour or nil
Tour.Go(6)
check(opened[#opened] == "raids/organisation", "the sign-up step opens Raids > Organisation")
Tour.Go(#steps)
Tour.Stop()
check(AmazingHubDB.packTour == Tour.VERSION and not Tour.running, "seen")
local before = #opened
win.hooks.OnShow(win)
check(#opened == before and not Tour.running, "not again")
-- /amazing tour shows it again; other commands pass
SlashCmdList.AMAZINGHUB("tour")
check(Tour.running, "/amazing tour")
SlashCmdList.AMAZINGHUB("help")
check(cmd[#cmd] == "help", "other commands pass")
Tour.Stop()
-- not before the hub's first-run wizard is done
AmazingHubDB.packTour = nil
onboarded = false
Tour.MaybeStart()
check(not Tour.running, "the wizard first")
print("ok")
