-- Frames that remember, for checks that run on the whole hub loaded in TOC order (addon/tests/test_toc_load.py's
-- loader, toc_stub.lua). The test file joins this text in front of its check file (the loader takes dofile away),
-- after the load: a frame records its text, shown state, scripts, hooks, text insets and focus, and answers every other
-- method with nothing (a width or height with 0, a level or scale with 1), so the hub's real window can be built.
-- Used by hub_search_hooks.lua and hub_tour_hooks.lua (cleanup C4b, Search and Tour).

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

local function noop() end
local function zero() return 0 end
local function one() return 1 end
local frame
local METHODS = {}
-- Child frames the game makes from a template: not there (a method of that name would be a function).
local CHILDREN = { ScrollBar = true, ScrollUpButton = true, ScrollDownButton = true, ThumbTexture = true }
function METHODS:SetScript(k, fn) self.scripts[k] = fn; self.hooks[k] = {} end
function METHODS:GetScript(k) return self.scripts[k] end
function METHODS:HookScript(k, fn) local h = self.hooks[k] or {}; self.hooks[k] = h; h[#h + 1] = fn end
function METHODS:Show() self.shown = true; self:Fire("OnShow") end
function METHODS:Hide() local was = self.shown; self.shown = false; if was then self:Fire("OnHide") end end
function METHODS:SetShown(v) if v then self:Show() else self:Hide() end end
function METHODS:IsShown() return self.shown end
function METHODS:IsVisible() return self.shown end
function METHODS:SetText(t) self.text = t end
function METHODS:GetText() return self.text end
function METHODS:GetParent() return self.parent end
function METHODS:SetTextInsets(l, r) self.insets = { l, r } end
function METHODS:SetFocus() self.focus = true end
function METHODS:ClearFocus() self.focus = false end
function METHODS:HasFocus() return self.focus == true end
function METHODS:Fire(k, ...)
  if self.scripts[k] then self.scripts[k](self, ...) end
  for _, fn in ipairs(self.hooks[k] or {}) do fn(self, ...) end
end
local function region(parent, kind)
  local o = frame(parent, kind)
  if parent then parent.regions[#parent.regions + 1] = o end
  return o
end
METHODS.CreateFontString = function(self) return region(self, "FontString") end
METHODS.CreateTexture = function(self) return region(self, "Texture") end
METHODS.CreateMaskTexture = function(self) return region(self, "Texture") end
METHODS.CreateAnimationGroup = function(self) return frame(nil, "AnimationGroup") end
METHODS.CreateAnimation = function(self) return frame(nil, "Animation") end
frame = function(parent, kind)
  local o = { parent = parent, kind = kind, shown = true, scripts = {}, hooks = {}, kids = {}, regions = {}, text = "" }
  setmetatable(o, { __index = function(_, k)
    if METHODS[k] then return METHODS[k] end
    if type(k) ~= "string" or not k:match("^%u") or CHILDREN[k] then return nil end
    if k:match("^Get.*Width$") or k:match("^Get.*Height$") then return zero end
    if k:match("Level$") or k:match("Scale$") then return one end
    return noop
  end })
  return o
end
function CreateFrame(kind, name, parent)
  local f = frame(parent, kind)
  if parent and parent.kids then parent.kids[#parent.kids + 1] = f end
  if name then _G[name] = f end
  return f
end
UIParent = frame(nil, "Frame")
UIFrameFadeIn = noop
local chat = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chat[#chat + 1] = m end }
function GetTime() return 1000 end
function IsInGuild() return true end
function GetGuildInfo() return AmazingHub.Guest and AmazingHub.Guest.GUILD or "Amazing" end   -- ours: not a guest

local A, UI = AmazingHub, AmazingHub.UI
A.db = { settings = { officerMaxRank = 1 }, members = {}, altLinks = {} }
