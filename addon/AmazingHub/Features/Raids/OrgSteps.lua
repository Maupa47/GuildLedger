----------------------------------------------------------------------
-- Amazing Hub - Raids > My sign-up (Amazing Forever Guild Pack; our own file, not upstream; admin, 2026-12-26)
--   One question a page instead of one long form: Role, Raids, My week, Dates, Group, Check. Next waits until the page
--   is answered. Who is signed up sees an overview with the calendar instead; "Change" opens one page by itself.
--   "All on one page" (admin, 2027-01-01) shows the same pages under each other instead, for who prefers that.
--   The answers: OrgForm.lua. Saving: Org.Save. The officers' "Edit" of a member's sign-up is OrgPanel.lua's.
----------------------------------------------------------------------
local UI = AmazingHub.UI
local C = AmazingHub.Colors or {}
local Org, F = AmazingHub.Org, AmazingHub.OrgForm
local Steps = {}
AmazingHub.OrgSteps = Steps

local words, choices = F.Text, F.Choices
local LEFT, BAR_H, FOOT_H = 4, 30, 38
local GREY = "|cff7d7263%s|r"
local floor = math.floor

local function colour(name, r, g, b)
    local c = C[name]
    if type(c) == "table" then return c.r, c.g, c.b end
    return r, g, b
end
local function soft() return colour("label", 0.7, 0.7, 0.7) end
local function gold() return colour("gold", 1, 0.82, 0) end

AmazingHub.Dialogs = AmazingHub.Dialogs or {}
AmazingHub.Dialogs.AMAZINGHUB_ORG_WITHDRAW = {
    text = "%s", button1 = "Withdraw", button2 = "Cancel",
    OnAccept = function(_, data) if data and data.go then data.go() end end,
}

-- Whether this character went through the steps once (org.news[key].steps): older sign-ups are asked to.
local function walked(set)
    local db, key = Org.DB(), Org.MyKey()
    if not (db and key) then return true end
    db.news = type(db.news) == "table" and db.news or {}
    local m = type(db.news[key]) == "table" and db.news[key] or {}
    if set then m.steps = true; db.news[key] = m end
    return m.steps == true
end

-- All questions on one page, or one a page (org.onePage, on this PC for all characters).
function Steps.OnePage(set)
    local db = Org.DB()
    if not db then return false end
    if set ~= nil then db.onePage = set or nil end
    return db.onePage == true
end
local ONE = { "role", "raids", "week", "dates", "group" }   -- what stands on the one page

-- The form of what is saved, with the player's other characters.
local function formOf(rec)
    local f, A = F.Of(rec), AmazingHub.OrgAlts
    if A and not F.IsGuest() then
        f.others = A.Others()
        if #f.others > 0 then f.p = f.p or 1 end
    end
    return f
end

-- Builds the view; returns its refresh. S (the third value, for tests and the tour) holds the state.
function Steps.Build(panel)
    if AmazingHub.OrgAlts then AmazingHub.OrgAlts.Even() end
    local S = { step = 1, form = formOf((Org.Mine())) }
    local pages, refresh = {}, nil
    local mine = Org.Mine()
    local function fits(mode) return Steps.OnePage() and "all" or mode end
    S.mode = fits(mine and not mine.off and "view" or "steps")
    if not (mine and not mine.off) and F.TakeDraft(S.form) then
        S.dirty, S.step, S.note = true, F.FirstOpen(S.form) or #F.STEPS, "Your answers from last time are filled in."
    end

    local scroll, content = UI:CreateScrollFrame(panel, "AmazingHubOrgScroll")
    if UI.BindScrollChildWidth then UI:BindScrollChildWidth(scroll, content) end
    local function top()
        if scroll.SetVerticalScroll then scroll:SetVerticalScroll(0) end
    end
    local function closeMenus()
        for _, p in pairs(pages) do if p.calendar then p.calendar.menu.Close() end end
    end
    local function go(mode, step)
        S.mode, S.step, S.note = fits(mode), step or S.step, nil
        closeMenus()
        top()
        refresh()
    end
    local function changed(note)
        S.dirty, S.note = true, note
        refresh()
    end

    -- From one page to the steps and back; what is filled in stays.
    local function switch()
        local one = not Steps.OnePage()
        Steps.OnePage(one)
        local rec = Org.Mine()
        local signed = rec and not rec.off
        go(signed and "view" or "steps", signed and 1 or F.FirstOpen(S.form) or #F.STEPS)
    end
    local function askWithdraw()
        AmazingHub:ShowDialog("AMAZINGHUB_ORG_WITHDRAW", "Withdraw your raid sign-up" .. (F.Several(S.form) and ", with all your characters" or "") .. "?\nYou are not planned any more, and you lose your place in the order of sign-ups.",
            nil, { go = function()
                if Org.Withdraw() then F.KeepDraft(nil); S.form, S.dirty = formOf(nil), nil; go("steps", 1) end
            end })
    end
    local flip = UI:CreateButton(content, "All on one page", 124, 24)
    flip:SetPoint("TOPRIGHT", -6, -2)
    flip:SetScript("OnClick", switch)
    local away = UI:CreateButton(content, "Withdraw", 84, 24)
    away:SetPoint("RIGHT", flip, "LEFT", -6, 0)
    away:SetScript("OnClick", askWithdraw)

    -- The steps' names over the page, and the buttons under it.
    local bar = CreateFrame("Frame", nil, panel)
    bar:SetPoint("TOPLEFT", LEFT, -6)
    bar:SetPoint("TOPRIGHT", -4, -6)
    bar:SetHeight(24)
    local chips = {}
    for i, s in ipairs(F.STEPS) do
        chips[i] = UI:CreateButton(bar, i .. "  " .. s[2], 110, 22)
        chips[i]:SetScript("OnClick", function()
            if not F.FirstOpen(S.form, i) then go("steps", i) end
        end)
    end
    -- Right under the last answer, from the left as the answers are (admin, 2026-12-28: "the save button should move to
    -- where the eyes are"); at the window's foot when the page is longer. Next/Save first: it never changes its place
    -- for Back.
    local foot = CreateFrame("Frame", nil, panel)
    foot:SetHeight(FOOT_H - 8)
    local left = UI:CreateButton(foot, "Back", 110, 26)
    local right = UI:CreateButton(foot, "Next", 130, 26)
    local undo = UI:CreateButton(foot, "Undo", 80, 26)
    local hint = UI:CreateText(foot, "", 12, gold())
    hint:SetJustifyH("LEFT")
    local function placeFoot(start, height)
        foot:ClearAllPoints()
        local room = panel:GetHeight() or 0
        if room > 0 then
            local y = math.max(start, math.min(start + height, room - FOOT_H + 4))
            foot:SetPoint("TOPLEFT", LEFT, -y)
            foot:SetPoint("TOPRIGHT", -8, -y)
        else   -- not laid out yet
            foot:SetPoint("BOTTOMLEFT", LEFT, 4)
            foot:SetPoint("BOTTOMRIGHT", -8, 4)
        end
        local x = 0
        for _, b in ipairs({ right, undo, left }) do
            b:ClearAllPoints()
            b:SetPoint("LEFT", x, 0)
            if b:IsShown() then x = x + (b == right and 130 or b == undo and 80 or 110) + 8 end
        end
        hint:ClearAllPoints()
        hint:SetPoint("LEFT", x + (x > 0 and 6 or 0), 0)
        hint:SetPoint("RIGHT", 0, 0)
    end

    ------------------------------------------------------------------
    -- The pages: { frame, Layout(width) -> height, Refresh() }
    ------------------------------------------------------------------
    local function page(key, title, sub)
        local p = { frame = CreateFrame("Frame", nil, content) }
        function p.Put(y)
            p.frame:ClearAllPoints()
            p.frame:SetPoint("TOPLEFT", 0, -y)
            p.frame:SetPoint("TOPRIGHT", 0, -y)
        end
        p.Put(0)
        p.frame:SetHeight(10)
        p.title = words(p.frame, title, 18)
        p.sub = words(p.frame, sub or "", 12, soft())
        function p.Head(w)
            p.title.At(LEFT, 2, w)
            return 26 + p.sub.At(LEFT, 26, w) + 10
        end
        pages[key] = p
        return p, p.frame
    end
    local function title(parent, str)
        local t = UI:CreateSectionTitle(parent, str)
        function t.At(y)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", LEFT, -y)
            return 28
        end
        return t
    end
    local function pickRow(row, chosen)
        for _, b in ipairs(row.buttons) do UI:SetSelected(b, b == row[chosen]) end
    end

    -- 1. Role
    do
        local p, f = page("role", "What do you play?", "Click the roles in the order you like them. A second role gets you a seat more often.")
        local who = words(f, "", 12, soft())
        -- one row of roles for one character; with several, a row each with its priority
        local rows = {}
        local function row(i)
            if rows[i] then return rows[i] end
            local r = { name = words(f, "", 13), info = words(f, "", 11, soft()) }
            r.roles = choices(f, { { "T", "Tank", 130 }, { "H", "Healer", 130 }, { "D", "Damage", 130 } }, 28, function(role)
                F.ClickRole(S.form, i, role)
                changed()
            end)
            local list = {}
            for n, prio in ipairs(AmazingHub.OrgAlts and AmazingHub.OrgAlts.ORDER or {}) do list[n] = { prio, AmazingHub.OrgAlts.NAMES[prio], 116 } end
            r.prio = choices(f, list, 28, function(prio) F.SetPriority(S.form, i, prio); changed() end)
            function r.Show(on, several)
                r.name:SetShown(on and several); r.info:SetShown(on and several)
                for _, b in ipairs(r.roles.buttons) do b:SetShown(on) end
                for _, b in ipairs(r.prio.buttons) do b:SetShown(on and several) end
            end
            rows[i] = r
            return r
        end
        local headR, headP = words(f, "Roles, best first", 12, gold()), words(f, "How much do you want to raid on it?", 12, gold())
        local one = words(f, "You get one seat a night, whichever character it is. Your days and dates count for all of them.", 11, soft())
        local link = UI:CreateButton(f, "Link my characters", 170, 24)
        link:SetScript("OnClick", function()
            local found = AmazingHub.OrgAlts.Unlinked()
            if found then AmazingHub.AltAutoDetect:LinkOwnAlts(found.main, found.group) end
            AmazingHub.OrgAlts.Even()
            local others, keep = AmazingHub.OrgAlts.Others(), {}
            for _, c in ipairs(S.form.others or {}) do keep[c.key] = c end   -- what was picked already stays
            for i, c in ipairs(others) do others[i] = keep[c.key] or c end
            S.form.others = others
            if #others > 0 then S.form.p = S.form.p or 1 end
            changed()
        end)
        local linkText = words(f, "", 11, soft())
        local only = words(f, "", 12, gold())
        local leadTitle = title(f, "Would you lead a raid?")
        local lead = choices(f, { { "yes", "Yes, gladly", 130 }, { "res", "Only in an emergency", 180 }, { "no", "No", 90 } }, 26, function(a)
            F.SetLead(S.form, a)
            changed()
        end)
        local leadHint = words(f, "An officer approves raid leads. In an emergency means: when nobody else can.", 11, soft())
        function p.Refresh()
            local rec, key = Org.Mine()
            local name = key and (key:match("^([^-]+)") or key) or "this character"
            local chars, several = F.Chars(S.form), F.Several(S.form)
            p.title:SetText(several and "Who do you raid with?" or "What do you play?")
            local text = several and "" or "For " .. name .. "."
            local level, cfg = Org.MyLevel(), Org.Cfg()
            if level < cfg.seatLevel then text = text .. string.format(" You are seated once you reach level %d.", cfg.seatLevel) end
            if F.IsGuest() and not rec or rec and (rec.off or S.mode == "all") then text = text .. "\n" .. Org.StatusLine() end
            who:SetText((text:gsub("^%s+", "")))
            for i = 1, math.max(#rows, #chars) do
                local c, w = chars[i], row(i)
                w.Show(c ~= nil, several)
                if c then
                    local col = c.class and type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[c.class]
                    w.name:SetText(c.name)
                    if col then w.name:SetTextColor(col.r, col.g, col.b) else w.name:SetTextColor(1, 1, 1) end
                    local class = c.class and (type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE[c.class]
                        or c.class:sub(1, 1) .. c.class:sub(2):lower())
                    w.info:SetText((class and class .. ", " or "") .. "level " .. tostring(c.level or "?"))
                    for n, r in ipairs({ "T", "H", "D" }) do
                        local at = c.p > 0 and c.r:find(r, 1, true)
                        w.roles.buttons[n].label:SetText(at and (at .. " · " .. Org.ROLE_NAMES[r]) or Org.ROLE_NAMES[r])
                        UI:SetSelected(w.roles.buttons[n], at and true or false)
                    end
                    pickRow(w.prio, c.p)
                end
            end
            headR:SetShown(several); headP:SetShown(several); one:SetShown(several)
            local found = AmazingHub.OrgAlts and not F.IsGuest() and AmazingHub.OrgAlts.Unlinked()
            link:SetShown(found and true or false); linkText:SetShown(found and true or false)
            linkText:SetText(found and "Found on your account and not linked yet: " .. table.concat(found.names, ", ")
                .. ". Linked, they share this sign-up: you say once when you can raid." or "")
            only:SetText(not several and (S.form.r == "T" or S.form.r == "H")
                and "Only one role: you get a raid seat less often. A second role raises your chances." or "")
            pickRow(lead, S.form.lead)
            local member = not F.IsGuest()   -- guests never lead
            leadTitle:SetShown(member)
            leadHint:SetShown(member)
            for _, b in ipairs(lead.buttons) do b:SetShown(member) end
        end
        function p.Layout(w)
            local y = p.Head(w)
            local several = F.Several(S.form)
            if (who:GetText() or "") ~= "" then y = y + who.At(LEFT, y - 6, w) + 6 end
            if several then
                -- name, roles and priority side by side; in a narrow window the priority goes under the roles
                local nameW = w >= 700 and 150 or 110
                local rolesW = w >= 700 and math.min(280, floor((w - nameW) * 0.38)) or w - nameW
                local wide = w >= 700
                headR.At(LEFT + nameW, y, rolesW)
                headP:SetShown(wide)
                if wide then headP.At(LEFT + nameW + rolesW + 16, y, w - nameW - rolesW - 16) end
                y = y + 20
                for i = 1, #F.Chars(S.form) do
                    local r = rows[i]
                    r.name.At(LEFT, y, nameW - 6)
                    r.info.At(LEFT, y + 16, nameW - 6)
                    r.roles.At(LEFT + nameW, y, rolesW)
                    if wide then
                        r.prio.At(LEFT + nameW + rolesW + 16, y, w - nameW - rolesW - 16)
                        y = y + 40
                    else
                        r.prio.At(LEFT + nameW, y + 32, rolesW)
                        y = y + 74
                    end
                end
                y = y + one.At(LEFT, y, w) + 22
            else
                y = y + rows[1].roles.At(LEFT, y, w) + 8
                y = y + math.max(only.At(LEFT, y, w), 14) + 14
            end
            if link:IsShown() then
                y = y + linkText.At(LEFT, y, w) + 6
                link:ClearAllPoints()
                link:SetPoint("TOPLEFT", LEFT, -y)
                y = y + 40
            end
            y = y + leadTitle.At(y)
            y = y + lead.At(LEFT, y, w) + 8
            return y + leadHint.At(LEFT, y, w)
        end
    end

    -- 2. Raids
    do
        local p, f = page("raids", "Which raids, and how often?", "Pick every raid you would go to.")
        local list = {}
        for i, raid in ipairs(Org.RAIDS) do list[i] = { raid.bit, string.format("%s (%d)", raid.name, raid.size), 210 } end
        local raids = choices(f, list, 32, function(bit) F.ToggleRaid(S.form, bit); changed() end)
        local amulet = words(f, "Onyxia's Lair also needs the Drakefire Amulet; the addon cannot check it.", 11, soft())
        local nightTitle = title(f, "How many nights a week at most?")
        local nights = {}
        for i = 1, 7 do nights[i] = { i, tostring(i), 50 } end
        local nightRow = choices(f, nights, 26, function(n) S.form.n = n; changed() end)
        local nightHint = words(f, "You are never planned for more than this, however many days you mark. All your characters together.", 11, soft())
        function p.Refresh()
            for i, raid in ipairs(Org.RAIDS) do UI:SetSelected(raids.buttons[i], F.HasRaid(S.form, raid.bit)) end
            pickRow(nightRow, S.form.n)
        end
        function p.Layout(w)
            local y = p.Head(w)
            y = y + raids.At(LEFT, y, w) + 8
            y = y + amulet.At(LEFT, y, w) + 16
            y = y + nightTitle.At(y)
            y = y + nightRow.At(LEFT, y, w) + 8
            return y + nightHint.At(LEFT, y, w)
        end
    end

    -- 3. My week: the four answers side by side, each with what it does
    do
        local p, f = page("week", "Your usual week")
        local HEAD = { W = { "I want to raid", "You are placed here first" }, C = { "I can raid", "You are placed here too" },
            B = { "Backup only", "Only if somebody drops out" }, N = { "No", "You are never planned" } }
        local heads, days = {}, {}
        for _, s in ipairs(F.STATES) do
            local c = UI.STATE_COLOURS and UI.STATE_COLOURS[s] or { r = 1, g = 1, b = 1 }
            heads[s] = { words(f, HEAD[s][1], 13, c.r, c.g, c.b), words(f, HEAD[s][2], 11, soft()) }
        end
        for i = 1, 7 do
            local d = { name = words(f, "", 13), cells = {} }
            for _, s in ipairs(F.STATES) do
                local b = UI:CreateButton(f, F.SHORT[s], 120, 24)
                b.day, b.choice = i, s
                b:SetScript("OnClick", function() F.SetDay(S.form, i, s); changed() end)
                d.cells[s] = b
            end
            days[i] = d
        end
        local few = words(f, "", 12, gold())
        -- Raid hours (admin, 2026-12-15): one window for all days, server time. They set a raid's start, never a seat.
        local other = UI:CreateCheckbox(f, "I can only raid at other hours")
        other.checkbox.onChanged = function(_, on)
            local cfg = Org.Cfg()
            S.form.h = on and Org.HoursKey(cfg.slotHour, cfg.slotHour + cfg.hours) or nil
            changed()
        end
        local from, to = UI:CreateDropdown(f, 80, 22), UI:CreateDropdown(f, 80, 22)
        local toLabel = UI:CreateText(f, "to", 12)
        local opts = {}
        for i, h in ipairs(Org.DayHours()) do opts[i] = { value = h, text = string.format("%02d:00", h) } end
        from:SetOptions(opts)
        to:SetOptions(opts)
        from.onSelect = function(_, v)
            local _, len = Org.HoursOf(S.form.h)
            S.form.h = Org.HoursKey(v, v + math.max(len or 0, Org.Cfg().hours))
            changed()
        end
        to.onSelect = function(_, v)
            local start = Org.HoursOf(S.form.h)
            if start and start ~= v then S.form.h = Org.HoursKey(start, v) end
            changed()
        end
        local hoursHint = words(f, "", 11, soft())
        function p.Refresh()
            local cfg, Plan = Org.Cfg(), AmazingHub.OrgPlan
            p.sub:SetText("Raids are " .. (Plan and Plan.TimeLabel and Plan.TimeLabel(cfg, nil, true) or "at 20:00 server time")
                .. ". Give every day an answer.")
            local keys, first = Org.WeekKeys(Org.WeekNum(GetServerTime()))
            local gr, gg, gb = gold()
            for i, d in ipairs(days) do
                local now = S.form.w:sub(i, i)
                d.name:SetText(Org.WeekdayName(first + i - 1))
                if now == "?" then d.name:SetTextColor(gr, gg, gb) else d.name:SetTextColor(1, 1, 1) end
                for s, b in pairs(d.cells) do
                    b.label:SetText(s == now and F.SHORT[s] or GREY:format(F.SHORT[s]))
                    UI:SetSelected(b, s == now)
                    UI:SetStateLine(b, s == now and s or nil)
                end
            end
            local answered = not F.Missing(S.form, "week")
            few:SetText(answered and Org.GoodNights({ w = S.form.w }, keys) < 3
                and "With three or more days on Want or Can we can place you much more easily." or "")
            local start, len = Org.HoursOf(S.form.h)
            other.checkbox:SetChecked(start ~= nil)
            from:SetShown(start ~= nil); to:SetShown(start ~= nil); toLabel:SetShown(start ~= nil)
            from:SetValue(start)
            to:SetValue(start and (start + len) % 24 or nil)
            hoursHint:SetText(not start and "" or len < cfg.hours
                and string.format("|cffffd100A raid lasts %d hours: with less than that you rarely fit one.|r", cfg.hours)
                or start < Org.DAY_START and string.format("%02d:00 is after midnight: for Friday that is the night from Friday to Saturday.", start)
                or "Server time, every day you raid. The raid's time is set where most of its members can come.")
        end
        function p.Layout(w)
            local y = p.Head(w)
            local nameW, gap = 52, 6
            local cell = math.min(170, floor((w - nameW - 3 * gap) / 4))
            local low = 0
            for i, s in ipairs(F.STATES) do
                local x = LEFT + nameW + (i - 1) * (cell + gap)
                local h = heads[s][1].At(x + 2, y, cell)
                low = math.max(low, h + 2 + heads[s][2].At(x + 2, y + h + 2, cell - 4))
            end
            y = y + low + 5
            for _, d in ipairs(days) do
                d.name.At(LEFT, y + 5, nameW)
                for i, s in ipairs(F.STATES) do
                    d.cells[s]:ClearAllPoints()
                    d.cells[s]:SetPoint("TOPLEFT", LEFT + nameW + (i - 1) * (cell + gap), -y)
                    d.cells[s]:SetWidth(cell)
                end
                y = y + 27
            end
            y = y + 3 + math.max(few.At(LEFT, y + 3, w), 12) + 6
            other:ClearAllPoints()
            other:SetPoint("TOPLEFT", LEFT, -y)
            local x = w >= 480 and LEFT + 250 or LEFT + 20
            if w < 480 then y = y + 26 end
            for i, o in ipairs({ from, toLabel, to }) do
                o:ClearAllPoints()
                o:SetPoint("TOPLEFT", x + ({ 0, 88, 106 })[i], -y + (o == toLabel and -4 or 2))
            end
            y = y + 28
            return y + hoursHint.At(LEFT, y, w)
        end
    end

    -- 4. Dates
    do
        local p, f = page("dates", "Is anything different in the next weeks?",
            "Holiday, work, a birthday, a free evening? Click the date. The rest stays as in your usual week.")
        p.calendar = F.Calendar(f, panel, function() return S.form end, changed)
        local same = UI:CreateButton(f, "Nothing is different", 180, 26)
        same:SetScript("OnClick", function() S.form.same = true; changed() end)
        function p.Refresh()
            p.calendar.Refresh()
            UI:SetSelected(same, S.form.same and not S.form.d)
            same:SetShown(not S.form.d and S.mode ~= "all")
        end
        function p.Layout(w)
            local y = p.Head(w)
            if S.mode ~= "all" then   -- above the calendar: twelve weeks are longer than the window
                same:ClearAllPoints()
                same:SetPoint("TOPLEFT", LEFT, -y)
                y = y + 32
            end
            return y + p.calendar.Place(LEFT, y, w) + 6
        end
    end

    -- 5. Group: how they like to raid (admin, 2026-12-16) and up to three names (admin, 2026-12-15)
    do
        local p, f = page("group", "Your group", "Both are wishes: they help the planner, they promise nothing. You can skip this page.")
        local styleTitle = title(f, "How do you like to raid?")
        local style = choices(f, { { "C", "Competitive", 130 }, { "R", "Relaxed", 130 }, { "CR", "Both are fine", 130 } }, 26, function(m)
            S.form.m = S.form.m ~= m and m or nil
            changed()
        end)
        local styleHint = words(f, "Players who like the same are put together where it fits.", 11, soft())
        local withTitle = title(f, "Who would you like to raid with?")
        local Pick = AmazingHub.OrgPick
        local names = {}
        for i, field in ipairs(Org.BUDDY_FIELDS) do
            local box = UI:CreateInput(f, 220, 24, { max = Org.NAME_MAX,
                placeholder = i == 1 and "type a guild member's name" or "another one, if you like" })
            local line = UI:CreateText(f, "", 12)
            line:SetPoint("LEFT", box, "RIGHT", 12, 0)
            line:SetJustifyH("LEFT")
            local picker = Pick.Make(f, box, function(name)
                S.form[field] = name
                box:SetText(name)
                box:ClearFocus()
                changed()
            end)
            box:HookScript("OnTextChanged", function(self, user)
                Pick.Describe(line, self:GetText())
                if not user then return end
                S.form[field], S.dirty = self:GetText(), true
                picker.Fill(self:GetText())
            end)
            box:HookScript("OnEditFocusLost", function()   -- after a click on a name has landed
                local function done() picker.Close(); if f:IsVisible() then refresh() end end
                if AmazingHub.Compat and AmazingHub.Compat.After then AmazingHub.Compat.After(0.2, done) else done() end
            end)
            box:HookScript("OnEnterPressed", function(self) picker.TakeFirst(); self:ClearFocus() end)
            names[i] = { box = box, line = line, field = field }
        end
        local withHint = words(f, "Up to three guild members. With more names, each one counts less.", 11, soft())
        p.names = names
        function p.Refresh()
            pickRow(style, S.form.m)
            for _, n in ipairs(names) do
                local with = S.form[n.field] or ""
                if n.box:GetText() ~= with and not n.box:HasFocus() then n.box:SetText(with) end
                Pick.Describe(n.line, with)
            end
        end
        function p.Layout(w)
            local y = p.Head(w)
            y = y + styleTitle.At(y)
            y = y + style.At(LEFT, y, w) + 8
            y = y + styleHint.At(LEFT, y, w) + 16
            y = y + withTitle.At(y)
            for _, n in ipairs(names) do
                n.box:ClearAllPoints()
                n.box:SetPoint("TOPLEFT", LEFT + 2, -y)
                y = y + 30
            end
            p.spare = 60   -- room for the list of names; the buttons may stand in it
            return y + withHint.At(LEFT, y, w) + p.spare
        end
    end

    -- The sign-up in words, a line per step with its "Change": on Check and in the overview.
    local function lines(f, list, mode)
        local rows = {}
        for i, s in ipairs(F.STEPS) do
            for _, want in ipairs(list) do
                if want == s[1] then
                    local r = { key = s[1], name = words(f, s[1] == "week" and "Usual week" or s[1] == "dates" and "Other dates" or s[2], 12, gold()), text = words(f, "", 12) }
                    r.change = UI:CreateButton(f, "Change", 80, 22)
                    r.change:SetScript("OnClick", function() go(mode, i) end)
                    rows[#rows + 1] = r
                end
            end
        end
        function rows.Refresh()
            for _, r in ipairs(rows) do
                r.text:SetText(F.Words(S.form, r.key))
                if r.key == "role" then r.name:SetText(F.Several(S.form) and "Characters" or "Role") end
            end
        end
        function rows.At(y, w)
            for _, r in ipairs(rows) do
                r.name.At(LEFT, y + 5, 96)
                local h = r.text.At(LEFT + 100, y + 5, w - 200)
                r.change:ClearAllPoints()
                r.change:SetPoint("TOPLEFT", w - 84, -y)
                y = y + math.max(26, h + 11)
            end
            return y
        end
        return rows
    end

    -- 6. Check
    do
        local p, f = page("check", "Is this right?", "This is how the planner reads your sign-up.")
        local rows = lines(f, { "role", "raids", "week", "dates", "group" }, "steps")
        local know = title(f, "Good to know")
        local a = words(f, "Seats are given on Friday for the week from Wednesday. On a day with Want or Can you can get a seat, and the raid counts on you.", 12)
        local b = words(f, "If a day changes, change it here before Friday: that is always fine. Cancelling after the raids are set leaves a hole in the group.", 12)
        p.Refresh = rows.Refresh
        function p.Layout(w)
            local y = rows.At(p.Head(w), w) + 14
            y = y + know.At(y)
            y = y + a.At(LEFT, y, w) + 6
            return y + b.At(LEFT, y, w)
        end
    end

    -- The overview of who is signed up
    do
        local p, f = page("view", "Your raid sign-up")
        local all = UI:CreateButton(f, "Go through all steps", 160, 24)
        all:SetScript("OnClick", function() S.form.same = nil; go("steps", 1) end)
        local withdraw = UI:CreateButton(f, "Withdraw", 84, 24)
        withdraw:SetScript("OnClick", askWithdraw)
        local one = UI:CreateButton(f, "All on one page", 124, 24)
        one:SetScript("OnClick", switch)
        local new = words(f, "New: the sign-up goes step by step now. Please go through it once; your answers are filled in.", 12, gold())
        local rows = lines(f, { "role", "raids", "week", "group" }, "one")
        local when = title(f, "My next weeks: click a date to change it")
        p.calendar = F.Calendar(f, panel, function() return S.form end, changed)
        function p.Refresh()
            local _, key = Org.Mine()
            local level, cfg = Org.MyLevel(), Org.Cfg()
            p.sub:SetText((F.Several(S.form) and "For all your characters. " or "For " .. (key and (key:match("^([^-]+)") or key) or "this character") .. ". ") .. Org.StatusLine()
                .. (level < cfg.seatLevel and string.format(" You are seated once you reach level %d.", cfg.seatLevel) or ""))
            new:SetShown(not walked())
            rows.Refresh()
            p.calendar.Refresh()
        end
        function p.Layout(w)
            withdraw:ClearAllPoints()
            withdraw:SetPoint("TOPLEFT", w - 88, -2)
            local allW = w < 590 and 84 or 160   -- beside the title in a narrow window too
            all.label:SetText(allW == 84 and "All steps" or "Go through all steps")
            all:SetWidth(allW)
            all:ClearAllPoints()
            all:SetPoint("TOPLEFT", w - 94 - allW, -2)
            one:ClearAllPoints()
            one:SetPoint("TOPLEFT", w - 224 - allW, -2)
            local y = p.Head(w)
            if not walked() then y = y + new.At(LEFT, y, w) + 8 end
            y = rows.At(y, w) + 8
            y = y + when.At(y)
            return y + p.calendar.Place(LEFT, y, w) + 6
        end
    end

    ------------------------------------------------------------------
    -- Saving and moving on
    ------------------------------------------------------------------
    local function save()
        for _, n in ipairs(pages.group.names) do n.box:ClearFocus() end
        local full = S.mode == "steps" or S.mode == "all"
        local rec, why = Org.Save(S.form)
        if not rec then S.note = why; refresh(); return end
        if full then walked(true) end
        F.KeepDraft(nil)
        S.form, S.dirty = formOf(rec), nil
        go("view")
    end
    -- The page is left, the window closed or the game ended with changes not saved (admin, 2026-12-28: "if people close
    -- the ui to early that it saves the settings either way"). Who is signed up: they are saved. A first sign-up: saved
    -- when the last page was open with everything answered, else kept as a draft for next time.
    local function leave()
        local rec = Org.Mine()
        local signed = rec and not rec.off
        if not S.dirty or rec and S.form.at ~= rec.at and Org.FromElsewhere(rec) then return end
        local last = S.mode == "steps" and S.step == #F.STEPS or S.mode == "all"
        local ready = signed or last
        for _, s in ipairs(F.STEPS) do
            -- "Go through all steps" asks for the dates again; the ones saved stand. The one page never asks for them
            if F.Missing(S.form, s[1]) and not ((signed or S.mode == "all") and s[1] == "dates") then ready = false end
        end
        local new = ready and Org.Save(S.form)
        if new then
            if last then walked(true) end
            F.KeepDraft(nil)
            S.form, S.dirty, S.mode = formOf(new), nil, fits("view")
            S.note = signed and "Your changes were saved when you left the page." or "Your sign-up was saved when you left the page."
        elseif not signed then
            F.KeepDraft(S.form)
        end
    end
    local function current() return S.mode == "view" and "view" or S.mode == "all" and ONE[1] or F.STEPS[S.step][1] end
    left:SetScript("OnClick", function()
        if S.mode == "view" or S.mode == "all" then
            local _, why = Org.StillRight()
            S.note = why
            refresh()
        elseif S.mode == "one" or S.step == 1 then
            S.form, S.dirty = formOf((Org.Mine())), nil
            go("view")
        else
            go("steps", S.step - 1)
        end
    end)
    right:SetScript("OnClick", function()
        if S.mode == "steps" and S.step < #F.STEPS then
            if F.Missing(S.form, current()) then refresh() else go("steps", S.step + 1) end   -- refresh: says what is missing
        else
            save()
        end
    end)
    undo:SetScript("OnClick", function()
        S.form, S.dirty, S.note = formOf((Org.Mine())), nil, nil
        closeMenus()
        refresh()
    end)

    -- What the window's width allows; then the page's own layout.
    local closed = words(panel, "", 12)
    local function layout()
        local barW = bar:GetWidth() or 0
        local step = math.min(118, floor(((barW > 200 and barW or 700) + 6) / #chips))
        for i, b in ipairs(chips) do
            b:ClearAllPoints()
            b:SetPoint("LEFT", (i - 1) * step, 0)
            b:SetWidth(step - 6)
        end
        local w = (content:GetWidth() or 0) - LEFT - 6
        if w < 200 then w = 860 end   -- not laid out yet
        local p, height = pages[current()], 0
        if S.mode == "all" then   -- under each other
            for _, key in ipairs(ONE) do
                p = pages[key]
                p.Put(height)
                height = height + p.Layout(w) + (key == ONE[#ONE] and 8 or 30)
            end
        else
            p.Put(0)
            height = p.Layout(w) + 8
        end
        content:SetHeight(height)
        placeFoot(S.mode == "steps" and BAR_H + 8 or 6, height - (p.spare or 0) + 6)
    end

    function refresh()
        local rec = Org.Mine()
        -- an officer or the website changed it meanwhile, or the reminder saved it: the page shows what counts now
        if rec and S.form.at ~= rec.at and (Org.FromElsewhere(rec) or not S.dirty) then
            S.form, S.dirty = formOf(rec), nil
            S.mode, S.step = fits(rec.off and "steps" or "view"), 1
        end
        -- the guild's list or a link arrived after the form was made
        if AmazingHub.OrgAlts and not F.IsGuest() and not F.Several(S.form) then
            S.form.others = AmazingHub.OrgAlts.Others()
            if #S.form.others > 0 then S.form.p = S.form.p or 1 end
        end
        local signed = rec and not rec.off
        if (S.mode == "view" or S.mode == "one") and not signed then S.mode, S.step = "steps", 1 end
        local cfg, level = Org.Cfg(), Org.MyLevel()
        local open = level >= cfg.minLevel
        closed:SetText(open and "" or string.format("Sign-up opens at level %d. You are level %d.", cfg.minLevel, level))
        closed.At(LEFT, 8, 600)
        scroll:SetShown(open)
        foot:SetShown(open)
        bar:SetShown(open and S.mode == "steps")
        if not open then return end
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", 0, -(S.mode == "steps" and BAR_H + 8 or 6))
        scroll:SetPoint("BOTTOMRIGHT", -(UI.SCROLL_GUTTER or 26), FOOT_H + 2)

        local now, all = current(), S.mode == "all"
        for key, p in pairs(pages) do p.frame:SetShown(not all and key == now) end
        for _, key in ipairs(all and ONE or { now }) do
            pages[key].frame:Show()
            pages[key].Refresh()
        end
        flip:SetShown(all or S.mode == "steps")
        flip.label:SetText(all and "Step by step" or "All on one page")
        away:SetShown(all and signed or false)
        local reach = F.FirstOpen(S.form) or #F.STEPS
        for i, b in ipairs(chips) do
            local name = i .. "  " .. (i == 1 and F.Several(S.form) and "Characters" or F.STEPS[i][2])
            b.label:SetText(i == S.step and name or i <= reach and F.Paint("W", name) or GREY:format(name))
            UI:SetSelected(b, i == S.step)
        end

        local missing = S.mode ~= "view" and F.Missing(S.form, now) or nil
        if all then
            missing = nil
            for _, key in ipairs(ONE) do missing = missing or key ~= "dates" and F.Missing(S.form, key) or nil end
        end
        if S.mode == "steps" and now == "check" then missing = select(2, F.FirstOpen(S.form)) end
        local due = signed and GetServerTime() - (rec.ok or rec.at) > 86400
        right.label:SetText(S.mode == "steps" and S.step < #F.STEPS and "Next" or signed and "Save" or "Sign up")
        local home = S.mode == "view" or all and signed   -- nothing to save until something changes
        right:SetShown(not home or S.dirty or false)
        right:SetEnabled(not missing)
        if UI.SetButtonVariant then UI:SetButtonVariant(right, missing and "secondary" or "primary") end
        left.label:SetText(home and "Still right" or (S.mode == "one" or S.step == 1) and "Cancel" or "Back")
        left:SetShown(home and due and not S.dirty or S.mode == "one" or S.mode == "steps" and (S.step > 1 or signed) or false)
        undo:SetShown(home and S.dirty or false)
        hint:SetText(S.note or missing or home and S.dirty and "Not saved yet." or "")
        layout()
    end

    -- On the panel, not on the scroll frame: MakeResponsive would take over the handler that keeps its child's width.
    if UI.MakeResponsive then UI:MakeResponsive(panel, refresh) end
    panel:HookScript("OnShow", function() AmazingHub:SafeCall(refresh) end)
    panel:HookScript("OnHide", function() closeMenus(); AmazingHub:SafeCall(leave) end)
    local Compat = AmazingHub.Compat
    if Compat and Compat.RegisterEvent then   -- /reload and logging out hide nothing
        local out = CreateFrame("Frame")
        Compat.RegisterEvent(out, "PLAYER_LOGOUT")
        out:SetScript("OnEvent", function() AmazingHub:SafeCall(leave) end)
    end
    AmazingHub:SafeCall(refresh)
    S.go, S.pages, S.panel, S.leave = go, pages, panel, leave
    Steps.S = S
    return refresh
end

return Steps
