----------------------------------------------------------------------
-- Amazing Hub - "Help" on every page, until 2026-12-28 a small "?" (Amazing Forever Guild Pack; our own file, not upstream)
-- At the right end of the row of tabs: what the open page is for, in one sentence and up to three short points, and a
-- button that plays the page's lesson (texts: Lessons.PAGES; admin, 2026-12-26), and one to all lessons. For the member who comes back after
-- two weeks. Opens on a click only; goes with another click, with another tab and with the window.
-- Not for a guest (their pages have their own words, Features/Roster/Guest.lua).
----------------------------------------------------------------------
local UI = AmazingHub.UI
local C = AmazingHub.Colors
local Help = {}
AmazingHub.PageHelp = Help

local W, PAD = 330, 14

local function T(k) local L = AmazingHub.L; return L and L[k] or k end
local function guest() local G = AmazingHub.Guest; return G and G.Is and G.Is() or false end

function Help.Page(key) return AmazingHub.Lessons.PAGES[key] end

local function build(win)
    local f = UI:CreatePanel(win, "AmazingHubPageHelp")
    f:SetWidth(W)
    f:SetFrameStrata("DIALOG")
    f:SetFrameLevel(40)
    f:EnableMouse(true)
    if UI.StylePopup then UI:StylePopup(f) end
    f.title = UI:CreateText(f, "", 14, C.gold.r, C.gold.g, C.gold.b)
    f.title:SetPoint("TOPLEFT", PAD, -12)
    local close = UI:CreateCloseButton(f)
    close:SetPoint("TOPRIGHT", -6, -6)
    close:SetScript("OnClick", function() f:Hide() end)
    f.lines = {}
    for i = 1, 4 do
        local col = i == 1 and C.text or C.textSoft
        local t = UI:CreateText(f, "", 12, col.r, col.g, col.b)
        t:SetWidth(W - 2 * PAD)
        t:SetJustifyH("LEFT")
        t:SetWordWrap(true)
        if i == 1 then t:SetPoint("TOPLEFT", PAD, -36)
        else t:SetPoint("TOPLEFT", f.lines[i - 1], "BOTTOMLEFT", 0, i == 2 and -12 or -7) end
        f.lines[i] = t
    end
    f.go = UI:CreateButton(f, "", 120, 24)
    f.go:SetPoint("BOTTOMLEFT", PAD, PAD)
    if UI.SetButtonVariant then UI:SetButtonVariant(f.go, "primary") end
    f.go:SetScript("OnClick", function()
        f:Hide()
        if f.entry then AmazingHub.StartHere.Play(f.entry) end
    end)
    f.all = UI:CreateButton(f, "All lessons", 120, 24)
    f.all:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    f.all:SetScript("OnClick", function()
        f:Hide()
        AmazingHub.StartHere.Open()
    end)
    f:Hide()
    return f
end

-- Fills the card with the open page. False when the page has no text.
function Help.Fill(f, key)
    local page = Help.Page(key)
    if not page then return false end
    local def = UI:GetFeature(key)
    f.key = key
    f.title:SetText(def and def.label or key)
    local h = 36
    for i, t in ipairs(f.lines) do
        t:SetText(page[i] and T(page[i]) or "")
        if page[i] then h = h + math.max(14, t:GetStringHeight() or 0) + (i == 2 and 12 or i > 2 and 7 or 0) end
    end
    local e
    f.entry = nil
    for _, id in ipairs({ page.entry or "", page.other or "" }) do
        local one = not f.entry and AmazingHub.StartHere.Entry(id)
        local ok, yes = pcall(function() return one and one.for_() end)
        if ok and yes then e, f.entry = one, one.id end
    end
    f.go:SetShown(f.entry ~= nil)
    if f.entry then f.go.label:SetText(T(e.button or "Show me")) end
    f:SetHeight(h + PAD + 24 + 12)
    return true
end

function Help.Toggle()
    local win = AmazingHub.RosterFrame
    if not win then return end
    Help.card = Help.card or build(win)
    local f = Help.card
    if f:IsShown() then f:Hide() return end
    if not Help.Fill(f, win.activeTab) then return end
    f:ClearAllPoints()
    f:SetPoint("TOPRIGHT", win.helpButton, "BOTTOMRIGHT", 0, -4)
    f:Show()
end

-- The window laid its tabs out, or opened another one (UI/Window.lua, LayoutTabs).
function Help.TabChanged(win)
    local b = win.helpButton
    if b then b:SetShown(not guest() and Help.Page(win.activeTab) ~= nil) end
    if Help.card and Help.card:IsShown() and Help.card.key ~= win.activeTab then Help.card:Hide() end
end

if UI.OnMainWindow then
    UI:OnMainWindow(function(win)
        if win.helpButton then win.helpButton:SetScript("OnClick", function() AmazingHub:SafeCall(Help.Toggle) end) end
        win:HookScript("OnHide", function() if Help.card then Help.card:Hide() end end)
        Help.TabChanged(win)
    end)
end

return Help
