----------------------------------------------------------------------
-- Amazing Hub - the War table look's pictures (Amazing Forever Guild Pack, our own file, not upstream; 2027-01-02)
--
--   * Banners.Dress: a raid's own loading picture over a frame, darkened toward the words (Raid night's heads,
--     Features/Raids/NightCard.lua).
--   * Banners.Hero: the next raid across the top of the Now page, with my answer and the countdown
--     (Features/Now/NowWidgets.lua shows it in place of its "Next raid" widget, and of "Next event" for the same one).
-- The pictures are the game's, by file number (loading screens, 1.60.1.71619); nothing of them is shipped. A raid without
-- one here, or a client that does not draw it, gets a plain dark band.
----------------------------------------------------------------------
local Looks = AmazingHub.StyleLooks
if not Looks then return end
local UI = AmazingHub.UI
local C = AmazingHub.Colors

local Banners = {}
Looks.Banners = Banners

local WHITE = "Interface\\Buttons\\WHITE8x8"
local DOT = " \194\183 "

-- words of the raid's name -> file, the picture's width by its height, and how far down its best part is (0 to 1)
Banners.ART = {
    { "barrow", 7963774, 16 / 9, 0.52 },
    { "hyjal", 7963778, 16 / 9, 0.42 },
    { "molten", 131851, 4 / 3, 0.45 },
    { "blackwing", 131827, 4 / 3, 0.45 },
}

function Banners.On() return Looks.current ~= nil and Looks.current.banners == true end

function Banners.Find(name)
    if type(name) ~= "string" then return nil end
    local low = name:lower()
    for _, a in ipairs(Banners.ART) do
        if low:find(a[1], 1, true) then return a end
    end
    return nil
end

-- Puts the picture of raid `name` on `frame` (made once, changed by a later call).
function Banners.Dress(frame, name)
    local b = frame.__banner
    if not b then
        b = {}
        frame.__banner, frame.__ink = b, "dark"
        b.back = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
        b.back:SetAllPoints()
        b.back:SetTexture(WHITE)
        b.back:SetVertexColor(0.10, 0.075, 0.055, 1)
        b.pic = frame:CreateTexture(nil, "BACKGROUND", nil, -3)
        b.pic:SetAllPoints()
        b.shade = frame:CreateTexture(nil, "BACKGROUND", nil, -2)
        b.shade:SetAllPoints()
        b.shade:SetColorTexture(1, 1, 1, 1)
        if not (CreateColor and b.shade.SetGradient and pcall(b.shade.SetGradient, b.shade, "HORIZONTAL",
            CreateColor(0, 0, 0, 0.86), CreateColor(0, 0, 0, 0.22))) then
            b.shade:SetColorTexture(0, 0, 0, 0.55)
        end
        for i, at in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" },
            { "TOPRIGHT", "BOTTOMRIGHT" } }) do
            local line = frame:CreateTexture(nil, "BORDER")
            line:SetTexture(WHITE)
            line:SetVertexColor(0.56, 0.40, 0.20, 1)
            line:SetPoint(at[1])
            line:SetPoint(at[2])
            if i <= 2 then line:SetHeight(2) else line:SetWidth(2) end
        end
        b.fit = function()
            local art, w, h = b.art, frame:GetWidth() or 0, frame:GetHeight() or 0
            if not art or w < 1 or h < 1 then return end
            local part = math.min(1, h / w * art[3])           -- as much of its height as fits the frame's shape
            local top = math.max(0, math.min(1 - part, art[4] - part / 2))
            b.pic:SetTexCoord(0, 1, top, top + part)
        end
        frame:HookScript("OnSizeChanged", b.fit)
    end
    b.art = Banners.Find(name)
    b.pic:SetShown(b.art ~= nil and b.pic:SetTexture(b.art[2]) ~= false)
    b.fit()
end

----------------------------------------------------------------------
-- The Now page's top
----------------------------------------------------------------------
local ANSWERS = { { "Going", "yes" }, { "Tentative", "tentative" }, { "Absent", "no" } }
local HERO_H = 148

local function T(k) local L = AmazingHub.L; return L and L[k] or k end
local function now() return (GetServerTime and GetServerTime()) or time() end

-- The next raid's banner for `parent`: hero.Height() (0 with no raid or in another look), .Fill(), .Tick(); hero.raid.
function Banners.Hero(parent)
    if not Banners.On() then return nil end
    local A, cal = UI.Agora, AmazingHub.Calendar
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(HERO_H)
    local function words(size, col)
        local fs = UI:CreateText(f, "", size, col.r, col.g, col.b)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        fs:SetShadowOffset(1, -1)
        return fs
    end
    f.kicker = words(13, C.gold)
    f.kicker:SetPoint("TOPLEFT", 18, -14)
    f.kicker:SetText("Your next raid")
    f.title = words(24, C.text)
    Looks.TitleFont(f.title, 26)
    f.title:SetPoint("TOPLEFT", 18, -34)
    f.meta = words(13, C.text)
    f.meta:SetPoint("TOPLEFT", 18, -68)
    f.starts = words(12, C.textSoft)
    f.starts:SetPoint("BOTTOMRIGHT", -18, 60)
    f.starts:SetText("starts in")
    f.clock = words(34, C.text)
    f.clock:SetPoint("BOTTOMRIGHT", -18, 18)
    f.clock:SetJustifyH("RIGHT")
    f.site = words(12, C.textSoft)
    f.site:SetPoint("BOTTOMLEFT", 18, 22)
    f.site:SetText("Answer in Discord or on the website.")

    f.answers = {}
    for i, a in ipairs(ANSWERS) do
        local b = UI:CreateButton(f, T(a[1]), 92, 26)
        b:SetPoint("BOTTOMLEFT", 18 + (i - 1) * 98, 16)
        b:SetScript("OnClick", function()
            if not f.raid then return end
            local mine = cal:MyRsvp(f.raid)
            cal:Rsvp(f.raid.id, a[2], mine and mine.role or "DPS")
            f.Fill()
        end)
        b.status = a[2]
        f.answers[i] = b
    end
    local open = CreateFrame("Button", nil, f)     -- a click on the words opens the raid's day
    open:SetPoint("TOPLEFT", 10, -8)
    open:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -200, -90)
    open:SetScript("OnClick", function() if f.raid then UI:OpenWindow("calendar", nil, f.raid.when) end end)

    function f.Height()
        cal = AmazingHub.Calendar
        f.raid = A and A:NextRaid() or nil
        return f.raid and HERO_H or 0
    end
    function f.Tick()
        if f.raid then f.clock:SetText(A.Clock(f.raid.when - now())) end
    end
    function f.Fill()
        local raid = f.raid
        if not raid then return end
        local title = AmazingHub.SanitizeUserText and AmazingHub:SanitizeUserText(raid.title or "?") or raid.title or "?"
        Banners.Dress(f, title)
        local comp = cal:GetComposition(raid)
        f.title:SetText(title)
        f.meta:SetText(AmazingHub:LocalDate(T("%a %d %b, %H:%M"), raid.when) .. DOT .. string.format(T("%d going"), comp.yes))
        local web = cal.IsWebEvent and cal:IsWebEvent(raid) and true or false
        local mine = not web and cal:MyRsvp(raid) or nil
        f.site:SetShown(web)
        for _, b in ipairs(f.answers) do
            local on = mine ~= nil and mine.status == b.status
            b:SetShown(not web)
            UI:SetSelected(b, on)
            if UI.SetStateLine then UI:SetStateLine(b, on and UI.ANSWER_STATE[b.status] or nil) end
        end
        f.Tick()
    end
    return f
end
