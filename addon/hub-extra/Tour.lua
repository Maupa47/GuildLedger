----------------------------------------------------------------------
-- Amazing Hub - the tour (Amazing Forever Guild Pack 0.9.0; our own file, not upstream)
-- A step-by-step look at the important tabs and features, asked by the admin on 2026-12-04: the Now page and its
-- widgets, the search, the member list, crafts and orders, the raid sign-up and the week's raids, the loot rules,
-- the calendar, the Discord link, the settings. Each step opens its tab and says in two or three sentences what
-- it is for. Shown once per account (AmazingHubDB.packTour): after the hub's own first-run wizard, or the first
-- time the window opens after the update. Again any time with /amazing tour. Back, Next, Close; nothing is
-- changed by the tour itself.
-- Copied in by tools/rebrand-hub.py from addon/hub-extra/; edit it there.
----------------------------------------------------------------------
local UI = AmazingHub.UI
local C = AmazingHub.Colors or {}
local Tour = {}
AmazingHub.PackTour = Tour

Tour.VERSION = 1   -- raise to show a changed tour once more to everybody

-- { title, text, tab, sub }. A step whose tab this player does not have is left out.
Tour.STEPS = {
    { "Welcome to Amazing Hub", "Your guild's window: members, raids, crafts, loot and more, shared between everyone "
        .. "who runs the addon. This short tour shows the important places. Close it any time; /amazing tour shows it again.",
        "home" },
    { "The Now page", "What matters to you right now, as widgets: your next raid, what needs you, craft orders, guild "
        .. "chat and more. Choose which widgets show, their order and their height: the widget \"Adjust widgets\", or "
        .. "Settings > Interface > Now page widgets.", "home" },
    { "Search everything", "The search box in the title bar finds members, recipes, items, the guild bank, settings and "
        .. "places like \"raid sign-up\". Type two letters or more; words may come in any order.", "home" },
    { "The member list", "Everyone in the guild with level, class, rank, item level, last seen and professions. Click a "
        .. "name for the member's card. The columns are yours to choose: the Columns button.", "roster" },
    { "Crafts and orders", "Look up who in the guild can craft something. Order it from a crafter: they get a whisper "
        .. "with the order. For an enchant, Ask them whispers the enchanter. Each order says who brings the materials.",
        "recipes" },
    { "Raid sign-up", "Raids > Organisation > My sign-up: your roles in order, which raids you want, how many nights "
        .. "and which nights suit you. Each of your characters has its own sign-up. Officers plan the week from these.",
        "raids", "organisation" },
    { "This week's raids", "Raids > Organisation > This week: your raids with night, time (server time), lead and your "
        .. "role. Say I'll be there or Can't make it, so the raid lead can find a backup in time.", "raids", "organisation" },
    { "Loot rules", "The guild plays points with a fixed price: main spec before off spec, then the most points, then "
        .. "the roll. Loot > Rules says how it works; Loot > Points shows the standings.", "loot", "rule" },
    { "Guild calendar", "Raids and events with their dates; published raids show here too, with who is in them.",
        "guild", "calendar" },
    { "Discord link", "The Ledger tab links your character to the guild's Discord: get a code there with /link and "
        .. "enter it here.", "ledger" },
    { "Settings", "Everything the hub does can be adjusted here: chat tags and role icons, messages, the map, the look. "
        .. "The search finds settings too. That's the tour: have fun!", "settings" },
}

local function T(k) local L = AmazingHub.L; return L and L[k] or k end

-- The steps this player can see (their tab exists, is on and allowed).
function Tour.Steps()
    local out = {}
    local S = AmazingHub.PackSearch
    for _, s in ipairs(Tour.STEPS) do
        local def = UI.features and UI.features[s[3]]
        local shown = def ~= nil
        if def and S and S.TabShown then
            local ok, res = pcall(S.TabShown, def)
            shown = ok and res
        end
        if s[3] == "home" or s[3] == "settings" or shown then out[#out + 1] = s end
    end
    return out
end

function Tour.Seen()
    return type(AmazingHubDB) == "table" and (tonumber(AmazingHubDB.packTour) or 0) >= Tour.VERSION
end
function Tour.MarkSeen()
    if type(AmazingHubDB) == "table" then AmazingHubDB.packTour = Tour.VERSION end
end

local frame, steps, at = nil, {}, 1

local function build()
    local f = UI:CreatePanel(UIParent, "AmazingHubTour")
    f:SetSize(340, 190)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(s) s:StartMoving() end)
    f:SetScript("OnDragStop", function(s) s:StopMovingOrSizing() end)
    if UI.StylePopup then UI:StylePopup(f) end
    local gold = C.gold or { r = 1, g = 0.82, b = 0 }
    f.count = UI:CreateText(f, "", 10, 0.6, 0.6, 0.6)
    f.count:SetPoint("TOPRIGHT", -30, -12)
    f.title = UI:CreateText(f, "", 14, gold.r, gold.g, gold.b)
    f.title:SetPoint("TOPLEFT", 14, -12)
    f.title:SetPoint("RIGHT", f.count, "LEFT", -8, 0)
    f.title:SetJustifyH("LEFT")
    f.text = UI:CreateText(f, "", 12)
    f.text:SetPoint("TOPLEFT", 14, -38)
    f.text:SetPoint("RIGHT", -14, 0)
    f.text:SetJustifyH("LEFT")
    if f.text.SetWordWrap then f.text:SetWordWrap(true) end
    f.close = UI.CreateCloseButton and UI:CreateCloseButton(f) or UI:CreateButton(f, "x", 22, 22)
    f.close:SetPoint("TOPRIGHT", -6, -6)
    f.close:SetScript("OnClick", function() Tour.Stop() end)
    f.back = UI:CreateButton(f, T("Back"), 80, 24)
    f.back:SetPoint("BOTTOMLEFT", 12, 12)
    f.back:SetScript("OnClick", function() Tour.Go(at - 1) end)
    f.next = UI:CreateButton(f, T("Next"), 100, 24)
    f.next:SetPoint("BOTTOMRIGHT", -12, 12)
    if UI.SetButtonVariant then UI:SetButtonVariant(f.next, "primary") end
    f.next:SetScript("OnClick", function()
        if at >= #steps then Tour.Stop() else Tour.Go(at + 1) end
    end)
    f:Hide()
    return f
end

local function place()
    local win = AmazingHub.RosterFrame
    frame:ClearAllPoints()
    if win and win.IsShown and win:IsShown() then
        frame:SetPoint("TOPLEFT", win, "TOPRIGHT", 8, 0)
        -- off the right edge of the screen: inside the window's top right corner instead
        local right = win.GetRight and win:GetRight()
        local screen = UIParent and UIParent.GetWidth and UIParent:GetWidth()
        if right and screen and right + 8 + frame:GetWidth() > screen then
            frame:ClearAllPoints()
            frame:SetPoint("TOPRIGHT", win, "TOPRIGHT", -12, -60)
        end
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    end
end

function Tour.Go(i)
    if not frame or #steps == 0 then return end
    at = math.max(1, math.min(#steps, i))
    local s = steps[at]
    Tour.opening = true
    pcall(UI.OpenWindow, UI, s[3], s[4])
    Tour.opening = false
    frame.title:SetText(s[1])
    frame.text:SetText(s[2])
    frame.count:SetText(string.format("%d / %d", at, #steps))
    frame.back:SetEnabled(at > 1)
    frame.next.label:SetText(at >= #steps and T("Done") or T("Next"))
    local h = (frame.text.GetStringHeight and frame.text:GetStringHeight() or 60) + 90
    frame:SetHeight(math.max(150, h))
    place()
    frame:Show()
end

function Tour.Start()
    if InCombatLockdown and InCombatLockdown() then return false end
    frame = frame or build()
    steps = Tour.Steps()
    Tour.running = true
    Tour.Go(1)
    return true
end

function Tour.Stop()
    Tour.running = false
    Tour.MarkSeen()
    if frame then frame:Hide() end
end

-- Once per account: after the hub's first-run wizard closes, or the first time the window opens.
function Tour.MaybeStart()
    if Tour.running or Tour.opening or Tour.Seen() then return end
    if not (IsInGuild and IsInGuild()) then return end
    local wizard = AmazingHub.onboardingFrame
    if wizard and wizard.IsShown and wizard:IsShown() then return end   -- after the wizard, not over it
    if AmazingHub.GetSetting and not AmazingHub:GetSetting("onboarded") then return end
    if AmazingHub.Compat and AmazingHub.Compat.After then
        AmazingHub.Compat.After(0.3, function() if not Tour.running and not Tour.Seen() then Tour.Start() end end)
    else
        Tour.Start()
    end
end

-- The window: hooked the first time it is made (every way in goes through UI:GetMainWindow).
if UI and UI.GetMainWindow then
    local get = UI.GetMainWindow
    local hooked = false
    function UI:GetMainWindow(...)
        local win = get(self, ...)
        if win and not hooked and win.HookScript then
            hooked = true
            win:HookScript("OnShow", function() AmazingHub:SafeCall(Tour.MaybeStart) end)
        end
        return win
    end
end
-- The wizard: when it closes on its last step, the tour follows.
if AmazingHub.ShowOnboarding then
    local show = AmazingHub.ShowOnboarding
    function AmazingHub:ShowOnboarding(...)
        local r = show(self, ...)
        local f = self.onboardingFrame
        if f and not f.__packTour and f.HookScript then
            f.__packTour = true
            f:HookScript("OnHide", function() AmazingHub:SafeCall(Tour.MaybeStart) end)
        end
        return r
    end
end

-- /amazing tour
if type(SlashCmdList) == "table" and type(SlashCmdList.AMAZINGHUB) == "function" then
    local command = SlashCmdList.AMAZINGHUB
    SlashCmdList.AMAZINGHUB = function(msg, ...)
        if type(msg) == "string" and msg:lower():match("^%s*tour%s*$") then
            if AmazingHub.UI and AmazingHub.UI.GetMainWindow then pcall(AmazingHub.UI.GetMainWindow, AmazingHub.UI) end
            Tour.Start()
            return
        end
        return command(msg, ...)
    end
end

return Tour
