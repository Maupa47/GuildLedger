----------------------------------------------------------------------
-- Amazing Hub - Raids > This week (Amazing Forever Guild Pack; our own file, not upstream)
-- docs/dev/archive/organisation-instructions.md section 9 "This week" and "Answers", phase O4: my raids with
-- I'll be there / Can't make it, where I am a backup, why I got no raid, open seats with their backups and
-- Put in (officers and raid leads), the whole plan to read (officers; members see their own raids). This week and, once published, next week.
-- Logic: OrgPlan.lua.
----------------------------------------------------------------------
local UI = AmazingHub.UI
local C = AmazingHub.Colors or {}
local Org, Plan = AmazingHub.Org, AmazingHub.OrgPlan

local function colour(name, r, g, b)
    local c = C[name]
    if type(c) == "table" then return c.r, c.g, c.b end
    return r, g, b
end

local LEFT = 4
local GREY = { colour("label", 0.7, 0.7, 0.7) }
local GOLD = { colour("gold", 1, 0.82, 0) }
local WHITE = { 1, 1, 1 }
local function now() return type(GetServerTime) == "function" and GetServerTime() or time() end
local function dateLabel(days)
    local _, m, d = Org.CivilFromDays(days)
    return string.format("%s %02d.%02d", Org.WeekdayName(days), d, m)
end
-- "20:00 to 23:00 server time" (and the player's own time): the raid's own window when it has one (raid.st,
-- admin 2026-12-15), else the guild's. `bare` leaves the player's own time out (the draft's narrow cards).
local function timeLabel(cfg, raid, bare)
    local hour = Plan.StartHour and Plan.StartHour(cfg, raid) or cfg.slotHour
    local startMin = hour * 60 + cfg.slotMinute
    local endMin = startMin + cfg.hours * 60
    local clock = AmazingHub.ServerClock
    return string.format("%02d:%02d to %02d:%02d server time", hour, cfg.slotMinute,
        math.floor(endMin / 60) % 24, endMin % 60)
        .. ((not bare and clock and clock.Yours and clock.Yours(startMin, endMin)) or "")
end
Plan.TimeLabel = timeLabel

local raidTitle = Plan.Title
Plan.RaidTitle = raidTitle

function AmazingHub:CreateOrgWeek(frame)
    -- the colours of the look in use: this file loads before the look is chosen (Core/Style.lua, Style:Resolve)
    GREY[1], GREY[2], GREY[3] = colour("label", 0.7, 0.7, 0.7)
    GOLD[1], GOLD[2], GOLD[3] = colour("gold", 1, 0.82, 0)
    local scroll, content = UI:CreateScrollFrame(frame, "AmazingHubOrgWeekScroll")
    scroll:SetPoint("TOPLEFT", 0, -UI.GAP)
    scroll:SetPoint("BOTTOMRIGHT", -(UI.SCROLL_GUTTER or 26), 4)
    if UI.BindScrollChildWidth then UI:BindScrollChildWidth(scroll, content) end
    local refresh, note = nil, ""

    local texts, buttons, dds = {}, {}, {}
    local nT, nB, nD = 0, 0, 0
    local function pooled(list, i, make)
        if not list[i] then list[i] = make() end
        return list[i]
    end
    local function line(str, x, y, w, col, size)
        nT = nT + 1
        local fs = pooled(texts, nT, function()
            local f = UI:CreateText(content, "", 12); f:SetJustifyH("LEFT"); return f
        end)
        if AmazingHub.ApplyFont then AmazingHub:ApplyFont(fs, size or 12) end
        col = col or WHITE
        fs:SetTextColor(col[1] or 1, col[2] or 1, col[3] or 1)
        fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", x, -y); fs:SetWidth(w or 740); fs:SetText(str); fs:Show()
        return (fs.GetStringHeight and fs:GetStringHeight() or 12)
    end
    local function button(label, x, y, w, onClick, selected)
        nB = nB + 1
        local b = pooled(buttons, nB, function() return UI:CreateButton(content, "", w, 22) end)
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -y); b:SetWidth(w)
        b.label:SetText(label)
        UI:SetSelected(b, selected and true or false)
        b:SetScript("OnClick", onClick)
        b:Show()
        return b
    end
    local function dropdown(label, x, y, w, options, onSelect)
        nD = nD + 1
        local dd = pooled(dds, nD, function() return UI:CreateDropdown(content, w, 20) end)
        dd:ClearAllPoints(); dd:SetPoint("TOPLEFT", x, -y); dd:SetWidth(w)
        dd:SetOptions(options); dd:SetPlaceholder(label); dd:SetValue(nil)
        dd.onSelect = function(_, v) onSelect(v) end
        dd:Show()
        return dd
    end
    local function title(str, y) return line(str, LEFT, y, 740, GOLD, 14) + 8 end

    function refresh()
        nT, nB, nD = 0, 0, 0
        local cfg = Org.Cfg()
        local officer = AmazingHub:IsOfficer()
        local y = 0
        local any = false
        local LL = AmazingHub.LootLead   -- a raid without an officer (admin, 2026-12-28; Features/Loot/LootLead.lua)
        if LL and LL.Mine() then
            local w = LL.Window(Org.MyKey(), now())
            y = y + line((w.rank and "With your guild rank you can hand out the loot of our raids."
                or string.format("You %s until %s.", w.lead and "can hand out the loot of the raid you lead" or "are raid loot leader",
                    LL.UntilText(w.t))) .. " When you are the master looter, the loot table opens for you, and your awards charge the points.",
                LEFT, y, 540, GOLD, 12) + 8
        end
        for _, week in ipairs(Plan.WeeksNow()) do
            local plan, doc = Plan.Published(week)
            if plan then Plan.SortRaids(plan.raids) end
            local first = Org.WeekFirstDay(week)
            if plan then
                any = true
                y = y + title((week == Plan.WeeksNow()[1] and "This week" or "Next week") .. ", from " .. dateLabel(first), y)
                y = y + line(string.format("Published by %s. Raids run %d hours, from %s unless a raid says otherwise.",
                    tostring(doc.by), cfg.hours, timeLabel(cfg):match("^(%d+:%d+)") or "20:00"), LEFT, y, 740, GREY, 11) + 8
                local mine = Plan.Mine(week)
                -- my raids
                for _, s in ipairs(mine.seats) do
                    local raid = s.raid
                    y = y + line(raidTitle(raid), LEFT, y, 500, WHITE, 13) + 2
                    y = y + line(string.format("%s, %s. Lead: %s. Your role: %s.", dateLabel(first + raid.night - 1),
                        timeLabel(cfg, raid), raid.lead and Plan.short(raid.lead) or "none", Plan.ROLE_NAMES[s.role]), LEFT, y) + 4
                    local a = s.answer and s.answer.a
                    button("I'll be there", LEFT, y, 120, function()
                        Plan.Answer(week, raid.id, true); refresh()
                    end, a == "yes")
                    button("Can't make it", LEFT + 126, y, 120, function()
                        Plan.Answer(week, raid.id, false); note = "Your seat is open now; the raid lead sees the backups."; refresh()
                    end, a == "no")
                    y = y + 30
                    if a == "no" then   -- why, if they like (admin's plan of 2026-12-26): one click, officers see it
                        y = y + line("Why not? One click helps the officers plan (optional):", LEFT, y, 740, GREY, 11) + 4
                        for i, w in ipairs({ { "u", "Something came up" }, { "s", "My sign-up was wrong" }, { "o", "Another reason" } }) do
                            button(w[2], LEFT + (i - 1) * 166, y, 160, function()
                                Plan.Answer(week, raid.id, false, w[1])
                                note = w[1] == "s" and "Thank you. Please correct it under My sign-up." or "Thank you."
                                refresh()
                            end, s.answer.y == w[1])
                        end
                        y = y + 30
                    end
                end
                for _, s in ipairs(mine.others) do
                    y = y + line(string.format("With %s: %s on %s, as %s. Log in with %s to answer.", s.other, raidTitle(s.raid),
                        dateLabel(first + s.raid.night - 1), Plan.ROLE_NAMES[s.role], s.other), LEFT, y) + 4
                end
                for _, raid in ipairs(mine.backup) do
                    y = y + line(string.format("Backup for %s on %s.", raidTitle(raid), dateLabel(first + raid.night - 1)),
                        LEFT, y) + 4
                end
                for _, r in ipairs(mine.reasons) do
                    y = y + line(string.format("No %s for you this week: %s.", Plan.raidName(r.size), r.why), LEFT, y,
                        740, GREY) + 4
                end
                if #mine.seats == 0 and #mine.others == 0 and #mine.backup == 0 and #mine.reasons == 0 then
                    y = y + line("You have no raid in this week's plan.", LEFT, y, 740, GREY) + 4
                end
                y = y + 8
                -- open seats: officers and raid leads (raid leads have an officer rank)
                if officer then
                    local answers = Plan.Answers(week)
                    local built
                    for _, raid in ipairs(plan.raids) do
                        local _, open = Plan.Counts(raid, cfg, answers[raid.id])
                        local noes = {}
                        for _, s in ipairs(raid.seats) do
                            local a = answers[raid.id] and answers[raid.id][s.k]
                            if a and a.a == "no" then noes[#noes + 1] = s end
                        end
                        if open.T + open.H + open.D > 0 or #noes > 0 then
                            built = built or Plan.PoolFor(week)
                            local parts = {}
                            for _, r in ipairs({ "T", "H", "D" }) do
                                if open[r] > 0 then parts[#parts + 1] = open[r] .. " " .. Plan.ROLE_NAMES[r] end
                            end
                            y = y + line(string.format("Open in %s on %s: %s.", raidTitle(raid), dateLabel(first + raid.night - 1),
                                #parts > 0 and table.concat(parts, ", ") or "none"), LEFT, y, 740, GOLD) + 4
                            local cands = Plan.Candidates(plan, raid, built.all, cfg, answers)
                            local function opts(role)
                                local list = {}
                                for _, c in ipairs(cands) do
                                    for _, r in ipairs(c.roles) do
                                        if r == role then
                                            list[#list + 1] = { value = c.key, text = string.format("%s%s (%s)", c.name, c.guest and " [guest]" or "", Org.STATE_NAMES[c.state]) }
                                        end
                                    end
                                end
                                return list
                            end
                            for _, s in ipairs(noes) do
                                local o = opts(s.r)
                                y = y + line(string.format("%s can't make it (%s).", Plan.short(s.k), Plan.ROLE_NAMES[s.r]), LEFT + 12, y) + 2
                                if #o > 0 then
                                    dropdown("Put in ...", LEFT + 12, y, 260, o, function(v)
                                        local d, why = Plan.PutIn(week, raid.id, s.k, v, s.r)
                                        note = d and ("Put in: " .. Plan.short(v) .. ".") or (why or "")
                                        refresh()
                                    end)
                                    y = y + 26
                                else
                                    y = y + line("No backup is free that night in this role.", LEFT + 12, y, 740, GREY) + 4
                                end
                            end
                            for _, r in ipairs({ "T", "H", "D" }) do
                                local missing = open[r] - 0
                                for _, s in ipairs(noes) do if s.r == r then missing = missing - 1 end end
                                if missing > 0 then
                                    local o = opts(r)
                                    if #o > 0 then
                                        dropdown("Put in a " .. Plan.ROLE_NAMES[r] .. " ...", LEFT + 12, y, 260, o, function(v)
                                            local d, why = Plan.PutIn(week, raid.id, nil, v, r)
                                            note = d and ("Put in: " .. Plan.short(v) .. ".") or (why or "")
                                            refresh()
                                        end)
                                        y = y + 26
                                    end
                                end
                            end
                            y = y + 4
                        end
                    end
                end
                -- the whole plan for officers; a member sees the rosters of their own raids only (admin, 2026-12-09)
                local guest = AmazingHub.Guest and AmazingHub.Guest.Is()   -- a guest knows only their own raids
                local shown = {}
                for _, raid in ipairs(guest and {} or plan.raids) do
                    if officer or Plan.HasMySeat(raid) then shown[#shown + 1] = raid end
                end
                if #shown > 0 then y = y + line(officer and "The whole plan" or "Your raids", LEFT, y, 740, GOLD, 12) + 4 end
                local answers = Plan.Answers(week)
                for _, raid in ipairs(shown) do
                    local by = { T = {}, H = {}, D = {} }
                    for _, s in ipairs(raid.seats) do
                        local a = answers[raid.id] and answers[raid.id][s.k]
                        local mark = a and (a.a == "yes" and " (yes)" or " (no)") or ""
                        table.insert(by[s.r], Plan.short(s.k) .. mark)
                    end
                    local _, open = Plan.Counts(raid, cfg, answers[raid.id])
                    local openParts = {}
                    for _, r in ipairs({ "T", "H", "D" }) do
                        if open[r] > 0 then openParts[#openParts + 1] = open[r] .. " " .. Plan.ROLE_NAMES[r] end
                    end
                    y = y + line(string.format("%s, %s. Lead: %s.", raidTitle(raid), dateLabel(first + raid.night - 1),
                        raid.lead and Plan.short(raid.lead) or "none"), LEFT, y, 740, WHITE, 12) + 2
                    for _, r in ipairs({ "T", "H", "D" }) do
                        if #by[r] > 0 then
                            table.sort(by[r])
                            y = y + line(Plan.ROLE_PLURAL[r] .. ": " .. table.concat(by[r], ", "), LEFT + 12, y, 728, nil, 11) + 2
                        end
                    end
                    if #openParts > 0 then
                        y = y + line("Open: " .. table.concat(openParts, ", "), LEFT + 12, y, 728, GREY, 11) + 2
                    end
                    y = y + 8
                end
                y = y + 12
            end
        end
        if not any then
            y = y + line("No raid week is published yet. Officers publish the next week, normally on Friday evening.",
                LEFT, y, 740, GREY)
        end
        if note ~= "" then y = y + 8 + line(note, LEFT, y + 8, 740, GOLD) end
        for i = nT + 1, #texts do texts[i]:Hide() end
        for i = nB + 1, #buttons do buttons[i]:Hide() end
        for i = nD + 1, #dds do dds[i]:Hide() end
        content:SetHeight(y + 30)
    end

    frame:HookScript("OnShow", function() AmazingHub:SafeCall(refresh) end)
    return refresh
end
