-- The Classic look on the hub's real widgets (cleanup C4b, Style). Core/Data.lua, Core/Style.lua, UI/Helpers.lua, the
-- search field's "×" (Features/Search/ClearBox.lua) and the three Classic-look files (UI/Style/StyleForever.lua,
-- StyleKit.lua, StyleWire.lua) load in the TOC's order on a client that keeps what was painted. In the Modern style every
-- widget is the original hub's; in the Classic style the look's own step has run, and run last: after everything the
-- factory itself does (each check below reads something the factory set and the step changed). Written before the
-- steps moved from wrappers into the functions they follow, and passed unchanged after. Run by
-- addon/tests/test_hub_style.py with ADDON = the AmazingHub folder.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

-- ── The client: a frame keeps its size, points, colours, art and scripts; any other method does nothing ──
local NOOP = function() end
local M = {}
local function new(kind, parent)
  return setmetatable({ kind = kind, parent = parent, shown = true, alpha = 1, level = 1, enabled = true,
                        points = {}, scripts = {}, textures = {} }, M)
end
M.__index = function(_, k)
  local m = rawget(M, k)
  if m then return m end
  if type(k) == "string" and k:match("^%u") then return NOOP end
end
function M:SetPoint(...) self.points[#self.points + 1] = { ... } end
function M:ClearAllPoints() self.points = {} end
function M:SetSize(w, h) self.w, self.h = w, h end
function M:SetWidth(w) self.w = w end
function M:SetHeight(h) self.h = h end
function M:GetWidth() return self.w or 0 end
function M:GetHeight() return self.h or 0 end
function M:GetEffectiveScale() return 1 end
function M:GetScale() return 1 end
function M:Show() self.shown = true end
function M:Hide() self.shown = false end
function M:SetShown(v) self.shown = v and true or false end
function M:IsShown() return self.shown end
function M:SetAlpha(a) self.alpha = a end
function M:GetAlpha() return self.alpha end
function M:SetText(t) self.text = t end
function M:GetText() return self.text end
function M:GetStringWidth() return #(self.text or "") * 6 end
function M:SetFont(file, size, flags) self.font = { file, size, flags }; return true end
function M:SetTextColor(r, g, b) self.color = { r, g, b } end
function M:SetVertexColor(r, g, b, a) self.vertex = { r, g, b, a } end
function M:SetTexture(file) self.file = file end
function M:SetAtlas(name) self.atlas = name; return true end
function M:SetNormalAtlas(name) self.normal = name end
function M:SetTextInsets(l, r) self.insets = { l, r } end
function M:SetBackdrop(b) self.backdrop = b end
function M:SetBackdropColor(r, g, b, a) self.bg = { r, g, b, a } end
function M:SetBackdropBorderColor(r, g, b, a) self.border = { r, g, b, a } end
function M:CreateTexture(_, layer)
  local t = new("Texture", self)
  t.layer = layer
  self.textures[#self.textures + 1] = t
  return t
end
function M:CreateFontString() return new("FontString", self) end
function M:CreateMaskTexture() return new("MaskTexture", self) end
function M:SetScript(event, fn) self.scripts[event] = fn end
function M:GetScript(event) return self.scripts[event] end
function M:HookScript(event, fn)
  local prev = self.scripts[event]
  self.scripts[event] = prev and function(...) prev(...); fn(...) end or fn
end
function M:Fire(event, ...) if self.scripts[event] then self.scripts[event](self, ...) end end
function M:IsEnabled() return self.enabled end
function M:Enable() self.enabled = true; self:Fire("OnEnable") end
function M:Disable() self.enabled = false; self:Fire("OnDisable") end
function M:IsMouseOver() return self.mouseOver end
function M:SetFrameLevel(l) self.level = l end
function M:GetFrameLevel() return self.level end
function M:GetParent() return self.parent end

function CreateFrame(kind, _, parent) return new(kind, parent) end
UIParent = new("Frame")
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
UIFrameFadeIn = NOOP
Enum = { UITextureSliceMode = { Stretched = 0 } }
C_Texture = { GetAtlasInfo = function() return { width = 64, height = 32 } end }   -- the client has every piece
NineSliceUtil = { GetLayout = function() return {} end, ApplyLayout = NOOP }

local printed = {}
AmazingHub = {
  Dialogs = {},
  Compat = { After = NOOP },
  L = setmetatable({}, { __index = function(_, k) return k end }),
}
function AmazingHub:Print(m) printed[#printed + 1] = m end

-- The TOC's order: Core/Data.lua #17, Core/Style.lua #18, UI/Helpers.lua #103, Features/Search/ClearBox.lua #154,
-- UI/Style/StyleForever.lua #162, StyleKit.lua #163, StyleWire.lua #164.
dofile(ADDON .. "/Core/Data.lua")
dofile(ADDON .. "/Core/Style.lua")
dofile(ADDON .. "/UI/Helpers.lua")
dofile(ADDON .. "/Features/Search/ClearBox.lua")
dofile(ADDON .. "/UI/Style/StyleForever.lua")
dofile(ADDON .. "/UI/Style/StyleKit.lua")
dofile(ADDON .. "/UI/Style/StyleWire.lua")
local UI, Style, SF = AmazingHub.UI, AmazingHub.Style, AmazingHub.StyleForever
local Wire = SF and SF.Wire
check(Wire ~= nil, "the Classic look's wiring loaded")

local function C() return AmazingHub.Colors end
local function same(rgb, token)
  return rgb and token and math.abs(rgb[1] - token.r) < 1e-6 and math.abs(rgb[2] - token.g) < 1e-6
    and math.abs(rgb[3] - token.b) < 1e-6
end
local parent = new("Frame")
parent:SetSize(400, 300)

-- Everything the look touches, made once; `look` is what to expect of each.
local function scrollFrame()
  local sf = new("ScrollFrame", parent)
  sf.ScrollBar = new("Slider", sf)
  sf.ScrollBar.ScrollUpButton, sf.ScrollBar.ScrollDownButton = new("Button", sf.ScrollBar), new("Button", sf.ScrollBar)
  sf.ScrollBar.ThumbTexture = new("Texture", sf.ScrollBar)
  return sf
end
local function make()
  local w = {}
  w.button = UI:CreateButton(parent, "Analytics", 100, 22)
  w.toggle = UI:CreateButton(parent, "Raids", 100, 22)
  w.primary = UI:CreateButton(parent, "Raid night", 120, 26)
  UI:SetButtonVariant(w.primary, "primary")
  w.title = UI:CreateSectionTitle(parent, "Ranks")
  w.chip = UI:CreateMetricChip(parent, "567", "members")
  w.subBar = UI:StyleSubTabBar(new("Frame", parent))
  w.subTab = UI:CreateTab(parent, "Ledger", 80, true)
  w.tab = UI:CreateTab(parent, "Now", 80)
  w.scroll = scrollFrame()
  w.bar = UI:SkinScrollBar(w.scroll)
  w.progress = UI:CreateProgressBar(parent, 120, 10)
  w.search = UI:CreateInput(parent, 160, 22, { placeholder = "Search members" })
  w.name = UI:CreateInput(parent, 160, 22, { placeholder = "Player name..." })
  w.plain = UI:CreateInput(parent, 160, 22)
  w.panel = new("Frame", parent)
  w.panel:SetSize(200, 100)
  w.look = Style:Paint(w.panel, "panel")
  return w
end

-- ── Modern: the original hub's widgets, untouched ───────────────────────────────────────────────────
check(Style.current == "amazinghub", "Modern until the style is resolved")
local row1 = { C().row1.r, C().row1.g, C().row1.b }
local m = make()
check(m.button.__amzWire == nil and m.button.__amzSt == nil, "Modern: a button got the Classic art")
check(same(m.button.label.color, C().text), "Modern: a button's label is the paper colour")
check(m.title.bar == nil and m.title.rule and m.title.rule.alpha == 1, "Modern: a section title got the bar")
check(m.chip.__amzWire == nil and same(m.chip.label.color, C().label), "Modern: a number chip got the card")
check(m.subBar.bg.alpha == 1, "Modern: the band behind the sub-tabs went")
check(m.subTab.h == 28 and m.tab.h == 28, "Modern: a sub-tab was made smaller")
check(m.bar.__amzCaps == nil and m.bar.ScrollUpButton.alpha == 0, "Modern: a scroll bar got arrow caps")
check(m.progress.bar.atlas == nil, "Modern: a progress bar got the game's fill")
check(m.search.glass == nil and m.search.packClear ~= nil, "Modern: a search field got the magnifier, or lost its ×")
check(m.search.insets[1] == 6 and m.search.insets[2] == 22, "Modern: the × keeps its room at the right")
check(same(m.search.placeholder.color, C().textSoft), "Modern: a field's hint is the soft text colour")
check(m.plain.insets[1] == 6 and m.plain.insets[2] == 6, "Modern: a field without a hint")
check(m.panel.__amzWire == nil, "Modern: a panel got the card")
m.toggle:SetBaseColor(0.2, 0.6, 0.2, 1)
check(m.toggle.__amzWire == nil and m.toggle.artState == nil, "Modern: a toggle's fill reached the Classic art")

-- ── Classic: the style resolved at load, as Core/Core.lua does on ADDON_LOADED ──────────────────────
AmazingHubDB = { style = "forever" }
check(Style:Resolve() == "forever" and Style.current == "forever" and SF.Active(), "the Classic style is drawn")
check(#printed == 0, "nothing said when the saved style is drawn")
-- The palette: the look's row tones and its gold selection, once the Forever palette is in.
check(C().row1.r == Wire.ROWS.row1[1] and C().row2.g == Wire.ROWS.row2[2] and C().rowHover.b == Wire.ROWS.rowHover[3],
  "the table rows' tones are the look's")
check(C().row1.r ~= row1[1] or C().row1.g ~= row1[2], "the row tones changed")
check(C().accentSoft.a == Wire.SELECTED[4] and C().accentSoft.g == Wire.SELECTED[2], "a selected row is the gold wash")
AmazingHub:RepointColors({ well = { r = 0.5, g = 0.5, b = 0.5 } })   -- any other palette: the look adds nothing
check(C().row1.r == 0.5, "another palette's row tone is Data.lua's (the well's)")
AmazingHub:RepointColors(Style.FOREVER_PALETTE)
check(C().row1.r == Wire.ROWS.row1[1] and C().well.r ~= 0.5, "the Forever palette again: the look's row tones again")

local c = make()
-- Buttons: the art, gold at rest (the factory painted the label paper-coloured first), white on hover.
local b = c.button
check(b.__amzWire and b.__amzWire.art.shown and b.artState == "rest", "a button wears the Classic art")
check(same(b.label.color, C().gold), "at rest its label is gold, painted after the factory's")
check(b.bg[4] == 0 and b.border[4] == 0, "no flat fill or line behind the art")
b.mouseOver = true
b:Fire("OnEnter")
check(b.artState == "hover" and b.__amzSt == "hover" and same(b.label.color, C().text), "hovered: the hover art, white")
b:Fire("OnLeave")
check(b.artState == "rest" and same(b.label.color, C().gold), "left: back to rest")
b:Disable()
check(b.artState == "disabled" and not b.__amzWire.mark.shown, "disabled: the disabled art")
b:Enable()
-- A toggle: its own fill says chosen; the look paints it again each time the fill is set.
local t = c.toggle
check(t.artState == "rest" and not t.__amzWire.mark.shown, "a toggle at rest")
t:SetBaseColor(0.2, 0.6, 0.2, 1)
check(t.artState == "pressed" and t.__amzWire.mark.shown, "a chosen toggle is pressed, with the gold line")
t:SetBaseColor(C().well.r, C().well.g, C().well.b, 0)
check(t.artState == "rest" and not t.__amzWire.mark.shown, "and back when it is not chosen")
-- The primary button keeps the game's red art; the look still hears its states.
local p = c.primary
check(p.__forever == true, "the primary button wears the game's art")
p.mouseOver = true
p:Fire("OnEnter")
check(p.__amzSt == "hover" and (p.__amzWire == nil or not p.__amzWire.art.shown), "the look leaves the primary alone")
-- Section titles: the leather bar, in place of the rule the factory drew.
check(c.title.bar ~= nil and c.title.rule.alpha == 0, "a section title has the bar, its rule gone")
c.title:Hide()
check(not c.title.bar.shown, "the bar hides with its title")
c.title:Show()
check(c.title.bar.shown, "and shows with it")
-- Number chips: a small card, the caption gold (the factory painted it in the label colour).
check(c.chip.__amzWire ~= nil and c.chip.rule.alpha == 0 and same(c.chip.label.color, C().gold), "a number chip")
check(c.subBar.bg.alpha == 0, "no band behind the sub-tabs (the factory made it)")
check(c.subTab.h == 24 and c.tab.h == 28, "a sub-tab is one size under the window's tabs")
-- Scroll bars: the game's arrow caps, where the factory had hidden the buttons (alpha 0, 1 x 1).
local up = c.bar.ScrollUpButton
check(c.bar.__amzCaps ~= nil and up.alpha == 1 and up.w == 12 and up.h == 8, "a scroll bar has the arrow caps")
check(c.progress.bar.atlas == SF.ART.barFill, "a progress bar has the game's fill")
-- Fields: the hint grey; a search field's magnifier and margins, set after the ×'s (ClearBox loads first).
local s = c.search
check(s.glass ~= nil and s.packClear ~= nil, "a search field has the magnifier and the ×")
-- Left 22: the magnifier's step ran after the ×'s (which sets 6). Right 22: the ×'s room stays (6 before cleanup C4b
-- Search: long text ran under the ×).
check(s.insets[1] == 22 and s.insets[2] == 22, "the magnifier's margin is the last one set, the ×'s room kept: "
  .. tostring(s.insets[1]) .. ", " .. tostring(s.insets[2]))
check(same(s.placeholder.color, C().disabled), "its hint is grey")
check(c.name.glass == nil and c.name.insets[1] == 6 and c.name.insets[2] == 22, "a field that does not search")
check(same(c.name.placeholder.color, C().disabled), "its hint is grey as well")
check(c.plain.glass == nil and c.plain.insets[1] == 6, "a field without a hint")
-- Blocks: the card, the paint's own answer kept.
check(c.panel.__amzWire ~= nil and c.panel.__amzWire.art.shown, "a panel wears the card")
check(c.look == "flat", "the paint's answer is kept: " .. tostring(c.look))
check(Wire.error == nil, "a step of the look failed: " .. tostring(Wire.error))

print("ok")
