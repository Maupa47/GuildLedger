-- The Forever look's components (addon/hub-extra/StyleKit.lua, as built into addon/AmazingHub/UI) and the kit
-- page that shows them (addon/AmazingHubDev/Kit.lua), on fake frames: once with the game's art, once on a
-- client that has none of it. Run by addon/tests/test_hub.py with ADDON = the AmazingHub folder.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

-- A widget method is capitalised; a field the addon keeps on a frame is not, and reads as unset.
local NOOP = { __index = function(_, k) if type(k) == "string" and k:match("^%u") then return function() end end end }
local function obj(parent, kind)
  local o = setmetatable({ parent = parent, kind = kind, shown = true, scripts = {}, enabled = true, text = "" }, NOOP)
  function o:SetShown(v) self.shown = v and true or false end
  function o:Show() self.shown = true end
  function o:Hide() self.shown = false end
  function o:IsShown() return self.shown end
  function o:SetText(t) self.text = t end
  function o:GetText() return self.text end
  function o:SetSize(w, h) self.w, self.h = w, h end
  function o:SetWidth(w) self.w = w end
  function o:SetHeight(h) self.h = h end
  function o:GetWidth() return self.w or 100 end
  function o:GetHeight() return self.h or 20 end
  function o:SetAtlas(a) self.atlas = a end
  function o:SetTexture(t) self.file, self.atlas = t, nil end
  function o:SetTextureSliceMargins(m) self.margin = m end
  function o:SetTextColor(r, g, b) self.color = { r, g, b } end
  function o:Enable() self.enabled = true; if self.scripts.OnEnable then self.scripts.OnEnable(self) end end
  function o:Disable() self.enabled = false; if self.scripts.OnDisable then self.scripts.OnDisable(self) end end
  function o:IsEnabled() return self.enabled end
  function o:SetScript(k, fn) self.scripts[k] = fn end
  function o:GetScript(k) return self.scripts[k] end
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
local art = true
C_Texture = { GetAtlasInfo = function(name) return art and { width = 60, height = 30 } or nil end }

local UI = {}
function UI:CreatePanel(parent) return obj(parent, "Panel") end
function UI:CreateCloseButton(parent) return obj(parent, "Button") end
function UI:CreateButton(parent, text) local b = obj(parent, "Button"); b.label = obj(b, "FontString"); b.label.text = text; return b end
function UI:SetButtonVariant(b) return b end
function UI:CreateTab(parent, text) local t = obj(parent, "Button"); t.text = text; return t end
function UI:CreateCheckbox(parent, label) local f = obj(parent, "Frame"); f.checkbox = obj(f, "CheckButton"); return f end
function UI:GetMainWindow() end
function UI:Edge() return 1 end

local gold, white, grey = { r = 1, g = 0.8, b = 0 }, { r = 1, g = 1, b = 1 }, { r = 0.4, g = 0.4, b = 0.4 }
AmazingHub = {
  UI = UI,
  Style = { current = "forever", FOREVER = { window = {} }, _HasArt = function() return true end },
  Colors = setmetatable({ gold = gold, text = white, disabled = grey }, { __index = function() return { r = 0.5, g = 0.5, b = 0.5 } end }),
}
function AmazingHub:ApplyFont() end

dofile(ADDON .. "/UI/StyleForever.lua")
dofile(ADDON .. "/UI/StyleKit.lua")
local SF = AmazingHub.StyleForever
dofile(ADDON .. "/../AmazingHubDev/Kit.lua")

-- The secondary button's states.
local b = SF.Button(UIParent, "Analytics", 100, 24)
check(b.artState == "rest" and b.label.color[2] == gold.g, "at rest: gold text")
b.scripts.OnEnter(b)
check(b.artState == "hover" and b.label.color[2] == white.g, "hovered: white text")
b.scripts.OnMouseDown(b)
check(b.artState == "pressed", "pressed")
b.scripts.OnMouseUp(b); b.scripts.OnLeave(b)
check(b.artState == "rest", "back at rest")
b:Disable()
check(b.artState == "disabled" and b.label.color[1] == grey.r, "disabled: grey text")
b:Enable()
b:SetChosen(true)
check(b.artState == "pressed" and b.label.color[2] == white.g, "chosen: pressed art, white text")

-- The toggle: one chosen, and the click tells the caller.
local picked
local t = SF.Toggle(UIParent, { { id = "all", text = "All" }, { id = "online", text = "Online" } }, function(id) picked = id end)
t:Pick("all")
check(t.buttons.all.chosen and not t.buttons.online.chosen and picked == nil, "Pick chooses without calling back")
t.buttons.online.scripts.OnClick(t.buttons.online)
check(picked == "online" and t.buttons.online.chosen and not t.buttons.all.chosen, "a click chooses and calls back")

-- A row: one selection mark, hover only when not selected.
local row = SF.Row(obj(UIParent, "Frame"))
row:SetRowState(2, true, false)
check(row.__amzRow.zebra.shown and row.__amzRow.hover.shown and not row.__amzRow.active.shown, "second row, hovered")
row:SetRowState(3, true, true)
check(not row.__amzRow.zebra.shown and not row.__amzRow.hover.shown and row.__amzRow.active.shown, "selected row")

-- A card's states, a bar, the search field.
local card = SF.Card(obj(UIParent, "Frame"))
card:SetCardState("selected")
check(card.__amzCard.file:find("piece-card-selected.tga", 1, true) and card.__amzCard.margin == 12, "card piece and slices")
local bar = SF.Bar(UIParent, 206, 18)
bar:SetProgress(0.5)
check(bar.progress == 0.5, "bar progress")
bar:SetProgress(7)
check(bar.progress == 1, "bar progress is capped")
local s = SF.Search(UIParent, 200, "Search members")
check(s.hint.text == "Search members" and s.hint.shown and not s.clear.shown, "empty search field")
s.box.text = "abc"; s.box.scripts.OnTextChanged(s.box)
check(not s.hint.shown and s.clear.shown, "typed: hint gone, clear button there")
s.clear.scripts.OnClick(s.clear); s.box.scripts.OnTextChanged(s.box)
check(s.box.text == "" and s.hint.shown, "cleared")

-- The kit page builds with the art ...
local ok, why = AmazingHubDevKit()
check(ok, "the kit page failed: " .. tostring(why))

-- ... and every component builds flat on a client without it.
art = false
check(SF.Sliced(obj(UIParent, "Texture"), "common-insideframe") == false, "sliced art on a client without it")
local well = SF.Well(obj(UIParent, "Frame"))
check(well.__amzWell.file:find("piece-well.tga", 1, true), "a well is our own piece, whatever art the client has")
SF.Card(obj(UIParent, "Frame")):SetCardState("hover")
SF.HeaderBar(UIParent, "Ranks", 200)
SF.Divider(UIParent, "section"); SF.Divider(UIParent, "vertical"); SF.Divider(UIParent, "hair")
SF.Button(UIParent, "x"):SetChosen(true)
SF.Chip(UIParent, "1", "one"); SF.Bar(UIParent):SetProgress(0.3); SF.Slot(UIParent); SF.Search(UIParent)
SF.Row(obj(UIParent, "Frame")):SetRowState(1, false, true)

print("ok")
