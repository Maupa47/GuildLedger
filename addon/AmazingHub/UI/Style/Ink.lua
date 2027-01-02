----------------------------------------------------------------------
-- Amazing Hub - the Open book look's ink (Amazing Forever Guild Pack, our own file, not upstream; 2027-01-02)
--
-- Every screen writes light words, because its page was always dark: from the palette, in class and item colours, and
-- with colour codes inside a text. On the book's light page those cannot be read. So each text the hub makes
-- (AmazingHub:ApplyFont ends here) gets its colour through this file: on a light surface a light colour becomes the
-- same hue in a dark ink, on a dark one (a button, a tab, a search field, the window's frame) it stays as it is.
--
-- The surface is asked for at the time of writing: the nearest parent that says so (`__ink` = "paper" or "dark"), or
-- that has a filled backdrop of its own; else the page. What the screen asked for is kept, so GetText answers it
-- unchanged and a colour is never darkened twice. A secret value is handed to the game untouched.
-- Only attached while the Open book look is in use (Looks.Use).
----------------------------------------------------------------------
local Looks = AmazingHub.StyleLooks
if not Looks then return end

local Ink = {}
Looks.Ink = Ink

local FAR = 14                     -- parents asked
local DARK_LUMA = 0.055            -- an ink is no lighter than this (the page is about 0.45)
local RED = { 0.45, 0.07, 0.02 }   -- headings: what was gold

local function secret(v)
    return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function luma(r, g, b)
    return 0.2126 * r ^ 2.2 + 0.7152 * g ^ 2.2 + 0.0722 * b ^ 2.2
end

-- The same colour as ink.
function Ink.Of(r, g, b)
    local hi, lo = math.max(r, g, b), math.min(r, g, b)
    local l = luma(r, g, b)
    if l <= DARK_LUMA then return r, g, b end
    if r > 0.85 and g > 0.68 and g < 0.9 and b < 0.4 then return RED[1], RED[2], RED[3] end
    if (hi - lo) / hi < 0.35 then
        -- white, grey and the parchment tones: the brighter it was, the darker the ink
        local t = math.max(0, math.min(1, (1 - hi) / 0.6))
        return 0.13 + 0.27 * t, 0.07 + 0.21 * t, 0.03 + 0.12 * t
    end
    local k = (DARK_LUMA / l) ^ (1 / 2.2)
    -- and a little purer, or a pale class colour turns to mud
    local mid = (r + g + b) / 3
    local function pure(v) return math.max(0, math.min(1, mid + (v - mid) * 1.45)) * k end
    return pure(r), pure(g), pure(b)
end

local codes = {}
local function inkCode(a, rr, gg, bb)
    local key = a .. rr .. gg .. bb
    local out = codes[key]
    if not out then
        local r, g, b = Ink.Of(tonumber(rr, 16) / 255, tonumber(gg, 16) / 255, tonumber(bb, 16) / 255)
        out = string.format("|c%s%02x%02x%02x", a, math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
        codes[key] = out
    end
    return out
end

function Ink.Text(s)
    if type(s) ~= "string" or not s:find("|c", 1, true) then return s end
    return (s:gsub("|c(%x%x)(%x%x)(%x%x)(%x%x)", inkCode))
end

-- Whether a region stands on paper.
function Ink.OnPaper(node)
    for _ = 1, FAR do
        if not node then return true end
        local says = node.__ink
        if says then return says == "paper" end
        local bd = node.GetBackdropColor and (node.backdropInfo or node.GetBackdrop and node:GetBackdrop())
        if bd and bd.bgFile then
            local r, g, b, a = node:GetBackdropColor()
            if r and (a or 1) >= 0.5 then return luma(r, g, b) > 0.16 end
        end
        node = node.GetParent and node:GetParent()
    end
    return true
end

local function paint(fs)
    local w = fs.__inkOf
    local c, paper = w.color, Ink.OnPaper(w.isText and fs:GetParent() or fs)
    local r, g, b = c[1], c[2], c[3]
    if paper then r, g, b = Ink.Of(r, g, b) end
    w.setColor(fs, r, g, b, c[4])
    if w.isText and w.text and (paper ~= w.paper or w.fresh) then
        w.setText(fs, paper and Ink.Text(w.text) or w.text)
    end
    w.paper, w.fresh = paper, nil
end

-- Written again: after its surface changed.
function Ink.Refresh(fs)
    if fs and fs.__inkOf then paint(fs) end
end

local fresh, waiting = {}, false
local function later()
    waiting = false
    local list = fresh
    fresh = {}
    for _, fs in ipairs(list) do pcall(paint, fs) end
end

function Ink.Attach(fs)
    if not fs or fs.__inkOf or not (fs.SetTextColor and fs.GetParent) then return end
    local kind = fs.GetObjectType and fs:GetObjectType()
    local w = { color = { 1, 1, 1, 1 }, isText = kind ~= "EditBox", setColor = fs.SetTextColor }
    fs.__inkOf = w
    fs.SetTextColor = function(self, r, g, b, a)
        if secret(r) or secret(g) or secret(b) then return w.setColor(self, r, g, b, a) end
        w.color = { r or 1, g or 1, b or 1, a }
        paint(self)
    end
    if w.isText then
        local set, get, form = fs.SetText, fs.GetText, fs.SetFormattedText
        w.setText = set
        fs.SetText = function(self, s)
            if s == nil or secret(s) then
                w.text = nil
                return set(self, s)
            end
            w.text = tostring(s)
            w.fresh = true
            paint(self)
        end
        fs.GetText = function(self)
            if w.text and w.text ~= "" then return w.text end
            return get(self)
        end
        fs.SetFormattedText = function(self, words, ...)
            for i = 1, select("#", ...) do
                if secret((select(i, ...))) then
                    w.text = nil
                    return form(self, words, ...)      -- the game puts a secret in, never we
                end
            end
            self:SetText(string.format(words, ...))
        end
    end
    -- Its surface may be painted after it: looked at once more when the screen is done.
    fresh[#fresh + 1] = fs
    if not waiting then
        waiting = true
        C_Timer.After(0, later)
    end
end

-- A button wearing the dark art is a dark surface; its words are written again once it does.
local function button(btn)
    local w = btn.__amzWire
    local dark = btn.__forever or (w and w.art and w.art:IsShown())
    btn.__ink = dark and "dark" or nil
    Ink.Refresh(btn.label)
    if not dark and btn.underline and btn.label and btn.label.__inkOf then
        local c = btn.label.__inkOf.color
        local r, g, b = c[1], c[2], c[3]
        if Ink.OnPaper(btn) then r, g, b = Ink.Of(r, g, b) end
        btn.underline:SetVertexColor(r, g, b, 1)
    end
end

function Ink.Use(also)
    also("ApplyFont", Ink.Attach)
    also("_ButtonState", button)
    if AmazingHub.UI.OnMainWindow then
        AmazingHub.UI:OnMainWindow(function(f) f.__ink = "dark" end)
    end
end
