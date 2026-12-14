-- The Forever look's window chrome (addon/AmazingHub/UI/Style/StyleForever.lua) on a fake
-- of the window UI/Window.lua builds: like the real one, it runs what registered with UI:OnMainWindow once it is made,
-- and its layout ends with the look's step (Style:After); StyleWire.lua attaches the chrome to both (cleanup C4b,
-- Style; hub_window.lua runs the real window). Run by addon/tests/test_hub_style.py with ADDON = the AmazingHub folder.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

-- A widget method is capitalised; a field the addon keeps on a frame is not, and reads as unset.
local NOOP = { __index = function(_, k) if type(k) == "string" and k:match("^%u") then return function() end end end }
local function obj(parent, kind)
  local o = setmetatable({ parent = parent, kind = kind, shown = true, points = {}, scripts = {}, hooks = {}, text = "" }, NOOP)
  function o:SetPoint(...) self.points[#self.points + 1] = { ... } end
  function o:ClearAllPoints() self.points = {} end
  function o:SetShown(v) self.shown = v and true or false end
  function o:Show() self.shown = true end
  function o:Hide() self.shown = false end
  function o:IsShown() return self.shown end
  function o:SetText(t) self.text = t end
  function o:GetText() return self.text end
  function o:SetSize(w, h) self.w, self.h = w, h end
  function o:GetWidth() return self.w or 1000 end
  function o:GetHeight() return self.h or 620 end
  function o:GetFrameLevel() return self.level or 10 end
  function o:SetFrameLevel(n) self.level = n end
  function o:SetScript(k, fn) self.scripts[k] = fn end
  function o:GetScript(k) return self.scripts[k] end
  function o:HookScript(k, fn) self.hooks[k] = fn end
  function o:SetTexture(file, wrap) self.file, self.wrap = file, wrap end
  function o:SetTexCoord(...) self.coords = { ... } end
  function o:SetVertexColor(r) self.tint = r end
  function o:CreateTexture() return obj(self, "Texture") end
  function o:CreateMaskTexture() return obj(self, "Mask") end
  function o:CreateFontString() return obj(self, "FontString") end
  return o
end
function CreateFrame(kind, _, parent) return obj(parent, kind) end
GameFontNormal = {}

local settings, tabard, emblems, layouts = {}, { background = { 100, 20, 20 } }, 0, {}
function SetLargeGuildTabardTextures() emblems = emblems + 1 end
NineSliceUtil = {
  GetLayout = function(name) return (name == "ButtonFrameTemplateNoPortrait" or name == "PortraitFrameTemplate") and { name = name } or nil end,
  ApplyLayout = function(frame, layout) layouts[#layouts + 1] = layout.name; frame.layout = layout.name end,
}

local built = 0
local function window()
  local f = obj(nil, "Window")
  f.__nine = { TopEdge = obj(f, "Texture"), LeftEdge = obj(f, "Texture") }
  f.titleBar, f.footer, f.content = obj(f, "Frame"), obj(f, "Frame"), obj(f, "Frame")
  f.closeButton, f.minimise, f.wordmark = obj(f, "Button"), obj(f, "Button"), obj(f, "FontString")
  f.grip = obj(f, "Button")
  f.wordmark.text = "AmazingHub"
  f.band = "full"
  f.layouts, f.titles = 0, 0
  f.Layout = function(self)
    self.layouts = self.layouts + 1
    self.closeButton.points = { { "RIGHT" } }
    AmazingHub.Style:After("Layout", self)
  end
  f.LayoutTitle = function(self) self.titles = self.titles + 1 end
  f.titleBar.scripts.OnDragStart = function() f.dragged = true end
  built = built + 1
  return f
end

local current
local whenMade, madeFor = {}, {}
AmazingHub = {
  -- UI/Window.lua's, as far as the chrome leans on it: what runs once a window is made, and the window.
  UI = {
    OnMainWindow = function(_, fn) whenMade[#whenMade + 1] = fn end,
    GetMainWindow = function()
      if current and not madeFor[current] then
        madeFor[current] = true
        for _, fn in ipairs(whenMade) do fn(current) end
      end
      return current
    end,
  },
  Style = { current = "amazinghub", FOREVER = { window = {} }, _HasArt = function() return true end,
            After = function(_, name, ...)   -- Core/Style.lua's
              local SF = AmazingHub.StyleForever
              local step = SF and SF.Wire and SF.Wire.After and SF.Wire.After[name]
              if step then step(...) end
            end },
  Colors = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1 } end }),
  Compat = { GuildTabard = function() return tabard end },
}
function AmazingHub:GetSetting(k) return settings[k] end
function AmazingHub:SetSetting(k, v) settings[k] = v end
function AmazingHub:ApplyFont() end
function AmazingHub:SafeCall(fn, ...) return true, fn(...) end

dofile(ADDON .. "/UI/Style/StyleForever.lua")
-- The look's entry file attaches the chrome to the window. Without the parts (StyleKit.lua, not loaded here) the frame
-- is still attached, and the rest of the look reads as not drawn.
dofile(ADDON .. "/UI/Style/StyleWire.lua")
local SF = AmazingHub.StyleForever
check(SF.Card == nil and SF.Wire and SF.Wire.After.Layout and SF.Wire.On() == false and SF.Wire.After.CreateButton == nil,
  "without the parts: the frame's steps only, and the look reads as not drawn")

-- Modern style: nothing of ours.
current = window()
check(SF.Chrome(current) == nil, "the Modern style got the stock frame")
check(AmazingHub.UI:GetMainWindow() == current and current.layouts == 0 and current.__nine.TopEdge.shown,
  "the Modern window was touched")

-- Classic style, a guild with a tabard: the portrait frame.
AmazingHub.Style.current = "forever"
current = window()
local f = current
local room = SF.Chrome(f)
check(room and room.top == 26 and room.side == 3 and room.foot == 3, "insets with the medallion")
check(AmazingHub.UI:GetMainWindow() == f, "the window comes back")
local ch = f.__amzChrome
check(SF.error == nil, "building failed: " .. tostring(SF.error))
check(ch.art.layout == "PortraitFrameTemplate", "layout " .. tostring(ch.art.layout))
check(not f.__nine.TopEdge.shown, "upstream's quarter-size frame still shows")
f.__nine.TopEdge:SetShown(true)
check(not f.__nine.TopEdge.shown, "upstream's size check brought its frame back")
check(ch.page.file:find("parchment.tga", 1, true) and ch.page.wrap == "REPEAT" and ch.page.tint == SF.DEPTH.page,
  "the page is not the parchment")
check(ch.footLeather.file:find("leather.tga", 1, true) and ch.footSeam == nil, "footer: leather, no seam")
check(f.grip.w == 22 and f.grip.level == 42, "the resize grip is larger and over the frame")
local c = ch.page.coords   -- 996 x 597 of a 512 px tile, from a random origin
check(math.abs((c[2] - c[1]) - 996 / 512) < 1e-6 and math.abs((c[4] - c[3]) - 597 / 512) < 1e-6, "the page's tiling")
check(ch.footLeather.coords[1] ~= ch.page.coords[1], "two elements share one offset")
check(emblems == 2 and ch.medallion and ch.watermark.shown, "medallion and watermark")
check(ch.logo.w == 56 and ch.logo.h == 64 and ch.logo.points[1][1] == "CENTER" and ch.logo.points[1][4] == 25
  and ch.logo.points[1][5] == -23, "the emblem is where the game's guild window puts it")
check(ch.title.text == "Amazing Hub", "title")
check(f.layouts == 1, "the window was not laid out again")
check(f.closeButton.w == 28 and f.closeButton.points[1][1] == "TOPRIGHT" and f.minimise.w == 28, "stock-size buttons in the band")
check(f.wordmark.text == "" and f.titleLeft == 65 and f.titles == 1, "the toolbar row starts right of the medallion")
ch.band.scripts.OnDragStart()
check(f.dragged, "the title band does not drag the window")
AmazingHub.UI:GetMainWindow()
check(f.layouts == 1, "built twice")

-- Folded to its bar: upstream's flat line, with its own buttons and wordmark.
f.band = "bar"
f:Layout(320)
check(not f.grip.shown, "the grip shows on the folded bar")
check(not ch.art.shown and not ch.band.shown and not ch.page.shown and not ch.medallion.shown and not ch.watermark.shown,
  "the chrome shows on the folded bar")
check(f.closeButton.w == 20 and f.closeButton.points[1][1] == "RIGHT", "the folded bar's close button")
check(f.wordmark.text == "AmazingHub" and f.titleLeft == nil, "the folded bar's wordmark")
f.band = "full"
f:Layout(1000)
check(ch.art.shown and f.wordmark.text == "" and f.closeButton.w == 28, "unfolded again")

-- The watermark's switch.
AmazingHub.RosterFrame = f
SF.SetWatermark(false)
check(not ch.watermark.shown and settings.watermark == false, "watermark off")
SF.SetWatermark(true)
check(ch.watermark.shown, "watermark on")

-- No tabard: the plain frame, no medallion, no watermark.
tabard = nil
current = window()
room = SF.Chrome(current)
AmazingHub.UI:GetMainWindow()
ch = current.__amzChrome
check(room.top == 23 and ch.art.layout == "ButtonFrameTemplateNoPortrait" and not ch.medallion and not ch.watermark,
  "a guild without a tabard")
check(current.titleLeft == 12, "toolbar row without the medallion")

-- A client without the art or the layouts: upstream's window.
NineSliceUtil.GetLayout = function() return nil end
check(SF.Chrome(window()) == nil, "no layout, but the stock frame was promised")

print("ok")
