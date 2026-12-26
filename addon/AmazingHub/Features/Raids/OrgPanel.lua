----------------------------------------------------------------------
-- Amazing Hub - Raids > Organisation, the screens (Amazing Forever Guild Pack; our own file, not upstream)
-- docs/dev/archive/organisation-instructions.md section 9. The views and their buttons, and the form with which an
-- officer corrects a member's sign-up (Planning's "Edit", admin 2026-12-16; OrgFix.lua). The player's own sign-up is
-- OrgSteps.lua (admin, 2026-12-26). Data and sync: Org.lua.
----------------------------------------------------------------------
local UI = AmazingHub.UI
local C = AmazingHub.Colors or {}
local Org, Plan = AmazingHub.Org, AmazingHub.OrgPlan

local function colour(name, r, g, b)
    local c = C[name]
    if type(c) == "table" then return c.r, c.g, c.b end
    return r, g, b
end

local Pick
local ROLE_ORDER = { "T", "H", "D" }
local LEFT = 4
local DAY_W, DAY_GAP = 170, 6
local DATE_W, DATE_H = 70, 20
local SHORT_UNDER = 140   -- a day button under this says "Backup", not "Backup only"

----------------------------------------------------------------------
-- "I would like to raid with": a list of matching guild members under the box (Pick.Make) and a line beside it
-- that shows the member once the name is one (Pick.Describe). Members are read as the hub's search reads them.
----------------------------------------------------------------------
Pick = { ROWS = 6, ROW_H = 20, W = 260 }
AmazingHub.OrgPick = Pick   -- Names.lua

local function classColour(file)
    local c = (type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[file or ""]) or nil
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

-- Guild members whose name matches `q` (two letters at least), best first.
function Pick.Find(q)
    q = type(q) == "string" and q:match("^%s*(.-)%s*$") or ""
    if #q < 2 then return {} end
    local S = AmazingHub.PackSearch
    if not (S and S.Members) then return {} end
    local ok, rows = pcall(S.Members, q)
    if not ok or type(rows) ~= "table" then return {} end
    local out = {}
    for _, m in ipairs(rows) do
        if m.byName then out[#out + 1] = m end
        if #out >= Pick.ROWS then break end
    end
    return out
end

-- The member named exactly `name` (case ignored), or nil.
function Pick.Member(name)
    if type(name) ~= "string" or name == "" then return nil end
    local want = name:lower()
    for _, m in ipairs(Pick.Find(name)) do
        if m.name:lower() == want then return m end
    end
end

-- The line beside the box: the member, or what is wrong with the name.
function Pick.Describe(fs, name)
    if type(name) ~= "string" or name:match("^%s*$") or (AmazingHub.Guest and AmazingHub.Guest.Is()) then fs:SetText(""); return end
    local m = Pick.Member(name)
    if m then
        local r, g, b = classColour(m.class)
        fs:SetText(string.format("|cff%02x%02x%02x%s|r  |cff8c8c8cLevel %d%s|r", r * 255, g * 255, b * 255, m.name,
            m.level or 0, m.online and ", online" or ""))
    elseif #name:match("^%s*(.-)%s*$") < 2 then
        fs:SetText("")
    else
        fs:SetText("|cffff8040Not a guild member: pick a name from the list.|r")
    end
end

-- The list under `box`; `onPick(name)` when a name is clicked. find(q): other names than the guild's.
function Pick.Make(parent, box, onPick, find)
    local list = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    list:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -2)
    list:SetSize(Pick.W, Pick.ROW_H * Pick.ROWS + 4)
    if list.SetBackdrop then
        list:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = UI.Edge and UI:Edge(list) or 1 })
        list:SetBackdropColor(0.05, 0.05, 0.06, 0.97)
        list:SetBackdropBorderColor(0.45, 0.4, 0.25, 1)
    end
    list:SetFrameStrata("DIALOG")
    list:Hide()
    local rows, found = {}, {}
    for i = 1, Pick.ROWS do
        local b = CreateFrame("Button", nil, list)
        b:SetSize(Pick.W - 4, Pick.ROW_H)
        b:SetPoint("TOPLEFT", 2, -2 - (i - 1) * Pick.ROW_H)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        if hl then
            hl:SetAllPoints(b)
            hl:SetColorTexture(1, 0.82, 0, 0.15)
        end
        b.text = UI:CreateText(b, "", 12)
        b.text:SetPoint("LEFT", 6, 0)
        b.text:SetJustifyH("LEFT")
        b:SetScript("OnClick", function(self)
            list:Hide()
            if self.name then onPick(self.name) end
        end)
        rows[i] = b
    end
    local P = { frame = list }
    function P.Fill(q)
        found = (find or Pick.Find)(q)
        if #found == 0 or (#found == 1 and found[1].name:lower() == (q or ""):lower()) then list:Hide(); return end
        for i, b in ipairs(rows) do
            local m = found[i]
            b.name = m and m.name or nil
            if m then
                local r, g, bl = classColour(m.class)
                b.text:SetText(string.format("|cff%02x%02x%02x%s|r  |cff8c8c8c%s%s|r", r * 255, g * 255, bl * 255, m.name,
                    (m.level or 0) > 0 and "L" .. m.level or "", m.online and "" or ", offline"))
            end
            b:SetShown(m ~= nil)
        end
        list:SetHeight(Pick.ROW_H * #found + 4)
        list:Show()
    end
    function P.Close() list:Hide() end
    function P.TakeFirst()
        if list:IsShown() and found[1] then list:Hide(); onPick(found[1].name) end
    end
    return P
end

-- The form for an officer who corrects a member's sign-up (admin, 2026-12-16): everything on one page.
-- `E` = { key = the member's, done = function(note) }. Returns its refresh, and a function that starts the form anew.
local function buildEdit(panel, E)
    local scroll, content = UI:CreateScrollFrame(panel, "AmazingHubOrgEditScroll")
    local function formOf()
        local f = AmazingHub.OrgForm.Of(E.key and AmazingHub.OrgFix.Held(E.key) or nil)
        f.w, f.n = f.w:gsub("%?", "N"), f.n or 2
        return f
    end
    scroll:SetPoint("TOPLEFT", 0, -UI.GAP)
    scroll:SetPoint("BOTTOMRIGHT", -(UI.SCROLL_GUTTER or 26), 4)
    if UI.BindScrollChildWidth then UI:BindScrollChildWidth(scroll, content) end
    content:SetHeight(900)

    local form = formOf()
    local refresh
    local y = 0
    local function text(str, size, r, g, b, x)
        local fs = UI:CreateText(content, str, size or 12, r, g, b)
        fs:SetJustifyH("LEFT")
        fs:SetPoint("TOPLEFT", x or LEFT, -y)
        fs:SetWidth(720)
        return fs
    end
    local function section(str, first)
        if not first then y = y + 6 end   -- the rule above a title stays clear of the box or button over it
        local t = UI:CreateSectionTitle(content, str, first)
        t:SetPoint("TOPLEFT", LEFT, -y)
        y = y + 24
        return t
    end

    -- Head: whose sign-up this is, and the time rule.
    local title = UI:CreateSectionTitle(content, "Correct a sign-up", true)
    title:SetPoint("TOPLEFT", LEFT, -y)
    y = y + 22
    local who = text("", 12, colour("label", 0.7, 0.7, 0.7))
    y = y + 26

    -- Roles in order.
    section("Roles, in order of preference")
    local roleBtns = {}
    for i, letter in ipairs(ROLE_ORDER) do
        local b = UI:CreateButton(content, Org.ROLE_NAMES[letter], 110, 22)
        b:SetPoint("TOPLEFT", LEFT + (i - 1) * 116, -y)
        b:SetScript("OnClick", function()
            form.r = Org.ToggleRole(form.r, letter)
            refresh()
        end)
        roleBtns[letter] = b
    end
    y = y + 28
    local ROLE_HINT = "Click the roles in the order you like them. Tanks and healers: a second role gives you more seats."
    local roleHint = text(ROLE_HINT,
        11, colour("label", 0.7, 0.7, 0.7))
    y = y + 20
    -- The two lead boxes one under the other: beside the roles the first was cut in a narrow window.
    local lead = UI:CreateCheckbox(content, "I can lead a raid (an officer approves it)")
    lead:SetPoint("TOPLEFT", LEFT, -y)
    lead.checkbox.onChanged = function(_, on)
        form.l = on and true or nil
        if on then form.e = nil end
        refresh()
    end
    y = y + 22
    local reserve = UI:CreateCheckbox(content, "Reserve raid lead: I can lead in an emergency, when nobody else can")
    reserve:SetPoint("TOPLEFT", LEFT, -y)
    reserve.checkbox.onChanged = function(_, on)
        form.e = on and true or nil
        if on then form.l = nil end
        refresh()
    end
    y = y + 30

    -- How they like to raid (admin, 2026-12-16): one of the two pulls players of the same kind into one group.
    section("How I like to raid")
    local styleBoxes = {}
    for i, s in ipairs({ { "C", "Competitive" }, { "R", "Relaxed" } }) do
        local cb = UI:CreateCheckbox(content, s[2])
        cb:SetPoint("TOPLEFT", LEFT + (i - 1) * 130, -y)
        cb.checkbox.onChanged = function(_, on)
            local other = s[1] == "C" and "R" or "C"
            local has = (form.m or ""):find(other, 1, true) ~= nil
            form.m = on and (has and "CR" or s[1]) or (has and other or nil)
            refresh()
        end
        styleBoxes[s[1]] = cb
    end
    y = y + 22
    text("Players who like the same are put together where it fits. Both or neither: any group is fine.", 11,
        colour("label", 0.7, 0.7, 0.7))
    y = y + 26

    -- Raids.
    section("Raids I want")
    local raidBoxes = {}
    for _, raid in ipairs(Org.RAIDS) do
        local cb = UI:CreateCheckbox(content, string.format("%s (%d)", raid.name, raid.size))
        cb.y = y
        cb.checkbox.onChanged = function(_, on)
            local s = form.s or 0
            local has = math.floor(s / raid.bit) % 2 == 1
            if on and not has then s = s + raid.bit elseif not on and has then s = s - raid.bit end
            form.s = s
        end
        raidBoxes[raid.bit] = cb
    end
    y = y + 24
    text("Onyxia's Lair also needs the Drakefire Amulet; the addon cannot check it.", 11,
        colour("label", 0.7, 0.7, 0.7))
    y = y + 20
    text("Nights a week at most:", 12)
    local nights = UI:CreateDropdown(content, 60, 22)
    nights:SetPoint("TOPLEFT", LEFT + 150, -y + 3)
    local opts = {}
    for i = 1, 7 do opts[i] = { value = i, text = tostring(i) } end
    nights:SetOptions(opts)
    nights.onSelect = function(_, v) form.n = v end
    y = y + 30

    -- The week.
    section("My week (raids " .. (Plan and Plan.TimeLabel and Plan.TimeLabel(Org.Cfg()) or "from 20:00 server time") .. ")")
    local dayBtns = {}
    -- Two rows (four days, then three): "Wed · Backup only" needs room (admin, 2026-12-04).
    for i = 1, 7 do
        local row, col = (i <= 4) and 0 or 1, (i <= 4) and (i - 1) or (i - 5)
        local b = UI:CreateButton(content, "", DAY_W, 22)
        b.col, b.y = col, y + row * 28
        b:SetScript("OnClick", function()
            form.w = Org.StepDay(form.w, i)
            refresh()
        end)
        dayBtns[i] = b
    end
    y = y + 56
    text("Each click steps a day: Want, Can, Backup only, No. The week starts on the reset day.", 11,
        colour("label", 0.7, 0.7, 0.7))
    y = y + 26

    -- Raid hours (admin, 2026-12-15): one window for all days, server time. The raid's time is set where most of
    -- its members can come; the hours never decide who gets a seat.
    text("I can raid from", 12)
    local fromDD = UI:CreateDropdown(content, 120, 22)
    fromDD:SetPoint("TOPLEFT", LEFT + 110, -y + 3)
    local toLabel = UI:CreateText(content, "to", 12)
    toLabel:SetPoint("TOPLEFT", LEFT + 240, -y)
    local toDD = UI:CreateDropdown(content, 90, 22)
    toDD:SetPoint("TOPLEFT", LEFT + 262, -y + 3)
    -- The first choice names the guild's raid time itself ("20:00 to 23:00", admin 2026-12-15); refresh keeps it current.
    local hourOpts, fromOpts = {}, { { value = -1, text = Plan.TimeLabel(Org.Cfg(), nil, true):gsub(" server time$", "") } }
    for _, h in ipairs(Org.DayHours()) do   -- 10:00 to 09:00 (admin, 2026-12-15)
        hourOpts[#hourOpts + 1] = { value = h, text = string.format("%02d:00", h) }
        fromOpts[#fromOpts + 1] = { value = h, text = string.format("%02d:00", h) }
    end
    fromDD:SetOptions(fromOpts)
    toDD:SetOptions(hourOpts)
    fromDD.onSelect = function(_, v)
        if v == -1 then
            form.h = nil
        else
            local _, len = Org.HoursOf(form.h)
            form.h = Org.HoursKey(v, v + math.max(len or 0, Org.Cfg().hours))
        end
        refresh()
    end
    toDD.onSelect = function(_, v)
        local from = Org.HoursOf(form.h)
        if from == nil then from = (v - Org.Cfg().hours) % 24 end
        form.h = from ~= v and Org.HoursKey(from, v) or nil
        refresh()
    end
    y = y + 30
    local hoursHint = text("", 11, colour("label", 0.7, 0.7, 0.7))
    y = y + 26

    -- Single dates: the next six weeks.
    section("Single dates (override the weekday)")
    local headers, dateBtns = {}, {}
    for i = 1, 7 do
        local h = UI:CreateHeaderText(content, "")
        h.y = y
        headers[i] = h
    end
    y = y + 16
    for row = 1, 6 do
        for col = 1, 7 do
            local b = UI:CreateButton(content, "", DATE_W, DATE_H)
            b.col, b.y = col - 1, y
            b:SetScript("OnClick", function(self)
                if not self.dateKey then return end
                local d, ok = Org.StepDate(form.d, self.dateKey)
                form.d = d
                if not ok then form.note = "At most " .. Org.MAX_DATES .. " single dates." end
                refresh()
            end)
            dateBtns[#dateBtns + 1] = b
        end
        y = y + DATE_H + 4
    end
    text("A click steps a date: as the weekday, Want, Can, Backup only, No. Marked dates differ from the weekday.",
        11, colour("label", 0.7, 0.7, 0.7))
    y = y + 20
    local fewHint = text("", 12, colour("gold", 1, 0.82, 0))
    y = y + 26

    -- Friends: up to three (admin, 2026-12-15).
    section("I would like to raid with")
    local buddies = {}
    for i, field in ipairs(Org.BUDDY_FIELDS) do
        local box = UI:CreateInput(content, 220, 22, { max = Org.NAME_MAX,
            placeholder = i == 1 and "type a guild member's name" or "another one, if you like" })
        box:SetPoint("TOPLEFT", LEFT, -y)
        -- 0.9.2 (admin, 2026-12-05): the name is picked from the guild's members as you type, and shown once it is one
        local line = UI:CreateText(content, "", 12)
        line:SetPoint("LEFT", box, "RIGHT", 12, 0)
        line:SetJustifyH("LEFT")
        local picker = Pick.Make(content, box, function(name)
            form[field] = name
            box:SetText(name)
            box:ClearFocus()
            refresh()
        end)
        box:HookScript("OnTextChanged", function(self, user)
            form[field] = self:GetText()
            if user then picker.Fill(self:GetText()) end
            Pick.Describe(line, form[field])
        end)
        box:HookScript("OnEditFocusLost", function()
            -- after a click on a name has landed
            if AmazingHub.Compat and AmazingHub.Compat.After then AmazingHub.Compat.After(0.2, picker.Close) else picker.Close() end
        end)
        box:HookScript("OnEnterPressed", function() picker.TakeFirst() end)
        buddies[i] = { box = box, line = line, field = field }
        y = y + 26
    end
    text("A wish, not a promise. With more than one name, each of them counts less.", 11, colour("label", 0.7, 0.7, 0.7))
    y = y + 26

    local save = UI:CreateButton(content, "Save", 110, 24)
    save:SetPoint("TOPLEFT", LEFT, -y)
    if UI.SetButtonVariant then UI:SetButtonVariant(save, "primary") end
    local cancel = UI:CreateButton(content, "Cancel", 110, 24)
    cancel:SetPoint("LEFT", save, "RIGHT", 8, 0)
    y = y + 32
    local note = text("", 12, colour("gold", 1, 0.82, 0))
    y = y + 30
    content:SetHeight(y)

    -- The columns follow the window (admin, 2026-12-15: in a narrow one Saturday was cut): the raids, the days and the
    -- dates share the width there is, up to their full size. Only their x and width change, never a row.
    local shortBackup = false
    local function layout()
        local room = (content:GetWidth() or 0) - LEFT
        if room < 200 then room = 4 * DAY_W + 3 * DAY_GAP end   -- not laid out yet
        local step = math.min(220, math.floor(room / #Org.RAIDS))
        for i, raid in ipairs(Org.RAIDS) do
            raidBoxes[raid.bit]:ClearAllPoints()
            raidBoxes[raid.bit]:SetPoint("TOPLEFT", LEFT + (i - 1) * step, -raidBoxes[raid.bit].y)
        end
        local dayW = math.min(DAY_W, math.floor((room - 3 * DAY_GAP) / 4))
        shortBackup = dayW < SHORT_UNDER
        for _, b in ipairs(dayBtns) do
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", LEFT + b.col * (dayW + DAY_GAP), -b.y)
            b:SetWidth(dayW)
        end
        local dateW = math.min(DATE_W, math.floor((room - 6 * DAY_GAP) / 7))
        for i, h in ipairs(headers) do
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", LEFT + (i - 1) * (dateW + DAY_GAP), -h.y)
        end
        for _, b in ipairs(dateBtns) do
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", LEFT + b.col * (dateW + DAY_GAP), -b.y)
            b:SetWidth(dateW)
        end
    end
    layout()
    -- On the panel, not on the scroll frame: MakeResponsive would take over the handler that keeps its child's width.
    if UI.MakeResponsive then UI:MakeResponsive(panel, function() layout(); refresh() end) end

    save:SetScript("OnClick", function()
        for _, b in ipairs(buddies) do b.box:ClearFocus() end
        local saved, why = AmazingHub.OrgFix.Save(E.key, form)
        form.note = why
        if saved then E.done("Saved and sent: " .. (E.key:match("^([^-]+)") or E.key) .. "'s sign-up."); return end
        refresh()
    end)
    cancel:SetScript("OnClick", function() E.done("") end)

    function refresh()
        local cfg = Org.Cfg()
        who:SetText("For " .. (E.key and (E.key:match("^([^-]+)") or E.key) or "this character")
            .. ". They see that you changed it; what they save afterwards counts.")

        for _, letter in ipairs(ROLE_ORDER) do
            local b, at = roleBtns[letter], (form.r or ""):find(letter, 1, true)
            b.label:SetText(at and (at .. " · " .. Org.ROLE_NAMES[letter]) or Org.ROLE_NAMES[letter])
            UI:SetSelected(b, at and true or false)
        end
        lead.checkbox:SetChecked(form.l and true or false)
        reserve.checkbox:SetChecked(form.e and true or false)
        for letter, cb in pairs(styleBoxes) do cb.checkbox:SetChecked((form.m or ""):find(letter, 1, true) ~= nil) end
        for _, raid in ipairs(Org.RAIDS) do
            raidBoxes[raid.bit].checkbox:SetChecked(math.floor((form.s or 0) / raid.bit) % 2 == 1)
        end
        nights:SetValue(form.n)
        local guildTime = Plan.TimeLabel(cfg, nil, true):gsub(" server time$", "")
        fromOpts[1].text = guildTime
        fromDD:SetOptions(fromOpts)
        -- One role as a tank or healer is allowed (admin, 2026-12-15), with a warning.
        if form.r == "T" or form.r == "H" then
            roleHint:SetText("|cffffd100Only one role: you get a raid seat less often. A second role raises your chances.|r")
        else
            roleHint:SetText(ROLE_HINT)
        end
        local hFrom, hLen = Org.HoursOf(form.h)
        fromDD:SetValue(hFrom or -1)
        toDD:SetValue(hFrom and (hFrom + hLen) % 24 or nil)
        toDD:SetShown(hFrom ~= nil)
        toLabel:SetShown(hFrom ~= nil)
        if hFrom and hLen < cfg.hours then
            hoursHint:SetText(string.format("|cffffd100A raid lasts %d hours: with less than that you rarely fit one.|r", cfg.hours))
        elseif hFrom and hFrom < Org.DAY_START then
            hoursHint:SetText(string.format("%02d:00 is after midnight: for Friday that is the night from Friday to Saturday.", hFrom))
        elseif hFrom then
            hoursHint:SetText("Server time, every day you raid. The raid's time is set where most of its members can come.")
        else
            hoursHint:SetText(string.format("Server time. The guild raids %s; pick your own hours only if they differ.", guildTime))
        end

        local n = Org.WeekNum(type(GetServerTime) == "function" and GetServerTime() or time())
        local keys, first = Org.WeekKeys(n)
        for i = 1, 7 do
            local s = form.w:sub(i, i)
            local state = (shortBackup and s == "B") and "Backup" or Org.STATE_NAMES[s]
            dayBtns[i].label:SetText(Org.WeekdayName(first + i - 1) .. " · " .. state)
            UI:SetStateLine(dayBtns[i], s)
            headers[i]:SetText(Org.WeekdayName(first + i - 1):upper())
        end
        local today = Org.Today()
        for idx, b in ipairs(dateBtns) do
            local days = first + idx - 1
            local k = Org.KeyOfDays(days)
            local _, m, d = Org.CivilFromDays(days)
            local o = form.d and form.d[k]
            b.dateKey = days >= today and k or nil
            b.label:SetText(string.format("%02d.%02d", d, m) .. (o and (" " .. o) or ""))
            b:SetEnabled(days >= today)
            UI:SetStateLine(b, o, days < today)
        end
        local good = Org.GoodNights({ w = form.w, d = form.d }, keys)
        fewHint:SetText(good < 3 and "With three or more nights we can place you much more easily." or "")
        for _, b in ipairs(buddies) do
            local with = form[b.field] or ""
            if b.box:GetText() ~= with and not b.box:HasFocus() then b.box:SetText(with) end
            Pick.Describe(b.line, with)
        end

        note:SetText(form.note or "")
    end

    panel:HookScript("OnShow", function() AmazingHub:SafeCall(refresh) end)   -- unsaved choices stay
    AmazingHub:SafeCall(refresh)
    return refresh, function()
        form = formOf()
        if scroll.SetVerticalScroll then scroll:SetVerticalScroll(0) end
    end
end

-- Raids > Organisation: a bar with the views (My sign-up; Planning for officers, OrgPlanning.lua).
function AmazingHub:CreateOrgPanel(panel)
    local bar = CreateFrame("Frame", nil, panel)
    bar:SetPoint("TOPLEFT", 0, 0)
    bar:SetPoint("TOPRIGHT", 0, 0)
    bar:SetHeight(26)
    local function view()
        local f = CreateFrame("Frame", nil, panel)
        f:SetPoint("TOPLEFT", 0, -28)
        f:SetPoint("BOTTOMRIGHT", 0, 0)
        f:Hide()
        return f
    end
    local views = {
        { key = "mine", label = "My sign-up", frame = view() },
        { key = "week", label = "This week", frame = view() },
        { key = "planning", label = "Planning", frame = view(), officers = true },
        { key = "draft", label = "Draft", frame = view(), officers = true },
        { key = "night", label = "Raid night", frame = view(), officers = true },
    }
    local builders = { week = "CreateOrgWeek", planning = "CreateOrgPlanning", draft = "CreateOrgDraft",
        night = "CreateOrgNight" }
    views[1].refresh = AmazingHub.OrgSteps.Build(views[1].frame)
    -- A member's sign-up for an officer: no button of its own, opened and left by Planning's "Edit".
    local edit = { frame = view(), E = {} }
    for _, v in ipairs(views) do
        local make = builders[v.key] and AmazingHub[builders[v.key]]
        if make then v.refresh = make(AmazingHub, v.frame) end
    end
    -- This week first once a week is published, else the sign-up.
    local Plan = AmazingHub.OrgPlan
    local active = "mine"
    if Plan and Plan.WeeksNow then
        for _, w in ipairs(Plan.WeeksNow()) do if Plan.Published(w) then active = "week" end end
    end
    local function select(key)
        for _, v in ipairs(views) do
            if v.officers and not AmazingHub:IsOfficer() and v.key == key then key = "mine" end
        end
        if key == "edit" and not (AmazingHub:IsOfficer() and edit.E.key) then key = "planning" end
        active = key
        edit.frame:SetShown(key == "edit")
        if key == "edit" then AmazingHub:SafeCall(edit.refresh) end
        for _, v in ipairs(views) do
            local on = v.key == key
            v.frame:SetShown(on)
            if v.button then UI:SetSelected(v.button, on) end
            if on and v.refresh then AmazingHub:SafeCall(v.refresh) end
        end
    end
    function panel.EditSignup(key)
        edit.E.key = key
        if not edit.refresh then edit.refresh, edit.start = buildEdit(edit.frame, edit.E) else edit.start() end
        select("edit")
    end
    function edit.E.done(note)
        edit.E.key = nil
        panel.planningNote = note   -- OrgPlanning.lua shows it over the list
        select("planning")
    end
    for _, v in ipairs(views) do
        local b = UI:CreateButton(bar, v.label, 110, 22)
        b:SetScript("OnClick", function() select(v.key) end)
        v.button = b
    end
    -- Side by side, narrower where the window is too narrow for all five.
    local function placeButtons()
        local w = bar:GetWidth() or 0
        local step = w > 100 and math.min(116, math.floor((w - 4) / #views)) or 116
        for i, v in ipairs(views) do
            v.button:ClearAllPoints()
            v.button:SetPoint("LEFT", 4 + (i - 1) * step, 0)
            v.button:SetWidth(step - 6)
        end
    end
    placeButtons()
    if UI.MakeResponsive then UI:MakeResponsive(bar, placeButtons) end
    local function showButtons()
        local officer = AmazingHub:IsOfficer()
        for _, v in ipairs(views) do v.button:SetShown(not v.officers or officer) end
        select(active)
    end
    Org.OnChanged = function()
        for _, v in ipairs(views) do
            if v.refresh and v.frame:IsVisible() then AmazingHub:SafeCall(v.refresh) end
        end
    end
    panel:HookScript("OnShow", showButtons)
    showButtons()
    panel.SelectView = select
    -- For the tour (Tour.lua): each view's button and frame, and which view shows.
    panel.views = {}
    for _, v in ipairs(views) do panel.views[v.key] = { button = v.button, frame = v.frame } end
    panel.ActiveView = function() return active end
    AmazingHub.OrgPanelFrame = panel
end
