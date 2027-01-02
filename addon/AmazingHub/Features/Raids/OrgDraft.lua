----------------------------------------------------------------------
-- Amazing Hub - Raids > Draft (Amazing Forever Guild Pack; our own file, not upstream)
-- docs/dev/archive/organisation-instructions.md section 9 "Planning", phase O4: Propose (fresh or keep groups), the
-- draft as raid cards, every seat a menu (replace, role, pin, take out, move, swap), Add per role, Add a raid (a group
-- or a second night by hand: OrgEdit.lua, admin 2026-12-16), a raid's night and its pin, its time, what
-- breaks a rule marked and named, the raiders without a raid and why, Publish after one confirmation.
-- Officers only. Logic: OrgPlan.lua; the solver: OrgSolver.lua.
----------------------------------------------------------------------
local UI = AmazingHub.UI
local C = AmazingHub.Colors or {}
local Org, Plan, Pool, Solver = AmazingHub.Org, AmazingHub.OrgPlan, AmazingHub.OrgPool, AmazingHub.OrgSolver

local function colour(name, r, g, b)
    local c = C[name]
    if type(c) == "table" then return c.r, c.g, c.b end
    return r, g, b
end

local LEFT, CARD_W, ROW_H = 4, 260, 20
local LIST_W = 340   -- the open lists: a name, its answer and its other roles
local BUDGET = 15   -- ms of solving per frame
local ROLE_LETTER = { T = "T", H = "H", D = "D" }

local function now() return type(GetServerTime) == "function" and GetServerTime() or time() end
local function ms() return type(debugprofilestop) == "function" and debugprofilestop() or 0 end
local function dateLabel(days)
    local _, m, d = Org.CivilFromDays(days)
    return string.format("%s %02d.%02d", Org.WeekdayName(days), d, m)
end

-- The pool for a week, with "sat out last week" (decision 15).
local function poolFor(week)
    local cfg = Org.Cfg()
    local keys = Org.WeekKeys(week)
    local o = Org.DB() or { signups = {} }
    local links = AmazingHub.OrgAlts and AmazingHub.OrgAlts.Links() or {}
    local built = Pool.Build(o.signups, Org.Roster(), AmazingHub.db and AmazingHub.db.members, Org.Leads(), cfg, keys, now(), Org.Guests(), links)
    -- who sat out is a player, whichever character the plan named
    local sat, player = Plan.SatOut(week), {}
    for key in pairs(sat) do player[links[key] or key] = true end
    local St = AmazingHub.OrgStrikes   -- declines and no-shows, by player (admin, 2026-12-26); 0 = the weight is off
    local LP = AmazingHub.LootPack
    local by = St and cfg.w_reliable > 0 and St.Now() or {}
    for _, p in ipairs(built.pool) do
        p.satout = player[p.player] or false
        local s = by[LP and LP.Owner and LP.Owner(p.id) or p.id]
        p.strikes = s and s.strikes or 0
        p.unreliable = s and s.strikes > 0 and St.Line(s) or nil
    end
    return built, cfg
end
Plan.PoolFor = poolFor

-- Propose: the solver over frames, then the draft (pins kept). done(draft) when finished.
function Plan.Propose(week, mode, done, progress)
    local built, cfg = poolFor(week)
    local o = Plan.DB()
    local old = o and o.drafts[week]
    local input = Pool.SolverSettings(cfg)
    local closed = Plan.Closed(week)
    input.players = Plan.WithoutClosed(built.pool, closed)
    input.mode = mode
    input.last = mode == "keep" and Plan.LastForSolver(week) or nil
    input.pins = Plan.SolverPins(old)
    local kept = Plan.ApplyLocks(input, old)   -- raids kept whole (admin, 2026-12-15)
    input.seed = week
    local run = Solver.Start(input)
    local function step()
        local t = ms()
        local finished = run:Step(function() return ms() - t > BUDGET end)
        if progress then progress(run.done, run.total) end
        if not finished and C_Timer and C_Timer.After then C_Timer.After(0, step); return end
        if not finished then while not run:Step() do end end
        local draft = Plan.FromResult(Plan.Renumber(run:Result(), kept), week, mode)
        draft.pins = old and old.pins or nil
        -- raids kept whole come back as they were (admin, 2026-12-15); the solver planned around them
        for _, raid in ipairs(old and old.raids or {}) do
            if raid.lock and not Plan.RaidOf(draft, raid.id) then table.insert(draft.raids, Plan.Copy(raid)) end
        end
        Plan.SortRaids(draft.raids)
        for _, raid in ipairs(draft.raids) do
            local before = old and Plan.RaidOf(old, raid.id)
            if before and before.pin and before.night == raid.night then raid.pin = true end
            if before and before.fix == "hand" and before.night == raid.night then raid.fix, raid.st = "hand", before.st end
            for _, s in ipairs(raid.seats) do
                if draft.pins and draft.pins[raid.id .. "|" .. s.k] then s.pin = true end
            end
        end
        Plan.FillGuests(draft, Plan.WithoutClosed(built.guests, closed), cfg)
        local byId = {}
        for _, p in ipairs(built.all) do byId[p.id] = p end
        Plan.SetWindows(draft, byId, cfg)
        if o then o.drafts[week] = draft end
        if done then done(draft) end
    end
    step()
end

AmazingHub.Dialogs = AmazingHub.Dialogs or {}
AmazingHub.Dialogs.AMAZINGHUB_ORG_PUBLISH = {
    text = "%s", button1 = "Publish", button2 = "Cancel",
    OnAccept = function(_, data) if data and data.go then data.go() end end,
}

function AmazingHub:CreateOrgDraft(frame)
    local scroll, content = UI:CreateScrollFrame(frame, "AmazingHubOrgDraftScroll")
    scroll:SetPoint("TOPLEFT", 0, -UI.GAP)
    scroll:SetPoint("BOTTOMRIGHT", -(UI.SCROLL_GUTTER or 26), 4)
    if UI.BindScrollChildWidth then UI:BindScrollChildWidth(scroll, content) end
    local refresh
    local week, mode, busy, note = nil, "fresh", false, ""

    local y = 0
    local function text(str, size, r, g, b, x, w)
        local fs = UI:CreateText(content, str or "", size or 12, r, g, b)
        fs:SetJustifyH("LEFT")
        fs:SetPoint("TOPLEFT", x or LEFT, -y)
        fs:SetWidth(w or 760)
        return fs
    end
    local head = UI:CreateSectionTitle(content, "Draft", true)
    head:SetPoint("TOPLEFT", LEFT, -y)
    y = y + 24
    local weekBtns = {}
    for i, k in ipairs({ "this", "next" }) do
        local b = UI:CreateButton(content, "", 200, 22)
        b:SetPoint("TOPLEFT", LEFT + (i - 1) * 206, -y)
        b:SetScript("OnClick", function(self) week = self.week; note = ""; refresh() end)
        weekBtns[k] = b
    end
    y = y + 28
    local modeBtns = {}
    for i, m in ipairs({ { "fresh", "Fresh: everything anew" }, { "keep", "Keep groups: fill the holes" } }) do
        local b = UI:CreateButton(content, m[2], 200, 22)
        b:SetPoint("TOPLEFT", LEFT + (i - 1) * 206, -y)
        b:SetScript("OnClick", function() mode = m[1]; refresh() end)
        modeBtns[m[1]] = b
    end
    y = y + 30
    -- 2026-12-09 (admin): a night can be closed for a week, e.g. the raid opens later than the reset
    local closedLabel = text("No raids on:", 12)
    closedLabel:SetWidth(90)
    local dayBtns = {}
    for i = 1, 7 do
        local b = UI:CreateButton(content, "", 84, 22)
        b:SetPoint("TOPLEFT", LEFT + 94 + (i - 1) * 88, -y + 3)
        b:SetScript("OnClick", function(self)
            local c = Plan.Closed(week)
            c[i] = not c[i] or nil
            note = c[i] and "No raids on that night. Press Propose again." or "That night is open again."
            refresh()
        end)
        dayBtns[i] = b
    end
    y = y + 30
    local propose = UI:CreateButton(content, "Propose", 180, 24)
    propose:SetPoint("TOPLEFT", LEFT, -y)
    if UI.SetButtonVariant then UI:SetButtonVariant(propose, "primary") end
    local publishBtn = UI:CreateButton(content, "Publish", 130, 24)
    publishBtn:SetPoint("LEFT", propose, "RIGHT", 8, 0)
    local edit = UI:CreateButton(content, "Change the published plan", 200, 24)
    edit:SetPoint("LEFT", publishBtn, "RIGHT", 8, 0)
    local discard = UI:CreateButton(content, "Discard draft", 130, 24)
    discard:SetPoint("LEFT", publishBtn, "RIGHT", 8, 0)   -- never shown together with `edit`
    y = y + 30
    local status = text("", 12)
    y = y + 18
    local noteLine = text("", 12, colour("gold", 1, 0.82, 0))
    y = y + 24
    -- Add a raid by hand (admin, 2026-12-16): another group, or a second night of a group
    local addWhat = UI:CreateDropdown(content, 250, 22)
    addWhat:SetPoint("TOPLEFT", LEFT, -y)
    addWhat:SetPlaceholder("Add a raid ...")
    addWhat.listWidth = 330
    local addNight = UI:CreateDropdown(content, 110, 22)
    addNight:SetPoint("LEFT", addWhat, "RIGHT", 6, 0)
    addNight:SetPlaceholder("on ...")
    local addTime = UI:CreateDropdown(content, 110, 22)   -- its time by hand (admin, 2027-01-01)
    addTime:SetPoint("LEFT", addNight, "RIGHT", 6, 0)
    addTime:SetPlaceholder("at ...")
    addTime.listWidth = 190
    local addRaid = UI:CreateButton(content, "Add", 60, 22)
    addRaid:SetPoint("LEFT", addTime, "RIGHT", 6, 0)
    local addSame = UI:CreateCheckbox(content, "with the same players")
    addSame:SetPoint("TOPLEFT", addWhat, "BOTTOMLEFT", 0, -4)   -- a row of its own: a narrow window cut it
    addSame.checkbox:SetChecked(true)
    y = y + 30
    local cardsTop = y

    local cards, extra = {}, {}
    local function pooled(list, i, make)
        local w = list[i]
        if not w then w = make(); list[i] = w end
        return w
    end
    local texts, dds, buttons, checks = {}, {}, {}, {}
    local nT, nD, nB, nC = 0, 0, 0, 0
    local function aText(str, x, yy, w, r, g, b, size)
        nT = nT + 1
        local fs = pooled(texts, nT, function()
            local f = UI:CreateText(content, "", 11); f:SetJustifyH("LEFT"); return f
        end)
        if AmazingHub.ApplyFont then AmazingHub:ApplyFont(fs, size or 11) end
        fs:SetTextColor(r or 1, g or 1, b or 1)
        fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", x, -yy); fs:SetWidth(w); fs:SetText(str); fs:Show()
        return fs
    end
    local function aDropdown(label, x, yy, w, options, onSelect)
        nD = nD + 1
        local dd = pooled(dds, nD, function() return UI:CreateDropdown(content, w, 18) end)
        dd:ClearAllPoints(); dd:SetPoint("TOPLEFT", x, -yy); dd:SetWidth(w)
        dd:SetOptions(options)
        dd:SetPlaceholder(label)
        dd:SetValue(nil)
        dd.onSelect = function(_, v) onSelect(v) end
        dd.listWidth = nil
        dd:Show()
        return dd
    end
    local function aButton(label, x, yy, w, onClick)
        nB = nB + 1
        local b = pooled(buttons, nB, function() return UI:CreateButton(content, "", w, 18) end)
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -yy); b:SetWidth(w)
        b.label:SetText(label)
        b:SetScript("OnClick", onClick)
        b:Show()
        return b
    end
    local function aCheck(label, x, yy, on, onChange)
        nC = nC + 1
        local cb = pooled(checks, nC, function() return UI:CreateCheckbox(content, "") end)
        cb:ClearAllPoints(); cb:SetPoint("TOPLEFT", x, -yy)
        cb.label:SetText(label)
        cb.checkbox:SetChecked(on and true or false)
        cb.checkbox.onChanged = function(_, v) onChange(v) end
        cb:Show()
        return cb
    end

    local function current()
        local o = Plan.DB()
        return o and o.drafts[week]
    end
    local function save() refresh() end

    propose:SetScript("OnClick", function()
        if busy then return end
        busy = true
        note = ""
        Plan.Propose(week, mode, function()
            busy = false
            note = "Proposed. Change what you like, then Publish."
            refresh()
        end, function(d, t) status:SetText(string.format("Solving ... %d of %d", d, t)) end)
    end)
    discard:SetScript("OnClick", function()
        local o = Plan.DB()
        if o then o.drafts[week] = nil end
        note = "Draft discarded."
        refresh()
    end)
    edit:SetScript("OnClick", function()
        local pub = Plan.Published(week)
        local o = Plan.DB()
        if pub and o then Plan.StartDraft(week); note = "Editing a copy of the published plan." end
        refresh()
    end)
    publishBtn:SetScript("OnClick", function()
        local draft = current()
        if not draft then return end
        local built, cfg = poolFor(week)
        local _, total = Plan.Check(draft, built.all, cfg, Org.Leads())
        local seats = 0
        for _, r in ipairs(draft.raids) do seats = seats + #r.seats end
        local msg = string.format("Publish %d raids with %d seats for the week from %s?", #draft.raids, seats,
            dateLabel(Org.WeekFirstDay(week)))
        if total > 0 then msg = msg .. string.format("\n%d rule problems are marked in red.", total) end
        -- 2026-12-15 (admin): a change to a published plan names who it moves
        local before = Plan.Published(week)
        local changes = before and Plan.ChangesText(Plan.Changes(before, draft)) or ""
        if changes ~= "" then msg = msg .. "\n\n" .. changes .. "\n" end
        msg = msg .. "\nEvery raid becomes a calendar event."
        AmazingHub:ShowDialog("AMAZINGHUB_ORG_PUBLISH", msg, nil, { go = function()
            local doc, why = Plan.Publish(draft)
            note = doc and "Published. Members see it in This week and in the calendar." or (why or "")
            refresh()
        end })
    end)

    addWhat.onSelect = function() refresh() end
    addRaid:SetScript("OnClick", function()
        local kind, id = tostring(addWhat:GetValue() or ""):match("^(%a+):(.+)$")
        local built, cfg = poolFor(week)
        if not kind or not addNight:GetValue() then
            note = "Pick the raid and the night first."
        else
            local draft = Plan.StartDraft(week)
            local raid, left = nil, nil
            local start = addTime:GetValue()
            if draft then
                raid, left = Plan.AddRaid(draft, { size = kind == "new" and tonumber(id) or nil, second = kind == "second" and id or nil,
                    night = addNight:GetValue(), same = addSame.checkbox:GetChecked() and true or false,
                    start = start and start >= 0 and start or nil }, built.all, cfg, Org.Leads())
            end
            if raid then
                note = string.format("Added: %s on %s%s. Fill it with + tank, + healer and + damage.", Plan.Title(raid, draft),
                    dateLabel(Org.WeekFirstDay(week) + raid.night - 1), raid.fix and ", " .. Plan.TimeLabel(cfg, raid, true) or "")
                if left > 0 then note = note .. string.format(" %d of the first night cannot come that day.", left) end
                addWhat:SetValue(nil); addNight:SetValue(nil); addTime:SetValue(nil)
            else
                note = left or "The guild's data is not loaded yet."
            end
        end
        refresh()
    end)

    function refresh()
        nT, nD, nB, nC = 0, 0, 0, 0
        local n = Org.WeekNum(now())
        week = week or (n + 1)
        for k, b in pairs(weekBtns) do
            local w = (k == "this") and n or (n + 1)
            b.week = w
            b.label:SetText((k == "this" and "This week, from " or "Next week, from ") .. dateLabel(Org.WeekFirstDay(w)))
            UI:SetSelected(b, w == week)
        end
        local hasLast = Plan.Published(week - 1) ~= nil
        if not hasLast and mode == "keep" then mode = "fresh" end
        for k, b in pairs(modeBtns) do UI:SetSelected(b, k == mode) end
        modeBtns.keep:SetEnabled(hasLast)
        local closed = Plan.Closed(week)
        for i, b in ipairs(dayBtns) do
            b.label:SetText(dateLabel(Org.WeekFirstDay(week) + i - 1))
            UI:SetSelected(b, closed[i] == true)
        end
        local draft, pub = current(), Plan.Published(week)
        local days = {}
        for i = 1, 7 do days[i] = { value = i, text = dateLabel(Org.WeekFirstDay(week) + i - 1) } end
        addNight:SetOptions(days)
        addWhat:SetOptions(Plan.AddRaidOptions(draft or pub))
        addSame:SetShown(tostring(addWhat:GetValue() or ""):find("^second:") ~= nil)
        propose.label:SetText(draft and "Propose again (pins stay)" or "Propose")
        propose:SetEnabled(not busy)
        publishBtn:SetShown(draft ~= nil)
        discard:SetShown(draft ~= nil)
        edit:SetShown(draft == nil and pub ~= nil)
        noteLine:SetText(note)

        local built, cfg = poolFor(week)
        addTime:SetOptions(Plan.StartOptions(cfg))
        local leads = Org.Leads()
        local plan = draft or pub
        if plan then Plan.SortRaids(plan.raids) end   -- drafts and plans kept from before 2026-12-10 too
        local yy = cardsTop + (addSame:IsShown() and 24 or 0)
        if not plan then
            if not busy then
                status:SetText(string.format("No draft for this week. %d raiders in the pool. Propose makes one.", #built.pool))
            end
        else
            local problems, total = Plan.Check(plan, built.all, cfg, leads)
            local seats = 0
            for _, r in ipairs(plan.raids) do seats = seats + #r.seats end
            if not busy then
                status:SetText(string.format("%s: %d raids, %d seats, %d rule problems.",
                    draft and "Draft (only you see it)" or "Published plan", #plan.raids, seats, total))
            end
            local width = scroll:GetWidth() or 800
            local perRow = math.max(1, math.floor((width > 1 and width or 800) / (CARD_W + 8)))
            local col, rowTop, rowH = 0, yy, 0
            local byId = {}
            for _, p in ipairs(built.all) do byId[p.id] = p end
            if draft then Plan.SetWindows(draft, byId, cfg); Plan.SortRaids(draft.raids) end   -- hand edits change who can come when
            for _, raid in ipairs(plan.raids) do
                local x, cy = LEFT + col * (CARD_W + 8), rowTop
                aText(Plan.Title(raid, plan), x, cy, CARD_W, 1, 0.82, 0, 12)
                cy = cy + 18
                if draft then
                    local nightOpts = {}
                    for i = 1, 7 do nightOpts[i] = { value = i, text = dateLabel(Org.WeekFirstDay(week) + i - 1) } end
                    local dd = aDropdown(dateLabel(Org.WeekFirstDay(week) + raid.night - 1), x, cy, 110, nightOpts, function(v)
                        Plan.SetNight(draft, raid.id, v, true); save()
                    end)
                    dd:SetValue(raid.night)
                    aCheck("pin night", x + 116, cy, raid.pin or raid.lock, function(v) raid.pin = v and true or nil; save() end)
                    aButton("Drop", x + 210, cy, 46, function() Plan.DropRaid(draft, raid.id, leads); save() end)
                    cy = cy + 22
                    -- 2026-12-15 (admin): keep this raid with its members; Propose again plans the rest around it
                    aCheck("keep this raid as it is", x, cy, raid.lock, function(v) Plan.SetLock(draft, raid.id, v); save() end)
                else
                    aText(dateLabel(Org.WeekFirstDay(week) + raid.night - 1), x, cy, CARD_W)
                end
                cy = cy + 22
                aText("Lead: " .. (raid.lead and (Plan.short(raid.lead) .. (not leads[raid.lead] and Plan.IsReserve(raid.lead) and " (reserve)" or ""))
                    or "|cffff4040none yet|r"), x, cy, CARD_W, colour("label", 0.7, 0.7, 0.7))
                cy = cy + 16
                -- raid hours (admin, 2026-12-15): the window, who can come, and a note when it could run longer
                local win = Plan.Window(raid, byId, cfg, Plan.StartHour(cfg, raid))
                local hours = Plan.TimeLabel(cfg, raid, true)
                if draft then   -- the time is a list: an officer may set it (admin, 2027-01-01)
                    local dd = aDropdown(hours:gsub(" server time$", ""), x, cy, 130, Plan.StartOptions(cfg, raid, byId), function(v)
                        Plan.SetStart(draft, raid.id, v >= 0 and v or nil, cfg); save()
                    end)
                    dd.listWidth = 240
                    aText(win.total > 0 and string.format("%d of %d can come", win.fit, win.total) or "server time", x + 138, cy + 3, CARD_W - 138, colour("label", 0.7, 0.7, 0.7))
                    cy = cy + 22
                else
                    aText(string.format("%s, %d of %d can come", hours, win.fit, win.total), x, cy, CARD_W, colour("label", 0.7, 0.7, 0.7))
                    cy = cy + 16
                end
                if win.xt > 0 then
                    aText(string.format("Could run %d hour%s longer: all of them can stay.", win.xt, win.xt > 1 and "s" or ""),
                        x, cy, CARD_W, colour("success", 0.3, 0.9, 0.3))
                    cy = cy + 16
                end
                local styles = Plan.StyleLine(raid, byId)   -- admin, 2026-12-16
                if styles then
                    aText("Like to raid: " .. styles, x, cy, CARD_W, colour("label", 0.7, 0.7, 0.7))
                    cy = cy + 16
                end
                -- the same group once more on another day (admin, 2026-12-28; OrgSecond.lua)
                local function dayText(d) return dateLabel(Org.WeekFirstDay(week) + d - 1) end
                local later = AmazingHub.OrgSecond.Options(plan, raid, built.all, draft ~= nil and not Plan.RaidOf(pub or { raids = {} }, raid.id), dayText)
                if later then
                    local dd = aDropdown("Extend: add a second night ...", x, cy, CARD_W - 8, later, function(v)
                        note = AmazingHub.OrgSecond.Pick(week, raid.id, v, built.all, cfg, leads, dayText)
                        save()
                    end)
                    dd.listWidth = LIST_W
                    cy = cy + 22
                end
                local free = draft and Plan.Choices(plan, raid, built.all, cfg) or {}
                local order = { T = 1, H = 2, D = 3 }
                local seats = Plan.Copy(raid.seats)
                table.sort(seats, function(a, b)
                    if order[a.r] ~= order[b.r] then return order[a.r] < order[b.r] end
                    return a.k < b.k
                end)
                for _, s in ipairs(seats) do
                    local p = byId[s.k]
                    local state = p and p.avail:sub(raid.night, raid.night) or "?"
                    -- the other roles they named, so nobody is taken for a damage dealer only: "T  Ana Brook +D (W)"
                    local more = ""
                    for _, r in ipairs(p and p.roles or {}) do if r ~= s.r then more = more .. (more == "" and " +" or "/") .. ROLE_LETTER[r] end end
                    local label = string.format("%s  %s%s%s%s (%s)", ROLE_LETTER[s.r], Plan.short(s.k), more, p and p.guest and " [guest]" or "",
                        s.pin and " [pinned]" or "", state)
                    if draft then
                        local opts = { { value = "out", text = "Take out" },
                            { value = "pin", text = s.pin and "Unpin" or "Pin here (kept on Propose again)" } }
                        for _, r in ipairs(p and p.roles or {}) do
                            if r ~= s.r then opts[#opts + 1] = { value = "role:" .. r, text = "Play as " .. Plan.ROLE_NAMES[r] } end
                        end
                        -- everybody who can take this seat (admin, 2026-12-16): the seat's role first, then their others
                        local first, others = {}, {}
                        for _, c in ipairs(free) do
                            local same = c.role == s.r
                            table.insert(same and first or others, { value = "by:" .. c.role .. c.key, text = "   " .. Plan.ChoiceText(c, not same) })
                        end
                        local swaps = {}
                        opts[#opts + 1] = { value = "-by", disabled = true,
                            text = #first + #others > 0 and "Replace with:" or "Replace with: nobody else is free that night" }
                        for _, o in ipairs(first) do opts[#opts + 1] = o end
                        for _, o in ipairs(others) do opts[#opts + 1] = o end
                        for _, other in ipairs(plan.raids) do
                            if other.id ~= raid.id and other.size == raid.size then
                                swaps[#swaps + 1] = { value = "move:" .. other.id,
                                    text = "   Move to " .. Plan.Label(other, plan) }
                                for _, o2 in ipairs(other.seats) do
                                    if o2.r == s.r then
                                        swaps[#swaps + 1] = { value = "swap:" .. other.id .. "|" .. o2.k,
                                            text = string.format("   Swap with %s (%s)", Plan.short(o2.k), Plan.Label(other, plan)) }
                                    end
                                end
                            end
                        end
                        if #swaps > 0 then opts[#opts + 1] = { value = "-swap", disabled = true, text = "Other raids:" } end
                        for _, o in ipairs(swaps) do opts[#opts + 1] = o end
                        local dd = aDropdown(label, x, cy, CARD_W - 8, opts, function(v)
                            if v:find("^by:") then Plan.Replace(draft, raid.id, s.k, v:sub(5), v:sub(4, 4), leads)
                            elseif v:find("^role:") then Plan.SetRole(draft, raid.id, s.k, v:sub(6))
                            elseif v == "pin" then
                                if s.pin then Plan.Unpin(draft, raid.id, s.k) else Plan.Pin(draft, raid.id, s.k) end
                            elseif v == "out" then Plan.TakeOut(draft, raid.id, s.k, leads)
                            elseif v:find("^move:") then Plan.Move(draft, raid.id, s.k, v:sub(6), leads)
                            elseif v:find("^swap:") then
                                local id2, k2 = v:match("^swap:([^|]+)|(.+)$")
                                Plan.Swap(draft, raid.id, s.k, id2, k2, leads)
                            end
                            save()
                        end)
                        dd.listWidth = LIST_W
                    else
                        aText(label, x, cy, CARD_W)
                    end
                    cy = cy + ROW_H
                end
                local _, open = Plan.Counts(raid, cfg)
                local openText = {}
                for _, r in ipairs({ "T", "H", "D" }) do
                    if open[r] > 0 then openText[#openText + 1] = open[r] .. " " .. Plan.ROLE_NAMES[r] end
                end
                if #openText > 0 then
                    aText("Open: " .. table.concat(openText, ", "), x, cy, CARD_W, colour("label", 0.7, 0.7, 0.7))
                    cy = cy + 16
                end
                if draft then
                    -- one list per role, so whoever named two stands in both (admin, 2026-12-16)
                    local w = math.floor((CARD_W - 8 - 8) / 3)
                    for i, role in ipairs({ "T", "H", "D" }) do
                        local opts = {}
                        for _, c in ipairs(free) do
                            if c.role == role then opts[#opts + 1] = { value = c.key, text = Plan.ChoiceText(c) } end
                        end
                        if #opts == 0 then opts[1] = { value = "-", disabled = true, text = "Nobody else is free that night in this role." } end
                        local dd = aDropdown("+ " .. Plan.ROLE_NAMES[role], x + (i - 1) * (w + 4), cy, w, opts, function(v)
                            Plan.Add(draft, raid.id, v, role, leads); save()
                        end)
                        dd.listWidth = LIST_W
                    end
                    cy = cy + 22
                end
                for _, prob in ipairs(problems[raid.id] or {}) do
                    local fs = aText(prob, x, cy, CARD_W, colour("danger", 1, 0.3, 0.3))
                    cy = cy + math.max(14, (fs.GetStringHeight and fs:GetStringHeight() or 12) + 2)
                end
                rowH = math.max(rowH, cy - rowTop)
                col = col + 1
                if col >= perRow then col = 0; rowTop = rowTop + rowH + 12; rowH = 0 end
            end
            yy = rowTop + rowH + 16
            -- 2026-12-09 (admin): who has no raid at all this week, and who has no 10 or no 20 (looks for a group);
            -- guests too: the leftovers may form a group together
            local cover = Plan.Coverage(plan, built.all, (not draft) and Plan.Answers(week) or nil)
            local function block(fs) yy = yy + math.max(16, (fs.GetStringHeight and fs:GetStringHeight() or 12) + 4) end
            if #cover.none == 0 then
                local r, g, b = colour("success", 0.3, 0.9, 0.3)
                aText("Everyone who signed up has at least one raid this week.", LEFT, yy, 700, r, g, b, 12)
                yy = yy + 20
            else
                local r, g, b = colour("danger", 1, 0.3, 0.3)
                aText(string.format("No raid at all this week: %d", #cover.none), LEFT, yy, 700, r, g, b, 12)
                yy = yy + 20
                for _, e in ipairs(cover.none) do
                    local p = byId[e.key]   -- officers see here why somebody was placed late; never in the published plan
                    block(aText(e.name .. (e.guest and " [guest]" or "") .. (e.why ~= "" and (": " .. e.why) or "")
                        .. (p and p.unreliable and ("; placed later: " .. p.unreliable) or ""), LEFT + 10, yy, 690))
                end
            end
            yy = yy + 8
            for _, size in ipairs({ 10, 20 }) do
                local list = cover.missing[size] or {}
                if #list > 0 then
                    aText(string.format("No %d-man (%s) for %d: they can look for a group", size, Plan.raidName(size), #list), LEFT, yy, 700,
                        1, 0.82, 0, 12)
                    yy = yy + 20
                    local names = {}
                    for _, e in ipairs(list) do names[#names + 1] = e.name .. (e.guest and " [guest]" or "") .. (e.why ~= "" and (" (" .. e.why .. ")") or "") end
                    block(aText(table.concat(names, ", "), LEFT + 10, yy, 690))
                    yy = yy + 6
                end
            end
        end
        for i = nT + 1, #texts do texts[i]:Hide() end
        for i = nD + 1, #dds do dds[i]:Hide() end
        for i = nB + 1, #buttons do buttons[i]:Hide() end
        for i = nC + 1, #checks do checks[i]:Hide() end
        content:SetHeight(yy + 30)
    end

    frame:HookScript("OnShow", function() AmazingHub:SafeCall(refresh) end)
    return refresh
end
