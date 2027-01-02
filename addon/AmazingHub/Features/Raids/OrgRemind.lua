----------------------------------------------------------------------
-- Amazing Hub - "can you still raid on these days?" (Amazing Forever Guild Pack; our own file, not upstream; admin,
-- 2026-12-26). Every two days (`remindDays`, an officers' setting) after a signed-up player last saved or confirmed,
--   a small window shows the next raid week that is not published yet, as their sign-up has it. A day can be changed
--   right there. In game only, for guild characters at the seat level; never in a fight, in an instance, during the
--   tour or over the raid news card. Under it a line about the own wishlist and a button to it (admin, 2027-01-01); Settings > Chat switches it off with that card. Nothing goes into chat.
-- RaidNews.lua's timer asks. Loads after it.
----------------------------------------------------------------------
local UI, C = AmazingHub.UI, AmazingHub.Colors or {}
local Org, F, News = AmazingHub.Org, AmazingHub.OrgForm, AmazingHub.RaidNews
local Remind = {}
AmazingHub.OrgRemind = Remind

Remind.LATER = 12 * 3600   -- "Later" is quiet for this long
local W, PAD, DAY_W, GAP = 588, 14, 75, 6
local HEIGHT, WISH_H = 196, 38     -- of the window, and what the wishlist adds

local function away()
    if News.Busy() then return true end
    if type(IsInInstance) == "function" and IsInInstance() then return true end
    if News.card and News.card:IsShown() then return true end
    local S = AmazingHub.OrgSteps and AmazingHub.OrgSteps.S
    return S and S.panel:IsVisible() and true or false   -- they are looking at it
end

-- The own sign-up when it is time to ask, else nil.
function Remind.Due(now)
    if not News.On() or F.IsGuest() then return nil end
    local cfg = Org.Cfg()
    local rec, m = Org.Mine(), News.Memory()
    if cfg.remindDays < 1 or type(rec) ~= "table" or rec.off or not m or Org.MyLevel() < cfg.seatLevel then return nil end
    if now - (rec.ok or rec.at) < cfg.remindDays * 86400 then return nil end
    if m.later and now - m.later < Remind.LATER then return nil end
    return rec
end

-- The next raid week that is not published yet: a change there takes nobody's seat.
function Remind.Week(now)
    local week, Plan = Org.WeekNum(now) + 1, AmazingHub.OrgPlan
    if Plan and Plan.Published(week) then week = week + 1 end
    return week
end

local card
local function build()
    local f = News.Popup("AmazingHubRaidRemind", W, HEIGHT)
    f:SetPoint("TOP", 0, -140)
    local gold = C.gold or { r = 1, g = 0.82, b = 0 }
    local soft = C.label or { r = 0.7, g = 0.7, b = 0.7 }
    local t = UI:CreateText(f, "Can you still raid on these days?", 14, gold.r, gold.g, gold.b)
    t:SetPoint("TOPLEFT", PAD, -PAD)
    local sub = UI:CreateText(f, "Click a day to change it. These raids are not set yet, so a change is fine.", 12, soft.r, soft.g, soft.b)
    sub:SetPoint("TOPLEFT", PAD, -36)
    f.menu = F.Menu(f)
    f.days = {}
    for i = 1, 7 do
        local b = F.DayButton(f)
        b:Place(DAY_W)
        b:SetPoint("TOPLEFT", PAD + (i - 1) * (DAY_W + GAP), -62)
        b:SetScript("OnClick", function(self)
            f.menu.Open(self, F.DayText(self.days), Org.StateOn(f.form, i, self.dateKey), true, function(state)
                f.note = not F.SetDate(f.form, self.dateKey, i, state) and "At most " .. Org.MAX_DATES .. " dates can differ." or nil
                f.dirty = true
                Remind.Refresh()
            end, false, i > 4)
        end)
        f.days[i] = b
    end
    f.line = UI:CreateText(f, "", 11, soft.r, soft.g, soft.b)
    f.line:SetPoint("TOPLEFT", PAD, -110)
    f.line:SetWidth(W - 2 * PAD)
    f.line:SetJustifyH("LEFT")
    f.yes = UI:CreateButton(f, "Yes, still right", 150, 26)
    f.yes:SetPoint("BOTTOMLEFT", PAD, PAD)
    if UI.SetButtonVariant then UI:SetButtonVariant(f.yes, "primary") end
    f.yes:SetScript("OnClick", function()
        local rec, why = Org.Save(f.form)
        if rec then f:Hide() else f.note = why; Remind.Refresh() end
        if Org.OnChanged then AmazingHub:SafeCall(Org.OnChanged) end
    end)
    local function later()
        Remind.Keep()
        local m = News.Memory()
        if m then m.later = GetServerTime() end
        f:Hide()
    end
    f.open = UI:CreateButton(f, "Open my sign-up", 150, 26)
    f.open:SetPoint("LEFT", f.yes, "RIGHT", 8, 0)
    f.open:SetScript("OnClick", function() later(); News.Open("mine") end)
    f.wishes = UI:CreateButton(f, "Adjust my wishlist", 150, 26)
    f.wishes:SetPoint("BOTTOMRIGHT", -PAD, PAD + 26 + 12)
    f.wishes:SetScript("OnClick", function() later(); UI:OpenWindow("raids", "wishes") end)
    f.wish = UI:CreateText(f, "", 12)
    f.wish:SetPoint("LEFT", f, "BOTTOMLEFT", PAD, PAD + 26 + 12 + 13)
    f.wish:SetPoint("RIGHT", f.wishes, "LEFT", -10, 0)
    f.wish:SetJustifyH("LEFT")
    f.later = UI:CreateButton(f, "Later", 90, 26)
    f.later:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    f.later:SetScript("OnClick", later)
    return f
end

-- A day changed and not saved yet counts, however the window closes (admin, 2026-12-28); not over a sign-up that was
-- saved elsewhere meanwhile.
function Remind.Keep()
    local rec = Org.Mine()
    if card and card.dirty and rec and not rec.off and card.form.at == rec.at then Org.Save(card.form) end
    if card then card.dirty = nil end
end

-- The line about the own wishlist, or nil while no raid's items are known.
function Remind.WishText()
    local Wishes, R = AmazingHub.Wishes, AmazingHub.Reserves
    if not (Wishes and Wishes.Raids and R and R.Of) or #Wishes.Raids() == 0 then return nil end
    local n, held = #Wishes.Mine(), 0
    if n == 0 then return "Your wishlist is empty. Which items do you want from the raids?" end
    for _ in pairs(R.Of(Wishes.MyKey())) do held = held + 1 end
    return string.format("Your wishlist: %d %s%s. Anything to change?", n, n == 1 and "item" or "items",
        R.Enabled() and ", " .. held .. " reserved" or "")
end

function Remind.Refresh()
    local first = select(2, Org.WeekKeys(card.week))
    for i, b in ipairs(card.days) do
        local days = first + i - 1
        b.days, b.dateKey = days, Org.KeyOfDays(days)
        b:Show4(F.DayText(days), Org.StateOn(card.form, i, b.dateKey), card.form.d and card.form.d[b.dateKey] ~= nil, false)
    end
    card.line:SetText(card.note or (Org.MyKey():match("^([^-]+)") or "") .. ": " .. F.Words(card.form, "raids") .. ".")
    local wish = Remind.WishText()
    card.wish:SetText(wish or "")
    card.wishes:SetShown(wish ~= nil)
    card:SetHeight(HEIGHT + (wish and WISH_H or 0))
    card.yes.label:SetText(card.dirty and "Save" or "Yes, still right")
end

-- Shows or hides the window. Returns whether it is shown.
function Remind.Check()
    local now = GetServerTime()
    local rec = Remind.Due(now)
    if card and card:IsShown() then
        -- answered elsewhere meanwhile, or a fight began
        if rec and card.form.at == rec.at and not away() then return true end
        Remind.Keep()
        card:Hide()
    end
    if not rec or away() then return false end
    card = card or build()
    Remind.card = card
    card.form, card.dirty, card.note, card.week = F.Of(rec), nil, nil, Remind.Week(now)
    card.menu.Close()
    Remind.Refresh()
    card:Show()
    return true
end

return Remind
