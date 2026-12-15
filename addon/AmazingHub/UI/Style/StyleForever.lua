----------------------------------------------------------------------
-- Amazing Hub - the Forever look, phase R1: the window's chrome
-- (Amazing Forever Guild Pack 0.8.0; our own file, not upstream. docs/dev/archive/ui-redesign-instructions.md.)
--
-- In the Classic ("forever") style the main window gets what a stock WoW: Forever window has:
--   * the game's metal frame in stock proportion, through Blizzard's own nine-slice layouts
--     (NineSliceUtil, with Forever's offsets), in place of upstream's quarter-size frame;
--   * the title centred in the frame's title band, the close and minimise buttons at stock size in it;
--   * the guild's emblem in the round medallion top-left (admin's decision D1), when the guild has one;
--   * a dark parchment page instead of a flat fill, shaded softly toward the frame, a leather footer,
--     a larger gold resize grip;
--   * the guild's emblem as a faint watermark bottom-right of the content (D4; a setting turns it off).
-- Parchment and leather are our own textures (tools/make-hub-art.py; D3): the game has no dark
-- parchment and no leather by name. Every element shows its own patch of a texture (a random offset), so
-- two never show the same grain.
--
-- Upstream's window is built by UI/Window.lua; three small patches there ask this
-- file for the frame's insets and expose the wordmark. Everything else is added after the window is built
-- (SF.Finish) and after each of its layouts (SF.Place); UI/Style/StyleWire.lua, the look's one entry file, attaches
-- both. In the Modern style, or on a client without the art, nothing here runs and the window is upstream's.
--
----------------------------------------------------------------------
local UI = AmazingHub.UI
local Style = AmazingHub.Style
if not (UI and Style) then return end

local SF = {}
AmazingHub.StyleForever = SF

local MEDIA = "Interface\\AddOns\\AmazingHub\\Media\\"
SF.PARCHMENT = { file = MEDIA .. "parchment.tga", w = 512, h = 512 }
SF.LEATHER   = { file = MEDIA .. "leather.tga", w = 512, h = 128 }
-- One paper, three depths, by tint only (guide 5.0).
SF.DEPTH = { card = 1, page = 0.92, well = 0.55 }

-- A stock window's measures (Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml, and Camelot's
-- overrides for Forever): the background starts 21 px under the top and 2 px in from the other sides;
-- the title is 5 px under the top; the portrait is 62 px at (-5, 7); the close button 28 px at (0, 3).
local BG_TOP, BG_SIDE = 21, 2
local UNDER_TOP, UNDER_SIDE = 0, 6   -- the dark under page and title: clear of the frame's round corners
local TITLE_Y = 5
local PORTRAIT, PORTRAIT_X = 62, -5
-- The guild's tabard in the ring, as the game's own guild window places it (Blizzard_Communities/
-- CommunitiesFrame.xml, PortraitOverlay): a round background and border cut from GuildFrame, the emblem over them.
local TABARD_FILE = "Interface\\GuildFrame\\GuildFrame"
local EMBLEM_FILE = "Interface\\GuildFrame\\GuildEmblemsLG_01"
local TABARD_BG     = { w = 60, h = 60, x = -5, y = 8, coords = { 0.63183594, 0.69238281, 0.61914063, 0.74023438 } }
local TABARD_BORDER = { w = 60, h = 59, x = -5, y = 7, coords = { 0.63183594, 0.69238281, 0.74414063, 0.86523438 } }
local TABARD_EMBLEM = { w = 56, h = 64, cx = 25, cy = -23 }
local GRIP = 22
local BUTTON, BUTTON_Y = 28, 3
local BAR_BUTTON = 20          -- upstream's size, kept while the window is folded to its bar
local TOP_PLAIN, TOP_PORTRAIT = 23, 26   -- where the hub's own toolbar row starts, under the title band
local SIDE, FOOT = 3, 3
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local LAYOUT_PLAIN, LAYOUT_PORTRAIT = "ButtonFrameTemplateNoPortrait", "PortraitFrameTemplate"

local function noop() end

function SF.Active()
    return Style.current == "forever" and Style._HasArt ~= nil and Style:_HasArt(Style.FOREVER.window)
        and type(NineSliceUtil) == "table" and type(NineSliceUtil.ApplyLayout) == "function"
        and type(NineSliceUtil.GetLayout) == "function" and NineSliceUtil.GetLayout(LAYOUT_PLAIN) ~= nil
end

----------------------------------------------------------------------
-- Materials: a tiling texture of ours over a frame, each use at its own random offset.
-- opts: tint (brightness 0..1), alpha, layer, sub, left/top/right/bottom (insets), h (a strip this tall
-- along the top instead of the whole frame), y (the strip's offset down).
----------------------------------------------------------------------
function SF.Material(frame, mat, opts)
    opts = opts or {}
    local tex = frame:CreateTexture(nil, opts.layer or "BACKGROUND", nil, opts.sub or 0)
    tex:SetTexture(mat.file, "REPEAT", "REPEAT")
    local l, t, r, b = opts.left or 0, opts.top or 0, opts.right or 0, opts.bottom or 0
    tex:SetPoint("TOPLEFT", frame, "TOPLEFT", l, -(t + (opts.y or 0)))
    if opts.h then
        tex:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -r, -(t + (opts.y or 0)))
        tex:SetHeight(opts.h)
    else
        tex:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -r, b)
    end
    local k = opts.tint or 1
    tex:SetVertexColor(k, k, k, opts.alpha or 1)
    local u0, v0 = math.random(), opts.h and 0 or math.random()
    local function fit()
        local w = math.max(1, (frame:GetWidth() or 0) - l - r)
        local h = opts.h or math.max(1, (frame:GetHeight() or 0) - t - b)
        tex:SetTexCoord(u0, u0 + w / mat.w, v0, v0 + h / mat.h)
    end
    fit()
    frame:HookScript("OnSizeChanged", fit)
    tex.__amzFit = fit
    return tex
end

----------------------------------------------------------------------
-- The guild's emblem on a texture, as the game's own guild window draws it. False when it cannot.
----------------------------------------------------------------------
function SF.HasEmblem()
    local Compat = AmazingHub.Compat
    return type(SetLargeGuildTabardTextures) == "function" and Compat and Compat.GuildTabard ~= nil
        and Compat.GuildTabard() ~= nil
end

local function emblem(tex)
    return (pcall(SetLargeGuildTabardTextures, "player", tex, nil, nil))
end

local function roundMask(owner, tex, inset)
    if not (owner.CreateMaskTexture and tex.AddMaskTexture) then return end
    local mask = owner:CreateMaskTexture()
    mask:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetPoint("TOPLEFT", tex, "TOPLEFT", inset, -inset)
    mask:SetPoint("BOTTOMRIGHT", tex, "BOTTOMRIGHT", -inset, inset)
    tex:AddMaskTexture(mask)
end

----------------------------------------------------------------------
-- Early, from UI/Window.lua while it builds the window: the room the frame takes, or nil for upstream's.
----------------------------------------------------------------------
function SF.Chrome(f)
    if not SF.Active() then return nil end
    local portrait = SF.HasEmblem() and NineSliceUtil.GetLayout(LAYOUT_PORTRAIT) ~= nil
    f.__amzChrome = { portrait = portrait }
    return { top = portrait and TOP_PORTRAIT or TOP_PLAIN, side = SIDE, foot = FOOT }
end

----------------------------------------------------------------------
-- Late, once the window is built.
----------------------------------------------------------------------
local function build(f)
    local ch = f.__amzChrome
    local C = AmazingHub.Colors
    local level = f:GetFrameLevel() or 10

    -- Upstream's quarter-size frame: hidden for good (its own size check would show it again).
    for _, t in pairs(f.__nine or {}) do
        t:Hide()
        t.Show, t.SetShown = noop, noop
    end

    -- The page.
    ch.page = SF.Material(f, SF.PARCHMENT, { tint = SF.DEPTH.page, sub = 1,
        left = BG_SIDE, right = BG_SIDE, top = BG_TOP, bottom = BG_SIDE })

    -- The dark under the page and under the title, clear of the frame's round corners.
    ch.under = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    ch.under:SetTexture("Interface\\Buttons\\WHITE8x8")
    ch.under:SetPoint("TOPLEFT", UNDER_SIDE, -UNDER_TOP)
    ch.under:SetPoint("BOTTOMRIGHT", -UNDER_SIDE, BG_SIDE)
    ch.under:SetVertexColor(C.bg.r, C.bg.g, C.bg.b, 1)

    -- A soft shade toward the frame, so the page does not end flat against the metal.
    ch.vignette = {}
    if CreateColor then
        local dark, clear = CreateColor(0, 0, 0, 0.34), CreateColor(0, 0, 0, 0)
        local function shade(orientation, from, to, place)
            local t = f:CreateTexture(nil, "BACKGROUND", nil, 2)
            t:SetColorTexture(1, 1, 1, 1)
            place(t)
            if t.SetGradient and pcall(t.SetGradient, t, orientation, from, to) then
                ch.vignette[#ch.vignette + 1] = t
            else
                t:Hide()
            end
        end
        local W, H = 56, 44
        shade("HORIZONTAL", dark, clear, function(t)
            t:SetPoint("TOPLEFT", BG_SIDE, -BG_TOP); t:SetPoint("BOTTOMLEFT", BG_SIDE, BG_SIDE); t:SetWidth(W) end)
        shade("HORIZONTAL", clear, dark, function(t)
            t:SetPoint("TOPRIGHT", -BG_SIDE, -BG_TOP); t:SetPoint("BOTTOMRIGHT", -BG_SIDE, BG_SIDE); t:SetWidth(W) end)
        shade("VERTICAL", clear, dark, function(t)   -- a vertical gradient runs from the bottom colour to the top one
            t:SetPoint("TOPLEFT", BG_SIDE, -BG_TOP); t:SetPoint("TOPRIGHT", -BG_SIDE, -BG_TOP); t:SetHeight(H) end)
        shade("VERTICAL", dark, clear, function(t)
            t:SetPoint("BOTTOMLEFT", BG_SIDE, BG_SIDE); t:SetPoint("BOTTOMRIGHT", -BG_SIDE, BG_SIDE); t:SetHeight(H) end)
    end

    -- The game's frame, over everything at the window's edge.
    local art = CreateFrame("Frame", nil, f)
    art:SetAllPoints(f)
    art:SetFrameLevel(level + 30)
    NineSliceUtil.ApplyLayout(art, NineSliceUtil.GetLayout(ch.portrait and LAYOUT_PORTRAIT or LAYOUT_PLAIN))
    ch.art = art

    -- The medallion, under the frame's ring.
    if ch.portrait then
        local holder = CreateFrame("Frame", nil, f)
        holder:SetAllPoints(f)
        holder:SetFrameLevel(level + 29)
        local function piece(spec, sub)
            local t = holder:CreateTexture(nil, "BACKGROUND", nil, sub)
            t:SetTexture(TABARD_FILE)
            t:SetSize(spec.w, spec.h)
            t:SetPoint("TOPLEFT", spec.x, spec.y)
            t:SetTexCoord(spec.coords[1], spec.coords[2], spec.coords[3], spec.coords[4])
            return t
        end
        local back = piece(TABARD_BG, 1)
        local logo = holder:CreateTexture(nil, "BACKGROUND", nil, 2)
        logo:SetTexture(EMBLEM_FILE)
        logo:SetSize(TABARD_EMBLEM.w, TABARD_EMBLEM.h)
        logo:SetPoint("CENTER", holder, "TOPLEFT", TABARD_EMBLEM.cx, TABARD_EMBLEM.cy)
        local border = piece(TABARD_BORDER, 3)
        -- The game colours the three and picks the emblem.
        pcall(SetLargeGuildTabardTextures, "player", logo, back, border)
        ch.medallion, ch.logo = holder, logo
    end

    -- The title band: the title, and the drag the hub's own bar no longer covers.
    local band = CreateFrame("Frame", nil, f)
    band:SetPoint("TOPLEFT", f, "TOPLEFT", ch.portrait and 58 or 8, 0)
    band:SetPoint("TOPRIGHT", f, "TOPRIGHT", -(2 * BUTTON + 6), 0)
    band:SetHeight(ch.portrait and TOP_PORTRAIT or TOP_PLAIN)
    band:SetFrameLevel(level + 31)
    band:EnableMouse(true)
    band:RegisterForDrag("LeftButton")
    local bar = f.titleBar
    band:SetScript("OnDragStart", function() local s = bar and bar:GetScript("OnDragStart"); if s then s(bar) end end)
    band:SetScript("OnDragStop", function() local s = bar and bar:GetScript("OnDragStop"); if s then s(bar) end end)
    local title = band:CreateFontString(nil, "OVERLAY")
    if GameFontNormal and title.SetFontObject then
        title:SetFontObject(GameFontNormal)
    else
        AmazingHub:ApplyFont(title, 12)
        title:SetTextColor(C.gold.r, C.gold.g, C.gold.b)
    end
    title:SetPoint("TOP", f, "TOP", 0, -TITLE_Y)
    title:SetText("Amazing Hub")
    ch.band, ch.title = band, title

    -- The footer: a leather strip. (No stitched seam: the admin found it did not look good, 2026-11-26.)
    local foot = f.footer
    if foot then
        ch.footLeather = SF.Material(foot, SF.LEATHER, { tint = 0.85, left = BG_SIDE, right = BG_SIDE })
    end

    -- The resize grip: larger and gold, over the frame's corner, so it is seen (admin, 2026-11-26).
    local grip = f.grip
    if grip then
        grip:SetSize(GRIP, GRIP)
        grip:ClearAllPoints()
        grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 4)
        grip:SetFrameLevel(level + 32)
        local n = grip.GetNormalTexture and grip:GetNormalTexture()
        if n and n.SetVertexColor then n:SetVertexColor(1, 0.82, 0, 1) end
    end

    -- The watermark, under the tabs' content.
    if f.content and SF.HasEmblem() then
        local holder = CreateFrame("Frame", nil, f)
        holder:SetAllPoints(f.content)
        holder:SetFrameLevel(f.content:GetFrameLevel() or level)
        if holder.SetClipsChildren then holder:SetClipsChildren(true) end
        local mark = holder:CreateTexture(nil, "BORDER")
        mark:SetSize(220, 220)
        mark:SetPoint("BOTTOMRIGHT", 30, -40)
        mark:SetBlendMode("ADD")
        mark:SetAlpha(0.10)
        if mark.SetDesaturated then mark:SetDesaturated(true) end
        roundMask(holder, mark, 6)
        if not emblem(mark) then holder:Hide() end
        ch.watermark = holder
    end
end

-- After every layout of the window (UI/Window.lua's f:Layout ends with it, through StyleWire.lua): folded to its bar
-- it is upstream's flat line, else the chrome shows. Nothing before SF.Finish has built the chrome.
function SF.Place(f)
    local ch = f.__amzChrome
    if not (ch and ch.art) then return end
    local isBar = f.band == "bar"
    -- The window's own square fill stood out behind the frame's round corners (2026-12-15): it shows only folded to
    -- the bar, where there is no frame. Unfolded, a fill inside the frame is under the page instead. Asked at each
    -- layout, because the window paints its fill again when it is unfolded (Style:_PaintNine).
    if f.GetBackdropColor and f.SetBackdropColor then
        local r, g, b = f:GetBackdropColor()
        if r then f:SetBackdropColor(r, g, b, isBar and 1 or 0) end
    end
    if ch.under then ch.under:SetShown(not isBar) end
    ch.art:SetShown(not isBar)
    ch.band:SetShown(not isBar)
    ch.page:SetShown(not isBar)
    for _, t in ipairs(ch.vignette or {}) do t:SetShown(not isBar) end
    if ch.medallion then ch.medallion:SetShown(not isBar) end
    if ch.watermark then ch.watermark:SetShown(not isBar and AmazingHub:GetSetting("watermark") ~= false) end
    local close, minimise, wordmark = f.closeButton, f.minimise, f.wordmark
    local size = isBar and BAR_BUTTON or BUTTON
    if close then
        close:SetSize(size, size)
        if not isBar then
            close:ClearAllPoints()
            close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, BUTTON_Y)
            close:SetFrameLevel(ch.art:GetFrameLevel() + 2)
        end
    end
    if minimise then
        minimise:SetSize(size, size)
        if not isBar then minimise:SetFrameLevel(ch.art:GetFrameLevel() + 2) end
    end
    -- The wordmark is the folded bar's title only; unfolded, the title is in the frame.
    if f.grip then f.grip:SetShown(not isBar) end
    local left = (not isBar) and (ch.portrait and (PORTRAIT + PORTRAIT_X + 8) or 12) or nil
    local word = isBar and "AmazingHub" or ""
    if wordmark and (wordmark:GetText() ~= word or f.titleLeft ~= left) then
        wordmark:SetText(word)
        f.titleLeft = left
        if f.LayoutTitle then f:LayoutTitle() end
    end
end

-- Once the window is made (StyleWire.lua registers it with UI:OnMainWindow): the chrome, then a layout, which
-- places it.
function SF.Finish(f)
    local ch = f.__amzChrome
    if not ch or ch.done then return end
    ch.done = true
    local ok, err = pcall(build, f)
    if not ok then
        ch.art = nil
        if AmazingHub.Debug then AmazingHub:Debug("Forever chrome: " .. tostring(err)) end
        SF.error = tostring(err)
        return
    end
    f:Layout(f:GetWidth() or 0)
end

-- The watermark's switch (Settings > Interface).
function SF.SetWatermark(on)
    AmazingHub:SetSetting("watermark", on and true or false)
    local f = AmazingHub.RosterFrame
    if f then AmazingHub:SafeCall(SF.Place, f) end
end
