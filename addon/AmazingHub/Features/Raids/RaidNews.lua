----------------------------------------------------------------------
-- Amazing Hub - a card on the screen when something about the raids needs you (Amazing Forever Guild Pack 0.9.4; our
-- own file, not upstream; admin, 2026-12-09). Also the guild's Discord invitation.
--   Raiders and guests: a new seat, a changed or lost seat, another start time of their raid, a seat not answered yet
--   (once per login). Who signed up and got no seat: once, when the week's raids are published (admin, 2026-12-15).
--   Officers: a seated player who cannot come, a guest waiting to be accepted.
--   Every level 60 guild character without a sign-up, once a raid week from Thursday on: sign up, or "I don't raid",
--   which stops the question (admin, 2026-12-15 and 2026-12-26; in game only). Who is signed up: OrgRemind.lua.
-- What was shown is remembered per character when the card is clicked, so nothing is missed by logging out. Never in
-- combat or during the tour; Settings > Chat switches it off. Nothing goes into chat.
-- Loads after Guest.lua.
----------------------------------------------------------------------
local UI, C = AmazingHub.UI, AmazingHub.Colors or {}
local Compat = AmazingHub.Compat
local Org, Plan = AmazingHub.Org, AmazingHub.OrgPlan
local News = {}
AmazingHub.RaidNews = News

News.LINES = 6
News.INVITE = "discord.gg/amazing-guild"

local function short(s) return type(s) == "string" and (s:match("^([^-]+)") or s) or "?" end
local function officer() return AmazingHub:IsOfficer() and true or false end
function News.On() return not AmazingHub.GetSetting or AmazingHub:GetSetting("packRaidNews") ~= false end

----------------------------------------------------------------------
-- What is new
----------------------------------------------------------------------
local reminded = {}     -- [seat] = already asked for this session

-- This character's memory: { seats = { [raid id] = { x, d, t, st = start hour } }, seen = { [officer line] = true },
-- told = { [week] = true: whether there is a seat was said } }. A seat remembered before 0.13.0 has no `st`.
local function memory()
    local db, key = Org.DB(), Org.MyKey()
    if not (db and key) then return nil end
    if type(db.news) ~= "table" then db.news = {} end
    local m = db.news[key]
    if type(m) ~= "table" then m = {}; db.news[key] = m end
    if type(m.seats) ~= "table" then m.seats = {} end
    if type(m.seen) ~= "table" then m.seen = {} end
    if type(m.told) ~= "table" then m.told = {} end
    return m
end
News.Memory = memory   -- OrgRemind.lua

local function dayText(days)
    local _, m, d = Org.CivilFromDays(days)
    return string.format("%s %02d.%02d", Org.WeekdayName(days), d, m)
end
local function title(raid)
    return Plan.RaidTitle and Plan.RaidTitle(raid) or Plan.raidName(raid.size)
end

-- The weekly question (admin, 2026-12-15): from Thursday on (the raid week's second day), once per raid week and
-- character, every guild character at the seat level that is not signed up. Returns the line and the week, or nil.
News.WEEKLY_FROM = 2   -- the raid week's day: 1 = Wednesday (the reset), 2 = Thursday
function News.Weekly(m)
    local level = Org.MyLevel and Org.MyLevel() or 0
    local cfg = Org.Cfg and Org.Cfg()
    if level < ((cfg and cfg.seatLevel) or 60) then return nil end
    local G = AmazingHub.Guest
    if G and G.Is and G.Is() then return nil end   -- guests: not of the guild
    local week = Plan.WeeksNow()[1]
    local first = select(2, Org.WeekKeys(week))
    if type(first) ~= "number" or Org.Today() < first + News.WEEKLY_FROM - 1 or m.weekly == week or m.noraid then return nil end
    local mine = Org.Mine and Org.Mine()
    if type(mine) == "table" and not mine.off then return nil end
    if AmazingHub.OrgAlts and AmazingHub.OrgAlts.Signed() then return nil end   -- with another character
    return "You are not signed up for raids. Press Open to sign up.", week
end

-- The week is published and this character, signed up by then, has no seat in it: the line, or nil (admin, 2026-12-15).
-- Only while a raid of the week is still to come.
function News.NoSeat(week, first, mineOf)
    local G = AmazingHub.Guest
    if G and G.Is and G.Is() then return nil end
    local plan, doc = Plan.Published(week)
    local rec = Org.Mine and Org.Mine()
    local signed = type(rec) == "table" and Org.SignedAt and Org.SignedAt(rec)
    if not plan or not doc or not signed or type(doc.at) ~= "number" or signed > doc.at then return nil end
    local ahead = false
    for _, raid in ipairs(plan.raids or {}) do if first + raid.night - 1 >= Org.Today() then ahead = true end end
    if not ahead then return nil end
    local whys, known = {}, {}
    for _, r in ipairs(mineOf.reasons or {}) do
        if not known[r.why] then known[r.why] = true; whys[#whys + 1] = r.why end
    end
    local backups = #(mineOf.backup or {})
    return string.format("The raids of the week from %s are set. You have no seat this time%s.%s", dayText(first),
        #whys > 0 and " (" .. table.concat(whys, "; ") .. ")" or "",
        backups > 0 and string.format(" You are a backup for %d of them.", backups) or "")
end

-- The lines to show, and the state to remember once they were seen. view = the screen the Open button opens.
function News.Diff()
    local m = memory()
    if not m then return {}, nil end
    local today, lines, view = Org.Today(), {}, "week"
    local seats, seen, asked, told = {}, {}, {}, {}
    local cfg = Org.Cfg and Org.Cfg() or {}
    -- a friendly word when a sign-up looks unusual (admin, 2026-12-28; OrgUnusual.lua)
    local notes, soon = AmazingHub.OrgUnusual and AmazingHub.OrgUnusual.Mine(m) or {}, {}
    for _, n in ipairs(notes) do soon[n.id] = true end
    for _, w in ipairs(Plan.WeeksNow()) do
        local first = select(2, Org.WeekKeys(w))
        local mineOf = Plan.Mine(w)
        local others = mineOf.others or {}
        told[w] = m.told[w] or #mineOf.seats + #others > 0 or nil
        if not told[w] then
            local line = News.NoSeat(w, first, mineOf)
            if line then lines[#lines + 1] = line; told[w] = true end
        end
        local all = {}   -- this character's seats, then those of the player's others
        for _, s in ipairs(mineOf.seats) do all[#all + 1] = s end
        for _, s in ipairs(others) do all[#all + 1] = s end
        for _, s in ipairs(all) do
            local days = first + s.raid.night - 1
            if days >= today then
                local id = s.raid.id
                local st = Plan.StartHour and Plan.StartHour(cfg, s.raid) or nil
                local function clock(hour) return string.format("%02d:%02d", hour, cfg.slotMinute or 0) end
                local text = string.format("%s, %s%s, as %s", title(s.raid), dayText(days), st and " at " .. clock(st) or "",
                    Org.ROLE_NAMES[s.role] or s.role) .. (s.other and " with " .. s.other or "")
                local ask = s.other and " Log in with " .. s.other .. " to answer." or s.answer and "" or " Please answer."
                seats[id] = { x = s.raid.night .. s.role, d = days, t = text, st = st }
                local old = m.seats[id]
                if not old then
                    lines[#lines + 1] = "You have a seat: " .. text .. "." .. ask
                elseif old.x ~= seats[id].x then
                    lines[#lines + 1] = "Your seat changed: " .. text .. "." .. ask
                elseif st and old.st and old.st ~= st then
                    lines[#lines + 1] = "New start time: " .. text .. " (it was " .. clock(old.st) .. " server time)." .. ask
                elseif not s.answer and not s.other and not reminded[id] and not soon["soon|" .. id] then
                    lines[#lines + 1] = "Please answer: " .. text .. "."
                end
                asked[id] = true
            end
        end
    end
    local lost = {}
    for id, old in pairs(m.seats) do
        if not seats[id] and type(old) == "table" and type(old.d) == "number" and old.d >= today then
            lost[#lost + 1] = "You no longer have this seat: " .. tostring(old.t) .. "."
        end
    end
    table.sort(lost)
    for _, t in ipairs(lost) do lines[#lines + 1] = t end
    local gone = false
    for _, n in ipairs(notes) do
        if #lines == 0 then view = n.view end
        lines[#lines + 1] = n.text
        gone = gone or n.id == "gone"
    end
    local weekly, week = News.Weekly(m)
    if weekly and gone then weekly = nil end   -- said more kindly above
    if weekly then
        if #lines == 0 then view = "mine" end
        lines[#lines + 1] = weekly
    end
    if officer() then
        local mine, more = #lines, {}
        local function tell(id, text)
            seen[id] = true
            if not m.seen[id] then more[#more + 1] = text end
        end
        for _, w in ipairs(Plan.WeeksNow()) do
            local plan = Plan.Published(w)
            local first = select(2, Org.WeekKeys(w))
            for _, raid in ipairs(plan and plan.raids or {}) do
                local days = first + raid.night - 1
                local answers = days >= today and Plan.Answers(w)[raid.id] or {}
                for _, s in ipairs(raid.seats) do
                    local a = answers[s.k]
                    if a and a.a == "no" and s.k ~= Org.MyKey() then
                        tell("no|" .. raid.id .. "|" .. s.k, string.format("%s can't make it: %s, %s.", short(s.k), title(raid), dayText(days)))
                    end
                end
            end
        end
        local db, ok = Org.DB(), Org.Guests()
        for key, e in pairs(db.signups) do
            if type(e) == "table" and e.rec and e.rec.gc and not e.rec.off and not ok[key]
                and not (AmazingHub.Guest and not AmazingHub.Guest.Stranger(key)) then
                tell("guest|" .. key, short(key) .. " asks to raid as a guest: accept them in Planning.")
            end
        end
        table.sort(more)
        for _, t in ipairs(more) do lines[#lines + 1] = t end
        if mine == 0 and #more > 0 then view = "planning" end
    end
    if not officer() then seen = m.seen end   -- the rank may not be known yet
    return lines, { seats = seats, seen = seen, asked = asked, told = told, weekly = week, notes = notes }, view
end

-- The player has seen it.
function News.Commit(state)
    local m = memory()
    if not (m and state) then return end
    m.seats, m.seen, m.told = state.seats, state.seen, state.told
    if state.weekly then m.weekly = state.weekly end
    if state.notes and #state.notes > 0 then AmazingHub.OrgUnusual.Seen(m, state.notes) end
    for id in pairs(state.asked) do reminded[id] = true end
end
function News._Reset() reminded = {} end

----------------------------------------------------------------------
-- The card
----------------------------------------------------------------------
local WHITE = "Interface\\Buttons\\WHITE8x8"
local W, PAD = 380, 12

local function popup(name, width, height)
    local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    f:SetSize(width, height)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = UI:Edge(f) })
    f:SetBackdropColor(C.popup.r, C.popup.g, C.popup.b, 1)
    UI:StylePopup(f)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    return f
end

News.Popup = popup   -- OrgRemind.lua

-- Opens Raids at one of its views.
function News.Open(view)
    UI:OpenWindow("raids", "organisation")
    local function select() local p = AmazingHub.OrgPanelFrame; if p and p.SelectView then p.SelectView(view) end end
    if Compat.After then Compat.After(0.1, function() AmazingHub:SafeCall(select) end) else select() end
end

local card
local function build()
    local f = popup("AmazingHubRaidNews", W, 120)
    f:SetPoint("TOP", 0, -140)
    local gold = C.gold or { r = 1, g = 0.82, b = 0 }
    f.head = UI:CreateText(f, "Raids: this needs your attention", 14, gold.r, gold.g, gold.b)
    f.head:SetPoint("TOPLEFT", PAD, -PAD)
    f.body = UI:CreateText(f, "", 12, 1, 1, 1)
    f.body:SetPoint("TOPLEFT", PAD, -(PAD + 24))
    f.body:SetWidth(W - 2 * PAD)
    f.body:SetJustifyH("LEFT")
    f.body:SetWordWrap(true)
    f.open = UI:CreateButton(f, "Open", 110, 24)
    f.open:SetPoint("BOTTOMLEFT", PAD, PAD)
    f.open:SetScript("OnClick", function()
        f:Hide()
        News.Commit(f.state)
        News.Open(f.view)
    end)
    -- the weekly question's other answer: this character is not asked again
    f.never = UI:CreateButton(f, "I don't raid", 110, 24)
    f.never:SetPoint("BOTTOM", 0, PAD)
    f.never:SetScript("OnClick", function()
        f:Hide()
        News.Commit(f.state)
        local m = memory()
        if m then m.noraid = true end
    end)
    f.ok = UI:CreateButton(f, "OK", 110, 24)
    f.ok:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    f.ok:SetScript("OnClick", function() f:Hide(); News.Commit(f.state) end)
    return f
end

-- Not now: a fight, or the tour.
function News.Busy()
    if type(InCombatLockdown) == "function" and InCombatLockdown() then return true end
    if Compat.IsEncounterInProgress and Compat.IsEncounterInProgress() then return true end
    return AmazingHub.PackTour and AmazingHub.PackTour.running and true or false
end

-- Shows, updates or hides the card. Returns the number of lines.
function News.Check()
    if not News.On() then if card then card:Hide() end return 0 end
    if News.Busy() then return 0 end
    local lines, state, view = News.Diff()
    if #lines == 0 then
        if card then card:Hide() end
        if state then News.Commit(state) end   -- what is gone (a raid that is over) is forgotten
        return 0
    end
    card = card or build()
    News.card = card
    local shown = {}
    for i = 1, math.min(#lines, News.LINES) do shown[i] = lines[i] end
    if #lines > News.LINES then shown[#shown + 1] = string.format("and %d more.", #lines - News.LINES) end
    card.state, card.view = state, view
    card.head:SetText(state.notes and #state.notes == #lines and "A word about your raids" or "Raids: this needs your attention")
    card.never:SetShown(state and state.weekly and true or false)
    card.body:SetText(table.concat(shown, "\n"))
    card:SetHeight(PAD * 2 + 24 + math.ceil(card.body:GetStringHeight() or 14) + 12 + 24)
    card:Show()
    return #lines
end

----------------------------------------------------------------------
-- Discord: the invitation, to copy (addons cannot open a browser)
----------------------------------------------------------------------
local invite
function AmazingHub:ShowDiscordInvite()
    if not invite then
        local f = popup("AmazingHubDiscordInvite", 340, 92)
        f:SetPoint("CENTER")
        table.insert(UISpecialFrames, "AmazingHubDiscordInvite")
        local close = UI:CreateCloseButton(f)
        close:SetPoint("TOPRIGHT", -6, -6)
        close:SetScript("OnClick", function() f:Hide() end)
        local gold = C.gold or { r = 1, g = 0.82, b = 0 }
        local t = UI:CreateText(f, "Join our Discord", 14, gold.r, gold.g, gold.b)
        t:SetPoint("TOPLEFT", PAD, -PAD)
        local box = UI:CreateInput(f, 316, 22, { max = 64 })
        box:SetPoint("TOPLEFT", PAD, -36)
        box:HookScript("OnTextChanged", function(b) if b:GetText() ~= News.INVITE then b:SetText(News.INVITE); b:HighlightText() end end)
        box:HookScript("OnEscapePressed", function() f:Hide() end)
        f.box = box
        local h = UI:CreateText(f, "Press Ctrl+C, then paste it into your browser.", 11, 0.7, 0.7, 0.7)
        h:SetPoint("TOPLEFT", PAD, -66)
        invite = f
    end
    invite:Show()
    invite.box:SetText(News.INVITE)
    invite.box:SetFocus()
    invite.box:HighlightText()
    return invite
end

----------------------------------------------------------------------
-- When
----------------------------------------------------------------------
if type(CreateFrame) == "function" then
    local f, started = CreateFrame("Frame"), false
    if Compat.RegisterEvent then Compat.RegisterEvent(f, "PLAYER_ENTERING_WORLD") else f:RegisterEvent("PLAYER_ENTERING_WORLD") end
    f:SetScript("OnEvent", function()
        if started or not (C_Timer and C_Timer.NewTicker) then return end
        started = true
        -- the first look 30 s after login: the officers' newest plan has arrived by then
        C_Timer.After(15, function() C_Timer.NewTicker(15, function()
            AmazingHub:SafeCall(News.Check)
            if AmazingHub.OrgRemind then AmazingHub:SafeCall(AmazingHub.OrgRemind.Check) end
        end) end)
    end)
end

return News
