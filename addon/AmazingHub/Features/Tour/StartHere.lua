----------------------------------------------------------------------
-- Amazing Hub - the "Start here" list (Amazing Forever Guild Pack; our own file, not upstream)
-- The first thing on the Now page until it is empty: what a member can do here, at most SHOW entries, each with a
-- yellow ! (as over a quest giver's head) and a button that plays its short lesson. The same ! sits on the tabs the
-- entries lead to. It replaces the tour everybody had to go through (admin, 2026-12-26).
--   * An entry is ticked by what the member really did (Lessons.lua reads it from the hub's data), never by
--     clicking through. So a member who has used the hub for weeks sees only what is missing, or no list at all.
--   * The x takes an entry off for good: not for me, or done already in a way the addon cannot see.
--   * "All lessons" (here and under Help on every page) shows every entry, the done ones with "Again".
--   * Nothing pops up and nothing is compulsory.
-- Saved per account: AmazingHubDB.startHere = { done = { [entry] = time }, off = { [entry] = true } }.
-- The Now page makes room for the card (Features/Now/NowWidgets.lua, `banner`).
----------------------------------------------------------------------
local UI = AmazingHub.UI
local C = AmazingHub.Colors
local Start = {}
AmazingHub.StartHere = Start

Start.SHOW = 4          -- entries at a time
Start.all = false       -- every lesson on the card, the done ones to play again; until the window closes (admin, 2026-12-28)
local PAD, HEAD_H, ROW_H = 12, 34, 32
local BUTTON_W, WIDE = 96, 640   -- under WIDE the row's second text goes

local function T(k) local L = AmazingHub.L; return L and L[k] or k end
local function guest() local G = AmazingHub.Guest; return G and G.Is and G.Is() or false end

local function store()
    if type(AmazingHubDB) ~= "table" then return { done = {}, off = {} } end
    local s = AmazingHubDB.startHere
    if type(s) ~= "table" then s = {}; AmazingHubDB.startHere = s end
    if type(s.done) ~= "table" then s.done = {} end
    if type(s.off) ~= "table" then s.off = {} end
    return s
end

local function ask(fn)
    local ok, v = pcall(fn)
    return ok and v and true or false
end

----------------------------------------------------------------------
-- Which entries (no frames)
----------------------------------------------------------------------
function Start.Entry(id)
    for _, e in ipairs(AmazingHub.Lessons.ENTRIES) do if e.id == id then return e end end
end

function Start.IsDone(e)
    local s = store()
    if e.keep and s.done[e.id] then return true end
    if not ask(e.done) then return false end
    if e.keep then s.done[e.id] = GetServerTime and GetServerTime() or time() end
    return true
end

-- The entries still to do, all of them, in order.
function Start.Pending()
    local out, off = {}, store().off
    if guest() or not (IsInGuild and IsInGuild()) then return out end
    for _, e in ipairs(AmazingHub.Lessons.ENTRIES) do
        if not off[e.id] and ask(e.for_) and not Start.IsDone(e) then out[#out + 1] = e end
    end
    return out
end

-- What the card shows: { entry, done } each. The open ones first in number (never pushed out by a ticked one), in the
-- list's order; ticked ones fill up to SHOW. Empty as soon as nothing is open. Also returns how many are ticked and
-- how many there are.
function Start.List()
    if Start.all and not guest() and IsInGuild and IsInGuild() then
        local list, ticked = {}, 0
        for _, e in ipairs(AmazingHub.Lessons.ENTRIES) do
            if e.lesson and ask(e.for_) then
                local done = Start.IsDone(e)
                ticked = ticked + (done and 1 or 0)
                list[#list + 1] = { entry = e, done = done }
            end
        end
        return list, ticked, #list
    end
    local open = Start.Pending()
    if #open == 0 then return {}, 0, 0 end
    local isOpen, off = {}, store().off
    for i, e in ipairs(open) do if i <= Start.SHOW then isOpen[e.id] = true end end
    local room = Start.SHOW - math.min(#open, Start.SHOW)
    local list, ticked, all = {}, 0, #open
    for _, e in ipairs(AmazingHub.Lessons.ENTRIES) do
        if isOpen[e.id] then
            list[#list + 1] = { entry = e }
        elseif not off[e.id] and ask(e.for_) and Start.IsDone(e) then
            ticked, all = ticked + 1, all + 1
            if room > 0 then
                room = room - 1
                list[#list + 1] = { entry = e, done = true }
            end
        end
    end
    return list, ticked, all
end

----------------------------------------------------------------------
-- What the member does with it
----------------------------------------------------------------------
function Start.Refresh()
    if AmazingHub.NowWidgets and AmazingHub.NowWidgets.Apply then AmazingHub.NowWidgets.Apply() end
    Start.PaintTabs()
end

function Start.MarkDone(id)
    local s = store()
    s.done[id] = s.done[id] or (GetServerTime and GetServerTime() or time())
    Start.Refresh()
end

function Start.TakeOff(id)
    store().off[id] = true
    Start.Refresh()
end

-- Plays an entry's lesson. After it the member stays where they are; the list is up to date when they come back.
function Start.Play(id)
    local e = Start.Entry(id)
    if not e then return false end
    local busy = e.busy and e.busy()
    if busy then AmazingHub:Print(T(busy)) return false end
    return AmazingHub.PackTour.Start(e.lesson)
end

-- /amazing tour, Help > All lessons, the Settings button, the search: the Now page with every lesson.
function Start.Open()
    if guest() then return end
    store().off = {}
    UI:OpenWindow("home")
    Start.ShowAll(true)
end

function Start.ShowAll(on)
    Start.all = on and true or false
    Start.Refresh()
end

-- /amazing tour skip: the whole list away.
function Start.PutAway()
    for _, e in ipairs(AmazingHub.Lessons.ENTRIES) do store().off[e.id] = true end
    Start.all = false
    Start.Refresh()
end

----------------------------------------------------------------------
-- The card on the Now page
----------------------------------------------------------------------
local function makeRow(card, i)
    local r = CreateFrame("Frame", nil, card)
    r:SetHeight(ROW_H)
    r:SetPoint("TOPLEFT", PAD, -(HEAD_H + (i - 1) * ROW_H))
    r:SetPoint("TOPRIGHT", -PAD, -(HEAD_H + (i - 1) * ROW_H))
    r.mark = UI:CreateText(r, "!", 20, C.gold.r, C.gold.g, C.gold.b)
    r.mark:SetPoint("LEFT", 6, 0)
    r.tick = r:CreateTexture(nil, "ARTWORK")
    r.tick:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    r.tick:SetSize(16, 16)
    r.tick:SetPoint("LEFT", 0, 0)
    r.off = UI:CreateCloseButton(r)
    r.off:SetPoint("RIGHT", 0, 0)
    r.off:SetScript("OnClick", function() Start.TakeOff(r.id) end)
    r.off:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(T("Not for me, or done already: take it off the list"))
        GameTooltip:Show()
    end)
    r.off:HookScript("OnLeave", function() GameTooltip:Hide() end)
    r.go = UI:CreateButton(r, "", BUTTON_W, 24)
    r.go:SetPoint("RIGHT", r.off, "LEFT", -8, 0)
    if UI.SetButtonVariant then UI:SetButtonVariant(r.go, "primary") end
    r.go:SetScript("OnClick", function() Start.Play(r.id) end)
    r.title = UI:CreateText(r, "", 13, C.text.r, C.text.g, C.text.b)
    r.title:SetPoint("LEFT", 26, 0)
    r.title:SetJustifyH("LEFT")
    r.title:SetWordWrap(false)
    r.text = UI:CreateText(r, "", 12, C.textSoft.r, C.textSoft.g, C.textSoft.b)
    r.text:SetPoint("LEFT", 206, 0)
    r.text:SetPoint("RIGHT", r.go, "LEFT", -8, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    return r
end

-- For NowWidgets: the card, with Height(width) = the room it needs now (0: nothing to show) and Fill().
function Start.Banner(parent)
    local card = UI:CreatePanel(parent, nil, (parent:GetFrameLevel() or 1) + 1)
    card:SetBackdropColor(C.panel.r, C.panel.g, C.panel.b, 1)
    local head = UI:CreateHeaderText(card, T("START HERE"))
    head:SetPoint("TOPLEFT", PAD, -PAD)
    card.count = UI:CreateText(card, "", 11, C.label.r, C.label.g, C.label.b)
    card.more = UI:CreateButton(card, "", 100, 22)
    card.more:SetPoint("TOPRIGHT", -PAD, -7)
    card.more:SetScript("OnClick", function() Start.ShowAll(not Start.all) end)
    card.count:SetPoint("RIGHT", card.more, "LEFT", -10, 0)
    card.rows, card.list = {}, {}

    function card.Height(width)
        card.wide = (width or 0) >= WIDE
        card.list, card.ticked, card.all = Start.List()
        if #card.list == 0 then return 0 end
        return HEAD_H + #card.list * ROW_H + PAD - 4
    end

    function card.Fill()
        card.more.label:SetText(T(Start.all and "Show less" or "All lessons"))
        card.count:SetText(string.format(T("%d of %d done"), card.ticked or 0, card.all or 0))
        for i, item in ipairs(card.list) do
            local r, e = card.rows[i], item.entry
            if not r then r = makeRow(card, i); card.rows[i] = r end
            r.id = e.id
            r.mark:SetShown(not item.done)
            r.tick:SetShown(item.done and true or false)
            local again = item.done and Start.all
            r.go:SetShown(not item.done or again)
            r.off:SetShown(not item.done and not Start.all)
            r.go.label:SetText(T(again and "Again" or e.button or "Show me"))
            if UI.SetButtonVariant then UI:SetButtonVariant(r.go, not again and "primary" or nil) end
            r.title:SetText(T(e.title))
            r.text:SetText(T(e.text))
            r.text:SetShown(card.wide)
            r:SetAlpha(item.done and not again and 0.55 or 1)
            r:Show()
        end
        for i = #card.list + 1, #card.rows do card.rows[i]:Hide() end
    end
    return card
end

----------------------------------------------------------------------
-- The ! on the tabs
----------------------------------------------------------------------
function Start.PaintTabs()
    local w = AmazingHub.RosterFrame
    if not (w and w.tabs) then return end
    -- Help stands out as long as something is open
    if w.helpButton and UI.SetButtonVariant then UI:SetButtonVariant(w.helpButton, #Start.Pending() > 0 and "primary" or nil) end
    local marked = {}
    for i, e in ipairs(Start.Pending()) do if i <= Start.SHOW and e.tab then marked[e.tab] = true end end
    for _, tab in ipairs(w.tabs) do
        local on = marked[tab.key] or false
        if on and not tab.startMark then
            tab.startMark = UI:CreateText(tab, "!", 16, C.gold.r, C.gold.g, C.gold.b)
            tab.startMark:SetPoint("TOPRIGHT", -3, 3)
        end
        if tab.startMark then tab.startMark:SetShown(on) end
    end
end

if UI.OnMainWindow then
    UI:OnMainWindow(function(win)
        win:HookScript("OnShow", function() AmazingHub:SafeCall(Start.PaintTabs) end)
        win:HookScript("OnHide", function() Start.all = false end)
    end)
end

return Start
