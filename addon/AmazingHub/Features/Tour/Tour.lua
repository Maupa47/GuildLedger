----------------------------------------------------------------------
-- Amazing Hub - short lessons (Amazing Forever Guild Pack; our own file, not upstream)
-- Shows a member how to do one thing, on the real page. Until 0.15.0 this was a tour of fourteen steps everybody had
-- to go through; since 2026-12-26 (admin) it plays the lessons of the "Start here" list (Lessons.lua, StartHere.lua),
-- three steps at most each, and only when the member asks for one.
--   * every step frames what it talks about (a pulsing gold frame, the rest of the window dimmed) and the box jumps
--     beside it;
--   * where it can, the player does the thing: the step moves on when they did it;
--   * the texts are a few words;
--   * the X ends the lesson, and so does closing the hub. An entry of the list is ticked by what the member really
--     did, never by reaching the last step.
-- Nobody is trapped: a step whose control cannot be shown (a narrow window hides a tab), or that waits longer than
-- STUCK_AFTER seconds, gets a Next that does the click itself; three errors in a row end the lesson; it hides in
-- combat. A lesson changes no setting.
-- /amazing tour opens the list again, /amazing tour skip puts it away.
----------------------------------------------------------------------
local UI = AmazingHub.UI
local C = AmazingHub.Colors or {}
local Tour = {}
AmazingHub.PackTour = Tour

Tour.NEXT_DELAY = 1.5   -- seconds before Next can be pressed on a step the player only looks at
Tour.STUCK_AFTER = 20   -- seconds after which a "do it yourself" step offers Next (the lesson does the click)
Tour.DIM = 0.45         -- how dark the rest of the window gets (0: no dimming)
Tour.TICK = 0.05        -- seconds between two looks at the step's state
Tour.BOX_W = 270

local WHITE = "Interface\\Buttons\\WHITE8x8"
local GAP, PAD, EDGE = 10, 4, 2

local function T(k) local L = AmazingHub.L; return L and L[k] or k end
local function clock() return (type(GetTime) == "function" and GetTime()) or 0 end

----------------------------------------------------------------------
-- Where things are (every reader answers nil when the hub is built differently)
----------------------------------------------------------------------
local function window() return AmazingHub.RosterFrame end
local function tabButton(w, key)
    for _, tab in ipairs(w.tabs or {}) do
        if tab.key == key then return tab end
    end
end
local function label(key)
    local def = UI.features and UI.features[key]
    return def and def.label or key
end

-- A step that sends the player to a tab: they click it; Next (when offered) clicks for them.
function Tour.TabStep(key, text)
    return { id = key .. "-tab", title = function() return label(key) end, text = text, needs = key, away = key,
        hint = function() return string.format(T("Click the %s tab."), label(key)) end,
        target = function(w) return tabButton(w, key) end,
        done = function(w) return w.activeTab == key end,
        act = function(w) if w.SetActiveTab then w:SetActiveTab(key, true) end end,
        at = { "below", "above", "right" } }
end

----------------------------------------------------------------------
-- A lesson: { id, steps = { step ... }, onEnd(finished) }. The fields of a step:
--   id, title, text    what the box says (text and title may be functions)
--   needs              a tab the player must have, else the step is left out;  skip() true: left out too
--   tab, sub           the tab (and sub-tab) the step is shown on; opened when the step starts
--   away               a tab the step must NOT start on (the player is about to click it)
--   enter(w), leave(w) set the scene / tidy up
--   target(w)          the frame to put the gold frame around;  free: it may lie outside the window
--   at                 where the box goes, first that fits: right, left, below, above, inside (corner);
--                      align = "bottom": beside the feature's bottom instead of its top
--   hint + done(w)     a step the player does themselves: the hint says what, done says they did;
--   act(w)             what Next does for them when it is offered
--   later              nobody can do this step for the player: a "Later" button from the start, which ends the lesson
--   lost(w)            true: what the step is about is gone (its window was closed), the lesson ends
----------------------------------------------------------------------

-- The steps of a lesson this player gets (their tab exists, is on and allowed; nothing says to leave the step out).
function Tour.Steps(lesson)
    local out = {}
    local S = AmazingHub.PackSearch
    for _, s in ipairs(lesson.steps) do
        local shown = true
        if s.needs and s.needs ~= "home" and s.needs ~= "settings" then
            local def = UI.features and UI.features[s.needs]
            shown = def ~= nil
            if def and S and S.TabShown then
                local ok, res = pcall(S.TabShown, def)
                shown = ok and res and true or false
            end
        end
        if shown and s.skip then
            local ok, res = pcall(s.skip)
            if ok and res then shown = false end
        end
        if shown then out[#out + 1] = s end
    end
    return out
end

----------------------------------------------------------------------
-- The box, the gold frame and the dimming
----------------------------------------------------------------------
local frame, mark, shade, driver
local steps, at = {}, 0
local enteredAt, lastSetup, setups, failures = 0, 0, 0, 0

local function gold() return C.gold or { r = 1, g = 0.82, b = 0 } end

local function texture(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer)
    t:SetTexture(WHITE)
    t:SetVertexColor(r, g, b, a)
    return t
end

local function build()
    local g = gold()

    -- The dimming: a frame over the hub window with four dark bands around the framed feature.
    shade = CreateFrame("Frame", "AmazingHubTourShade", UIParent)
    shade:SetFrameStrata("DIALOG")
    shade:SetFrameLevel(1)
    shade:EnableMouse(false)
    shade.bands = {}
    for _, side in ipairs({ "top", "bottom", "left", "right" }) do
        shade.bands[side] = texture(shade, "BACKGROUND", 0, 0, 0, Tour.DIM)
    end
    shade:Hide()

    -- The gold frame around the feature. Clicks go through it to the control underneath.
    mark = CreateFrame("Frame", "AmazingHubTourMark", UIParent)
    mark:SetFrameStrata("DIALOG")
    mark:SetFrameLevel(5)
    mark:EnableMouse(false)
    mark.fill = texture(mark, "BACKGROUND", g.r, g.g, g.b, 0.07)
    mark.fill:SetAllPoints(mark)
    mark.edges = {}
    local function edge(p1, p2, w, h)
        local e = texture(mark, "OVERLAY", g.r, g.g, g.b, 1)
        e:SetPoint(p1, mark, p1, 0, 0)
        e:SetPoint(p2, mark, p2, 0, 0)
        if w then e:SetWidth(w) end
        if h then e:SetHeight(h) end
        mark.edges[#mark.edges + 1] = e
    end
    edge("TOPLEFT", "TOPRIGHT", nil, EDGE)
    edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, EDGE)
    edge("TOPLEFT", "BOTTOMLEFT", EDGE, nil)
    edge("TOPRIGHT", "BOTTOMRIGHT", EDGE, nil)
    mark:Hide()

    -- The box. Not movable: it goes where the step is.
    local f = UI:CreatePanel(UIParent, "AmazingHubTour")
    f:SetSize(Tour.BOX_W, 120)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    if f.SetFrameLevel then f:SetFrameLevel(200) end   -- above the search results
    f:EnableMouse(true)
    if f.SetClampedToScreen then f:SetClampedToScreen(true) end
    if UI.StylePopup then UI:StylePopup(f) end
    f.close = UI:CreateCloseButton(f)
    f.close:SetPoint("TOPRIGHT", -6, -6)
    f.close:SetScript("OnClick", function() Tour.Stop() end)
    f.count = UI:CreateText(f, "", 10, 0.6, 0.6, 0.6)
    f.count:SetPoint("TOPRIGHT", -34, -12)
    f.title = UI:CreateText(f, "", 14, g.r, g.g, g.b)
    f.title:SetPoint("TOPLEFT", 12, -10)
    f.title:SetPoint("RIGHT", f.count, "LEFT", -8, 0)
    f.title:SetJustifyH("LEFT")
    -- A fixed width, so the text wraps and its height is known at once (0.9.1 measured it before the box had a
    -- width and cut the first step's text to one line with "...").
    local textW = Tour.BOX_W - 24
    f.text = UI:CreateText(f, "", 12)
    f.text:SetPoint("TOPLEFT", 12, -32)
    f.text:SetWidth(textW)
    f.text:SetJustifyH("LEFT")
    if f.text.SetWordWrap then f.text:SetWordWrap(true) end
    if f.text.SetMaxLines then f.text:SetMaxLines(0) end
    f.hint = UI:CreateText(f, "", 12, 0.45, 1, 0.45)
    f.hint:SetPoint("TOPLEFT", f.text, "BOTTOMLEFT", 0, -6)
    f.hint:SetWidth(textW)
    f.hint:SetJustifyH("LEFT")
    if f.hint.SetWordWrap then f.hint:SetWordWrap(true) end
    if f.hint.SetMaxLines then f.hint:SetMaxLines(0) end
    f.back = UI:CreateButton(f, T("Back"), 60, 22)
    f.back:SetPoint("BOTTOMLEFT", 10, 10)
    f.back:SetScript("OnClick", function() Tour.Go(at - 1) end)
    f.next = UI:CreateButton(f, T("Next"), 90, 22)
    f.next:SetPoint("BOTTOMRIGHT", -10, 10)
    if UI.SetButtonVariant then UI:SetButtonVariant(f.next, "primary") end
    f.next:SetScript("OnClick", function()
        if not Tour.NextReady() then return end
        Tour.Advance(true)
    end)
    f:Hide()
    return f
end

local function hideAll()
    if frame then frame:Hide() end
    if mark then mark:Hide() end
    if shade then shade:Hide() end
end

-- A frame the gold frame can go around: shown, and laid out.
local function usable(t)
    if type(t) ~= "table" or type(t.IsVisible) ~= "function" then return nil end
    local ok, vis = pcall(t.IsVisible, t)
    if not (ok and vis) then return nil end
    return t
end

-- Whether frame `t` lies inside window `w` (a widget scrolled out of sight does not). Unknown counts as inside.
local function within(t, w)
    if t == w then return true end
    local ok, res = pcall(function()
        local ts, ws = t:GetEffectiveScale(), w:GetEffectiveScale()
        local l, r, top, b = t:GetLeft(), t:GetRight(), t:GetTop(), t:GetBottom()
        local wl, wr, wt, wb = w:GetLeft(), w:GetRight(), w:GetTop(), w:GetBottom()
        if not (ts and ws and l and r and top and b and wl and wr and wt and wb) then return true end
        local e = 2 * ws
        return l * ts >= wl * ws - e and r * ts <= wr * ws + e and top * ts <= wt * ws + e and b * ts >= wb * ws - e
    end)
    return (not ok) or res
end

local function targetOf(s, w)
    if not s.target then return nil end
    local ok, t = pcall(s.target, w)
    t = ok and usable(t) or nil
    if t and not s.free and not within(t, w) then t = nil end
    return t
end

-- The gold frame around `target`, the dimming over the rest of window `w`.
local function point(target, w)
    if mark.target ~= target then
        mark.target = target
        mark:ClearAllPoints()
        mark:SetPoint("TOPLEFT", target, "TOPLEFT", -PAD, PAD)
        mark:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", PAD, -PAD)
    end
    mark:Show()
    if Tour.DIM <= 0 or target == w then shade:Hide() return end
    if shade.over ~= w then
        shade.over = w
        shade:ClearAllPoints()
        shade:SetAllPoints(w)
    end
    local wl, wr, wt, wb = shade:GetLeft(), shade:GetRight(), shade:GetTop(), shade:GetBottom()
    local l, r, t, b = mark:GetLeft(), mark:GetRight(), mark:GetTop(), mark:GetBottom()
    if not (wl and wr and wt and wb and l and r and t and b) then shade:Hide() return end
    local top, bottom = math.max(0, wt - t), math.max(0, b - wb)
    local left, right = math.max(0, l - wl), math.max(0, wr - r)
    local key = string.format("%d %d %d %d", top, bottom, left, right)
    if shade.key ~= key then
        shade.key = key
        local bands = shade.bands
        local function band(tex, size, p1, x1, y1, p2, x2, y2, wide)
            tex:ClearAllPoints()
            if size < 1 then tex:Hide() return end
            tex:SetPoint(p1, shade, p1, x1, y1)
            tex:SetPoint(p2, shade, p2, x2, y2)
            if wide then tex:SetWidth(size) else tex:SetHeight(size) end
            tex:Show()
        end
        band(bands.top, top, "TOPLEFT", 0, 0, "TOPRIGHT", 0, 0)
        band(bands.bottom, bottom, "BOTTOMLEFT", 0, 0, "BOTTOMRIGHT", 0, 0)
        band(bands.left, left, "TOPLEFT", 0, -top, "BOTTOMLEFT", 0, bottom, true)
        band(bands.right, right, "TOPRIGHT", 0, -top, "BOTTOMRIGHT", 0, bottom, true)
    end
    shade:Show()
end

local INSIDE = { "inside" }
local CORNERS = {   -- where in the framed area the box sits: its left edge and its top edge
    CENTER = function(l, r, t, b, bw, bh) return (l + r - bw) / 2, (t + b + bh) / 2 end,
    TOPRIGHT = function(_, r, t, _, bw) return r - bw - 16, t - 16 end,
    TOPLEFT = function(l, _, t) return l + 16, t - 16 end,
    BOTTOMLEFT = function(l, _, _, b, _, bh) return l + 16, b + bh + 16 end,
    BOTTOMRIGHT = function(_, r, _, b, bw, bh) return r - bw - 16, b + bh + 16 end,
}

-- The box beside the framed feature: the first side of the step's list with room on the screen.
local function place(s, found)
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local l, r, t, b = mark:GetLeft(), mark:GetRight(), mark:GetTop(), mark:GetBottom()
    local bw, bh = frame:GetWidth(), frame:GetHeight()
    if not (sw and sh and l and r and t and b and bw and bh) then
        if frame.spot ~= "centre" then
            frame.spot = "centre"
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
        end
        return
    end
    -- Beside a feature that reaches the window's edge, the box stands outside the window's frame.
    local ol, orr = l, r
    local w = window()
    local ok, wl, wr = pcall(function()
        local k = w:GetEffectiveScale() / UIParent:GetEffectiveScale()
        return w:GetLeft() * k, w:GetRight() * k
    end)
    if ok and wl and wr then
        if l - wl >= 0 and l - wl < 60 then ol = wl end
        if wr - r >= 0 and wr - r < 60 then orr = wr end
    end
    local x, top
    for _, side in ipairs(found and s.at or INSIDE) do
        local beside = s.align == "bottom" and (b + bh) or t   -- level with the feature's top, or its bottom
        if side == "right" and orr + GAP + bw <= sw then x, top = orr + GAP, beside break
        elseif side == "left" and ol - GAP - bw >= 0 then x, top = ol - GAP - bw, beside break
        elseif side == "below" and b - GAP - bh >= 0 then x, top = l, b - GAP break
        elseif side == "above" and t + GAP + bh <= sh then x, top = l, t + GAP + bh break
        elseif side == "inside" then break end
    end
    if not x then
        x, top = (CORNERS[found and s.corner or "CENTER"] or CORNERS.BOTTOMRIGHT)(l, r, t, b, bw, bh)
    end
    x = math.max(4, math.min(sw - bw - 4, x))
    top = math.max(bh + 4, math.min(sh - 4, top))
    local spot = string.format("%d %d", x, top)
    if frame.spot ~= spot then
        frame.spot = spot
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, top)
    end
end

-- Set the scene of a step: its tab (or away from the tab the player is to click), then its own enter.
local function setup(s)
    lastSetup = clock()
    local w = window()
    if s.tab then
        pcall(UI.OpenWindow, UI, s.tab, s.sub)
    elseif s.away and w and w.activeTab == s.away then
        pcall(UI.OpenWindow, UI, "home")
    end
    w = window()
    if s.enter and w then pcall(s.enter, w) end
end

local function say(v) if type(v) == "function" then v = v() end return T(v or "") end

-- Whether Next takes a press: a moment after the step appeared, so nobody clicks through blind.
function Tour.NextReady()
    local s = steps[at]
    if not s then return false end
    return clock() >= enteredAt + (s.done and 0 or Tour.NEXT_DELAY)
end

-- What the player sees and may press, from the step's state now. Called at every tick.
local function refresh()
    local s, w = steps[at], window()
    if not (s and w) then return end
    local now = clock()
    local target = targetOf(s, w)
    local found = target ~= nil
    if not found then
        -- the player wandered off (another tab, another sub-tab): back to the step, a few times at most
        local off = s.tab and (w.activeTab ~= s.tab or s.sub ~= nil)
        if off and setups < 5 and now - lastSetup >= 1 then
            setups = setups + 1
            setup(s)
            target = targetOf(s, w)
            found = target ~= nil
        end
    end
    Tour.Fit()
    point(target or w, w)
    place(s, found)
    local own = s.done ~= nil
    local offered = (not own) or s.later or (not found) or (now - enteredAt >= Tour.STUCK_AFTER)
    frame.next:SetShown(offered)
    local ready = Tour.NextReady()
    frame.next:SetEnabled(ready)
    frame.next:SetAlpha(ready and 1 or 0.4)
end

function Tour.Go(i)
    if not frame or #steps == 0 then return end
    i = math.max(1, math.min(#steps, i))
    local prev = steps[at]
    if prev and i ~= at and prev.leave then pcall(prev.leave, window()) end
    at = i
    local s = steps[at]
    enteredAt, setups = clock(), 0
    setup(s)
    frame.title:SetText(say(s.title))
    frame.text:SetText(say(s.text))
    frame.hint:SetText(say(s.hint))
    frame.hint:SetShown(s.hint ~= nil)
    frame.count:SetText(string.format("%d / %d", at, #steps))
    frame.back:SetShown(at > 1)
    frame.next.label:SetText(s.later and T("Later") or at >= #steps and T("Done") or T("Next"))
    Tour.Fit()
    frame:Show()
    Tour.paused = false
    refresh()
end

-- The height a string needs at the box's text width: measured, or (font not ready) counted from its width.
-- The height a text needs at the box's width. Its own height is never set: a height measured before the game
-- wrapped the text cut a two-line text to one line with "..." (0.9.2 check). The longest of: the measured
-- height, and the lines its unwrapped width needs (with room for wrapping at word ends).
local function tall(fs)
    local h = fs.GetStringHeight and fs:GetStringHeight() or 0
    local w = (fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth())
        or (fs.GetStringWidth and fs:GetStringWidth()) or 0
    local width = (Tour.BOX_W - 24) * 0.85
    local lines = math.max(1, math.ceil((w or 0) / width))
    return math.max(h or 0, lines * 15)
end

-- The box as tall as its texts. Again at every tick: once the game has wrapped a text, its height is known.
function Tour.Fit()
    if not frame then return end
    local s = steps[at]
    local h = 32 + tall(frame.text)
    if s and s.hint then h = h + 6 + tall(frame.hint) end
    h = math.max(96, h + 44)
    if math.abs((frame:GetHeight() or 0) - h) >= 1 then frame:SetHeight(h) end
end

-- On from this step: by the player doing what it asked, or by Next (which does it for them) or Later (not now).
function Tour.Advance(byButton)
    local s = steps[at]
    if byButton and s and s.later then Tour.Stop() return end
    if byButton and s and s.done and s.act then pcall(s.act, window()) end
    if at >= #steps then Tour.Stop(true) else Tour.Go(at + 1) end
end

-- One look at the state: the hub closed ends the lesson; hidden in combat, back on the same step afterwards.
function Tour.Tick()
    if not Tour.running or not frame then return end
    local w = window()
    if not (w and w.IsShown and w:IsShown()) then Tour.Stop() return end
    if InCombatLockdown and InCombatLockdown() then
        if not Tour.paused then
            Tour.paused = true
            hideAll()
        end
        return
    end
    if Tour.paused then
        Tour.paused = false
        frame:Show()
    end
    local s = steps[at]
    if s and s.done then
        local ok, res = pcall(s.done, w)
        if ok and res then Tour.Advance(false) return end
    end
    if s and s.lost then
        local ok, res = pcall(s.lost, w)
        if ok and res then Tour.Stop() return end
    end
    refresh()
end

local acc, beat = 0, 0
local function onUpdate(_, elapsed)
    elapsed = tonumber(elapsed) or 0
    beat = beat + elapsed
    if mark and mark.edges then   -- the frame breathes
        local a = 0.55 + 0.45 * math.abs(math.sin(beat * 3))
        for _, e in ipairs(mark.edges) do e:SetAlpha(a) end
    end
    acc = acc + elapsed
    if acc < Tour.TICK then return end
    acc = 0
    local ok = AmazingHub:SafeCall(Tour.Tick)
    if ok then
        failures = 0
    else
        failures = failures + 1
        if failures >= 3 then Tour.Stop() end   -- broken on this client: no lesson is better than a stuck one
    end
end

-- Plays a lesson from its first step, in the hub's window. False when it cannot start now.
function Tour.Start(lesson)
    local G = AmazingHub.Guest   -- not for a guest: the steps need tabs a guest lacks (Features/Roster/Guest.lua)
    if G and G.Is and G.Is() then return false end
    if type(lesson) ~= "table" or type(lesson.steps) ~= "table" then return false end
    if InCombatLockdown and InCombatLockdown() then return false end
    if Tour.running then Tour.Stop() end
    local w = UI.GetMainWindow and UI:GetMainWindow()
    if not w then return false end
    if not w:IsShown() then w:Show() end
    frame = frame or build()
    driver = driver or CreateFrame("Frame")
    Tour.driver = driver
    steps, at, failures = Tour.Steps(lesson), 0, 0
    if #steps == 0 then return false end
    Tour.lesson = lesson
    Tour.running, Tour.paused = true, false
    driver:SetScript("OnUpdate", onUpdate)
    Tour.Go(1)
    return true
end

-- The end: after the last step (finished), or by the X, Later, the closed hub or /amazing tour skip.
function Tour.Stop(finished)
    if not Tour.running then return end
    local s, lesson = steps[at], Tour.lesson
    Tour.running, Tour.paused, Tour.lesson = false, false, nil
    if s and s.leave then pcall(s.leave, window()) end
    if driver then driver:SetScript("OnUpdate", nil) end
    hideAll()
    if lesson and lesson.onEnd then AmazingHub:SafeCall(lesson.onEnd, finished and true or false) end
end

-- /amazing tour (the "Start here" list, every entry back on it), /amazing tour skip (ends a lesson and puts the list
-- away): the /amazing command (Core/Commands.lua) asks this first, before its own verbs. True when the command was ours.
function Tour.Command(msg)
    local arg = type(msg) == "string" and msg:lower():match("^%s*tour%s*(%a*)%s*$")
    if arg == "skip" then
        Tour.Stop()
        if AmazingHub.StartHere then AmazingHub.StartHere.PutAway() end
        return true
    elseif arg == "" then
        Tour.Restart()
        return true
    end
    return false
end

-- The list from the Settings button, the search and /amazing tour.
function Tour.Restart()
    if AmazingHub.StartHere then AmazingHub.StartHere.Open() end
end

return Tour
