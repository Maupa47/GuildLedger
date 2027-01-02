----------------------------------------------------------------------
-- Amazing Hub - one raid on the Raid night page (Amazing Forever Guild Pack; our own file, not upstream; 2027-01-02)
--
-- The raid's head (name, day and time, lead, how many are online) and its raiders by role: Tanks, Healers, Damage, each
-- name once, with its class in picture and colour. A green light is online, a tick is in your group, faint is offline.
-- It took the place of two lists of the same names, the seats and "Missing, online / offline" (admin, 2027-01-01: pages
-- full of text are hard to read). In the War table look the head is the raid's picture (UI/Style/Banners.lua).
-- Only draws: Features/Raids/OrgNight.lua says what.
----------------------------------------------------------------------
local UI = AmazingHub.UI
local Card = {}
AmazingHub.NightCard = Card

local ROW_H, COL_MIN, GAP = 20, 138, 14
local ROLES = { { "T", "Tanks", "tank" }, { "H", "Healers", "heal" }, { "D", "Damage", "dps" } }
local WHITE = "Interface\\Buttons\\WHITE8x8"

local function C(name) return (AmazingHub.Colors or {})[name] or { r = 1, g = 1, b = 1 } end
local function atlas(name)
    local get = C_Texture and C_Texture.GetAtlasInfo
    local ok, info = pcall(function() return get and get(name) end)
    return ok and info and true or false
end
local function text(parent, size, col)
    local c = C(col)
    local fs = UI:CreateText(parent, "", size, c.r, c.g, c.b)
    fs:SetJustifyH("LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    return fs
end
local function banners()
    local L = AmazingHub.StyleLooks
    return L and L.Banners and L.Banners.On() and L.Banners or nil
end

-- A class's picture: the group finder's round one, else the character creation's.
local function classIcon(tex, class)
    local name = type(class) == "string" and "groupfinder-icon-class-" .. class:lower() or nil
    local cuts = _G.CLASS_ICON_TCOORDS
    local at = type(class) == "string" and type(cuts) == "table" and cuts[class] or nil
    if name and atlas(name) then
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetAtlas(name)
    elseif at then
        tex:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        tex:SetTexCoord(at[1], at[2], at[3], at[4])
    else
        tex:Hide()
        return
    end
    tex:Show()
end

local function newRow(card)
    local r = CreateFrame("Frame", nil, card)
    r:SetHeight(ROW_H)
    r.light = r:CreateTexture(nil, "ARTWORK")
    r.light:SetSize(14, 14)
    r.light:SetPoint("LEFT", 0, 0)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(16, 16)
    r.icon:SetPoint("LEFT", 18, 0)
    r.name = text(r, 12, "text")
    r.name:SetPoint("LEFT", 39, 0)
    r.name:SetPoint("RIGHT", 0, 0)
    return r
end

local function fillRow(r, p)
    if p.inGroup then
        r.light:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    else
        r.light:SetTexture(p.online and "Interface\\COMMON\\Indicator-Green" or "Interface\\COMMON\\Indicator-Gray")
    end
    classIcon(r.icon, p.class)
    local c = p.class and AmazingHub.ClassColors and AmazingHub.ClassColors[p.class] or C("text")
    r.name:SetTextColor(c.r, c.g, c.b)
    r.name:SetText(p.name)
    local here = p.online or p.inGroup
    r.light:SetAlpha(here and 1 or 0.6)
    r.icon:SetAlpha(here and 1 or 0.5)
    r.name:SetAlpha(here and 1 or 0.66)
end

-- Whether the buttons stand in the head at width `w`, or in a row below it.
function Card.Beside(card, w) return w >= (card.pics and 640 or 860) end

function Card.New(parent)
    local card = CreateFrame("Frame", nil, parent)
    card.head = CreateFrame("Frame", nil, card)
    card.head:SetPoint("TOPLEFT", 0, 0)
    card.head:SetPoint("TOPRIGHT", 0, 0)
    local pics = banners()
    card.pics = pics
    if pics then
        card.title = text(card.head, 20, "text")
        AmazingHub.StyleLooks.TitleFont(card.title, 21)
        card.title:SetPoint("TOPLEFT", 14, -10)
        card.title:SetShadowOffset(1, -1)
    else
        card.title = UI:CreateSectionTitle(card.head, "", true)
        card.title:SetPoint("TOPLEFT", 0, 0)
    end
    card.sub = text(card.head, 12, "textSoft")
    card.rows, card.roles = {}, {}
    for i, role in ipairs(ROLES) do
        local h = CreateFrame("Frame", nil, card)
        h:SetHeight(24)
        h.icon = h:CreateTexture(nil, "ARTWORK")
        h.icon:SetSize(20, 20)
        h.icon:SetPoint("LEFT", 0, 0)
        local art = "groupfinder-icon-role-large-" .. role[3]
        if atlas(art) then h.icon:SetAtlas(art) else h.icon:Hide() end
        h.name = text(h, 13, "gold")
        h.name:SetPoint("LEFT", atlas(art) and 26 or 0, 0)
        h.name:SetText(role[2])
        h.count = text(h, 12, "textSoft")
        h.count:SetPoint("RIGHT", -2, 0)
        h.line = h:CreateTexture(nil, "ARTWORK")
        h.line:SetTexture(WHITE)
        h.line:SetHeight(1)
        h.line:SetPoint("BOTTOMLEFT", 0, 0)
        h.line:SetPoint("BOTTOMRIGHT", 0, 0)
        local l = C("line")
        h.line:SetVertexColor(l.r, l.g, l.b, 1)
        card.roles[i] = h
    end
    return card
end

-- How the roles share `w`: how many columns of names each has (damage takes what is left), and a column's width.
function Card.Columns(w)
    local n = math.max(3, math.min(6, math.floor((w + GAP) / (COL_MIN + GAP))))
    return { T = 1, H = 1, D = n - 2 }, math.floor((w - GAP * (n - 1)) / n)
end

-- d: title, raid (its name, for the picture), sub, tonight, people = { T = { { name, class, online, inGroup } }, H, D },
-- or people = nil for the head alone; buttons = the width the head keeps free for buttons. Returns the card's height,
-- and where a row of buttons belongs: its right end and its top, from the card's corner.
function Card.Fill(card, w, d)
    card:SetWidth(w)
    local beside = Card.Beside(card, w)
    local room = beside and (d.buttons or 0) or 0
    card.title:SetText(d.title)
    card.sub:ClearAllPoints()
    card.sub:SetText(d.sub)
    local y, by
    if card.pics then
        card.pics.Dress(card.head, d.raid)
        card.sub:SetPoint("TOPLEFT", 14, -38)
        card.sub:SetWidth(math.max(60, w - 28))        -- under the buttons, which stand beside the title
        y, by = 62, 9
    else
        card.sub:SetPoint("TOPLEFT", 8, -32)
        card.sub:SetWidth(math.max(60, w - room - 16))
        y, by = 52, 27
    end
    card.head:SetHeight(y)
    if room == 0 and (d.buttons or 0) > 0 then by = y + 4; y = y + 30 end
    y = y + 4 + (d.gap or 0)

    for _, r in ipairs(card.rows) do r:Hide() end
    if not d.people then
        for _, h in ipairs(card.roles) do h:Hide() end
        return y, w - (card.pics and 12 or 0), by
    end
    local cols, cw = Card.Columns(w)
    local x, n, most = 0, 0, 0
    for i, role in ipairs(ROLES) do
        local list, h, nc = d.people[role[1]] or {}, card.roles[i], cols[role[1]]
        local online = 0
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", x, -y)
        h:SetWidth(nc * cw + (nc - 1) * GAP)
        for k, p in ipairs(list) do
            n = n + 1
            local r = card.rows[n]
            if not r then r = newRow(card); card.rows[n] = r end
            local c, line = (k - 1) % nc, math.floor((k - 1) / nc)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", x + c * (cw + GAP), -(y + 28 + line * ROW_H))
            r:SetWidth(cw)
            fillRow(r, p)
            r:Show()
            if p.online or p.inGroup then online = online + 1 end
            most = math.max(most, line + 1)
        end
        h.count:SetText(#list > 0 and string.format("%d of %d", online, #list) or "none")
        h:Show()
        x = x + nc * (cw + GAP)
    end
    return y + 28 + most * ROW_H + 6, w - (card.pics and 12 or 0), by
end

return Card
