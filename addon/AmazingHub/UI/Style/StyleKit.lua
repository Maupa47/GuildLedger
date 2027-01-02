----------------------------------------------------------------------
-- Amazing Hub - the Forever look, phase R2: the components
-- (Amazing Forever Guild Pack 0.8.0; our own file, not upstream. docs/dev/archive/ui-redesign-instructions.md 5.)
--
-- One of each: the well, the card, the header bar, the two dividers, the secondary button, the segmented
-- toggle, the row marks, the number chip, the status bar, the search field, the item slot.
--
-- Containers (card, well, button, header bar) are our own pieces (tools/make-hub-art.py, SF.PIECES): a
-- plain canvas with corners cut at 45 degrees, clear outside the cut, a thin bronze line, no ornament
-- (admin, 2026-11-26: the game's ornate pieces smeared when stretched and left a square behind their
-- corners). They are drawn sliced with a tiled middle, so any size keeps its corners. Bands, dividers,
-- bars and slots are the game's art, confirmed by the R0 probe; a piece the client lacks falls back
-- to flat paint, never an error.
--
-- Nothing on any screen uses these yet. `/amazing style kit` (addon/AmazingHubDev/Kit.lua, the admin's
-- install only) shows them all in every state; once that page holds up beside the stock windows, phase R3
-- puts them on the Roster through the hub's own factories (UI/Helpers.lua).
--
----------------------------------------------------------------------
local SF = AmazingHub.StyleForever
if not SF then return end

local WHITE = "Interface\\Buttons\\WHITE8x8"

-- Our own pieces: { file, margin } (the margins tools/make-hub-art.py draws them for).
local MEDIA = "Interface\\AddOns\\AmazingHub\\Media\\piece-"
local function piece(name, margin) return { file = MEDIA .. name .. ".tga", margin = margin } end
SF.PIECES = {
    well   = piece("well", 12),
    card   = { rest = piece("card", 12), hover = piece("card-hover", 12), selected = piece("card-selected", 12) },
    header = piece("bar", 8),
    button = { rest = piece("button", 8), hover = piece("button-hover", 8), pressed = piece("button-pressed", 8),
               disabled = piece("button-disabled", 8) },
}

-- The game's art, by job (names confirmed by the probe, 2026-11-26).
SF.ART = {
    divider    = "UI-Character-Info-ScrollLine-Long",
    vdivider   = "common-framedivider",
    rowBand    = "UI-Character-Info-Line-Bounce",
    rowHover   = "Options_List_Hover",
    rowActive  = "Options_List_Active",
    barTrack   = "common-stat-bar-BG",
    barFill    = "common-stat-bar-white",
    slot       = "bank-frame-item-slotframe",
    magnifier  = "common-search-magnifyingglass",
    clear      = "common-search-clearbutton",
    search     = { "common-search-border-left", "common-search-border-middle", "common-search-border-right" },
}

local function C() return AmazingHub.Colors end

function SF.Has(atlas)
    local get = C_Texture and C_Texture.GetAtlasInfo
    if not (get and type(atlas) == "string") then return nil end
    local ok, info = pcall(get, atlas)
    return ok and type(info) == "table" and info or nil
end

-- A game font object on a font string; the hub's own font when the client lacks it.
local function font(fs, name, size, col)
    local obj = _G[name]
    if obj and fs.SetFontObject then
        fs:SetFontObject(obj)
    else
        AmazingHub:ApplyFont(fs, size or 12)
        if col then fs:SetTextColor(col.r, col.g, col.b) end
    end
    return fs
end
SF.Font = font

-- An atlas stretched over a texture of any size with its corners kept: margins of a third of its
-- shorter side (what the probe showed stretched), or `margin`. False when the client lacks the atlas
-- or cannot slice.
function SF.Sliced(tex, atlas, margin)
    local info = SF.Has(atlas)
    if not info then return false end
    tex:SetAtlas(atlas)
    if tex.SetTextureSliceMargins and tex.SetTextureSliceMode and Enum and Enum.UITextureSliceMode then
        local m = margin or math.floor(math.min(info.width or 0, info.height or 0) / 3)
        pcall(function()
            tex:SetTextureSliceMargins(m, m, m, m)
            tex:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
        end)
    end
    return true
end

-- One of our pieces over a texture of any size: corners kept, edges and middle tiled. On a client that
-- cannot slice, the piece is stretched whole. A piece with an `atlas` is the game's own art, the file its stand-in on a
-- client without it (the trial looks, Looks.lua).
function SF.Piece(tex, p)
    if p.atlas and SF.Sliced(tex, p.atlas, p.margin) then
        tex.piece, tex.__atlasPiece = p, true
        return true
    end
    if tex.__atlasPiece then       -- a file after an atlas: the atlas's corner coordinates would stay
        tex.__atlasPiece = nil
        tex:SetTexCoord(0, 1, 0, 1)
    end
    tex:SetTexture(p.file)
    if tex.SetTextureSliceMargins and tex.SetTextureSliceMode and Enum and Enum.UITextureSliceMode then
        local m = p.margin
        pcall(function()
            tex:SetTextureSliceMargins(m, m, m, m)
            tex:SetTextureSliceMode(not p.stretch and Enum.UITextureSliceMode.Tiled or Enum.UITextureSliceMode.Stretched)
        end)
    end
    tex.piece = p
    return true
end

local function flat(frame, fill, line)
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture(WHITE)
    bg:SetAllPoints()
    bg:SetVertexColor(fill.r, fill.g, fill.b, 1)
    if line and frame.SetBackdrop then
        frame:SetBackdrop({ edgeFile = WHITE, edgeSize = AmazingHub.UI:Edge(frame) })
        frame:SetBackdropBorderColor(line.r, line.g, line.b, 1)
    end
    return bg
end

----------------------------------------------------------------------
-- Surfaces
----------------------------------------------------------------------

-- A well: darker than the page, a thin line, cut corners. For a list, a table body, a sidebar.
function SF.Well(frame)
    local art = frame:CreateTexture(nil, "BACKGROUND")
    art:SetAllPoints()
    SF.Piece(art, SF.PIECES.well)
    frame.__amzWell = art
    return frame
end

-- A card: a dashboard block, a stat tile, an order. frame:SetCardState("rest" | "hover" | "selected").
function SF.Card(frame)
    local art = frame:CreateTexture(nil, "BACKGROUND")
    art:SetAllPoints()
    SF.Piece(art, SF.PIECES.card.rest)
    function frame:SetCardState(state)
        SF.Piece(art, SF.PIECES.card[state] or SF.PIECES.card.rest)
        self.cardState = state
    end
    frame.__amzCard = art
    return frame
end

----------------------------------------------------------------------
-- Headings and dividers
----------------------------------------------------------------------

-- A section header bar: a plain leather bar with cut corners, the text centred in white.
function SF.HeaderBar(parent, text, width)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetSize(width or 200, 28)
    local art = bar:CreateTexture(nil, "BACKGROUND")
    art:SetAllPoints()
    SF.Piece(art, SF.PIECES.header)
    local fs = font(bar:CreateFontString(nil, "OVERLAY"), "GameFontHighlight", 12, C().text)
    fs:SetPoint("CENTER", 0, 0)
    fs:SetText(text or "")
    bar.text = fs
    return bar
end

-- kind "section" (between sections, under a screen title), "hair" (inside a table or a card) or
-- "vertical" (between two panes). Returns a texture to anchor; a section divider is 8 px high.
function SF.Divider(parent, kind)
    local tex = parent:CreateTexture(nil, "ARTWORK")
    local art = kind == "section" and SF.ART.divider or kind == "vertical" and SF.ART.vdivider or nil
    if art and SF.Has(art) then
        tex:SetAtlas(art)
        if kind == "vertical" then tex:SetWidth(11) else tex:SetHeight(8) end
    else
        tex:SetTexture(WHITE)
        tex:SetVertexColor(C().line.r, C().line.g, C().line.b, 1)
        if kind == "vertical" then tex:SetWidth(1) else tex:SetHeight(1) end
    end
    return tex
end

----------------------------------------------------------------------
-- Buttons
----------------------------------------------------------------------

-- The secondary button: a dark canvas with cut corners, gold text, white on hover, grey when off. `btn` is any Button;
-- its label is made here when it has none. btn:SetChosen(true) keeps it pressed with white text and a
-- gold line under it (one of a segmented toggle).
function SF.SkinSecondary(btn)
    local art = btn:CreateTexture(nil, "BACKGROUND")
    art:SetAllPoints()
    SF.Piece(art, SF.PIECES.button.rest)
    if not btn.label then
        btn.label = btn:CreateFontString(nil, "OVERLAY")
        btn.label:SetPoint("CENTER", 0, 0)
    end
    font(btn.label, "GameFontNormalSmall", 11, C().gold)
    local mark = btn:CreateTexture(nil, "ARTWORK")
    mark:SetTexture(WHITE)
    mark:SetHeight(2)
    mark:SetPoint("BOTTOMLEFT", 6, 3)
    mark:SetPoint("BOTTOMRIGHT", -6, 3)
    mark:SetVertexColor(C().gold.r, C().gold.g, C().gold.b, 1)
    mark:Hide()
    local s = { hover = false, down = false }
    local function paint()
        local off = btn.IsEnabled and not btn:IsEnabled()
        local state = off and "disabled" or (s.down or btn.chosen) and "pressed" or s.hover and "hover" or "rest"
        SF.Piece(art, SF.PIECES.button[state])
        local col = off and C().disabled or (btn.chosen or s.hover) and C().text or C().gold
        btn.label:SetTextColor(col.r, col.g, col.b)
        mark:SetShown(btn.chosen == true and not off)
        btn.artState = state
    end
    btn:HookScript("OnEnter", function() s.hover = true; paint() end)
    btn:HookScript("OnLeave", function() s.hover = false; paint() end)
    btn:HookScript("OnMouseDown", function() s.down = true; paint() end)
    btn:HookScript("OnMouseUp", function() s.down = false; paint() end)
    btn:HookScript("OnEnable", paint)
    btn:HookScript("OnDisable", paint)
    function btn:SetChosen(on) self.chosen = on and true or false; paint() end
    -- For a page that shows a state without the mouse: "hover" or "down" (the kit page).
    function btn:ShowState(key) s[key] = true; paint() end
    btn.Repaint = paint
    paint()
    return btn
end

function SF.Button(parent, text, width, height)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width or 100, height or 22)
    SF.SkinSecondary(b)
    b.label:SetText(text or "")
    return b
end

-- A segmented toggle for filters and modes: secondary buttons joined in a row, one chosen.
-- options = { { id, text, w }, ... }; onPick(id). toggle:Pick(id) chooses without calling onPick.
function SF.Toggle(parent, options, onPick)
    local t = CreateFrame("Frame", nil, parent)
    t.buttons = {}
    local x = 0
    for _, o in ipairs(options) do
        local b = SF.Button(t, o.text, o.w or 90, 22)
        b:SetPoint("LEFT", x, 0)
        b:SetScript("OnClick", function()
            t:Pick(o.id)
            if onPick then onPick(o.id) end
        end)
        t.buttons[o.id] = b
        x = x + (o.w or 90) - 1
    end
    t:SetSize(x + 1, 22)
    function t:Pick(id)
        self.chosen = id
        for key, b in pairs(self.buttons) do b:SetChosen(key == id) end
    end
    return t
end

----------------------------------------------------------------------
-- Rows
----------------------------------------------------------------------

-- The marks of a table row: a faint band on every second row, a hover band, one selection band.
-- row:SetRowState(index, hovered, selected).
function SF.Row(row)
    local function band(art, layer, sub)
        local t = row:CreateTexture(nil, layer, nil, sub)
        t:SetAllPoints()
        if SF.Has(art) then t:SetAtlas(art) else t:SetTexture(WHITE); t:SetVertexColor(1, 1, 1, 0.06) end
        t:Hide()
        return t
    end
    local zebra, hover, active = band(SF.ART.rowBand, "BACKGROUND", 0), band(SF.ART.rowHover, "BACKGROUND", 1),
        band(SF.ART.rowActive, "BACKGROUND", 2)
    zebra:SetAlpha(0.3)
    function row:SetRowState(index, hovered, selected)
        zebra:SetShown(index % 2 == 0)
        hover:SetShown(hovered == true and not selected)
        active:SetShown(selected == true)
        self.rowState = selected and "selected" or hovered and "hover" or "rest"
    end
    row.__amzRow = { zebra = zebra, hover = hover, active = active }
    return row
end

----------------------------------------------------------------------
-- Numbers, bars, slots, the search field
----------------------------------------------------------------------

-- A number with its caption, on a card: the value white, the caption gold and small under it.
function SF.Chip(parent, value, caption, width)
    local chip = CreateFrame("Frame", nil, parent)
    chip:SetSize(width or 110, 48)
    SF.Card(chip)
    chip.value = font(chip:CreateFontString(nil, "OVERLAY"), "GameFontHighlightLarge", 16, C().text)
    chip.value:SetPoint("TOPLEFT", 10, -8)
    chip.value:SetText(value or "")
    chip.label = font(chip:CreateFontString(nil, "OVERLAY"), "GameFontNormalSmall", 10, C().gold)
    chip.label:SetPoint("BOTTOMLEFT", 10, 8)
    chip.label:SetText(caption or "")
    function chip:SetValue(v) self.value:SetText(v or "") end
    return chip
end

-- A status bar: bar:SetProgress(0..1, r, g, b), bar:SetLabel(text).
function SF.Bar(parent, width, height)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetSize(width or 160, height or 16)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    if not SF.Sliced(track, SF.ART.barTrack, 8) then
        track:SetTexture(WHITE)
        track:SetVertexColor(0, 0, 0, 0.8)
    end
    local fill = bar:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 3, -3)
    fill:SetPoint("BOTTOMLEFT", 3, 3)
    if SF.Has(SF.ART.barFill) then fill:SetAtlas(SF.ART.barFill) else fill:SetTexture(WHITE) end
    local label = font(bar:CreateFontString(nil, "OVERLAY"), "GameFontHighlightSmall", 10, C().text)
    label:SetPoint("CENTER", 0, 0)
    function bar:SetProgress(frac, r, g, b)
        frac = math.max(0, math.min(1, tonumber(frac) or 0))
        fill:SetWidth(math.max(1, ((self:GetWidth() or 0) - 6) * frac))
        fill:SetShown(frac > 0)
        fill:SetVertexColor(r or 0.2, g or 0.7, b or 0.2, 1)
        self.progress = frac
    end
    function bar:SetLabel(text) label:SetText(text or "") end
    bar:SetProgress(0)
    return bar
end

function SF.Slot(parent, size)
    local slot = CreateFrame("Frame", nil, parent)
    slot:SetSize(size or 40, size or 40)
    local art = slot:CreateTexture(nil, "BORDER")
    art:SetAllPoints()
    if SF.Has(SF.ART.slot) then art:SetAtlas(SF.ART.slot) else flat(slot, C().well, C().line) end
    return slot
end

-- The search field: the game's rounded border, a magnifier, the hint in grey, a clear button while it
-- holds text. Returns the frame; frame.box is the EditBox.
function SF.Search(parent, width, hint)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(width or 200, 22)
    local l, m, r = f:CreateTexture(nil, "BACKGROUND"), f:CreateTexture(nil, "BACKGROUND"), f:CreateTexture(nil, "BACKGROUND")
    if SF.Has(SF.ART.search[1]) and SF.Has(SF.ART.search[2]) and SF.Has(SF.ART.search[3]) then
        l:SetAtlas(SF.ART.search[1]); m:SetAtlas(SF.ART.search[2]); r:SetAtlas(SF.ART.search[3])
        l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT"); l:SetWidth(9)
        r:SetPoint("TOPRIGHT"); r:SetPoint("BOTTOMRIGHT"); r:SetWidth(9)
        m:SetPoint("TOPLEFT", l, "TOPRIGHT"); m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")
    else
        l:Hide(); m:Hide(); r:Hide()
        flat(f, C().well, C().line)
    end
    local glass = f:CreateTexture(nil, "ARTWORK")
    glass:SetSize(14, 14)
    glass:SetPoint("LEFT", 6, 0)
    if SF.Has(SF.ART.magnifier) then glass:SetAtlas(SF.ART.magnifier) else glass:Hide() end
    glass:SetVertexColor(0.6, 0.6, 0.6, 1)
    local box = CreateFrame("EditBox", nil, f)
    box:SetPoint("TOPLEFT", 24, 0)
    box:SetPoint("BOTTOMRIGHT", -22, 0)
    box:SetAutoFocus(false)
    font(box, "GameFontHighlightSmall", 11, C().text)
    local ph = font(f:CreateFontString(nil, "ARTWORK"), "GameFontDisableSmall", 11, C().disabled)
    ph:SetPoint("LEFT", box, "LEFT", 0, 0)
    ph:SetText(hint or "Search")
    local clear = CreateFrame("Button", nil, f)
    clear:SetSize(14, 14)
    clear:SetPoint("RIGHT", -5, 0)
    local x = clear:CreateTexture(nil, "ARTWORK")
    x:SetAllPoints()
    if SF.Has(SF.ART.clear) then x:SetAtlas(SF.ART.clear) else x:SetTexture(WHITE); x:SetVertexColor(0.6, 0.6, 0.6, 1) end
    clear:Hide()
    clear:SetScript("OnClick", function() box:SetText(""); box:ClearFocus() end)
    box:SetScript("OnTextChanged", function(self)
        local has = (self:GetText() or "") ~= ""
        ph:SetShown(not has)
        clear:SetShown(has)
    end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    f.box, f.hint, f.clear = box, ph, clear
    return f
end
