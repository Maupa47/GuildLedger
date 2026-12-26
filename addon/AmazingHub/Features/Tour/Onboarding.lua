----------------------------------------------------------------------
-- Amazing Hub - First-run welcome
-- Two pages shown once (settings.onboarded): choose the look, then where to start. Everything else
-- is taught by the "Start here" list on the Now page, one thing at a time (StartHere.lua; admin,
-- 2026-12-26, it was six pages and a tour of fourteen steps).
----------------------------------------------------------------------
local UI = AmazingHub.UI
local C = AmazingHub.Colors
local L = AmazingHub.L
local Style = AmazingHub.Style
local WHITE = "Interface\\Buttons\\WHITE8x8"

local STEPS = {
    {
        -- First, where the client draws both styles (#375): the look, before anything else. A pick is
        -- saved at once; the reload it needs waits until the wizard is finished.
        title = L["Choose your style"],
        body  = string.format(L["How should Amazing Hub look? You can change it later in %s > %s."], L["Settings"], L["Interface"]),
        styleStep = true,
    },
    {
        title = L["Welcome to Amazing Hub"],
        body  = "The guild's window: raids, loot, crafts and more.\n\n"
            .. "|cffFFD700!|r  The first page has a short list: start there. Each yellow ! is one thing you can do.\n\n"
            .. "Open it any time with J or the minimap button."
            .. "\n\n|cff888888" .. L["Made with care by "] .. "|cffFFD700Maupa|r|r",
    },
}

local function BuildFrame()
    local f = UI:CreatePanel(UIParent, "AmazingHubOnboarding")
    f:SetSize(440, 300)   -- 300: the style step's cards and the buttons under them (#375)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetFrameLevel(50)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    UI:StylePopup(f, { shadowSize = 18 })

    local title = UI:CreateTitle(f, "", 18)
    title:SetPoint("TOP", 0, -18)
    f.title = title

    local stepLbl = UI:CreateText(f, "", 9, C.textDim.r, C.textDim.g, C.textDim.b)
    stepLbl:SetPoint("TOP", title, "BOTTOM", 0, -4)
    f.stepLbl = stepLbl

    local body = UI:CreateText(f, "", 12, C.text.r, C.text.g, C.text.b)
    body:SetPoint("TOPLEFT", 24, -78)
    body:SetPoint("TOPRIGHT", -24, -78)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetWordWrap(true)
    f.body = body

    -- The style step's cards (#375): each one its style's name, a sample of the look (a flat button, or
    -- the game's red button) and what it is; the chosen one marked as every selection is.
    local CARD_W, CARD_H, CARD_GAP = 188, 112, 16
    local cards = {}
    for i, id in ipairs(Style.ORDER) do
        local card = UI:CreateButton(f, "", CARD_W, CARD_H)
        card:SetPoint("TOPLEFT", 24 + (i - 1) * (CARD_W + CARD_GAP), -118)
        card.id = id
        card.title = UI:CreateText(card, Style:Name(id), 13, C.text.r, C.text.g, C.text.b)
        card.title:SetPoint("TOPLEFT", 10, -10)
        local sample = CreateFrame("Frame", nil, card, "BackdropTemplate")
        sample:SetSize(110, 22)
        sample:SetPoint("TOPLEFT", 10, -32)
        sample:EnableMouse(false)   -- a click on it is the card's
        if id == "forever" then
            Style:_PaintThree(sample, Style.FOREVER.button.rest, "ARTWORK")
        else
            sample:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = UI:Edge(sample) })
            sample:SetBackdropColor(C.well.r, C.well.g, C.well.b, 1)
            sample:SetBackdropBorderColor(C.lineHi.r, C.lineHi.g, C.lineHi.b, 1)
        end
        local word = UI:CreateText(sample, L["Apply"], 11, C.text.r, C.text.g, C.text.b)
        word:SetPoint("CENTER", 0, 0)
        card.sample = sample
        card.desc = UI:CreateText(card, Style:Description(id), 11, C.textSoft.r, C.textSoft.g, C.textSoft.b)
        card.desc:SetPoint("TOPLEFT", 10, -62)
        card.desc:SetPoint("TOPRIGHT", -10, -62)
        card.desc:SetJustifyH("LEFT")
        card.desc:SetWordWrap(true)
        card:SetScript("OnClick", function()
            if Style:Choose(id) then
                f.chosen = id
                f.render()
            end
        end)
        card:Hide()
        cards[#cards + 1] = card
    end
    f.styleCards = cards

    local backBtn = UI:CreateButton(f, L["Back"], 90, 24)
    backBtn:SetPoint("BOTTOMLEFT", 16, 16)
    f.backBtn = backBtn

    local nextBtn = UI:CreateButton(f, L["Next"], 90, 24)
    nextBtn:SetPoint("BOTTOMRIGHT", -16, 16)
    f.nextBtn = nextBtn

    f.step = 1
    f.steps = STEPS  -- replaced per-show by ShowOnboarding (one style only: no style step)

    local function render()
        local s = f.steps[f.step]
        f.title:SetText(s.title)
        f.stepLbl:SetText(string.format(L["Step %d of %d"], f.step, #f.steps))
        f.body:SetText(s.body)
        f.backBtn:SetShown(f.step > 1)
        -- A style picked that is not the one on screen: the last button says it reloads (#375).
        local reload = f.chosen ~= nil and f.chosen ~= f.startStyle
        f.nextBtn.label:SetText(f.step < #f.steps and L["Next"] or (reload and L["Finish and reload"] or "Open my list"))
        for _, card in ipairs(f.styleCards) do
            card:SetShown(s.styleStep and Style:Has(card.id) or false)
            UI:SetSelected(card, card.id == f.chosen)
        end
    end

    backBtn:SetScript("OnClick", function()
        if f.step > 1 then f.step = f.step - 1; render() end
    end)
    -- The game refuses a reload in combat (ADDON_ACTION_BLOCKED, seen in game): finished then, the wizard
    -- closes as ever and the style's reload is offered the moment combat ends, behind the click of the
    -- same dialog Settings uses (#375).
    local afterCombat = CreateFrame("Frame")
    afterCombat:SetScript("OnEvent", function(self)
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        -- The style saved by then, not the wizard's: a replay or Settings during the fight may have changed it.
        local want = type(AmazingHubDB) == "table" and AmazingHubDB.style or nil
        if want and want ~= Style:Current() then
            AmazingHub:ShowDialog("AMAZINGHUB_STYLE_RELOAD",
                string.format(L["Reload the interface now to use the %s style?"], Style:Name(want)))
        end
    end)
    f.afterCombat = afterCombat

    nextBtn:SetScript("OnClick", function()
        if f.step < #f.steps then
            f.step = f.step + 1
            render()
        else
            AmazingHub:SetSetting("onboarded", true)
            -- The style picked on the first step, if it is not the one on screen: its reload, now that the
            -- wizard is done and nothing of it is lost (#375). Before the wizard is hidden: on WoW: Forever
            -- a click that hid its window first could not reload (ADDON_ACTION_BLOCKED out of combat, seen in
            -- game), while Web's "Publish now", which only calls ReloadUI, reloads.
            if f.chosen ~= nil and f.chosen ~= f.startStyle then
                if not InCombatLockdown() then
                    ReloadUI()
                    return
                end
                AmazingHub:Print(L["Can't reload during combat."])
                afterCombat:RegisterEvent("PLAYER_REGEN_ENABLED")
            end
            f:Hide()
            AmazingHub.UI:OpenWindow("home")   -- the "Start here" list
        end
    end)

    f.render = render
    return f
end

function AmazingHub:ShowOnboarding()
    local G = AmazingHub.Guest   -- not for a guest: its steps need tabs a guest lacks (Features/Roster/Guest.lua)
    if G and G.Is and G.Is() then return end
    if not self.onboardingFrame then
        self.onboardingFrame = BuildFrame()
    end
    -- No style step where the client draws one style only (#375).
    local steps = {}
    local both = #Style:Available() > 1
    for _, s in ipairs(STEPS) do
        if not s.styleStep or both then steps[#steps + 1] = s end
    end
    self.onboardingFrame.steps = steps
    self.onboardingFrame.step = 1
    -- The style on screen, and the one already chosen: a style applied in Settings with its reload left for
    -- later is the chosen card, and finishing reloads to it (#375).
    local saved = type(AmazingHubDB) == "table" and AmazingHubDB.style or nil
    self.onboardingFrame.startStyle = Style:Current()
    self.onboardingFrame.chosen = (saved and Style:Has(saved)) and saved or Style:Current()
    self.onboardingFrame.render()
    self.onboardingFrame:Show()
end

-- Show the wizard once, on first run in a guild.
function AmazingHub:MaybeShowOnboarding()
    local G = AmazingHub.Guest
    if G and G.Is and G.Is() then return end
    if not IsInGuild() then return end
    if self:GetSetting("onboarded") then return end
    self:ShowOnboarding()
end
