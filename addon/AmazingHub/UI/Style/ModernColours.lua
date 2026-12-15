----------------------------------------------------------------------
-- Amazing Hub - the Modern look's own colours (Amazing Forever Guild Pack; our own file, not upstream; admin, 2026-12-15)
--   Two colours, chosen with the game's colour wheel in Settings > Interface: the base (window, cards, pop-ups, lines)
--   and the accent (titles, chosen tabs, main buttons). Kept for the account in AmazingHubDB.modern = { base, accent },
--   each { r, g, b }; nil = the look's own. Used at load like the look itself (Core/Style.lua, Style:Resolve), so a
--   change waits for a reload. The base keeps its hue but stays dark, and the accent is lightened until it can be
--   read on it: the texts stay as they are. Classic is not touched.
----------------------------------------------------------------------
local Style = AmazingHub.Style
local Tint = {}
Style.Tint = Tint

Tint.DARK, Tint.LIGHT = 0.05, 0.16   -- the window background's brightness, at least and at most
Tint.SAT = 0.65                      -- its strongest saturation
Tint.CONTRAST = 4.5                  -- the accent on a pop-up, at least (WCAG's ratio for text)
-- token = { brightness above the background, saturation as a share of the background's }: the look's own steps
local STEPS = { bg = { 0, 1 }, panel = { 0.036, 0.95 }, popup = { 0.063, 0.93 }, well = { -0.023, 1 }, dialog = { -0.011, 0.75 },
    line = { 0.114, 0.75 }, lineHi = { 0.385, 0.43 } }
-- greys that carry a little of the window's hue
local GREYS = { "textSoft", "label", "labelDim", "disabled" }

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

function Tint.ToHSV(r, g, b)
    local hi, lo = math.max(r, g, b), math.min(r, g, b)
    local d, h = hi - lo, 0
    if d > 0 then
        if hi == r then h = ((g - b) / d) % 6 elseif hi == g then h = (b - r) / d + 2 else h = (r - g) / d + 4 end
    end
    return h / 6, hi > 0 and d / hi or 0, hi
end

function Tint.FromHSV(h, s, v)
    local i = math.floor(h * 6)
    local f = h * 6 - i
    local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    i = i % 6
    if i == 0 then return v, t, p elseif i == 1 then return q, v, p elseif i == 2 then return p, v, t
    elseif i == 3 then return p, q, v elseif i == 4 then return t, p, v end
    return v, p, q
end

local function luminance(c)
    local function lin(x) return x <= 0.03928 and x / 12.92 or ((x + 0.055) / 1.055) ^ 2.4 end
    return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
end
function Tint.Contrast(a, b)
    local x, y = luminance(a), luminance(b)
    if x < y then x, y = y, x end
    return (x + 0.05) / (y + 0.05)
end

local function mix(c, to, share)
    return { r = c.r + (to - c.r) * share, g = c.g + (to - c.g) * share, b = c.b + (to - c.b) * share, a = 1 }
end

-- A saved colour, or nil when it is none.
function Tint.Valid(c)
    if type(c) ~= "table" then return nil end
    for _, k in ipairs({ "r", "g", "b" }) do
        local v = c[k]
        if type(v) ~= "number" or v ~= v or v < 0 or v > 1 then return nil end
    end
    return { r = c.r, g = c.g, b = c.b, a = 1 }
end

-- The palette's tokens for a base and an accent (either may be nil); `own` = the look's own colours.
function Tint.Tokens(base, accent, own)
    local out = {}
    if base then
        local h, s, v = Tint.ToHSV(base.r, base.g, base.b)
        s, v = math.min(s, Tint.SAT), clamp(v, Tint.DARK, Tint.LIGHT)
        local function token(sat, bright)
            local r, g, b = Tint.FromHSV(h, sat, clamp(bright, 0, 1))
            return { r = r, g = g, b = b, a = 1 }
        end
        for key, step in pairs(STEPS) do out[key] = token(s * step[2], v + step[1]) end
        for _, key in ipairs(GREYS) do
            local _, gs, gv = Tint.ToHSV(own[key].r, own[key].g, own[key].b)
            out[key] = token(s > 0.02 and gs or 0, gv)
        end
    end
    if accent then
        local popup, gold = out.popup or own.popup, accent
        for _ = 1, 40 do
            if Tint.Contrast(gold, popup) >= Tint.CONTRAST then break end
            gold = mix(gold, 1, 0.08)
        end
        out.gold, out.goldHover, out.goldActive = gold, mix(gold, 1, 0.2), mix(gold, 0, 0.12)
        out.onGold = mix(gold, 0, 0.9)
    end
    return out
end

local function saved() return type(AmazingHubDB) == "table" and type(AmazingHubDB.modern) == "table" and AmazingHubDB.modern or {} end
local function copyOf(list)
    local out = {}
    for _, key in ipairs(list) do
        local c = AmazingHub.Colors[key]
        out[key] = { r = c.r, g = c.g, b = c.b, a = 1 }
    end
    return out
end
-- The look's own colours, taken when this file loads: before any look is chosen.
Tint.OWN = copyOf({ "bg", "panel", "popup", "well", "line", "lineHi", "text", "textSoft", "label", "labelDim", "disabled", "gold", "onGold" })

function Tint.Get(which) return Tint.Valid(saved()[which]) end
function Tint.Set(which, r, g, b)
    if which ~= "base" and which ~= "accent" then return end
    if type(AmazingHubDB) ~= "table" then return end
    local d = type(AmazingHubDB.modern) == "table" and AmazingHubDB.modern or {}
    d[which] = Tint.Valid({ r = r, g = g, b = b })
    if d[which] then d[which].a = nil end
    AmazingHubDB.modern = next(d) and d or nil
end

local function signature()
    local out = {}
    for _, which in ipairs({ "base", "accent" }) do
        local c = Tint.Get(which)
        out[#out + 1] = c and string.format("%.3f,%.3f,%.3f", c.r, c.g, c.b) or "-"
    end
    return table.concat(out, ";")
end

-- Called by Style:Resolve when the Modern look is in use.
function Tint.Apply()
    Tint.used = signature()
    local base, accent = Tint.Get("base"), Tint.Get("accent")
    if base or accent then AmazingHub:RepointColors(Tint.Tokens(base, accent, Tint.OWN)) end
end

function Tint.Waiting() return Tint.used ~= nil and signature() ~= Tint.used end

----------------------------------------------------------------------
-- Settings > Interface (UI/SettingsPanel.lua calls it after the look's picker; waiting(on) = its reload line)
----------------------------------------------------------------------
function Tint.Rows(F, waiting)
    local UI, C = AmazingHub.UI, AmazingHub.Colors
    if Style:Current() ~= "amazinghub" then
        F:Note("The Modern style has colours you can choose yourself; they show here once it is in use.", { gap = 6 })
        return
    end
    local Plus = AmazingHub.SettingsPlus
    local canPick = Plus and Plus.PickColor and type(ColorPickerFrame) == "table"
        and type(ColorPickerFrame.SetupColorPickerAndShow) == "function"
    F:Section("Your colours")
    F:Note(canPick and "Click a colour to open the colour wheel. The base colour always stays dark and the accent light enough to read."
        or "The game's colour picker is not available on this client.")
    local WHITE = "Interface\\Buttons\\WHITE8x8"
    local row = CreateFrame("Frame", nil, F.content)
    row:SetSize(1, 84)
    local swatches, preview = {}, CreateFrame("Frame", nil, row, "BackdropTemplate")
    local function changed()
        waiting(Tint.Waiting())
        F:Refresh()
    end
    for i, d in ipairs({ { "base", "Base colour", "bg" }, { "accent", "Accent colour", "gold" } }) do
        local b = CreateFrame("Button", nil, row, "BackdropTemplate")
        b:SetSize(190, 24)
        b:SetPoint("TOPLEFT", 0, -(i - 1) * 30)
        b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = UI:Edge(b) })
        b:SetBackdropColor(C.well.r, C.well.g, C.well.b, 1)
        b:SetBackdropBorderColor(C.lineHi.r, C.lineHi.g, C.lineHi.b, 1)
        local sw = b:CreateTexture(nil, "ARTWORK")
        sw:SetSize(30, 16)
        sw:SetPoint("LEFT", 4, 0)
        local lbl = UI:CreateText(b, d[2], 12, C.text.r, C.text.g, C.text.b)
        lbl:SetPoint("LEFT", sw, "RIGHT", 8, 0)
        b:SetScript("OnClick", function()
            if not canPick then return end
            local had = Tint.Get(d[1])
            local from = had or Tint.OWN[d[3]]
            -- "Cancel" answers the colour the wheel opened with: the look's own stays "not chosen"
            Plus.PickColor(from.r, from.g, from.b, function(r, g, bl)
                if type(r) ~= "number" then return end
                local same = math.abs(r - from.r) + math.abs(g - from.g) + math.abs(bl - from.b) < 0.005
                if same and not had then Tint.Set(d[1]) else Tint.Set(d[1], r, g, bl) end
                changed()
            end)
        end)
        swatches[#swatches + 1] = { tex = sw, which = d[1], own = d[3] }
    end
    local reset = UI:CreateButton(row, "Back to the original colours", 190, 22)
    reset:SetPoint("TOPLEFT", 0, -60)
    reset:SetScript("OnClick", function() Tint.Set("base"); Tint.Set("accent"); changed() end)

    -- What it will look like, at once: a small window with a card, a title and a button.
    preview:SetSize(230, 82)
    preview:SetPoint("TOPLEFT", 206, 0)
    local card = CreateFrame("Frame", nil, preview, "BackdropTemplate")
    card:SetPoint("TOPLEFT", 8, -28)
    card:SetPoint("BOTTOMRIGHT", -8, 8)
    for _, f in ipairs({ preview, card }) do f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = UI:Edge(f) }) end
    local title = UI:CreateText(preview, "Preview", 12, 1, 1, 1)
    title:SetPoint("TOPLEFT", 10, -8)
    local body = UI:CreateText(card, "A line of text", 11, C.text.r, C.text.g, C.text.b)
    body:SetPoint("LEFT", 8, 0)
    local btn = card:CreateTexture(nil, "ARTWORK")
    btn:SetSize(64, 20)
    btn:SetPoint("RIGHT", -8, 0)
    local btnText = UI:CreateText(card, "Button", 11, 1, 1, 1)
    btnText:SetPoint("CENTER", btn, "CENTER", 0, 0)
    F:Sync(function()
        local t = Tint.Tokens(Tint.Get("base"), Tint.Get("accent"), Tint.OWN)
        local function tok(k) return t[k] or Tint.OWN[k] end
        for _, s in ipairs(swatches) do
            local c = Tint.Get(s.which) or Tint.OWN[s.own]
            s.tex:SetColorTexture(c.r, c.g, c.b, 1)
        end
        local bg, line, panel, gold, on = tok("bg"), tok("line"), tok("panel"), tok("gold"), tok("onGold")
        preview:SetBackdropColor(bg.r, bg.g, bg.b, 1)
        preview:SetBackdropBorderColor(line.r, line.g, line.b, 1)
        card:SetBackdropColor(panel.r, panel.g, panel.b, 1)
        card:SetBackdropBorderColor(line.r, line.g, line.b, 1)
        title:SetTextColor(gold.r, gold.g, gold.b)
        btn:SetColorTexture(gold.r, gold.g, gold.b, 1)
        btnText:SetTextColor(on.r, on.g, on.b)
        waiting(Tint.Waiting())
    end)
    F:Row(row, { wide = true, gap = 8, place = function(_, w)
        preview:ClearAllPoints()
        local under = w < 440
        preview:SetPoint("TOPLEFT", row, "TOPLEFT", under and 0 or 206, under and -90 or 0)
        local h = under and 172 or 84
        row:SetHeight(h)
        return h
    end })
end

return Tint
