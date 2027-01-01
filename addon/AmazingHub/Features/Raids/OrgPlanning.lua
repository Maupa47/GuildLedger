----------------------------------------------------------------------
-- Amazing Hub - Raids > Planning, first half (Amazing Forever Guild Pack; our own file)
-- docs/dev/archive/organisation-instructions.md section 9 "Planning", phase O3: the week to plan, the pool in numbers
-- and its bottleneck, nights against roles, the officers' settings, and the list of sign-ups with approving
-- leads. Since 0.13.0 (admin, 2026-12-16) each member's sign-up has "Edit" (the form of OrgPanel.lua) and "Remove"
-- (OrgFix.lua). Propose, the draft and Publish follow in O4. Officers only. Data: Org.lua; numbers: OrgPool.lua.
----------------------------------------------------------------------
local UI = AmazingHub.UI
local C = AmazingHub.Colors or {}
local Org = AmazingHub.Org
local Pool = AmazingHub.OrgPool

local function colour(name, r, g, b)
    local c = C[name]
    if type(c) == "table" then return c.r, c.g, c.b end
    return r, g, b
end

local LEFT, ROW_H = 4, 20
local ROLE_SHORT = { T = "Tank", H = "Heal", D = "Dmg" }

-- The settings form: { key, label } per section; switches apart.
local SETTINGS = {
    { "Sign-up and times", {
        { "minLevel", "Sign-up from level" }, { "seatLevel", "Seated from level" },
        { "staleDays", "A sign-up counts for (days since confirmed)" }, { "seenDays", "… and since last seen (days)" },
        { "remindDays", "Ask \"still right?\" every (days, 0 = never)" }, { "slotHour", "Raids start at (hour, server time)" },
        { "slotMinute", "… and minute" }, { "hours", "Raids last (hours)" } } },
    { "Seats per raid", {
        { "t10min", "10: tanks at least" }, { "t10max", "10: tanks at most" }, { "h10", "10: healers" },
        { "t20min", "20: tanks at least" }, { "t20max", "20: tanks at most" }, { "h20", "20: healers" },
        { "t40min", "40: tanks at least" }, { "t40max", "40: tanks at most" }, { "h40", "40: healers" },
        { "fill10", "10: seats from the guild at least (%)" }, { "fill20", "20: seats from the guild at least (%)" },
        { "fill40", "40: seats from the guild at least (%)" } } },
    { "The solver's weights", {
        { "w_want", "Seated on a \"want\" night" }, { "w_can", "Seated on a \"can\" night" },
        { "w_role1", "First role" }, { "w_role2", "Second role" }, { "w_role3", "Third role" },
        { "w_prio1", "Character: first choice" }, { "w_prio2", "Character: also good" },
        { "w_prio3", "Character: only if needed" },
        { "w_satout", "Sat out last week" }, { "w_buddy", "The person they asked for is in the raid" },
        { "classCut", "Classes a 10 should have" },
        { "w_class_missing", "A new class in a 10 below that" }, { "w_class_extra", "A new class in a 10 above that" },
        { "w_scarce", "Taken off for: a tank or healer used as damage while short" },
        { "w_seat_missing", "Taken off for: an empty healer seat" },
        { "w_tank_missing", "Taken off for: an empty tank seat" },
        { "w_reliable", "Taken off for: declines and no-shows (0 = off)" },
        { "w_style", "Competitive or relaxed players together" }, { "tries", "Tries per proposal" } } },
}
local SWITCHES = {
    { "second10", "A second night for an unfinished 10" }, { "second20", "A second night for an unfinished 20" },
    { "second40", "A second night for an unfinished 40" },
    { "showCores", "Show the old Cores sub-tab and Core Sign-up (after /reload)" },
    { "showRaiders", "Show the old Raiders sub-tab (after /reload)" },
}

-- The same lists in Settings > Officers (Features/Pack/OfficerSettings.lua).
AmazingHub.OrgSettings = { groups = SETTINGS, switches = SWITCHES }

local function dateLabel(days)
    local _, m, d = Org.CivilFromDays(days)
    return string.format("%s %02d.%02d", Org.WeekdayName(days), d, m)
end

AmazingHub.Dialogs = AmazingHub.Dialogs or {}
AmazingHub.Dialogs.AMAZINGHUB_ORG_REMOVE = {
    text = "%s", button1 = "Remove", button2 = "Cancel",
    OnAccept = function(_, data) if data and data.go then data.go() end end,
}

function AmazingHub:CreateOrgPlanning(frame)
    local scroll, content = UI:CreateScrollFrame(frame, "AmazingHubOrgPlanScroll")
    scroll:SetPoint("TOPLEFT", 0, -UI.GAP)
    scroll:SetPoint("BOTTOMRIGHT", -(UI.SCROLL_GUTTER or 26), 4)
    if UI.BindScrollChildWidth then UI:BindScrollChildWidth(scroll, content) end

    local y = 0
    local refresh
    local function text(str, size, r, g, b, x, w)
        local fs = UI:CreateText(content, str or "", size or 12, r, g, b)
        fs:SetJustifyH("LEFT")
        fs:SetPoint("TOPLEFT", x or LEFT, -y)
        fs:SetWidth(w or 720)
        return fs
    end
    local function section(str, first)
        local t = UI:CreateSectionTitle(content, str, first)
        t:SetPoint("TOPLEFT", LEFT, -y)
        y = y + 24
        return t
    end

    -- The week to plan: this one or the next (default: the next raid week).
    local week = nil
    section("Planning", true)
    local weekBtns = {}
    for i, k in ipairs({ "this", "next" }) do
        local b = UI:CreateButton(content, "", 200, 22)
        b:SetPoint("TOPLEFT", LEFT + (i - 1) * 206, -y)
        b:SetScript("OnClick", function(self) week = self.week; refresh() end)
        weekBtns[k] = b
    end
    y = y + 28
    text("Times are server time. Draft proposes and publishes the raids.", 11, colour("label", 0.7, 0.7, 0.7))
    y = y + 24

    -- The pool in numbers.
    section("The pool")
    local numbers = {}
    for i = 1, 5 do numbers[i] = text(""); y = y + 18 end
    local bottleneck = text("", 13, colour("gold", 1, 0.82, 0))
    y = y + 28

    -- Nights against roles.
    section("Nights against roles (want and can; backup only apart)")
    local COLS = { { "Night", 110 }, { "Want", 60 }, { "Can", 60 }, { "Backup", 70 }, { "Tank", 60 }, { "Heal", 60 }, { "Damage", 70 } }
    local x = LEFT
    for _, c in ipairs(COLS) do
        local h = UI:CreateHeaderText(content, c[1])
        h:SetPoint("TOPLEFT", x, -y)
        x = x + c[2]
    end
    y = y + 16
    local cells = {}
    for row = 1, 7 do
        cells[row] = {}
        x = LEFT
        for col, c in ipairs(COLS) do
            cells[row][col] = text("", 12, nil, nil, nil, x, c[2])
            x = x + c[2]
        end
        y = y + 18
    end
    y = y + 12

    -- Settings (officers write them; every client receives them).
    section("Settings")
    local inputs, dirty = {}, false
    for _, group in ipairs(SETTINGS) do
        text(group[1], 12, colour("label", 0.7, 0.7, 0.7))
        y = y + 18
        for i, item in ipairs(group[2]) do
            local col = (i - 1) % 2
            local lx = LEFT + col * 370
            local label = text(item[2], 11, nil, nil, nil, lx, 290)
            local box = UI:CreateInput(content, 50, 20, { max = 4 })
            box:SetPoint("LEFT", label, "LEFT", 296, 0)
            box:HookScript("OnTextChanged", function(_, user) if user then dirty = true end end)
            inputs[item[1]] = box
            if col == 1 or i == #group[2] then y = y + 24 end
        end
        y = y + 6
    end
    local switches = {}
    for _, item in ipairs(SWITCHES) do
        local cb = UI:CreateCheckbox(content, item[2])
        cb:SetPoint("TOPLEFT", LEFT, -y)
        cb.checkbox.onChanged = function() dirty = true end
        switches[item[1]] = cb
        y = y + 22
    end
    y = y + 6
    local saveCfg = UI:CreateButton(content, "Save settings", 130, 24)
    saveCfg:SetPoint("TOPLEFT", LEFT, -y)
    local undoCfg = UI:CreateButton(content, "Undo changes", 130, 24)
    undoCfg:SetPoint("LEFT", saveCfg, "RIGHT", 8, 0)
    y = y + 30
    local cfgLine = text("", 11, colour("label", 0.7, 0.7, 0.7))
    y = y + 18
    local cfgNote = text("", 12, colour("gold", 1, 0.82, 0))
    y = y + 28

    local function fillSettings()
        local cfg = Org.Cfg()
        for k, box in pairs(inputs) do box:SetText(tostring(cfg[k])) end
        for k, cb in pairs(switches) do cb.checkbox:SetChecked(cfg[k] and true or false) end
        dirty = false
    end
    saveCfg:SetScript("OnClick", function()
        local values = {}
        for k, box in pairs(inputs) do
            local v = tonumber(box:GetText())
            if v == nil then cfgNote:SetText("\"" .. k .. "\" is not a number."); return end
            values[k] = v
        end
        for k, cb in pairs(switches) do values[k] = cb.checkbox:GetChecked() and true or false end
        local doc, why = Org.SetCfg(values)
        cfgNote:SetText(doc and "Saved and sent to the guild." or why or "")
        if doc then dirty = false end
        refresh()
    end)
    undoCfg:SetScript("OnClick", function() fillSettings(); cfgNote:SetText(""); refresh() end)

    -- The list of sign-ups.
    section("Sign-ups")
    local filter = UI:CreateInput(content, 180, 22, { max = 40, placeholder = "filter by name" })
    filter:SetPoint("TOPLEFT", LEFT, -y)
    filter:HookScript("OnTextChanged", function() if refresh then refresh() end end)
    local leadsOnly = UI:CreateCheckbox(content, "Lead offers only")
    leadsOnly:SetPoint("TOPLEFT", LEFT + 200, -y + 1)
    leadsOnly.checkbox.onChanged = function() refresh() end
    y = y + 26
    local listNote = text("", 12, colour("gold", 1, 0.82, 0))
    y = y + 20
    -- The lead button sits before Status, and Status takes the rest of the width on one line (admin, 2026-12-15: the
    -- status ran into the next rows); BUTTON_COL is the button's place, STATUS_COL the last column. Edit and Remove
    -- (EDIT_COL) stand beside the name, in sight in a narrow window too.
    local LCOLS = { { "Name", 130 }, { "", 108 }, { "Class", 66 }, { "Roles", 108 }, { "Raids", 64 }, { "Nights", 45 },
        { "Week", 75 }, { "", 112 }, { "Status", 220 } }
    local EDIT_COL, BUTTON_COL, STATUS_COL = 2, 8, 9
    x = LEFT
    for _, c in ipairs(LCOLS) do
        local h = UI:CreateHeaderText(content, c[1])
        h:SetPoint("TOPLEFT", x, -y)
        x = x + c[2]
    end
    y = y + 18
    local listTop = y
    local rows = {}
    local function row(i)
        local r = rows[i]
        if r then return r end
        r = { cells = {} }
        local cx = LEFT
        for col, c in ipairs(LCOLS) do
            local fs = UI:CreateText(content, "", 11)
            fs:SetJustifyH("LEFT")
            fs:SetWidth(c[2] - 4)
            if col == STATUS_COL and fs.SetWordWrap then fs:SetWordWrap(false) end   -- one line; "…" when too long
            r.cells[col] = fs
            fs.x = cx
            if col == BUTTON_COL then r.buttonX = cx elseif col == EDIT_COL then r.editX = cx end
            cx = cx + c[2]
        end
        r.edit = UI:CreateButton(content, "Edit", 40, 18)
        r.edit:SetScript("OnClick", function(btn)
            local panel = AmazingHub.OrgPanelFrame
            if btn.key and panel and panel.EditSignup then panel.EditSignup(btn.key) end
        end)
        r.remove = UI:CreateButton(content, "Remove", 60, 18)
        r.remove:SetScript("OnClick", function(btn)
            local key = btn.key
            if not key then return end
            local name = key:match("^([^-]+)") or key
            AmazingHub:ShowDialog("AMAZINGHUB_ORG_REMOVE", "Take " .. name .. " off the raid sign-up?\nThey see that you did it, and "
                .. "can sign up again.", nil, { go = function()
                local rec, held = AmazingHub.OrgFix.Remove(key)
                if not rec then listNote:SetText(held or "")
                else
                    listNote:SetText(name .. " is off the sign-up." .. (#held > 0 and (" Still in the published plan: "
                        .. table.concat(held, ", ") .. ". Change it in Draft.") or ""))
                end
                refresh()
            end })
        end)
        r.button = UI:CreateButton(content, "Approve lead", 108, 18)
        r.button.x = r.buttonX
        r.button:SetScript("OnClick", function(self)
            if self.key then
                local _, why
                if self.guest then _, why = Org.SetGuest(self.key, self.approve)
                else _, why = Org.SetLead(self.key, self.approve) end
                if why then listNote:SetText(why) end
                refresh()
            end
        end)
        rows[i] = r
        return r
    end
    local empty = text("", 12, colour("label", 0.7, 0.7, 0.7))

    function refresh()
        local now = type(GetServerTime) == "function" and GetServerTime() or time()
        local thisWeek = Org.WeekNum(now)
        week = week or (thisWeek + 1)
        local panel = AmazingHub.OrgPanelFrame
        if panel and type(panel.planningNote) == "string" then listNote:SetText(panel.planningNote); panel.planningNote = nil end
        for k, b in pairs(weekBtns) do
            local n = (k == "this") and thisWeek or (thisWeek + 1)
            b.week = n
            b.label:SetText((k == "this" and "This week, from " or "Next week, from ") .. dateLabel(Org.WeekFirstDay(n)))
            UI:SetSelected(b, n == week)
        end
        local cfg = Org.Cfg()
        local keys, first = Org.WeekKeys(week)
        local db = Org.DB() or { signups = {} }
        local built = Pool.Build(db.signups, Org.Roster(), AmazingHub.db and AmazingHub.db.members, Org.Leads(), cfg, keys, now,
            Org.Guests(), AmazingHub.OrgAlts and AmazingHub.OrgAlts.Links())
        local n = Pool.Numbers(built, cfg)

        numbers[1]:SetText(string.format("Signed up: %d. Not counted: %d stale, %d below level %d, %d withdrawn, %d gone from the guild.",
            n.signed, n.stale, n.low, cfg.minLevel, built.withdrawn, #built.gone))
        numbers[2]:SetText(string.format("Signed up below level %d (planning only): %d. Guests: %d accepted, %d waiting.",
            cfg.seatLevel, n.below, #built.guests, #built.waiting))
        numbers[3]:SetText(string.format("First role: %d tank, %d healer, %d damage. Can tank: %d. Can heal: %d.",
            n.first.T, n.first.H, n.first.D, n.tank, n.heal))
        numbers[4]:SetText(string.format("Approved leads: %d. Reserve leads: %d. Offered to lead, not approved yet: %d.", n.leads, n.reserve, n.offered))
        numbers[5]:SetText(string.format("Want the 10: %d. The 20: %d. The 40: %d. Like it competitive: %d. Relaxed: %d.",
            n.wants[10], n.wants[20], n.wants[40], n.competitive, n.relaxed))
        bottleneck:SetText(n.line)

        local nights = Pool.Nights(built.pool, cfg)
        for i = 1, 7 do
            local r = nights[i]
            local vals = { dateLabel(first + i - 1), r.W, r.C, r.B, r.T, r.H, r.D }
            for col = 1, 7 do cells[i][col]:SetText(tostring(vals[col])) end
        end

        if not dirty then fillSettings() end
        local doc = db.cfgDoc
        cfgLine:SetText(type(doc) == "table"
            and string.format("Settings version %d, by %s.", doc.rev or 0, tostring(doc.by))
            or "The pack's own settings: no officer changed them yet.")

        -- the list: the pool and the stale sign-ups
        local entries = {}
        for _, p in ipairs(built.pool) do
            local status = (type(p.level) == "number" and p.level < cfg.seatLevel) and ("level " .. p.level) or ""
            entries[#entries + 1] = { key = p.id, name = p.name, cls = p.cls, rec = p.rec, week = p.avail, status = status,
                offered = p.offered, reserve = p.reserve, approved = Org.Leads()[p.id] and true or false,
                prio = p.several and p.prio or nil, player = p.several and p.player ~= p.id and p.player or nil }
        end
        for _, g in ipairs(built.guests) do
            entries[#entries + 1] = { key = g.id, name = g.name, cls = g.cls, rec = g.rec, week = g.avail, guest = "accepted",
                status = (g.level or 0) < cfg.seatLevel and ("guest, level " .. tostring(g.level)) or "guest" }
        end
        for _, g in ipairs(built.waiting) do
            entries[#entries + 1] = { key = g.id, name = g.name, cls = g.cls, rec = g.rec, week = g.avail, guest = "waiting",
                status = string.format("guest, waiting (level %s)", tostring(g.level)) }
        end
        for _, s in ipairs(built.stale) do
            local w = ""
            for i = 1, 7 do w = w .. Org.StateOn(s.rec, i, keys[i]) end
            entries[#entries + 1] = { key = s.key, name = s.name, cls = "", rec = s.rec, week = w, status = s.why, guest = s.guest and "accepted" or nil,
                offered = s.rec.l and true or false, reserve = s.rec.e == true, approved = Org.Leads()[s.key] and true or false }
        end
        table.sort(entries, function(a, b)   -- guests who wait for an answer first
            if (a.guest == "waiting") ~= (b.guest == "waiting") then return a.guest == "waiting" end
            return a.name < b.name
        end)
        entries = Pool.Filter(entries, filter:GetText(), leadsOnly.checkbox:GetChecked())

        local yy = listTop
        for i, e in ipairs(entries) do
            local r = row(i)
            local roles = {}
            for j = 1, #e.rec.r do roles[j] = ROLE_SHORT[e.rec.r:sub(j, j)] end
            local sizes = Pool.sizesOf(e.rec.s)
            local lead = e.approved and (e.offered and "lead" or "lead (offer withdrawn)") or (e.offered and "offers to lead" or e.reserve and "reserve lead" or "")
            local status = e.status ~= "" and (lead ~= "" and (e.status .. ", " .. lead) or e.status) or lead
            local Night = AmazingHub.OrgNight
            local counts = Night and Night.Line(e.key) or ""
            if counts ~= "" then status = status ~= "" and (status .. "; " .. counts) or counts end
            local signed = Org.SignedAt(e.rec)
            if signed then
                local _, mo, dy = Org.CivilFromDays(math.floor(signed / 86400))
                local since = string.format("signed up %02d.%02d", dy, mo)
                status = status ~= "" and (since .. "; " .. status) or since
            end
            local style = Org.StyleOf(e.rec)
            if style then status = Org.STYLES[style] .. "; " .. status end
            if e.prio then   -- one of several characters of a player
                status = AmazingHub.OrgAlts.NAMES[e.prio]:lower() .. (e.player and ", alt of " .. (e.player:match("^([^-]+)") or e.player) or "")
                    .. "; " .. status
            end
            if e.rec.x then status = status .. "; changed by " .. e.rec.x end
            if e.rec.web then status = status .. "; from the website" end
            local vals = { e.name, "", e.cls, table.concat(roles, " > "), table.concat(sizes, ", "), tostring(e.rec.n), e.week, "", status }
            local cw = content.GetWidth and content:GetWidth()
            for col, fs in ipairs(r.cells) do
                fs:ClearAllPoints()
                fs:SetPoint("TOPLEFT", fs.x, -yy)
                if col == STATUS_COL and type(cw) == "number" and cw > fs.x + 200 then fs:SetWidth(cw - fs.x - 8) end
                fs:SetText(vals[col])
                fs:Show()
            end
            r.edit.key, r.remove.key = e.key, e.key
            r.edit:ClearAllPoints(); r.edit:SetPoint("TOPLEFT", r.editX, -yy + 2)
            r.remove:ClearAllPoints(); r.remove:SetPoint("TOPLEFT", r.editX + 43, -yy + 2)
            r.edit:SetShown(e.guest == nil); r.remove:SetShown(e.guest == nil)   -- a guest's is their own (OrgFix.lua)
            r.button:ClearAllPoints()
            r.button:SetPoint("TOPLEFT", r.button.x, -yy + 2)
            r.button.key = e.key
            r.button.guest = e.guest ~= nil
            if e.guest == "waiting" then
                r.button.label:SetText("Accept guest"); r.button.approve = true; r.button:Show()
            elseif e.guest then
                r.button.label:SetText("Remove guest"); r.button.approve = false; r.button:Show()
            elseif e.approved then
                r.button.label:SetText("Remove lead"); r.button.approve = false; r.button:Show()
            elseif e.offered then
                r.button.label:SetText("Approve lead"); r.button.approve = true; r.button:Show()
            else
                r.button:Hide()
            end
            yy = yy + ROW_H
        end
        for i = #entries + 1, #rows do
            for _, fs in ipairs(rows[i].cells) do fs:Hide() end
            rows[i].button:Hide(); rows[i].edit:Hide(); rows[i].remove:Hide()
        end
        empty:ClearAllPoints()
        empty:SetPoint("TOPLEFT", LEFT, -yy)
        empty:SetText(#entries == 0 and "No sign-ups to show." or "")
        content:SetHeight(yy + 30)
    end

    frame:HookScript("OnShow", function() AmazingHub:SafeCall(refresh) end)
    return refresh
end
