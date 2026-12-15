-- UI preview: the parts of the WoW client that decide how a frame looks, so the hub can build its window outside
-- the game (tools/ui-preview/README.md). A test fake, not documentation of the game's API (CLAUDE.md hard rule 1:
-- the hub may use only what API_FINDINGS.md and the spec list; that something works here proves nothing).
--
-- Every frame, texture and font string remembers its anchors, size, text, font, colours, backdrop, texture,
-- shown state, strata and level. Positions follow the game's anchor rules (a point on this region pinned to a
-- point on another, two points on opposite edges set the size). A method no real code here needs does nothing:
-- only verb-named methods (Set..., Get..., Enable..., ...) exist that way, so a field such as `ScrollUpButton`
-- that the game's templates would make is nil, as on a client without it.
--
-- The host (hub.py) supplies three functions before this file runs:
--   __measure(fontFile, size, text) -> width in units, by the rule measured in game (ttf.py)
--   __wrap(fontFile, size, text, width) -> the number of lines, and the text with its line breaks in place
--   __lineheight(size) -> the height of one line
--   __err(message)                  an error in a script handler or timer
--   __chat(message)                 a line printed to the chat frame

local SCREEN_W, SCREEN_H = PREVIEW_SCREEN_W or 1600, PREVIEW_SCREEN_H or 900
local ALL = {}             -- every region, in creation order
local BYNAME = {}
local EVENTS = {}          -- event -> { [frame] = true }
local TIMERS = {}
local NOW = 1000
local MISSING = {}         -- method name -> calls (methods that do nothing here)
local FRAME = 1            -- the frame being drawn: goes up whenever time passes
local SCROLLS = {}         -- scroll frames with a scroll bar

local function noop() end
local REGION_KINDS = { Texture = true, FontString = true, Line = true, MaskTexture = true }

local Region = {}
local RegionMT

local function new(kind, parent, name)
  local o = { __kind = kind, __parent = parent, __points = {}, __shown = true, __scripts = {}, __hooks = {},
              __children = {}, __regions = {}, __alpha = 1, __scale = 1, __level = 0, __id = #ALL + 1 }
  setmetatable(o, RegionMT)
  if parent then
    local list = REGION_KINDS[kind] and parent.__regions or parent.__children
    list[#list + 1] = o
    if not REGION_KINDS[kind] then o.__level = (parent.__level or 0) + 1 end
  end
  ALL[#ALL + 1] = o
  if type(name) == "string" then
    if parent and parent.__name then name = name:gsub("%$parent", parent.__name) end
    o.__name = name
    BYNAME[name] = o
    _G[name] = o
  end
  return o
end

-- ── scripts and events ─────────────────────────────────────────────────
local function fire(self, script, ...)
  local fn = self.__scripts[script]
  if fn then
    local ok, err = pcall(fn, self, ...)
    if not ok then __err(script .. ": " .. tostring(err)) end
  end
  for _, h in ipairs(self.__hooks[script] or {}) do
    local ok, err = pcall(h, self, ...)
    if not ok then __err(script .. " (hook): " .. tostring(err)) end
  end
end

function Region:SetScript(script, fn) self.__scripts[script] = fn end
function Region:GetScript(script) return self.__scripts[script] end
function Region:HookScript(script, fn)
  local list = self.__hooks[script] or {}
  list[#list + 1] = fn
  self.__hooks[script] = list
end
function Region:HasScript() return true end
function Region:RegisterEvent(event) EVENTS[event] = EVENTS[event] or {}; EVENTS[event][self] = true end
Region.RegisterUnitEvent = Region.RegisterEvent
function Region:UnregisterEvent(event) if EVENTS[event] then EVENTS[event][self] = nil end end
function Region:UnregisterAllEvents() for _, set in pairs(EVENTS) do set[self] = nil end end
function Region:IsEventRegistered(event) return EVENTS[event] and EVENTS[event][self] or false end

-- ── anchors and sizes ──────────────────────────────────────────────────
local function relative(rel, self)
  if rel == nil then return self.__parent end
  if type(rel) == "string" then return BYNAME[rel] or _G[rel] end
  return rel
end

function Region:SetPoint(point, rel, relPoint, x, y)
  if type(rel) == "number" then rel, relPoint, x, y = nil, nil, rel, relPoint end
  if type(relPoint) == "number" then relPoint, x, y = nil, relPoint, x end
  point = point:upper()
  for i, p in ipairs(self.__points) do
    if p[1] == point then table.remove(self.__points, i) break end
  end
  self.__points[#self.__points + 1] = { point, relative(rel, self), (relPoint or point):upper(), x or 0, y or 0 }
end
function Region:ClearAllPoints() self.__points = {} end
function Region:ClearPoint(point)
  for i, p in ipairs(self.__points) do if p[1] == point:upper() then table.remove(self.__points, i) break end end
end
function Region:SetAllPoints(rel)
  self.__points = {}
  rel = relative(rel, self)
  self:SetPoint("TOPLEFT", rel, "TOPLEFT", 0, 0)
  self:SetPoint("BOTTOMRIGHT", rel, "BOTTOMRIGHT", 0, 0)
end
function Region:GetNumPoints() return #self.__points end
function Region:GetPoint(i)
  local p = self.__points[i or 1]
  if p then return p[1], p[2], p[3], p[4], p[5] end
end
function Region:SetWidth(w) self.__w = w end
function Region:SetHeight(h) self.__h = h end
function Region:SetSize(w, h) self.__w = w; self.__h = h or w end

local function hpos(p) if p:find("LEFT") then return 0 elseif p:find("RIGHT") then return 1 end return 0.5 end
local function vpos(p) if p:find("TOP") then return 1 elseif p:find("BOTTOM") then return 0 end return 0.5 end

local depth = 0
-- left, bottom, right, top in screen pixels (origin bottom left, as in the game), or nil when not placed
local function rect(self)
  if self == UIParent or self == WorldFrame then return 0, 0, SCREEN_W, SCREEN_H end
  if depth > 80 then return nil end       -- an anchor loop: the game refuses those too
  depth = depth + 1
  local l, b, r, t
  local scroll = self.__scrollOf
  if scroll then                          -- a scroll child: its top left at the scroll frame's, moved by the offsets
    local L, _, _, T = rect(scroll)
    depth = depth - 1
    if not L then return nil end
    l, t = L - (scroll.__hs or 0), T + (scroll.__vs or 0)
    return l, t - (self.__h or 0), l + (self.__w or 0), t
  end
  local cx, cy
  for _, p in ipairs(self.__points) do
    if p[2] then
      local L, B, R, T = rect(p[2])
      if L then
        local ax = L + (R - L) * hpos(p[3]) + p[4]
        local ay = B + (T - B) * vpos(p[3]) + p[5]
        local h, v = hpos(p[1]), vpos(p[1])
        if h == 0 then l = ax elseif h == 1 then r = ax else cx = cx or ax end
        if v == 0 then b = ay elseif v == 1 then t = ay else cy = cy or ay end   -- two anchors ask for two middles: the first one counts (seen in game)
      end
    end
  end
  depth = depth - 1
  if not (l or r or cx) or not (b or t or cy) then return nil end
  local w, h = self.__w, self.__h
  if self.__kind == "FontString" then
    if (not w or w == 0) and not (l and r) then w = self:GetStringWidth() end
    if (not h or h == 0) and not (b and t) then h = self:GetStringHeight() end
  end
  w, h = w or 0, h or 0
  if not l then l = r and (r - w) or (cx - w / 2) end
  if not r then r = l + w end
  if not b then b = t and (t - h) or (cy - h / 2) end
  if not t then t = b + h end
  return l, b, r, t
end

function Region:GetRect() local l, b, r, t = rect(self); if l then return l, b, r - l, t - b end end
function Region:GetLeft() return (rect(self)) end
function Region:GetBottom() local _, b = rect(self); return b end
function Region:GetRight() local _, _, r = rect(self); return r end
function Region:GetTop() local _, _, _, t = rect(self); return t end
function Region:GetCenter() local l, b, r, t = rect(self); if l then return (l + r) / 2, (b + t) / 2 end end
function Region:GetWidth()
  local l, _, r = rect(self)
  if l and #self.__points >= 2 then return r - l end
  if self.__kind == "FontString" and not self.__w then return self:GetStringWidth() end
  return self.__w or 0
end
function Region:GetHeight()
  local _, b, _, t = rect(self)
  if b and #self.__points >= 2 then return t - b end
  if self.__kind == "FontString" and not self.__h then return self:GetStringHeight() end
  return self.__h or 0
end
function Region:GetSize() return self:GetWidth(), self:GetHeight() end
function Region:IsRectValid() return rect(self) ~= nil end
function Region:SetScale(s) self.__scale = s end
function Region:GetScale() return self.__scale end
function Region:GetEffectiveScale() return 1 end
function Region:SetClipsChildren(v) self.__clips = v and true or false end
function Region:DoesClipChildren() return self.__clips or false end

-- ── shown and hidden ───────────────────────────────────────────────────
function Region:IsShown() return self.__shown end
function Region:IsVisible()
  local f = self
  while f do
    if not f.__shown then return false end
    f = f.__parent
  end
  return true
end
local function showTree(self)
  fire(self, "OnShow")
  for _, c in ipairs(self.__children) do if c.__shown then showTree(c) end end
end
local function hideTree(self)
  fire(self, "OnHide")
  for _, c in ipairs(self.__children) do if c.__shown then hideTree(c) end end
end
function Region:Show()
  if self.__shown then return end
  self.__shown = true
  if not self.__parent or self.__parent:IsVisible() then showTree(self) end
end
function Region:Hide()
  if not self.__shown then return end
  local was = self:IsVisible()
  self.__shown = false
  if was then hideTree(self) end
end
function Region:SetShown(v) if v then self:Show() else self:Hide() end end
function Region:SetAlpha(a) self.__alpha = a end
function Region:GetAlpha() return self.__alpha end
function Region:GetEffectiveAlpha()
  local a, f = 1, self
  while f do a = a * (f.__alpha or 1); f = f.__parent end
  return a
end

-- ── parents and names ──────────────────────────────────────────────────
function Region:GetParent() return self.__parent end
function Region:SetParent(p)
  local old = self.__parent
  if type(p) == "string" then p = _G[p] end
  if old then
    local list = REGION_KINDS[self.__kind] and old.__regions or old.__children
    for i, c in ipairs(list) do if c == self then table.remove(list, i) break end end
  end
  self.__parent = p
  if p then
    local list = REGION_KINDS[self.__kind] and p.__regions or p.__children
    list[#list + 1] = self
  end
end
function Region:GetName() return self.__name end
function Region:GetDebugName() return self.__name or ("<" .. self.__kind .. ">") end
function Region:GetObjectType() return self.__kind end
function Region:IsObjectType(t)
  if t == self.__kind or t == "Region" or t == "Object" then return true end
  return t == "Frame" and not REGION_KINDS[self.__kind]
end
function Region:GetChildren() return unpack(self.__children) end
function Region:GetNumChildren() return #self.__children end
function Region:GetRegions() return unpack(self.__regions) end
function Region:GetNumRegions() return #self.__regions end
function Region:IsForbidden() return false end
function Region:IsProtected() return false end

-- ── strata and levels ──────────────────────────────────────────────────
function Region:SetFrameStrata(s) self.__strata = s end
function Region:GetFrameStrata()
  local f = self
  while f do if f.__strata then return f.__strata end f = f.__parent end
  return "MEDIUM"
end
function Region:SetFrameLevel(l) self.__level = l end
function Region:GetFrameLevel() return self.__level end
function Region:Raise() self.__level = self.__level + 1 end
function Region:SetDrawLayer(layer, sub) self.__layer = layer; self.__sublayer = sub or 0 end
function Region:GetDrawLayer() return self.__layer or "ARTWORK", self.__sublayer or 0 end

-- ── backdrops (BackdropTemplate) ───────────────────────────────────────
function Region:SetBackdrop(bd) self.__backdrop = bd end
function Region:GetBackdrop() return self.__backdrop end
function Region:SetBackdropColor(r, g, b, a) self.__bdColor = { r, g, b, a or 1 } end
function Region:GetBackdropColor() local c = self.__bdColor or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end
function Region:SetBackdropBorderColor(r, g, b, a) self.__bdBorder = { r, g, b, a or 1 } end
function Region:GetBackdropBorderColor() local c = self.__bdBorder or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end

-- ── textures ───────────────────────────────────────────────────────────
function Region:SetTexture(file, wrapH, wrapV)
  self.__repeat = wrapH == "REPEAT" or wrapV == "REPEAT"
  self.__slice = nil
  self.__tex = file; self.__color = nil; self.__atlas = nil
  return true
end
function Region:GetTexture() return self.__tex end
function Region:SetColorTexture(r, g, b, a) self.__color = { r, g, b, a or 1 }; self.__tex = nil; self.__atlas = nil end
function Region:SetAtlas(name) self.__atlas = name; self.__tex = nil; self.__color = nil; return true end
function Region:GetAtlas() return self.__atlas end
function Region:SetVertexColor(r, g, b, a) self.__vertex = { r, g, b, a or 1 } end
function Region:GetVertexColor() local c = self.__vertex or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end
function Region:SetTexCoord(...) self.__coord = { ... } end
function Region:SetDesaturated(v) self.__desat = v and true or false end
function Region:SetBlendMode(m) self.__blend = m end
function Region:SetTextureSliceMargins(l, t, rr, b) self.__slice = { l, t, rr, b } end
function Region:SetTextureSliceMode(m) self.__sliceMode = m end
function Region:SetGradient(orientation, from, to)
  self.__gradient = { orientation, from.r, from.g, from.b, from.a or 1, to.r, to.g, to.b, to.a or 1 }
end

-- ── text ───────────────────────────────────────────────────────────────
local DEFAULT_FONT = "Fonts\\FRIZQT__.TTF"
local function fontObject(name, file, size, color)
  local o = new("Font", nil, nil)
  o.__font = { file, size, "" }
  o.__tc = color or { 1, 0.82, 0, 1 }
  _G[name] = o
  return o
end

function Region:SetText(s)
  local old = self.__text
  self.__text = s ~= nil and tostring(s) or nil
  if self.__kind == "EditBox" and (old or "") ~= (self.__text or "") then fire(self, "OnTextChanged", false) end
end
function Region:GetText() return self.__text end
function Region:SetFormattedText(fmt, ...) self.__text = string.format(fmt, ...) end
function Region:SetFont(file, size, flags)
  local was = self.__font
  if not was or was[1] ~= file or was[2] ~= size then self.__fontFrame = FRAME end
  self.__font = { file, size, flags or "" }
  return true
end
function Region:GetFont()
  local f = self.__font or (self.__fontObj and self.__fontObj.__font)
  if f then return f[1], f[2], f[3] end
  return DEFAULT_FONT, 12, ""
end
function Region:SetFontObject(o)
  if type(o) == "string" then o = _G[o] end
  self.__fontObj = o
end
function Region:GetFontObject() return self.__fontObj end
function Region:CopyFontObject(o)
  if type(o) == "string" then o = _G[o] end
  if o then self.__font = o.__font; self.__tc = o.__tc end
end
function Region:SetTextColor(r, g, b, a) self.__tc = { r, g, b, a or 1 } end
function Region:GetTextColor()
  local c = self.__tc or (self.__fontObj and self.__fontObj.__tc) or { 1, 0.82, 0, 1 }
  return c[1], c[2], c[3], c[4]
end
function Region:SetJustifyH(j) self.__jh = j end
function Region:GetJustifyH() return self.__jh or "CENTER" end
function Region:SetJustifyV(j) self.__jv = j end
function Region:GetJustifyV() return self.__jv or "MIDDLE" end
function Region:SetWordWrap(v) self.__wrap = v and true or false end
function Region:CanWordWrap() return self.__wrap ~= false end
function Region:SetMaxLines(n) self.__maxLines = n end
function Region:SetShadowOffset(x, y) self.__shadow = { x, y } end
function Region:SetSpacing(s) self.__spacing = s end
-- In the frame a text gets an addon's font file, the game may still answer with its own font's width (measured
-- 2026-12-15: the Modern look's footer links and Settings sub-tabs were exactly that narrow right after the switch to
-- Modern, and right later: probably only until the font is loaded). Always the bad case here; README.md.
function Region:GetStringWidth()
  local file, size = self:GetFont()
  if self.__fontFrame == FRAME and type(file) == "string" and file:find("AddOns", 1, true) then file = DEFAULT_FONT end
  return __measure(file, size, self.__text or "")
end
Region.GetUnboundedStringWidth = Region.GetStringWidth
function Region:GetLineHeight() local _, size = self:GetFont(); return __lineheight(size or 12) end
-- The width a text wraps at: its own, or its anchors'; nil when it has none (then only its own breaks count).
local function wrapWidth(self)
  local w = self.__w
  -- The width from the anchors; asked while the height is being worked out, so only once at a time.
  if #self.__points >= 2 and not self.__inLines then
    self.__inLines = true
    local l, _, r = rect(self)
    self.__inLines = nil
    if l and r - l > 0 then w = r - l end
  end
  return w and w > 0 and self.__wrap ~= false and w or nil
end
-- The text with the line breaks the game puts in (word wrap is on by default), and how many lines that is.
function Region:__broken()
  local text = self.__text or ""
  if text == "" then return "", 0 end
  local file, size = self:GetFont()
  local lines, broken = __wrap(file, size, text, wrapWidth(self) or 1e6, self.__maxLines or 0)
  return broken, lines
end
function Region:GetNumLines() return (select(2, self:__broken())) end
function Region:GetStringHeight()
  local n = self:GetNumLines()
  return n == 0 and 0 or n * self:GetLineHeight() + (n - 1) * (self.__spacing or 0)
end
function Region:IsTruncated()
  local w = self:GetWidth()
  return w > 0 and self.__wrap == false and self:GetStringWidth() > w + 0.5
end

-- ── buttons, check buttons, bars, edit boxes, scroll frames ────────────
function Region:SetFontString(fs) self.__fs = fs end
function Region:GetFontString()
  if not self.__fs then
    self.__fs = self:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self.__fs:SetPoint("CENTER")
  end
  return self.__fs
end
function Region:SetNormalFontObject(o) self:GetFontString():SetFontObject(o) end
function Region:SetHighlightFontObject() end
function Region:SetDisabledFontObject() end
local function textureSlot(key, layer, hidden)
  return function(self, file)
    local t = file
    if type(file) ~= "table" then
      t = self[key] or self:CreateTexture(nil, layer)
      t:SetAllPoints(self)
      if file then t:SetTexture(file) end
    end
    t.__stateHidden = hidden
    self[key] = t
  end
end
Region.SetNormalTexture = textureSlot("__normalTex", "ARTWORK", false)
Region.SetPushedTexture = textureSlot("__pushedTex", "ARTWORK", true)
Region.SetHighlightTexture = textureSlot("__highlightTex", "HIGHLIGHT", true)
Region.SetDisabledTexture = textureSlot("__disabledTex", "ARTWORK", true)
Region.SetCheckedTexture = textureSlot("__checkedTex", "OVERLAY", true)
Region.SetDisabledCheckedTexture = textureSlot("__disabledCheckedTex", "OVERLAY", true)
local function atlasSlot(setter, key)
  return function(self, atlas)
    setter(self, nil)
    self[key]:SetAtlas(atlas)
  end
end
Region.SetNormalAtlas = atlasSlot(Region.SetNormalTexture, "__normalTex")
Region.SetPushedAtlas = atlasSlot(Region.SetPushedTexture, "__pushedTex")
Region.SetHighlightAtlas = atlasSlot(Region.SetHighlightTexture, "__highlightTex")
Region.SetDisabledAtlas = atlasSlot(Region.SetDisabledTexture, "__disabledTex")
function Region:GetNormalTexture() return self.__normalTex end
function Region:GetPushedTexture() return self.__pushedTex end
function Region:GetHighlightTexture() return self.__highlightTex end
function Region:GetDisabledTexture() return self.__disabledTex end
function Region:GetCheckedTexture() return self.__checkedTex end
function Region:SetEnabled(v)
  local off = not v
  if off == (self.__disabled or false) then return end
  self.__disabled = off
  fire(self, off and "OnDisable" or "OnEnable")
end
function Region:Enable() self:SetEnabled(true) end
function Region:Disable() self:SetEnabled(false) end
function Region:IsEnabled() return not self.__disabled end
function Region:SetChecked(v)
  self.__checked = v and true or false
  if self.__checkedTex then self.__checkedTex.__stateHidden = not self.__checked end
end
function Region:GetChecked() return self.__checked or false end
function Region:Click(button) fire(self, "OnClick", button or "LeftButton", false) end
function Region:SetMinMaxValues(a, b)
  local changed = self.__min ~= a or self.__max ~= b
  self.__min, self.__max = a, b
  if changed then fire(self, "OnMinMaxChanged", a, b) end
end
function Region:GetMinMaxValues() return self.__min or 0, self.__max or 1 end
function Region:SetValue(v)
  local changed = self.__value ~= v
  self.__value = v
  if changed then fire(self, "OnValueChanged", v) end
end
function Region:GetValue() return self.__value or 0 end
function Region:SetStatusBarTexture(file)
  local t = self:GetStatusBarTexture()
  if type(file) ~= "table" then t:SetTexture(file) end
end
function Region:GetStatusBarTexture()
  if not self.__barTex then
    self.__barTex = self:CreateTexture(nil, "ARTWORK")
    self.__barTex.__bar = self
  end
  return self.__barTex
end
function Region:SetStatusBarColor(r, g, b, a) self:GetStatusBarTexture():SetVertexColor(r, g, b, a) end
function Region:SetScrollChild(c)
  if self.__scrollChild then self.__scrollChild.__scrollOf = nil end
  self.__scrollChild = c
  c.__scrollOf = self
  if c.__parent ~= self then c:SetParent(self) end
end
function Region:GetScrollChild() return self.__scrollChild end
function Region:SetVerticalScroll(v) self.__vs = v end
function Region:GetVerticalScroll() return self.__vs or 0 end
function Region:SetHorizontalScroll(v) self.__hs = v end
function Region:GetHorizontalScroll() return self.__hs or 0 end
function Region:GetVerticalScrollRange()
  local c = self.__scrollChild
  return c and math.max(0, (c.__h or 0) - self:GetHeight()) or 0
end
function Region:GetHorizontalScrollRange()
  local c = self.__scrollChild
  return c and math.max(0, (c.__w or 0) - self:GetWidth()) or 0
end
function Region:GetCursorPosition() return 0 end
function Region:HasFocus() return false end
function Region:SetTextInsets(l, r, t, b) self.__textInsets = { l or 0, r or 0, t or 0, b or 0 } end
function Region:SetMultiLine(on) self.__multiLine = on ~= false end
function Region:GetNumLetters() return #(self.__text or "") end
function Region:IsMouseOver() return false end
function Region:IsMouseEnabled() return false end
function Region:IsDragging() return false end
function Region:IsMovable() return true end
function Region:IsResizable() return true end
function Region:IsUserPlaced() return false end
function Region:GetID() return self.__idn or 0 end
function Region:SetID(i) self.__idn = i end
function Region:IsAnchoringRestricted() return false end
function Region:NumLines() return self.__lines and #self.__lines or 0 end
function Region:AddLine(s) self.__lines = self.__lines or {}; self.__lines[#self.__lines + 1] = s end
function Region:AddDoubleLine(a, b) self:AddLine((a or "") .. "  " .. (b or "")) end
function Region:ClearLines() self.__lines = {} end
function Region:CreateAnimationGroup() return new("AnimationGroup", nil, nil) end
function Region:CreateAnimation() return new("Animation", nil, nil) end
function Region:IsPlaying() return false end

-- ── children ───────────────────────────────────────────────────────────
function Region:CreateTexture(name, layer, _, sub)
  local t = new("Texture", self, name)
  t.__layer = layer or "ARTWORK"; t.__sublayer = sub or 0
  return t
end
function Region:CreateLine(name, layer, _, sub)
  local t = self:CreateTexture(name, layer, nil, sub)
  t.__kind = "Line"
  return t
end
function Region:CreateMaskTexture() return new("MaskTexture", nil, nil) end
function Region:CreateFontString(name, layer, template)
  local fs = new("FontString", self, name)
  fs.__layer = layer or "ARTWORK"; fs.__sublayer = 0
  if template then fs:SetFontObject(template) end
  return fs
end

local VERBS = { Set = 1, Get = 1, Is = 1, Has = 1, Can = 1, Enable = 1, Disable = 1, Register = 1, Unregister = 1,
  Clear = 1, Start = 1, Stop = 1, Play = 1, Lock = 1, Unlock = 1, Add = 1, Remove = 1, Reset = 1, Update = 1,
  Insert = 1, Highlight = 1, Unhighlight = 1, Create = 1, Adjust = 1, Apply = 1, Refresh = 1, Release = 1,
  Acquire = 1, Lower = 1, Toggle = 1, Fade = 1, Append = 1, Scroll = 1 }
-- `Scroll` stays a verb for methods (ScrollToBegin); the templates' ScrollUpButton/ScrollDownButton are made
-- below, so they never reach this fallback.

local BUTTONS = { Button = true, CheckButton = true }
RegionMT = { __index = function(t, k)
  if BUTTONS[t.__kind] then
    if k == "SetText" then return function(self, s)
      if s == nil and not self.__fs then return end
      self:GetFontString():SetText(s)
    end end
    if k == "GetText" then return function(self) return self.__fs and self.__fs.__text end end
    if k == "SetFormattedText" then return function(self, fmt, ...) self:GetFontString():SetText(string.format(fmt, ...)) end end
    if k == "GetTextWidth" then return function(self) return self.__fs and self.__fs:GetStringWidth() or 0 end end
  end
  local m = Region[k]
  if m then return m end
  if type(k) ~= "string" then return nil end
  local verb = k:match("^%u%l+")
  if not (verb and VERBS[verb]) or k == "ScrollUpButton" or k == "ScrollDownButton" or k == "ScrollBar" then return nil end
  MISSING[k] = (MISSING[k] or 0) + 1
  if verb == "Is" or verb == "Has" or verb == "Can" then return function() return false end end
  return noop
end }

-- ── the game's templates the hub uses, built simply ────────────────────
-- Blizzard art is not here: those parts are drawn as labelled stand-ins (atlas names starting "blizzard:").
local TEMPLATES = {}
TEMPLATES.UIPanelScrollFrameTemplate = function(f)
  local bar = CreateFrame("Slider", f.__name and (f.__name .. "ScrollBar") or nil, f)
  bar:SetPoint("TOPLEFT", f, "TOPRIGHT", 6, -16)
  bar:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", 6, 16)
  bar:SetWidth(16)
  bar.ScrollUpButton = CreateFrame("Button", nil, bar)
  bar.ScrollUpButton:SetPoint("BOTTOM", bar, "TOP")
  bar.ScrollUpButton:SetSize(16, 16)
  bar.ScrollDownButton = CreateFrame("Button", nil, bar)
  bar.ScrollDownButton:SetPoint("TOP", bar, "BOTTOM")
  bar.ScrollDownButton:SetSize(16, 16)
  bar.ThumbTexture = bar:CreateTexture(nil, "OVERLAY")
  bar.ThumbTexture:SetSize(16, 24)
  bar.ThumbTexture:SetPoint("TOP")
  bar.ThumbTexture:SetAtlas("blizzard:ScrollThumb")
  bar.GetThumbTexture = function(self) return self.ThumbTexture end
  bar.__scripts.OnValueChanged = function(_, v) f:SetVerticalScroll(v) end
  f.ScrollBar = bar
  SCROLLS[#SCROLLS + 1] = f
end
TEMPLATES.FauxScrollFrameTemplate = TEMPLATES.UIPanelScrollFrameTemplate
TEMPLATES.InputBoxTemplate = function(f)
  local bg = f:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(f)
  bg:SetAtlas("blizzard:InputBox")
  f.Left, f.Middle, f.Right = bg, bg, bg
end
TEMPLATES.UIDropDownMenuTemplate = function(f)
  local bg = f:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(f)
  bg:SetAtlas("blizzard:DropDown")
  f.Text = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  f.Text:SetPoint("CENTER")
  f.Button = CreateFrame("Button", nil, f)
end
TEMPLATES.OptionsSliderTemplate = function(f)
  f.Text = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  f.Text:SetPoint("BOTTOM", f, "TOP")
  f.Low = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  f.Low:SetPoint("TOPLEFT", f, "BOTTOMLEFT")
  f.High = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  f.High:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT")
end
TEMPLATES.GameTooltipTemplate = function(f) f.__shown = false end

function CreateFrame(kind, name, parent, template)
  if type(parent) == "string" then parent = _G[parent] end
  local f = new(kind, parent, name)
  f.__template = template
  if kind == "GameTooltip" then f.__shown = false end
  if type(template) == "string" then
    for t in template:gmatch("[^,%s]+") do
      local build = TEMPLATES[t]
      if build then build(f) end
    end
  end
  if f.__name then
    for _, k in ipairs({ "Text", "Low", "High" }) do
      if rawget(f, k) then _G[f.__name .. k] = rawget(f, k) end
    end
  end
  return f
end

-- The game's metal window frame (NineSlice.lua). One part here, drawn by page.py in the colours and thicknesses
-- measured in game, with the ring for the guild's emblem or without.
NineSliceUtil = {
  GetLayout = function(name)
    if name == "PortraitFrameTemplate" or name == "ButtonFrameTemplateNoPortrait" then return { name = name } end
  end,
  ApplyLayout = function(frame, layout)
    local t = frame:CreateTexture(nil, "OVERLAY")
    t:SetAllPoints(frame)
    t:SetAtlas(layout.name == "PortraitFrameTemplate" and "preview:metal-ring" or "preview:metal")
  end,
}

UIParent = new("Frame", nil, "UIParent")
WorldFrame = new("Frame", nil, "WorldFrame")
UIParent.__w, UIParent.__h = SCREEN_W, SCREEN_H

local WHITE = { 1, 1, 1, 1 }
local GREY = { 0.5, 0.5, 0.5, 1 }
fontObject("GameFontNormal", DEFAULT_FONT, 12)
fontObject("GameFontNormalSmall", DEFAULT_FONT, 10)
fontObject("GameFontNormalLarge", DEFAULT_FONT, 16)
fontObject("GameFontHighlight", DEFAULT_FONT, 12, WHITE)
fontObject("GameFontHighlightSmall", DEFAULT_FONT, 10, WHITE)
fontObject("GameFontHighlightLarge", DEFAULT_FONT, 16, WHITE)
fontObject("GameFontDisable", DEFAULT_FONT, 12, GREY)
fontObject("GameFontDisableSmall", DEFAULT_FONT, 10, GREY)
fontObject("GameTooltipText", DEFAULT_FONT, 12, WHITE)
fontObject("ChatFontNormal", "Fonts\\ARIALN.TTF", 14, WHITE)
fontObject("NumberFontNormal", "Fonts\\ARIALN.TTF", 14, WHITE)
function CreateFont(name) return fontObject(name, DEFAULT_FONT, 12) end
STANDARD_TEXT_FONT = DEFAULT_FONT

GameTooltip = CreateFrame("GameTooltip", "GameTooltip", UIParent)
ItemRefTooltip = CreateFrame("GameTooltip", "ItemRefTooltip", UIParent)
Minimap = CreateFrame("Minimap", "Minimap", UIParent)      -- there, but out of the picture
Minimap.__shown = false
DEFAULT_CHAT_FRAME = CreateFrame("Frame", "ChatFrame1", UIParent)
DEFAULT_CHAT_FRAME.__shown = false
function DEFAULT_CHAT_FRAME.AddMessage(_, msg) __chat(tostring(msg)) end
SELECTED_CHAT_FRAME = DEFAULT_CHAT_FRAME

-- ── timers ─────────────────────────────────────────────────────────────
local function timer(delay, fn, every, times)
  local t = { at = NOW + (delay or 0), fn = fn, every = every, left = times }
  t.handle = { Cancel = function() t.cancelled = true end, IsCancelled = function() return t.cancelled == true end }
  TIMERS[#TIMERS + 1] = t
  return t.handle
end
C_Timer = {
  After = function(delay, fn) timer(delay, fn) end,
  NewTimer = function(delay, fn) return timer(delay, fn) end,
  NewTicker = function(delay, fn, times) return timer(delay, fn, delay, times) end,
}
function GetTime() return NOW end

-- ── what the host drives ───────────────────────────────────────────────
PREVIEW = {}
function PREVIEW.fire(event, ...)
  local list = {}
  for f in pairs(EVENTS[event] or {}) do list[#list + 1] = f end
  table.sort(list, function(a, b) return a.__id < b.__id end)
  for _, f in ipairs(list) do fire(f, "OnEvent", event, ...) end
end
-- Let `seconds` of game time pass: timers and tickers run in order (at most 5000 runs).
function PREVIEW.advance(seconds)
  local target = NOW + seconds
  FRAME = FRAME + 1
  for _ = 1, 5000 do
    table.sort(TIMERS, function(a, b) return a.at < b.at end)
    local t = TIMERS[1]
    if not t or t.at > target then break end
    table.remove(TIMERS, 1)
    NOW = t.at
    FRAME = FRAME + 1
    if not t.cancelled then
      local ok, err = pcall(t.fn, t.handle)
      if not ok then __err("timer: " .. tostring(err)) end
      if t.every and not t.cancelled and (not t.left or t.left > 1) then
        t.left = t.left and t.left - 1
        t.at = NOW + math.max(t.every, 0.01)
        TIMERS[#TIMERS + 1] = t
      end
    end
  end
  NOW = target
end
-- The game sends OnSizeChanged when a frame's size changes; here, once per call, to every shown frame with one.
local function scrollPass()      -- the game tells a scroll bar how far its content reaches past the view
  for _, f in ipairs(SCROLLS) do
    if f:IsVisible() then f.ScrollBar:SetMinMaxValues(0, f:GetVerticalScrollRange()) end
  end
end
function PREVIEW.sizePass()
  scrollPass()
  for _, f in ipairs(ALL) do
    if (f.__scripts.OnSizeChanged or f.__hooks.OnSizeChanged) and f:IsVisible() then
      fire(f, "OnSizeChanged", f:GetWidth(), f:GetHeight())
    end
  end
  scrollPass()
end
function PREVIEW.all() return ALL end
function PREVIEW.missing() return MISSING end
function PREVIEW.rect(r) return rect(r) end
function PREVIEW.byName(name) return BYNAME[name] end
