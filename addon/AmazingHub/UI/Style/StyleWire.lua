----------------------------------------------------------------------
-- Amazing Hub - the Forever look, phases R3 to R5: the components on every screen; the look's one entry file
-- (Amazing Forever Guild Pack 0.8.0; our own file, not upstream. docs/dev/archive/ui-redesign-instructions.md 6.1.)
--
-- Every screen of the hub is built from the same factories (UI/Helpers.lua) and the same paint
-- (Core/Style.lua). Each of those ends with this file's step for it, so in the Classic style every screen gets,
-- without a patch of its own:
--   a block ("panel")        the card: dark canvas, a thin line, cut corners; lit on hover, gold line when chosen
--   an inset ("well")        the same, darker
--   a button                 a dark canvas button with gold text; a chosen one pressed, white, gold line
--   a section title          a plain leather bar behind it
--   a search field           a magnifier at its left
--   a table's rows           one pair of row tones and one hover tone, through the palette
--   a number chip            a small card, the caption in gold
--   a sub-tab bar            no band behind the tabs
--   a field's hint           grey, so it does not read as typed text
-- What a screen says with a colour is kept: a block or an inset that is given a fill other than its
-- resting one (a hovered row, a warning) shows that fill instead of the art. Every step is guarded: a
-- failure leaves upstream's flat paint, never an error. In the Modern style nothing here does anything.
--
-- Table rows are painted by hand in each screen (guide, section 2). The member list's rows come here
-- through a patch on its PaintRow: bands, a hover band, one selection band, no
-- lines. The other tables keep their own rows for now.
--
-- Where the Classic look reaches into the rest of the hub (cleanup C4b, Style): all of it is attached here;
-- StyleForever.lua (the window's frame) and StyleKit.lua (the parts) attach nothing themselves.
--   * After a function of the hub: the function ends with Style:After("<its name>", ...) (Core/Style.lua), which runs
--     Wire.After[<its name>] (below): UI:_ButtonState, CreateButton, CreateInput, CreateSectionTitle,
--     CreateMetricChip, StyleSubTabBar, CreateTab, SkinScrollBar, CreateProgressBar (UI/Helpers.lua), Style:Paint
--     (Core/Style.lua), AmazingHub:RepointColors (Core/Data.lua) and the main window's f:Layout (UI/Window.lua).
--     CreateInput's step runs after the search's "x" (Features/Search/ClearBox.lua), so the magnifier's margins are
--     set last (cleanup C4b, Search).
--   * Once the main window is made: UI:OnMainWindow (UI/Window.lua) runs SF.Finish, the frame.
--   * Asked directly by other files: SF.Chrome and the wordmark (UI/Window.lua, while it builds the window),
--     Wire.TabOrder (UI/Window.lua), Wire.Row and Wire.On (Features/Roster/RosterFrame.lua), Wire.Slot
--     (Features/Bank/GuildBankPanel.lua), Wire.On (Features/Crafts/CraftOrdersPanel.lua), SF.SetWatermark
--     (Features/Pack/SettingsPlus.lua), and the parts by /amazing style kit (addon/AmazingHubDev/Kit.lua).
--
----------------------------------------------------------------------
local UI = AmazingHub.UI
local Style = AmazingHub.Style
local SF = AmazingHub.StyleForever
if not (UI and Style and SF) then return end

-- The step after each function of the hub, by its name (Style:After, Core/Style.lua). Filled below, beside the part it
-- puts on. Until the parts are there (StyleKit.lua, checked below), the look reads as not drawn: Wire.On answers false.
local Wire = { After = {}, On = function() return false end }
SF.Wire = Wire

----------------------------------------------------------------------
-- The window's frame (StyleForever.lua): built once the window is made, placed again after each of its layouts.
-- Attached first: the frame needs nothing of the parts, as when StyleForever.lua attached it itself.
----------------------------------------------------------------------
function Wire.After.Layout(f)
    AmazingHub:SafeCall(SF.Place, f)
end

if UI.OnMainWindow then
    UI:OnMainWindow(function(f) SF.Finish(f) end)
end

-- Everything else puts on the parts.
if not SF.Card then return end

local SURFACE_MIN = 26           -- under this a block or an inset is too small for cut corners
local BUTTON_MIN_W, BUTTON_MIN_H = 20, 17
local SUB_TAB_H = 24             -- a sub-tab, one size under the window's tabs
local OFFICER_GAP = 14           -- before the officers' tabs

local function C() return AmazingHub.Colors end

-- Whether the Classic look is drawn, asked once per style.
local known, answer
local function on()
    if known ~= Style.current then
        known, answer = Style.current, SF.Active() and true or false
    end
    return answer
end
Wire.On = on

local function safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then Wire.error = tostring(err) end
    return ok
end

local function near(c, r, g, b, tol)
    tol = tol or 0.02
    return c and r and math.abs(c.r - r) <= tol and math.abs(c.g - g) <= tol and math.abs(c.b - b) <= tol
end

-- A fill a screen gives a surface at rest: one of the palette's surface colours, or none at all.
local function resting(r, g, b, a)
    if a ~= nil and a < 0.05 then return true end
    local c = C()
    return near(c.panel, r, g, b) or near(c.bg, r, g, b) or near(c.well, r, g, b)
end

local function tinted(r, g, b)
    return math.max(r, g, b) - math.min(r, g, b) > 0.08
end

-- Our art reaches past some elements (a title's bar, a number's box). One put at its parent's very
-- corner moves in by that much, else a scroll area cuts the art off there.
-- `move(point, x, y)` gives the new offsets; a point on anything but the parent's same edge is handed on untouched.
local function movePoint(region, parent, move)
    local set = region.SetPoint
    region.SetPoint = function(self, point, rel, relPoint, x, y, ...)
        if type(rel) == "number" then
            return set(self, point, parent, point, move(point, rel, relPoint or 0))
        elseif rel == nil then
            return set(self, point, parent, point, move(point, 0, 0))
        elseif rel == parent and relPoint == point then
            return set(self, point, parent, point, move(point, x or 0, y or 0))
        elseif y ~= nil then
            return set(self, point, rel, relPoint, x, y, ...)
        elseif relPoint ~= nil and x == nil then
            return set(self, point, rel, relPoint)
        end
        return set(self, point, rel, relPoint or point, x or 0, 0)
    end
end

-- A piece higher than its box is shrunk to it with its line, and the card's (128 px high) thin line all but vanished on
-- a low box such as the Roster's figures (2026-12-15). Under LOW a card at rest wears the button's piece (32 px),
-- darkened to the card's tone.
local LOW = 64
local function cardPiece(art, piece, height)
    local P = SF.PIECES
    local small = P.low or P.button
    local low = height < LOW and ((piece == P.card.rest and small.rest) or (piece == P.card.hover and small.hover)) or nil
    SF.Piece(art, low or piece)
    local tint = not low and piece.tint     -- a trial look lights its card by tint (Looks.lua)
    if tint then art:SetVertexColor(tint[1], tint[2], tint[3], 1) return end
    if low and not P.low then art:SetVertexColor(0.85, 0.82, 0.8, 1) else art:SetVertexColor(1, 1, 1, 1) end
end

----------------------------------------------------------------------
-- Surfaces
----------------------------------------------------------------------
local function watchSize(frame, fit)
    fit()
    frame:HookScript("OnSizeChanged", fit)
end

-- A surface wears one of our pieces in place of its square backdrop. While the piece shows, the
-- backdrop is clear, so nothing square stands behind the cut corners; a fill that says something (not
-- a resting surface colour), or a frame too small for the corners, shows the flat backdrop instead.
-- `states` (cards only) follows the border colour, which is how screens light a block: gold is
-- chosen, a light line is hovered.
local function surface(frame, pieces, role)
    if frame.__amzWire then return end
    local art = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    local out = pieces.out or 0      -- a frame with a soft shade around it reaches past the block by that much
    art:SetPoint("TOPLEFT", -out, out)
    art:SetPoint("BOTTOMRIGHT", out, -out)
    SF.Piece(art, pieces.rest or pieces)
    local c = C()
    local base = role == "well" and c.well or c.bg
    local w = { art = art, state = "rest", flat = false, fill = { base.r, base.g, base.b, 1 },
                edge = { c.line.r, c.line.g, c.line.b, 1 } }
    frame.__amzWire = w
    local fill, edge = frame.SetBackdropColor, frame.SetBackdropBorderColor
    local lowBefore
    local function dress()
        if pieces.rest then cardPiece(art, pieces[w.state], frame:GetHeight() or 0) end
    end
    local function apply()
        local low = (frame:GetHeight() or 0) < LOW
        if low ~= lowBefore then
            lowBefore = low
            dress()
        end
        local big = (frame:GetWidth() or 0) >= SURFACE_MIN and (frame:GetHeight() or 0) >= SURFACE_MIN
        local worn = big and not w.flat
        art:SetShown(worn)
        if fill then fill(frame, w.fill[1], w.fill[2], w.fill[3], worn and 0 or w.fill[4]) end
        if edge then edge(frame, w.edge[1], w.edge[2], w.edge[3], worn and 0 or w.edge[4]) end
    end
    w.apply = apply
    watchSize(frame, apply)
    if fill then
        frame.SetBackdropColor = function(_, r, g, b, a)
            w.fill = { r or 0, g or 0, b or 0, a == nil and 1 or a }
            w.flat = not resting(w.fill[1], w.fill[2], w.fill[3], w.fill[4])
            apply()
        end
    end
    if edge then
        frame.SetBackdropBorderColor = function(_, r, g, b, a)
            w.edge = { r or 0, g or 0, b or 0, a == nil and 1 or a }
            if pieces.rest then
                local state = near(c.gold, r, g, b, 0.05) and "selected"
                    or (near(c.label, r, g, b) or near(c.text, r, g, b) or near(c.lineHi, r, g, b)) and "hover" or "rest"
                if state ~= w.state then
                    w.state = state
                    dress()
                end
            end
            apply()
        end
    end
end

function Wire.Panel(frame) surface(frame, SF.PIECES.card, "panel") end
function Wire.Well(frame) surface(frame, SF.PIECES.well, "well") end

-- A table row (the member list's): a band on every second row, the hover band, the one selection band;
-- the row's own fill, line and gold edge go.
function Wire.Row(row)
    if not on() then return false end
    return safe(function()
        if not row.__amzRow then SF.Row(row) end
        row:SetBackdropColor(0, 0, 0, 0)
        if row.rule then row.rule:SetAlpha(0) end
        if row.selMark then row.selMark:Hide() end
        row:SetRowState(row.rowIndex or 1, row.hovered == true, row.selected == true)
    end)
end

function Wire.After.Paint(frame, role)
    if role == "panel" and on() then
        safe(Wire.Panel, frame)
    elseif role == "well" and on() then
        safe(Wire.Well, frame)
    end
end

----------------------------------------------------------------------
-- Buttons: every secondary and danger button. The one primary keeps the game's red art, a link stays a link.
----------------------------------------------------------------------
function Wire.Button(btn, state)
    btn.__amzSt = state
    local w = btn.__amzWire
    local variant = btn.variant
    local plain = btn.__forever or variant == "ghost" or variant == "primary"
        or (btn:GetWidth() or 0) < BUTTON_MIN_W or (btn:GetHeight() or 0) < BUTTON_MIN_H
    if plain then
        if w then w.art:Hide(); w.mark:Hide() end
        return
    end
    if not w then
        local art = btn:CreateTexture(nil, "BACKGROUND")
        art:SetAllPoints()
        local mark = btn:CreateTexture(nil, "ARTWORK")
        mark:SetTexture("Interface\\Buttons\\WHITE8x8")
        mark:SetHeight(2)
        mark:SetPoint("BOTTOMLEFT", 6, 3)
        mark:SetPoint("BOTTOMRIGHT", -6, 3)
        w = { art = art, mark = mark }
        btn.__amzWire = w
    end
    local c = C()
    local base = btn.baseColor
    -- Chosen: the identity's selection mark, or the tinted fill toggles give themselves.
    local chosen = btn.__selected == true
        or (base ~= nil and (base[4] or 0) >= 0.5 and tinted(base[1] or 0, base[2] or 0, base[3] or 0))
    local key = state == "disabled" and "disabled" or (state == "pressed" or chosen) and "pressed"
        or state == "hover" and "hover" or "rest"
    SF.Piece(w.art, SF.PIECES.button[key])
    w.art:Show()
    btn:SetBackdropColor(0, 0, 0, 0)
    btn:SetBackdropBorderColor(0, 0, 0, 0)
    w.mark:SetVertexColor(c.gold.r, c.gold.g, c.gold.b, 1)
    w.mark:SetShown(chosen and state ~= "disabled" and not btn.__state)   -- an answer has its own line (SetStateLine)
    -- Gold at rest, white when hovered or chosen; a colour the screen gave the label (danger, a class) stays.
    local ink = btn.baseLabelColor
    local own = variant == "danger" or (ink and not near(c.text, ink[1], ink[2], ink[3]) and not near(c.gold, ink[1], ink[2], ink[3]))
    if btn.label and state ~= "disabled" and not own then
        local col = (chosen or state == "hover") and c.text or c.gold
        btn.label:SetTextColor(col.r, col.g, col.b)
    end
    btn.artState = key
end

function Wire.After._ButtonState(btn, state)
    if on() then safe(Wire.Button, btn, state) end
end

function Wire.After.CreateButton(btn)
    if btn and on() and type(btn.SetBaseColor) == "function" then
        local set = btn.SetBaseColor
        btn.SetBaseColor = function(b, ...)   -- a toggle's fill: chosen or not, painted again
            set(b, ...)
            safe(Wire.Button, b, b.__amzSt or "rest")
        end
    end
end

----------------------------------------------------------------------
-- Section titles: the leather bar behind the title, in place of the rule above it.
----------------------------------------------------------------------
-- The bar reaches BAR_PAD left of its title and BAR_OVER above it. The screens put a title at their content's very
-- corner, where a scroll area cuts both off (2026-12-15: no angled corners on the left, the first bar cut at its top),
-- so a title held by its own parent's edge moves in by that much: the bar then starts at the edge itself.
-- In a scroll area the bar stops BAR_END short of the content, clear of the scroll bar's arrow.
local BAR_H, BAR_PAD, BAR_OVER, BAR_END = 22, 8, 4, 4

local function inScroll(frame)
    for _ = 1, 3 do
        if not frame then return false end
        if frame.GetObjectType and frame:GetObjectType() == "ScrollFrame" then return true end
        frame = frame.GetParent and frame:GetParent()
    end
    return false
end

function Wire.SectionTitle(parent, fs)
    movePoint(fs, parent, function(point, x, y)
        if point:find("LEFT", 1, true) then x = math.max(x, BAR_PAD) end
        if point:find("TOP", 1, true) then y = math.min(y, -BAR_OVER) end
        return x, y
    end)
    local bar = parent:CreateTexture(nil, "BACKGROUND", nil, 2)
    bar:SetPoint("LEFT", fs, "LEFT", -BAR_PAD, 0)
    bar:SetPoint("RIGHT", parent, "RIGHT", inScroll(parent) and -BAR_END or 0, 0)
    bar:SetHeight(BAR_H)
    SF.Piece(bar, SF.PIECES.header)
    if fs.rule then fs.rule:SetAlpha(0) end
    fs.bar = bar
    -- A texture does not follow a font string: the bar shows while its title does.
    local hide, show = fs.Hide, fs.Show
    fs.Hide = function(self) hide(self); bar:Hide() end
    fs.Show = function(self) show(self); bar:Show() end
    fs.SetShown = function(self, v) if v then self:Show() else self:Hide() end end
end

function Wire.After.CreateSectionTitle(fs, parent)
    if fs and on() then safe(Wire.SectionTitle, parent, fs) end
end

----------------------------------------------------------------------
-- Number chips, sub-tab bars, field hints
----------------------------------------------------------------------
function Wire.Chip(chip)
    local art = chip:CreateTexture(nil, "BACKGROUND")
    art:SetPoint("TOPLEFT", -5, 4)      -- chips stand 12 px apart: further out, one covered its neighbour's line
    art:SetPoint("BOTTOMRIGHT", 5, -4)
    cardPiece(art, SF.PIECES.card.rest, chip:GetHeight() or 0)
    -- A row of chips starts at its parent's corner: the whole row moves in, so its gaps stay even; down only as far as
    -- the box needs at the very top.
    movePoint(chip, chip:GetParent(), function(point, x, y)
        if point == "TOPLEFT" then return x + 5, math.min(y, -4) end
        return x, y
    end)
    if chip.rule then chip.rule:SetAlpha(0) end
    local c = C()
    if chip.label then chip.label:SetTextColor(c.gold.r, c.gold.g, c.gold.b) end
    chip.__amzWire = art
end

function Wire.After.CreateMetricChip(chip)
    if chip and on() then safe(Wire.Chip, chip) end
end

function Wire.After.StyleSubTabBar(bar)
    if on() and bar and bar.bg then bar.bg:SetAlpha(0) end
end

-- A field's hint in grey; a field whose hint says "Search" gets the game's magnifier at its left.
function Wire.Input(box)
    local ph = box.placeholder
    local c = C().disabled
    ph:SetTextColor(c.r, c.g, c.b)
    local hint = ph.GetText and ph:GetText() or ""
    if type(hint) == "string" and hint:lower():find("search", 1, true) and SF.Has(SF.ART.magnifier) then
        local glass = box:CreateTexture(nil, "ARTWORK")
        glass:SetSize(12, 12)
        glass:SetPoint("LEFT", 6, 0)
        glass:SetAtlas(SF.ART.magnifier)
        glass:SetVertexColor(0.65, 0.6, 0.5, 1)
        box:SetTextInsets(22, box.packClear and 22 or 6, 0, 0)   -- room for the search's "×" on the right
        ph:ClearAllPoints()
        ph:SetPoint("LEFT", 22, 0)
        box.glass = glass
    end
end

-- After UI:CreateInput, which sets the search's "x" first (Features/Search/ClearBox.lua, margins 6 and 22): a field
-- with a hint gets Wire.Input, whose margins come last.
function Wire.After.CreateInput(box)
    if box and box.placeholder and on() then safe(Wire.Input, box) end
end

----------------------------------------------------------------------
-- Table rows on every screen: the screens paint their rows by hand, but from three palette colours
-- (row1, row2, rowHover). In the Classic look those are two tones of the well and one warm hover tone,
-- so every table has the same faint bands and the same hover, whatever screen it is on.
----------------------------------------------------------------------
Wire.ROWS = {
    row1 = { 0.094, 0.075, 0.059 }, row2 = { 0.125, 0.102, 0.078 }, rowHover = { 0.212, 0.169, 0.110 },
}
-- The selected row of a table: the screens wash it with accentSoft. One gold wash for all of them.
Wire.SELECTED = { 1.0, 0.82, 0.0, 0.22 }

function Wire.Rows()
    local c = C()
    for key, v in pairs(Wire.ROWS) do
        local t = c[key]
        if t then t.r, t.g, t.b, t.a = v[1], v[2], v[3], 1 end
    end
    local s = c.accentSoft
    if s then s.r, s.g, s.b, s.a = Wire.SELECTED[1], Wire.SELECTED[2], Wire.SELECTED[3], Wire.SELECTED[4] end
end

function Wire.After.RepointColors(tokens)
    if tokens == Style.FOREVER_PALETTE then safe(Wire.Rows) end
end

----------------------------------------------------------------------
-- Sub-tabs: the same art as the window's tabs, one size smaller.
----------------------------------------------------------------------
function Wire.After.CreateTab(tab, sub)
    if tab and sub and on() then tab:SetHeight(SUB_TAB_H) end
end

----------------------------------------------------------------------
-- Scroll bars: the game's arrow caps at both ends of the track (they scroll a step, as the game's do).
----------------------------------------------------------------------
local ARROW = { up = "minimal-scrollbar-arrow-top", down = "minimal-scrollbar-arrow-bottom" }

function Wire.ScrollBar(scrollFrame, bar, name)
    local up = bar.ScrollUpButton or (name and _G[name .. "ScrollBarScrollUpButton"])
    local down = bar.ScrollDownButton or (name and _G[name .. "ScrollBarScrollDownButton"])
    if not (up and down and up.SetNormalAtlas and SF.Has(ARROW.up) and SF.Has(ARROW.down)) then return end
    bar:ClearAllPoints()
    bar:SetPoint("TOPRIGHT", scrollFrame, "TOPRIGHT", -2, -14)
    bar:SetPoint("BOTTOMRIGHT", scrollFrame, "BOTTOMRIGHT", -2, 14)
    local function cap(btn, art, point, rel, y)
        btn:SetAlpha(1)
        btn:SetSize(12, 8)
        btn:EnableMouse(true)
        btn:ClearAllPoints()
        btn:SetPoint(point, bar, rel, 0, y)
        btn:SetNormalAtlas(art)
        btn:SetPushedAtlas(SF.Has(art .. "-down") and (art .. "-down") or art)
        btn:SetDisabledAtlas(art)
        btn:SetHighlightAtlas(SF.Has(art .. "-over") and (art .. "-over") or art)
    end
    cap(up, ARROW.up, "BOTTOM", "TOP", 3)
    cap(down, ARROW.down, "TOP", "BOTTOM", -3)
    -- Nothing to scroll: no caps either, as upstream shows no track.
    local function show()
        local lo, hi = bar:GetMinMaxValues()
        local any = (hi or 0) > (lo or 0)
        up:SetShown(any)
        down:SetShown(any)
    end
    bar:HookScript("OnMinMaxChanged", show)
    show()
    bar.__amzCaps = { up = up, down = down }
end

function Wire.After.SkinScrollBar(scrollFrame, bar, name)
    if bar and on() then safe(Wire.ScrollBar, scrollFrame, bar, name) end
end

----------------------------------------------------------------------
-- Progress bars: the game's bar texture as the fill (the screens tint it by state as before).
----------------------------------------------------------------------
function Wire.After.CreateProgressBar(frame)
    if frame and frame.bar and on() and SF.Has(SF.ART.barFill) then
        safe(function() frame.bar:SetAtlas(SF.ART.barFill) end)
    end
end

----------------------------------------------------------------------
-- The guild bank's grid (a patch in Features/Bank/GuildBankPanel.lua hands each cell over): the game's slot frame
-- under the item, in place of the square line.
----------------------------------------------------------------------
function Wire.Slot(cell)
    if not (on() and SF.Has(SF.ART.slot)) then return false end
    return safe(function()
        local art = cell:CreateTexture(nil, "BORDER")
        art:SetAllPoints()
        art:SetAtlas(SF.ART.slot)
        cell.__amzSlot = art
    end)
end

----------------------------------------------------------------------
-- The window's tabs (a patch in UI/Window.lua asks): the officers' tabs (Leadership, Ledger) stand at
-- the right end after a gap, so a member's tabs read as one group. Returns the tabs in that order and
-- where the officers' start; the same list and nil when there is nothing to part.
----------------------------------------------------------------------
Wire.OFFICER_GAP = OFFICER_GAP
Wire.OFFICER_TABS = { ledger = true }

function Wire.TabOrder(shown)
    if not on() then return shown, nil end
    local rest, officers = {}, {}
    for _, tab in ipairs(shown) do
        local def = UI.GetFeature and UI:GetFeature(tab.key)
        if (def and def.officerOnly) or Wire.OFFICER_TABS[tab.key] then
            officers[#officers + 1] = tab
        else
            rest[#rest + 1] = tab
        end
    end
    if #officers == 0 or #rest == 0 then return shown, nil end
    local from = #rest + 1
    for _, tab in ipairs(officers) do rest[#rest + 1] = tab end
    return rest, from
end
