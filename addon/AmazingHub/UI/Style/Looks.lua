----------------------------------------------------------------------
-- Amazing Hub - three looks on trial: Bronze, War table, Open book
-- (Amazing Forever Guild Pack, our own file, not upstream. Admin, 2027-01-02: "add all 3, i need to see them ingame for
-- some days, give me the option to switch between them".)
--
-- Each is the Classic look (StyleForever.lua, StyleKit.lua, StyleWire.lua) in other clothes, so everything Classic does
-- stays: this file hands it other colours, other pieces and other tabs when the interface loads (Looks.Use, called by
-- Style:Resolve), and adds its own step after some of Classic's (Wire.After). Without a look on trial nothing here runs.
--   bronze    near-black page, bronze frames, brown title bars with gold words, a stone strip behind the tabs, the open
--             tab in bright bronze; the sub-tabs are plain words with a gold line
--   wartable  bronze, with a menu at the left side (SideMenu.lua) and the raids' pictures (Banners.lua)
--   book      a light parchment page, dark words (Ink.lua), dark red headings; buttons, tabs and search fields stay dark
--
-- The game's art is named, never shipped. Its names were read from the client's own tables (1.60.1.71619) and not seen
-- in game yet, so each has a stand-in of ours (tools/make-hub-art.py) for a client that does not know it.
--
-- When the admin has chosen one, the others go: their entry in SPEC, and for the War table or the book their own files.
----------------------------------------------------------------------
local UI = AmazingHub.UI
local Style = AmazingHub.Style
local SF = AmazingHub.StyleForever
if not (UI and Style and SF and SF.Wire and SF.Piece) then return end
local Wire = SF.Wire

local Looks = { SPEC = {} }
AmazingHub.StyleLooks = Looks

local WHITE = "Interface\\Buttons\\WHITE8x8"
local MEDIA = "Interface\\AddOns\\AmazingHub\\Media\\"
local function C() return AmazingHub.Colors end
local function rgb(r, g, b) return { r = r, g = g, b = b, a = 1 } end
local function piece(name, margin, more)
    local p = { file = MEDIA .. "piece-" .. name .. ".tga", margin = margin }
    for k, v in pairs(more or {}) do p[k] = v end
    return p
end
local function tab(name) return piece(name, 8, { stretch = true }) end

-- The game's dark button; our own brown one where the client does not know it.
local function gameButton(state, stand)
    return piece(stand, 8, { atlas = "common-button-tertiary-" .. state })
end
local BUTTONS = { rest = gameButton("normal", "button"), hover = gameButton("hover", "button-hover"),
                  pressed = gameButton("pressed", "button-pressed"), disabled = gameButton("disabled", "button-disabled") }
local CHOSEN = gameButton("selected", "button-pressed")

local function bronzeCard(tint, stand)
    return piece(stand, 12, { atlas = "Legacy-Rewards-Tracker-Cards", tint = tint })
end

Looks.SPEC.bronze = {
    palette = {
        bg = rgb(0.055, 0.041, 0.031), panel = rgb(0.110, 0.078, 0.052), popup = rgb(0.137, 0.100, 0.066),
        well = rgb(0.035, 0.026, 0.020), line = rgb(0.420, 0.310, 0.176), lineHi = rgb(0.690, 0.510, 0.263),
        text = rgb(1.000, 0.965, 0.890), textSoft = rgb(0.847, 0.776, 0.643), label = rgb(0.765, 0.671, 0.502),
        disabled = rgb(0.486, 0.439, 0.365),
    },
    rows = { row1 = { 0.063, 0.047, 0.035 }, row2 = { 0.114, 0.084, 0.058 }, rowHover = { 0.255, 0.173, 0.086 } },
    selected = { 1.0, 0.68, 0.16, 0.26 },
    pieces = {
        card = { rest = bronzeCard({ 0.92, 0.88, 0.84 }, "card-bronze"), hover = bronzeCard({ 1, 1, 1 }, "card-bronze-hover"),
                 selected = bronzeCard({ 1, 0.84, 0.42 }, "card-bronze-selected"), out = 3 },
        low = { rest = piece("low-bronze", 8), hover = piece("low-bronze-hover", 8) },
        well = piece("well-bronze", 12),
        header = piece("bar-bronze", 8),
        button = BUTTONS, chosen = CHOSEN,
    },
    tabs = { rest = tab("tab-dark"), hover = tab("tab-dark-hover"), open = tab("tab-bronze"), openInk = rgb(1, 1, 1) },
    page = { atlas = "Legacy-Challenge-BG", head = 53 / 510, shade = 1 },
    strip = { atlas = "groupfinder-Stat-StoneBG", stand = { 0.16, 0.13, 0.11 }, tint = { 1.35, 1.25, 1.15 } },
}
Looks.SPEC.wartable = setmetatable({ side = true, banners = true }, { __index = Looks.SPEC.bronze })

Looks.SPEC.book = {
    -- The surfaces are light; the words keep the light colours the screens and the tooltips know, and Ink.lua turns
    -- them into ink where they stand on a light surface.
    palette = {
        bg = rgb(0.835, 0.694, 0.463), panel = rgb(0.863, 0.733, 0.510), popup = rgb(0.890, 0.776, 0.573),
        well = rgb(0.784, 0.639, 0.412), line = rgb(0.541, 0.380, 0.208), lineHi = rgb(0.439, 0.259, 0.118),
        disabled = rgb(0.486, 0.439, 0.365),
    },
    rows = { row1 = { 0.851, 0.718, 0.494 }, row2 = { 0.796, 0.655, 0.427 }, rowHover = { 0.937, 0.827, 0.620 } },
    selected = { 0.62, 0.16, 0.04, 0.24 },
    pieces = {
        card = { rest = piece("paper-card", 12), hover = piece("paper-card-hover", 12), selected = piece("paper-card-selected", 12) },
        low = { rest = piece("paper-low", 8), hover = piece("paper-low-hover", 8) },
        well = piece("paper-well", 12),
        header = piece("bar", 8),
        button = BUTTONS, chosen = CHOSEN,
    },
    tabs = { rest = tab("tab-leather"), hover = tab("tab-leather-hover"), open = tab("tab-paper"), openInk = rgb(0.16, 0.09, 0.04) },
    strip = { leather = 0.55 },
    book = true,
}

-- The look in use (its entry in SPEC), or nil.
function Looks.Now() return Looks.current end

----------------------------------------------------------------------
-- Words: the book's headings are in the game's quest title font (which has every letter of the client's language).
----------------------------------------------------------------------
function Looks.TitleFont(fs, size)
    local obj = _G.QuestTitleFont
    local file = obj and obj.GetFont and obj:GetFont()
    if not (type(file) == "string" and pcall(fs.SetFont, fs, file, size, "")) then AmazingHub:ApplyFont(fs, size - 2) end
end

local function gold(fs) fs:SetTextColor(C().gold.r, C().gold.g, C().gold.b) end

-- A rule under a heading of the book.
local function inkRule(parent, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(WHITE)
    t:SetVertexColor(0.42, 0.16, 0.06, 0.55)
    t:SetHeight(1)
    return t
end

----------------------------------------------------------------------
-- Steps after Classic's own
----------------------------------------------------------------------
local Step = {}

-- A section title: gold words on the brown bar; in the book dark red ones over a thin rule, no bar.
function Step.CreateSectionTitle(fs, parent)
    if not fs then return end
    gold(fs)
    if not Looks.current.book then return end
    Looks.TitleFont(fs, 17)
    if fs.bar then
        fs.bar:SetAlpha(0)
        local rule = inkRule(parent)
        rule:SetPoint("BOTTOMLEFT", fs.bar, "BOTTOMLEFT", 0, 0)
        rule:SetPoint("BOTTOMRIGHT", fs.bar, "BOTTOMRIGHT", 0, 0)
        hooksecurefunc(fs.bar, "Show", function() rule:Show() end)
        hooksecurefunc(fs.bar, "Hide", function() rule:Hide() end)
        fs.inkRule = rule
    end
end

-- "NEXT RAID" reads calmer as "Next raid"; only in English, where lower case is safe byte by byte.
local function calm(s)
    if type(s) ~= "string" or s:find("[a-z|]") then return s end
    return s:sub(1, 1) .. s:sub(2):lower()
end

-- The head of a card on the Now page (Dashboard.lua, NowWidgets.lua): a title bar across it.
function Step.CardHead(card)
    local hdr, book = card.hdr, Looks.current.book
    if not hdr then return end
    if (AmazingHub.Locale or "enUS"):sub(1, 2) == "en" then
        local set = hdr.SetText
        hdr.SetText = function(self, s) set(self, calm(s)) end
        hdr:SetText(hdr:GetText())
    end
    if book then
        Looks.TitleFont(hdr, 16)
        local rule = inkRule(card)
        rule:SetPoint("TOPLEFT", 10, -(card.headH or 22) - 6)
        rule:SetPoint("TOPRIGHT", -10, -(card.headH or 22) - 6)
    else
        AmazingHub:ApplyFont(hdr, 13)
        local bar = card:CreateTexture(nil, "BACKGROUND", nil, 1)
        bar:SetPoint("TOPLEFT", 6, -6)
        bar:SetPoint("TOPRIGHT", -6, -6)
        bar:SetHeight(card.headH or 21)
        SF.Piece(bar, SF.PIECES.header)
        card.headBar = bar
    end
    gold(hdr)
end

-- A chosen button wears the game's lit one.
function Step._ButtonState(btn)
    local w = btn.__amzWire
    local worn = w and w.art and w.art:IsShown()
    if worn and btn.artState == "pressed" and w.mark and w.mark:IsShown() or worn and btn.__state and btn.__selected then
        SF.Piece(w.art, SF.PIECES.chosen)
    end
end

-- Tabs. The window's own wear our tab pieces and stand on the strip's foot; a sub-tab is a word with a line.
local function tabArt(t)
    local art = t:CreateTexture(nil, "BACKGROUND", nil, 1)
    for _, x in pairs(t.__three or {}) do x:SetAlpha(0) end
    return art
end

function Step.TabState(t)
    local spec = Looks.current.tabs
    if t.__side then return Looks.Side.TabState(t) end
    if t.__sub then
        local open = t.isActive
        local c = open and C().gold or t.__over and C().text or C().textSoft
        t.label:SetTextColor(c.r, c.g, c.b)
        t.underline:SetShown(open and true or false)
        return
    end
    if t.__sub == nil then return end     -- still being made (CreateTab's step says which kind it is)
    t.__tabArt = t.__tabArt or tabArt(t)
    local art, open = t.__tabArt, t.isActive
    art:ClearAllPoints()
    art:SetPoint("TOPLEFT", 0, open and 1 or -3)
    art:SetPoint("BOTTOMRIGHT", 0, open and 0 or Looks.current.book and 1 or 2)     -- the line runs under the closed ones
    SF.Piece(art, open and spec.open or t.__over and spec.hover or spec.rest)
    art:Show()
    t.__ink = (open and Looks.current.book) and "paper" or "dark"
    local c = open and spec.openInk or t.__over and C().text or C().textSoft
    t.label:SetTextColor(c.r, c.g, c.b)
end

function Step.CreateTab(t, sub)
    if not (t and t.__styleTab) then return end
    t.__sub = sub and true or false
    if sub then
        for _, x in pairs(t.__three or {}) do x:SetAlpha(0) end
        t.underline:SetHeight(2)
        if Looks.current.book then t.underline:SetVertexColor(0.60, 0.14, 0.05, 1) end
    end
    t:HookScript("OnEnter", function(self) self.__over = true; Step.TabState(self) end)
    t:HookScript("OnLeave", function(self) self.__over = nil; Step.TabState(self) end)
    Step.TabState(t)
end

-- A sub-tab bar: one thin line under the words.
function Step.StyleSubTabBar(bar)
    local line = bar:CreateTexture(nil, "BACKGROUND")
    line:SetTexture(WHITE)
    line:SetVertexColor(C().line.r, C().line.g, C().line.b, 0.9)
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
end

-- A scroll bar's track on the light page: a soft groove, not a black one.
function Step.SkinScrollBar(_, bar)
    if not (Looks.current.book and bar) then return end
    for _, t in ipairs({ bar:GetRegions() }) do
        if t ~= bar.customThumb and t.SetVertexColor and t.GetAtlas and t:GetAtlas() == Style.FOREVER.scroll.track then
            t:SetTexture(WHITE)
            t:SetVertexColor(0.42, 0.27, 0.13, 0.35)
        end
    end
end

-- A search field of the book
function Step.Paint(frame, role)
    if role ~= "input" or not Looks.current.book then return end
    frame.__ink = "dark"                  -- the game's dark search field stays dark
    if frame.__inputFill then frame.__inputFill:SetVertexColor(0.09, 0.06, 0.04, 1) end
end

----------------------------------------------------------------------
-- The main window
----------------------------------------------------------------------
-- Part of a picture over a texture: an atlas by its name (its place in the client's file comes from GetAtlasInfo), or a
-- file by its number. `cut` = the parts left off at left, top, right, bottom. False when the client does not know it.
function Looks.Cut(tex, art, cut)
    local u0, u1, v0, v1 = 0, 1, 0, 1
    if type(art) == "string" then
        local info = SF.Has(art)
        if not (info and info.file and info.leftTexCoord and info.rightTexCoord and info.topTexCoord and info.bottomTexCoord) then
            return false
        end
        art, u0, u1, v0, v1 = info.file, info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord
    end
    if tex:SetTexture(art) == false then return false end
    local w, h = u1 - u0, v1 - v0
    tex:SetTexCoord(u0 + cut[1] * w, u1 - cut[3] * w, v0 + cut[2] * h, v1 - cut[4] * h)
    return true
end

-- The page's corners moved: dx, dy its top left one, rx its bottom right one (f:Layout sets both anew each time).
function Looks.Inset(content, dx, dy, rx)
    local list = {}
    for i = 1, content:GetNumPoints() do list[i] = { content:GetPoint(i) } end
    for _, a in ipairs(list) do
        local left = a[1] == "TOPLEFT"
        content:SetPoint(a[1], a[2], a[3], a[4] + (left and dx or rx), a[5] + (left and dy or 0))
    end
end

local function buildWindow(f)
    local ch, spec = f.__amzChrome, Looks.current
    if not (ch and ch.art) or ch.look then return end
    ch.look = {}
    -- All on the window itself, over Classic's page and under everything else.
    local function picture(sub)
        local t = f:CreateTexture(nil, "BACKGROUND", nil, sub)
        ch.look.page[#ch.look.page + 1] = t
        return t
    end
    ch.look.page = {}
    if spec.book then
        ch.page:SetVertexColor(0.30, 0.22, 0.16, 1)             -- the dark cover around the page
        for _, t in ipairs(ch.vignette or {}) do t:SetAlpha(0) end
        local page = picture(3)
        page:SetPoint("TOPLEFT", f.content, "TOPLEFT", -20, 11)
        page:SetPoint("BOTTOMRIGHT", f.content, "BOTTOMRIGHT", 20, -11)
        if not Looks.Cut(page, "spellbook-Page-Left-C60", { 0.016, 0.078, 0.002, 0.006 }) then
            page:SetTexture(MEDIA .. "paper.tga", "REPEAT", "REPEAT")
            page:SetTexCoord(0, 4, 0, 2.4)
        end
        -- lighter where the words stand; the paper's own dark rim stays
        local glow = picture(4)
        glow:SetPoint("TOPLEFT", page, "TOPLEFT", 12, -10)
        glow:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -12, 10)
        glow:SetTexture(WHITE)
        glow:SetVertexColor(1, 0.91, 0.70, 0.34)
        f.content.__ink = "paper"
    else
        local page = picture(1)
        page:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -21)
        page:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
        if Looks.Cut(page, spec.page.atlas, { 0, spec.page.head, 0, 0 }) then ch.page:SetAlpha(0) else page:SetAlpha(0) end
    end

    -- Behind the tabs: a strip that is neither the page nor the tabs, and a bright line the open tab stands on.
    local strip, s = f.rule:CreateTexture(nil, "BACKGROUND", nil, -2), spec.strip
    strip:SetPoint("TOPLEFT", 3, 2)
    strip:SetPoint("BOTTOMRIGHT", -3, 0)
    if s.atlas and SF.Has(s.atlas) then
        strip:SetAtlas(s.atlas)
        strip:SetVertexColor(1, 0.94, 0.86, 1)
        local lift = f.rule:CreateTexture(nil, "BACKGROUND", nil, -1)
        lift:SetAllPoints(strip)
        lift:SetTexture(WHITE)
        lift:SetVertexColor(1, 0.86, 0.66, 0.07)
        ch.look.lift = lift
    elseif s.stand then
        strip:SetTexture(WHITE)
        strip:SetVertexColor(s.stand[1], s.stand[2], s.stand[3], 1)
    else
        strip:SetTexture(WHITE)
        strip:SetVertexColor(0, 0, 0, 0.28)
    end
    local line = f.rule:CreateTexture(nil, "BORDER")
    line:SetTexture(WHITE)
    if spec.book then line:SetVertexColor(0.58, 0.42, 0.22, 1) else line:SetVertexColor(0.80, 0.56, 0.26, 1) end
    line:SetHeight(spec.book and 1 or 2)
    line:SetPoint("BOTTOMLEFT", 3, 0)
    line:SetPoint("BOTTOMRIGHT", -3, 0)
    ch.look.strip, ch.look.line = strip, line
    if f.ruleLine then f.ruleLine:SetAlpha(0) end      -- the window's own thin one
    if spec.side then Looks.Side.Build(f) end
end

function Step.Layout(f)
    local ch, spec = f.__amzChrome, Looks.current
    if not (ch and ch.look) then return end
    local isBar = f.band == "bar"
    for _, t in ipairs(ch.look.page) do t:SetShown(not isBar) end
    if isBar then return end
    if spec.book and not f.__bookPad then
        -- The words stay clear of the page's torn rim.
        f.__bookPad = true
        Looks.Inset(f.content, 14, 0, -14)
        f.__bookPad = nil
    end
    if spec.side then Looks.Side.Layout(f) end
end

----------------------------------------------------------------------
-- Taken into use at load, before any window is made (Style:Resolve). False leaves the Classic look.
----------------------------------------------------------------------
local function also(name, fn)
    local before = Wire.After[name]
    Wire.After[name] = function(...)
        if before then before(...) end
        if not Wire.On() then return end
        local ok, err = pcall(fn, ...)
        if not ok then
            Looks.error = name .. ": " .. tostring(err)
            if AmazingHub.RecordError and not Looks.told then
                Looks.told = true
                AmazingHub:RecordError("look " .. tostring(Style.look) .. ", " .. Looks.error)
            end
        end
    end
end

function Looks.Use(id)
    local spec = Looks.SPEC[id]
    if not spec or Looks.current or not SF.Active() then return false end
    Looks.current = spec
    for key, v in pairs(spec.rows) do Wire.ROWS[key] = v end
    Wire.SELECTED = spec.selected
    for key, v in pairs(spec.pieces) do SF.PIECES[key] = v end
    AmazingHub:RepointColors(spec.palette)
    Wire.Rows()
    for name, fn in pairs(Step) do also(name, fn) end
    if spec.book then Looks.Ink.Use(also) end
    if UI.OnMainWindow then
        UI:OnMainWindow(function(f)
            buildWindow(f)
            f:Layout(f:GetWidth() or 0)
        end)
    end
    return true
end
