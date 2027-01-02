----------------------------------------------------------------------
-- Amazing Hub - the War table look's menu at the left side (Amazing Forever Guild Pack, our own file, not upstream;
-- 2027-01-02)
--
-- The window's tabs themselves, stood under each other with an icon and in groups, instead of in a row at the top: the
-- same buttons (f.tabs), so what opens a tab, marks it or points at it works as before. In a window too narrow or too low
-- for the menu they go back into the row, as in the Bronze look.
-- UI/Window.lua asks Side.Tabs at the end of its own LayoutTabs; Looks.lua asks Side.Layout after f:Layout.
----------------------------------------------------------------------
local Looks = AmazingHub.StyleLooks
if not Looks then return end
local UI = AmazingHub.UI
local SF = AmazingHub.StyleForever

local Side = {}
Looks.Side = Side

local WHITE = "Interface\\Buttons\\WHITE8x8"
local WIDTH = 146                  -- the menu
local MIN_WINDOW = 880             -- a narrower window keeps the row of tabs
local ROW_MAX, ROW_MIN = 30, 21
local HEAD_H = 20
local ICON = 20

-- In this order. The pictures are the game's own icons, by file number.
Side.GROUPS = {
    { tabs = { "home", "calendar" } },
    { name = "Raiding", tabs = { "raids", "loot", "groups" } },
    { name = "Guild", tabs = { "roster", "guild", "recipes", "bank" } },
    { name = "Officers", tabs = { "management", "ledger" } },
    { tabs = { "settings" } },
}
Side.ICONS = {
    home = 134227, calendar = 134376, raids = 134153, loot = 132594, groups = 132147, roster = 134149, guild = 135026,
    recipes = 136241, bank = 133641, management = 132767, ledger = 134327, settings = 134063,
}
local OTHER = 134400               -- the question mark: a tab made later

local function C() return AmazingHub.Colors end

-- The shown tabs in the menu's order: { head = "Raiding" } or { tab = tab } each. A tab no group names goes before Settings.
function Side.Order(shown)
    local byKey, named, out = {}, {}, {}
    for _, t in ipairs(shown) do byKey[t.key] = t end
    for _, g in ipairs(Side.GROUPS) do
        for _, key in ipairs(g.tabs) do named[key] = true end
    end
    for i, g in ipairs(Side.GROUPS) do
        local list = {}
        if i == #Side.GROUPS then
            for _, t in ipairs(shown) do
                if not named[t.key] then list[#list + 1] = t end
            end
        end
        for _, key in ipairs(g.tabs) do list[#list + 1] = byKey[key] end
        if #list > 0 and (g.name or i == #Side.GROUPS) then out[#out + 1] = { head = g.name or "" } end
        for _, t in ipairs(list) do out[#out + 1] = { tab = t } end
    end
    return out
end

local function top(f) return -(select(5, f.rule:GetPoint(1)) or 0) end

local function room(f)
    return (f:GetHeight() or 0) - top(f) - (f.footer:GetHeight() or 0) - 20
end

-- Whether the menu fits; the row height it gets.
local function rowHeight(f, order)
    if (f:GetWidth() or 0) < MIN_WINDOW then return nil end
    local heads, rows = 0, 0
    for _, e in ipairs(order) do
        if e.head then heads = heads + (e.head == "" and 8 or HEAD_H) else rows = rows + 1 end
    end
    local h = math.floor((room(f) - heads) / math.max(1, rows))
    return h >= ROW_MIN and math.min(ROW_MAX, h) or nil
end

function Side.Build(f)
    local rail = CreateFrame("Frame", nil, f)
    rail:SetPoint("TOPLEFT", f.rule, "TOPLEFT", 3, 0)
    rail:SetPoint("BOTTOMLEFT", f.footer, "TOPLEFT", 3, 0)
    rail:SetWidth(WIDTH)
    rail:EnableMouse(false)
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, 3)      -- on the window: under the tabs whatever the frames' levels
    bg:SetAllPoints(rail)
    rail.bg = bg
    if SF.Has("ui-stables-footer-bg") then
        bg:SetAtlas("ui-stables-footer-bg")
    else
        bg:SetTexture(WHITE)
        bg:SetVertexColor(0.05, 0.037, 0.026, 1)
    end
    local line = f:CreateTexture(nil, "BACKGROUND", nil, 4)
    rail.line = line
    line:SetTexture(WHITE)
    line:SetVertexColor(0.56, 0.40, 0.20, 1)
    line:SetWidth(2)
    line:SetPoint("TOPRIGHT", rail, "TOPRIGHT")
    line:SetPoint("BOTTOMRIGHT", rail, "BOTTOMRIGHT")
    rail.heads = {}
    bg:Hide()
    line:Hide()
    rail:Hide()
    f.sideRail = rail
end

local function head(rail, i)
    local h = rail.heads[i]
    if h then return h end
    h = CreateFrame("Frame", nil, rail)
    h:SetSize(WIDTH - 16, HEAD_H)
    h.text = UI:CreateText(h, "", 11, C().label.r, C().label.g, C().label.b)
    h.text:SetPoint("BOTTOMLEFT", 2, 4)
    h.line = UI:CreateSeparator(h)
    h.line:SetPoint("BOTTOMLEFT", 0, 1)
    h.line:SetPoint("BOTTOMRIGHT", 0, 1)
    rail.heads[i] = h
    return h
end

-- A tab of the menu: lit from the left with a gold edge while open, faintly while the mouse is on it.
function Side.TabState(t)
    local s, open = t.__sideArt, t.isActive
    s.lit:SetShown((open or t.__over) and true or false)
    s.lit:SetAlpha(open and 1 or 0.4)
    s.edge:SetShown(open and true or false)
    s.frame:SetVertexColor(open and 1 or 0.5, open and 0.78 or 0.37, open and 0.3 or 0.19, 1)
    local c = (open or t.__over) and C().text or C().textSoft
    t.label:SetTextColor(c.r, c.g, c.b)
end

local function dress(t)
    if t.__sideArt then return end
    local s = {}
    t.__sideArt = s
    s.lit = t:CreateTexture(nil, "BACKGROUND", nil, 2)
    s.lit:SetAllPoints()
    s.lit:SetColorTexture(1, 1, 1, 1)
    if not (CreateColor and s.lit.SetGradient and pcall(s.lit.SetGradient, s.lit, "HORIZONTAL",
        CreateColor(0.62, 0.37, 0.13, 0.95), CreateColor(0.30, 0.17, 0.07, 0.25))) then
        s.lit:SetColorTexture(0.42, 0.25, 0.10, 0.8)
    end
    s.edge = t:CreateTexture(nil, "ARTWORK")
    s.edge:SetTexture(WHITE)
    s.edge:SetVertexColor(1, 0.80, 0.16, 1)
    s.edge:SetWidth(3)
    s.edge:SetPoint("TOPLEFT")
    s.edge:SetPoint("BOTTOMLEFT")
    s.frame = t:CreateTexture(nil, "ARTWORK", nil, 0)
    s.frame:SetTexture(WHITE)
    s.icon = t:CreateTexture(nil, "ARTWORK", nil, 1)
    s.icon:SetTexture(Side.ICONS[t.key] or OTHER)
    s.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    s.icon:SetSize(ICON, ICON)
    s.icon:SetPoint("LEFT", 9, 0)
    s.frame:SetPoint("TOPLEFT", s.icon, "TOPLEFT", -1, 1)
    s.frame:SetPoint("BOTTOMRIGHT", s.icon, "BOTTOMRIGHT", 1, -1)
end

-- One tab in the menu, or back in the row.
local function place(t, on)
    if (t.__side or false) == on then return end
    t.__side = on or nil
    if on then dress(t) end
    for _, x in pairs(t.__sideArt or {}) do x:SetShown(on) end
    if t.__tabArt then t.__tabArt:SetShown(not on) end
    t.label:ClearAllPoints()
    if on then
        t.label:SetPoint("LEFT", ICON + 18, 0)
    else
        t.label:SetPoint("CENTER")
        t:SetHeight(28)
    end
end

-- The window's tabs, `shown` in their usual order. True when the menu holds them (Window.lua then lays out no row).
function Side.Tabs(f, shown)
    local rail = f.sideRail
    if not rail then return false end
    local order = Side.Order(shown)
    local h = (f.band ~= "watch" and f.band ~= "bar") and rowHeight(f, order) or nil
    rail:SetShown(h ~= nil)
    rail.bg:SetShown(h ~= nil)
    rail.line:SetShown(h ~= nil)
    if f.sideOn ~= nil and f.sideOn ~= (h ~= nil) and not f.sideAsked then
        f.sideAsked = true      -- it came or went with a tab: the page moves with it
        C_Timer.After(0, function() f.sideAsked = nil; f:Layout(f:GetWidth() or 0) end)
    end
    f.sideOn = h ~= nil
    for _, t in ipairs(f.tabs) do place(t, h ~= nil) end
    if not h then
        for _, t in ipairs(f.tabs) do t:SetActive(t.key == f.activeTab) end
        return false
    end
    local y, heads = 6, 0
    for _, e in ipairs(order) do
        if e.head then
            if e.head == "" then
                y = y + 8
            else
                heads = heads + 1
                local hd = head(rail, heads)
                hd:ClearAllPoints()
                hd:SetPoint("TOPLEFT", 8, -y)
                hd.text:SetText(AmazingHub.L and AmazingHub.L[e.head] or e.head)
                hd:Show()
                y = y + HEAD_H
            end
        else
            local t = e.tab
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", rail, "TOPLEFT", 4, -y)
            t:SetSize(WIDTH - 10, h - 1)
            t:SetActive(t.key == f.activeTab)
            t:Show()
            y = y + h
        end
    end
    for i = heads + 1, #rail.heads do rail.heads[i]:Hide() end
    return true
end

-- After f:Layout: with the menu the page starts beside it and right under the title row; Help moves up into that row.
function Side.Layout(f)
    local ch, on = f.__amzChrome, f.sideOn
    local look, help = ch.look, f.helpButton
    look.strip:SetShown(not on)
    look.line:SetShown(not on)
    if look.lift then look.lift:SetShown(not on) end
    if on then
        Looks.Inset(f.content, WIDTH + 2, (f.rule:GetHeight() or 0) - 4, 0)
    end
    if help and help.__side ~= on then
        help.__side = on
        help:ClearAllPoints()
        if on then
            help:SetPoint("RIGHT", f.titleBar, "RIGHT", -8, 0)
            help:SetFrameLevel(f.titleBar:GetFrameLevel() + 5)
        else
            help:SetPoint("RIGHT", f.rule, "RIGHT", -6, 0)
            help:SetFrameLevel(f.rule:GetFrameLevel() + 1)
        end
    end
end
