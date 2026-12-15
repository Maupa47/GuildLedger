-- The Forever look on every screen (addon/AmazingHub/UI/Style/StyleWire.lua): the hub's
-- factories and paint are faked as upstream's behave, each ending with the look's step (Style:After) as the real ones
-- do since cleanup C4b (hub_classic.lua runs the real ones). Run by addon/tests/test_hub_style.py with
-- ADDON = the AmazingHub folder.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

-- A widget method is capitalised; a field the addon keeps on a frame is not, and reads as unset.
local NOOP = { __index = function(_, k) if type(k) == "string" and k:match("^%u") then return function() end end end }
local function obj(parent, kind)
  local o = setmetatable({ parent = parent, kind = kind, shown = true, scripts = {}, enabled = true, text = "", alpha = 1 }, NOOP)
  function o:SetShown(v) self.shown = v and true or false end
  function o:Show() self.shown = true end
  function o:Hide() self.shown = false end
  function o:IsShown() return self.shown end
  function o:SetText(t) self.text = t end
  function o:SetSize(w, h) self.w, self.h = w, h; if self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self) end end
  function o:GetWidth() return self.w or 0 end
  function o:GetHeight() return self.h or 0 end
  function o:SetAtlas(a) self.atlas = a end
  function o:SetNormalAtlas(a) self.normal = a end
  function o:SetHeight(h) self.h = h end
  function o:SetPoint(...) self.point = { ... } end
  function o:SetTexture(t) self.file = t end
  function o:GetText() return self.text end
  function o:SetTextInsets(l) self.inset = l end
  function o:SetAlpha(a) self.alpha = a end
  function o:SetTextColor(r, g, b) self.color = { r, g, b } end
  function o:SetBackdropColor(r, g, b, a) self.fill = { r, g, b, a } end
  function o:SetBackdropBorderColor(r, g, b, a) self.edge = { r, g, b, a } end
  function o:IsEnabled() return self.enabled end
  function o:SetScript(k, fn) self.scripts[k] = fn end
  function o:HookScript(k, fn)
    local old = self.scripts[k]
    self.scripts[k] = old and function(...) old(...); fn(...) end or fn
  end
  function o:CreateTexture() return obj(self, "Texture") end
  function o:CreateFontString() return obj(self, "FontString") end
  return o
end
function CreateFrame(kind, _, parent) return obj(parent, kind) end
UIParent = obj(nil, "Frame")
Enum = { UITextureSliceMode = { Stretched = 0 } }
C_Texture = { GetAtlasInfo = function() return { width = 60, height = 30 } end }
NineSliceUtil = { GetLayout = function() return {} end, ApplyLayout = function() end }

local function rgb(r, g, b) return { r = r, g = g, b = b } end
local Colors = { panel = rgb(0.125, 0.106, 0.086), bg = rgb(0.078, 0.067, 0.055), well = rgb(0.051, 0.043, 0.035),
  gold = rgb(1, 0.82, 0), text = rgb(1, 0.957, 0.859), label = rgb(0.722, 0.643, 0.482), lineHi = rgb(0.549, 0.443, 0.263),
  line = rgb(0.361, 0.29, 0.18), disabled = rgb(0.4, 0.361, 0.298), danger = rgb(0.9, 0.2, 0.2), popup = rgb(0.157, 0.133, 0.106) }

-- Upstream's factories, as far as the look's steps lean on them; each ends with the step, as UI/Helpers.lua's do.
local function after(name, ...) AmazingHub.Style:After(name, ...) end
local UI = {}
function UI:_ButtonState(btn, state)
  local ink = state == "disabled" and Colors.disabled or state == "hover" and Colors.text
    or { r = btn.baseLabelColor[1], g = btn.baseLabelColor[2], b = btn.baseLabelColor[3] }
  btn:SetBackdropColor(btn.baseColor[1], btn.baseColor[2], btn.baseColor[3], btn.baseColor[4])
  btn:SetBackdropBorderColor(Colors.lineHi.r, Colors.lineHi.g, Colors.lineHi.b, 1)
  btn.label:SetTextColor(ink.r, ink.g, ink.b)
  after("_ButtonState", btn, state)
end
function UI:CreateButton(parent, text, w, h)
  local btn = obj(parent, "Button")
  btn:SetSize(w or 120, h or 22)
  btn.label = obj(btn, "FontString")
  btn.variant = "secondary"
  btn.baseColor = { Colors.well.r, Colors.well.g, Colors.well.b, 0 }
  btn.baseLabelColor = { Colors.text.r, Colors.text.g, Colors.text.b }
  function btn:SetBaseColor(r, g, b, a) self.baseColor = { r, g, b, a or 1 } end
  self:_ButtonState(btn, "rest")
  after("CreateButton", btn)
  return btn
end
function UI:CreateSectionTitle(parent, text, first)
  local fs = obj(parent, "FontString")
  if not first then fs.rule = obj(parent, "Texture") end
  after("CreateSectionTitle", fs, parent)
  return fs
end
function UI:CreateMetricChip(parent)
  local chip = obj(parent, "Frame")
  chip.rule, chip.label = obj(chip, "Texture"), obj(chip, "FontString")
  after("CreateMetricChip", chip)
  return chip
end
function UI:StyleSubTabBar(bar) bar.bg = obj(bar, "Texture"); after("StyleSubTabBar", bar); return bar end
function UI:CreateInput(parent, w, h, opts)
  local box = obj(parent, "EditBox")
  if opts and opts.placeholder then box.placeholder = obj(box, "FontString"); box.placeholder.text = opts.placeholder end
  after("CreateInput", box)
  return box
end
function UI:GetMainWindow() end
function UI:CreateTab(parent, text, width, sub) local t = obj(parent, "Button"); t.h = 28; after("CreateTab", t, sub); return t end
function UI:SkinScrollBar(scrollFrame, name)
  local bar = obj(scrollFrame, "Slider")
  bar.ScrollUpButton, bar.ScrollDownButton = obj(bar, "Button"), obj(bar, "Button")
  bar.ScrollUpButton.shown, bar.ScrollDownButton.shown = false, false
  function bar:GetMinMaxValues() return 0, self.max or 0 end
  after("SkinScrollBar", scrollFrame, bar, name)
  return bar
end
function UI:CreateProgressBar(parent)
  local f = obj(parent, "Frame")
  f.bar = obj(f, "Texture")
  after("CreateProgressBar", f)
  return f
end
function UI:GetFeature(id) return ({ management = { officerOnly = true } })[id] or {} end

local painted = 0
Colors.row1, Colors.row2, Colors.rowHover, Colors.accentSoft = rgb(0, 0, 0), rgb(0, 0, 0), rgb(0, 0, 0), rgb(0, 0, 0)
local FOREVER_PALETTE = {}
AmazingHub = {
  UI = UI, Colors = Colors,
  RepointColors = function(_, tokens)
    Colors.row1.r, Colors.row2.r, Colors.rowHover.r = 0, 0, 0
    AmazingHub.Style:After("RepointColors", tokens)
  end,
  Style = { current = "amazinghub", FOREVER = { window = {} }, FOREVER_PALETTE = FOREVER_PALETTE,
            _HasArt = function() return true end,
            After = function(_, name, ...)   -- Core/Style.lua's
              local SF = AmazingHub.StyleForever
              local step = SF and SF.Wire and SF.Wire.After and SF.Wire.After[name]
              if step then step(...) end
            end,
            Paint = function(self, frame, role)
              painted = painted + 1
              local c = role == "well" and Colors.well or Colors.bg
              frame:SetBackdropColor(c.r, c.g, c.b, 1)
              self:After("Paint", frame, role)
              return "flat"
            end },
}
function AmazingHub:ApplyFont() end

dofile(ADDON .. "/UI/Style/StyleForever.lua")
dofile(ADDON .. "/UI/Style/StyleKit.lua")
dofile(ADDON .. "/UI/Style/StyleWire.lua")
local SF, Style = AmazingHub.StyleForever, AmazingHub.Style
local function fail() return SF.Wire.error end

-- The Modern style: upstream's, untouched.
local m = obj(UIParent, "Frame")
check(Style:Paint(m, "panel") == "flat" and m.__amzWire == nil, "a Modern panel got the card")
local mb = UI:CreateButton(UIParent, "Reset", 64, 22)
check(mb.__amzWire == nil and mb.edge[1] == Colors.lineHi.r, "a Modern button got the game's art")
check(UI:CreateSectionTitle(UIParent, "Ranks").bar == nil, "a Modern section title got the bar")
check(SF.Wire.Row(obj(UIParent, "Button")) == false, "a Modern row was repainted")
check(UI:CreateTab(UIParent, "Ledger", 80, true).h == 28, "a Modern sub-tab was made smaller")
check(UI:SkinScrollBar(obj(UIParent, "ScrollFrame")).__amzCaps == nil, "a Modern scroll bar got arrow caps")
check(UI:CreateProgressBar(UIParent).bar.atlas == nil, "a Modern progress bar got the game's fill")
check(SF.Wire.Slot(obj(UIParent, "Button")) == false, "a Modern bank slot got the game's frame")
local tabs = { { key = "home" }, { key = "management" }, { key = "ledger" }, { key = "settings" } }
local same, from = SF.Wire.TabOrder(tabs)
check(same == tabs and from == nil, "Modern tabs were reordered")

-- The Classic style.
Style.current = "forever"

-- A block: the card; lit by its border; a fill that says something shows instead of the art.
local card = obj(UIParent, "Frame")
card:SetSize(300, 160)
check(Style:Paint(card, "panel") == "flat" and painted == 2, "the paint's own answer is kept")
local w = card.__amzWire
local function wears(tex, name) return tex.file and tex.file:find("piece-" .. name .. ".tga", 1, true) ~= nil end
check(w and wears(w.art, "card") and w.art.shown, "a block is not a card: " .. tostring(fail()))
-- A low box wears the button's piece: the card's line is shrunk away there (2026-12-15).
card:SetSize(300, 36)
check(wears(w.art, "button") and w.art.shown, "a low block kept the card's vanishing line")
card:SetBackdropBorderColor(Colors.label.r, Colors.label.g, Colors.label.b, 1)
check(wears(w.art, "button-hover"), "a hovered low block went back to the card's line")
card:SetBackdropBorderColor(Colors.line.r, Colors.line.g, Colors.line.b, 1)
card:SetSize(300, 160)
check(wears(w.art, "card"), "a high block is the card again")
check(card.fill[4] == 0 and card.edge == nil or card.edge[4] == 0, "a square backdrop stands behind the card's cut corners")
card:SetBackdropBorderColor(Colors.label.r, Colors.label.g, Colors.label.b, 1)
check(wears(w.art, "card-hover") and card.edge[4] == 0, "hover border")
card:SetBackdropBorderColor(Colors.gold.r, Colors.gold.g, Colors.gold.b, 1)
check(wears(w.art, "card-selected"), "gold border")
card:SetBackdropBorderColor(Colors.line.r, Colors.line.g, Colors.line.b, 1)
check(wears(w.art, "card"), "back at rest")
card:SetBackdropColor(Colors.panel.r, Colors.panel.g, Colors.panel.b, 1)
check(w.art.shown, "the resting fill hid the card")
card:SetBackdropColor(0.5, 0.1, 0.1, 1)
check(not w.art.shown and card.fill[1] == 0.5 and card.fill[4] == 1 and card.edge[4] == 1, "a warning fill is covered by the card")
card:SetBackdropColor(Colors.bg.r, Colors.bg.g, Colors.bg.b, 1)
check(w.art.shown and card.fill[4] == 0, "the card did not come back")
card:SetSize(30, 18)
check(not w.art.shown and card.fill[4] == 1, "a block too small for cut corners is not flat")

-- An inset: the darker piece.
local well = obj(UIParent, "Frame")
well:SetSize(400, 200)
Style:Paint(well, "well")
local ww = well.__amzWire
check(ww and ww.art.shown and wears(ww.art, "well") and well.fill[4] == 0, "a well: " .. tostring(fail()))
well:SetSize(60, 30)
check(ww.art.shown, "a small inset lost its piece")
well:SetSize(60, 22)
check(not ww.art.shown and well.fill[4] == 1, "an inset too low for cut corners is not flat")
well:SetSize(400, 200)
well:SetBackdropColor(Colors.popup.r, Colors.popup.g, Colors.popup.b, 1)
check(not ww.art.shown and well.fill[4] == 1, "a hovered inset's fill is covered")

-- A button: grey art, gold text; white on hover; chosen by the selection mark or a tinted fill.
local b = UI:CreateButton(UIParent, "Analytics", 100, 22)
check(b.artState == "rest" and b.fill[4] == 0 and b.edge[4] == 0 and b.label.color[2] == Colors.gold.g,
  "a button at rest: " .. tostring(fail()))
UI:_ButtonState(b, "hover")
check(b.artState == "hover" and b.label.color[2] == Colors.text.g, "hover")
UI:_ButtonState(b, "disabled")
check(b.artState == "disabled" and b.label.color[1] == Colors.disabled.r and not b.__amzWire.mark.shown, "disabled")
b.__selected = true
UI:_ButtonState(b, "rest")
check(b.artState == "pressed" and b.__amzWire.mark.shown and b.label.color[2] == Colors.text.g, "the selection mark")
b.__state = "W"
UI:_ButtonState(b, "rest")
check(not b.__amzWire.mark.shown, "an answer's own line (UI:SetStateLine) has the gold mark under it")
b.__state = nil
b.__selected = nil
b:SetBaseColor(0.1, 0.5, 0.1, 0.9)        -- a toggle's green fill
check(b.artState == "pressed" and b.__amzWire.mark.shown, "a tinted fill means chosen")
b:SetBaseColor(0.1, 0.09, 0.08, 0.92)     -- a toggle's neutral fill
check(b.artState == "rest" and not b.__amzWire.mark.shown, "a neutral fill means not chosen")
local red = UI:CreateButton(UIParent, "Remove", 90, 22)
red.variant = "danger"
red.baseLabelColor = { Colors.danger.r, Colors.danger.g, Colors.danger.b }
UI:_ButtonState(red, "rest")
check(red.artState == "rest" and red.label.color[1] == Colors.danger.r, "a danger button's red text")
local link = UI:CreateButton(UIParent, "Open calendar", 90, 22)
link.variant = "ghost"
UI:_ButtonState(link, "rest")
check(not link.__amzWire.art.shown and link.edge[1] == Colors.lineHi.r, "a link wears the button art")
local tiny = UI:CreateButton(UIParent, "x", 14, 14)
check(tiny.__amzWire == nil and tiny.edge[1] == Colors.lineHi.r, "a tiny button wears the button art")

local row0 = obj(UIParent, "Frame")
-- A section title: the bar, in place of the rule, shown with its title.
local fs = UI:CreateSectionTitle(UIParent, "Ranks")
check(fs.bar and wears(fs.bar, "bar") and fs.rule.alpha == 0, "the header bar: " .. tostring(fail()))
fs:Hide(); check(not fs.bar.shown, "a hidden title left its bar")
fs:SetShown(true); check(fs.bar.shown, "a shown title has no bar")
-- A title at its parent's corner moves in by what the bar reaches past it; any other place is kept.
fs:SetPoint("TOPLEFT", 0, 0)
check(fs.point[4] == 8 and fs.point[5] == -4, "the bar of a title in the corner is cut off")
fs:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -100)
check(fs.point[4] == 20 and fs.point[5] == -100, "a title with room was moved")
fs:SetPoint("TOPLEFT", row0, "BOTTOMLEFT", 0, -6)
check(fs.point[4] == 0 and fs.point[5] == -6, "a title under something else was moved")
-- In a scroll area the bar ends before the scroll bar's arrow.
local area = obj(UIParent, "ScrollFrame")
function area:GetObjectType() return "ScrollFrame" end
local child = obj(area, "Frame")
function child:GetParent() return area end
check(UI:CreateSectionTitle(child, "Rules").bar.point[4] == -4 and fs.bar.point[4] == 0, "the bar runs under the arrow")

-- The member list's rows.
local row = obj(UIParent, "Button")
row.rule, row.selMark, row.rowIndex, row.selected = obj(row, "Texture"), obj(row, "Texture"), 4, true
check(SF.Wire.Row(row) and row.rowState == "selected" and row.fill[4] == 0 and row.rule.alpha == 0 and not row.selMark.shown,
  "a member row: " .. tostring(fail()))
check(row.__amzRow.zebra.shown and row.__amzRow.active.shown, "the row's bands")
row.selected, row.hovered = false, true
SF.Wire.Row(row)
check(row.rowState == "hover" and not row.__amzRow.active.shown, "a hovered row")

-- Sub-tabs, scroll bars, progress bars, bank slots.
check(UI:CreateTab(UIParent, "Ledger", 80, true).h == 24 and UI:CreateTab(UIParent, "Now", 80).h == 28, "sub-tabs one size smaller")
local sb = UI:SkinScrollBar(obj(UIParent, "ScrollFrame"))
check(sb.__amzCaps and sb.ScrollUpButton.normal == "minimal-scrollbar-arrow-top" and sb.ScrollUpButton.w == 12
  and not sb.ScrollUpButton.shown, "a scroll bar's caps (hidden while nothing scrolls): " .. tostring(fail()))
sb.max = 300; sb.scripts.OnMinMaxChanged(sb)
check(sb.ScrollUpButton.shown and sb.ScrollDownButton.shown, "the caps do not come when there is something to scroll")
check(UI:CreateProgressBar(UIParent).bar.atlas == "common-stat-bar-white", "a progress bar's fill")
local cell = obj(UIParent, "Button")
check(SF.Wire.Slot(cell) and cell.__amzSlot.atlas == "bank-frame-item-slotframe", "a bank slot")

-- The window's tabs: the officers' last.
local ordered, at = SF.Wire.TabOrder(tabs)
check(ordered[1].key == "home" and ordered[2].key == "settings" and ordered[3].key == "management"
  and ordered[4].key == "ledger" and at == 3, "the officers' tabs are not last")
local only, none = SF.Wire.TabOrder({ { key = "home" }, { key = "settings" } })
check(#only == 2 and none == nil, "a member's tabs got a gap")

-- Chips, sub-tab bars, hints.
local chip = UI:CreateMetricChip(UIParent, "567", "members")
check(chip.__amzWire and chip.rule.alpha == 0 and chip.label.color[2] == Colors.gold.g, "a chip")
check(UI:StyleSubTabBar(obj(UIParent, "Frame")).bg.alpha == 0, "the band behind sub-tabs")
local search = UI:CreateInput(UIParent, 100, 22, { placeholder = "Search members" })
check(search.placeholder.color[1] == Colors.disabled.r and search.glass and search.inset == 22, "a search field: grey hint, magnifier")
check(UI:CreateInput(UIParent, 100, 22, { placeholder = "Player name..." }).glass == nil, "a magnifier on a field that does not search")
check(UI:CreateInput(UIParent, 100, 22) ~= nil, "a field without a hint")

-- Every table's rows: the palette's row tones, set when the Classic palette is.
AmazingHub:RepointColors({})
check(Colors.rowHover.r == 0, "another palette got the Classic rows")
AmazingHub:RepointColors(FOREVER_PALETTE)
check(Colors.rowHover.r == 0.212 and Colors.row1.r == 0.094 and Colors.row2.r == 0.125 and Colors.row1.a == 1, "the Classic rows")
check(Colors.accentSoft.a == 0.22 and Colors.accentSoft.g == 0.82, "the one selection wash")
check(fail() == nil, "a step failed: " .. tostring(fail()))

-- A client without the game's art: our own pieces need none of it; only the magnifier is the game's.
C_Texture.GetAtlasInfo = function() return nil end
local p2 = obj(UIParent, "Frame"); p2:SetSize(200, 100)
Style:Paint(p2, "panel")
check(p2.__amzWire and wears(p2.__amzWire.art, "card"), "a card needs the game's art")
local b2 = UI:CreateButton(UIParent, "Reset", 64, 22)
check(b2.artState == "rest", "a button needs the game's art")
check(UI:CreateInput(UIParent, 100, 22, { placeholder = "Search" }).glass == nil, "a magnifier the client does not have")
check(fail() == nil, "a step failed without the art: " .. tostring(fail()))

print("ok")
