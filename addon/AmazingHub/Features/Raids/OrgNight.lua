----------------------------------------------------------------------
-- Amazing Hub - raid organisation, the raid night (Amazing Forever Guild Pack; our own file, not upstream)
-- docs/dev/archive/organisation-instructions.md section 9 "The raid night" and "Counts", phase O5:
--   Invite: the hub's own raid stepper (UI:CreateRaidStepper, CompanionImport's RaidStart) with a roster made
--   from the plan: invite who is online and not in the group, convert to a raid, arrange the groups; one step
--   per click, only for the group's leader or an assistant (ORG_AUDIT item 7).
--   Who is missing; Close the night (who was in the lead's group counts as came); the counts per raider
--   (officers' document "stats"); Add a second night behind its switch per raid size (decision 20).
-- The view "Raid night" in Raids, for officers (raid leads have an officer rank).
----------------------------------------------------------------------
local Org, Plan = AmazingHub.Org, AmazingHub.OrgPlan
local Night = {}
AmazingHub.OrgNight = Night

local function serverNow() return type(GetServerTime) == "function" and GetServerTime() or time() end
local function short(key) return Plan.short(key) end
local COUNTS = { "seated", "yes", "noInTime", "noLate", "noShow", "came" }
Night.COUNTS = COUNTS
Night.MAX_KEYS = 400

----------------------------------------------------------------------
-- Pure
----------------------------------------------------------------------
-- The seat holders who still count (an answer "no" gives the seat up).
function Night.Holders(raid, answers)
    local out = {}
    for _, s in ipairs(raid.seats) do
        local a = answers and answers[s.k]
        if not (a and a.a == "no") then out[#out + 1] = s end
    end
    return out
end

-- The roster the stepper acts on: names as the guild roster writes them, five to a group (tanks, healers,
-- damage, in that order), marked as ours so the web companion's switch does not apply.
function Night.Roster(raid, answers)
    local order = { T = 1, H = 2, D = 3 }
    local holders = Night.Holders(raid, answers)
    table.sort(holders, function(a, b)
        if order[a.r] ~= order[b.r] then return order[a.r] < order[b.r] end
        return a.k < b.k
    end)
    local members = {}
    for i, s in ipairs(holders) do members[i] = { name = short(s.k), group = math.floor((i - 1) / 5) + 1 } end
    return { title = Plan.RaidTitle and Plan.RaidTitle(raid) or raid.id, instance = Plan.raidName(raid.size),
        members = members, signups = {}, amzOrg = true }
end

-- Who is missing: seat holders not in the group. `roster` = Org.Roster() (online), `inGroup(key)` answers
-- whether a key is in my group; `me` is in it. Each { key, name, online, role }.
function Night.Missing(raid, answers, roster, inGroup, me)
    local out = {}
    for _, s in ipairs(Night.Holders(raid, answers)) do
        if s.k ~= me and not inGroup(s.k) then
            local m = roster and roster[s.k]
            out[#out + 1] = { key = s.k, name = short(s.k), role = s.r,
                -- nobody can see whether a guest is online: they are asked
                online = (m and m.online or (not m and roster and AmazingHub.Guest and Org.Guests()[s.k])) and true or false }
        end
    end
    table.sort(out, function(a, b)
        if a.online ~= b.online then return a.online end
        return a.name < b.name
    end)
    return out
end

-- Who the Invite click asks: online and missing.
function Night.ToInvite(missing)
    local out = {}
    for _, m in ipairs(missing) do if m.online then out[#out + 1] = m end end
    return out
end

-- The counts after closing one raid night: every seat holder of the plan (also those who said no) is counted
-- once per raid. `came[key]` = in the lead's group at the close; `start` = the raid's start (UTC).
function Night.Count(stats, raid, answers, came, start)
    local v = Plan.Copy(stats or {})
    v.closed = v.closed or {}
    v.by = v.by or {}
    if v.closed[raid.id] then return v, false end
    for _, s in ipairs(raid.seats) do
        local c = v.by[s.k] or { seated = 0, yes = 0, noInTime = 0, noLate = 0, noShow = 0, came = 0 }
        v.by[s.k] = c
        local a = answers and answers[s.k]
        c.seated = c.seated + 1
        if a and a.a == "yes" then c.yes = c.yes + 1 end
        if a and a.a == "no" then
            if start and a.t <= start - Plan.LATE_NO then c.noInTime = c.noInTime + 1 else c.noLate = c.noLate + 1 end
        elseif came[s.k] then
            c.came = c.came + 1
        else
            c.noShow = c.noShow + 1   -- not there and said nothing
        end
    end
    v.closed[raid.id] = serverNow()
    return v, true
end

-- A stats document as it may travel.
function Org.ValidateStats(v)
    if type(v) ~= "table" or type(v.by) ~= "table" then return nil end
    local out, n = { by = {}, closed = {} }, 0
    for k, c in pairs(v.by) do
        n = n + 1
        if n > Night.MAX_KEYS or type(k) ~= "string" or #k > 80 or type(c) ~= "table" then return nil end
        local row = {}
        for _, f in ipairs(COUNTS) do
            local x = c[f] or 0
            if type(x) ~= "number" or x < 0 or x > 10000 or x ~= math.floor(x) then return nil end
            row[f] = x
        end
        out.by[AmazingHub:LocalMemberKey(k)] = row
    end
    for id, t in pairs(type(v.closed) == "table" and v.closed or {}) do
        if type(id) == "string" and type(t) == "number" then out.closed[id] = t end
    end
    return out
end

function Night.Stats()
    local db = Org.DB()
    local doc = db and db.statsDoc
    return (type(doc) == "table" and type(doc.v) == "table") and doc.v or { by = {}, closed = {} }
end

-- "seated 3, yes 2, came 2, no in time 1, no-show 0": a raider's counts in one line (Planning's list).
function Night.Line(key)
    local c = Night.Stats().by[key]
    if not c then return "" end
    return string.format("seated %d, came %d, yes %d, no %d (late %d), no-show %d", c.seated, c.came, c.yes,
        c.noInTime + c.noLate, c.noLate, c.noShow)
end

-- The week's other nights for a second night of `raid`, best first: how many of its seat holders are free
-- (want or can) that night and hold no seat in another raid then. `pool` = OrgPool entries.
function Night.SecondNights(plan, raid, pool, answers)
    local byId = {}
    for _, p in ipairs(pool) do byId[p.id] = p end
    local busy = {}
    for _, r in ipairs(plan.raids) do
        if r.id ~= raid.id then
            for _, s in ipairs(r.seats) do busy[r.night .. "|" .. s.k] = true end
        end
    end
    local holders = Night.Holders(raid, answers)
    local out = {}
    for n = raid.night + 1, 7 do
        local free = 0
        for _, s in ipairs(holders) do
            local p = byId[s.k]
            local st = p and p.avail:sub(n, n)
            if (st == "W" or st == "C") and not busy[n .. "|" .. s.k] then free = free + 1 end
        end
        out[#out + 1] = { night = n, free = free, of = #holders }
    end
    table.sort(out, function(a, b)
        if a.free ~= b.free then return a.free > b.free end
        return a.night < b.night
    end)
    return out
end

----------------------------------------------------------------------
-- Game side
----------------------------------------------------------------------
local function officer() return AmazingHub.IsOfficer and AmazingHub:IsOfficer() or false end

-- Officers: close one raid night. Who is in my group (and I) counts as came. Returns the stats document.
function Night.Close(week, raidId)
    if not officer() then return nil, "Only officers and raid leads can close a night." end
    local plan = Plan.Published(week)
    local raid = plan and Plan.RaidOf(plan, raidId)
    if not raid then return nil end
    local C = AmazingHub.Compat
    local members = (C and C.GroupRoster) and C.GroupRoster() or {}
    local me = Org.MyKey()
    local came = {}
    for _, s in ipairs(raid.seats) do
        if s.k == me or (C and C.InGroup and C.InGroup(members, s.k)) then came[s.k] = true end
    end
    local start = Plan.When(week, raid.night, Org.Cfg(), raid)
    local v, changed = Night.Count(Night.Stats(), raid, Plan.Answers(week)[raid.id], came, start)
    if not changed then return nil, "This night is closed already." end
    return Org.WriteDoc("stats", v)
end

-- Officers: a second night for an unfinished raid, with the same seats (its own calendar event).
function Night.AddSecond(week, raidId, night)
    if not officer() then return nil, "Only officers and raid leads can add a night." end
    local cfg = Org.Cfg()
    local plan = Plan.Published(week)
    local raid = plan and Plan.RaidOf(plan, raidId)
    if not raid then return nil end
    if not cfg["second" .. raid.size] then return nil, "A second night is switched off for the " .. raid.size .. " (Planning > Settings)." end
    local copy = Plan.Copy(plan)
    local id = raid.id .. "-2"
    if Plan.RaidOf(copy, id) then return nil, "This raid has its second night already." end
    local second = Plan.Copy(raid)
    second.id, second.night, second.second, second.of = id, night, true, raid.id
    table.insert(copy.raids, second)
    return Plan.Publish(copy)
end

-- Invites run through the hub's stepper; a roster of ours needs no web companion, the rest is the hub's check.
-- CompanionImport:CanInvite asks this first (cleanup C4b, Raids; wrapped before): nil for a roster not ours.
function Night.CanInvite(roster)
    if not (type(roster) == "table" and roster.amzOrg) then return nil end
    local C = AmazingHub.Compat
    if not (C and C.IsLeaderOrAssist and C.IsLeaderOrAssist()) then
        local L = AmazingHub.L or {}
        return false, L["Only the group's leader or an assistant can invite."] or "Only the group's leader or an assistant can invite."
    end
    return true
end

----------------------------------------------------------------------
-- The view: Raids > Raid night (officers, and who may run a raid without one: OrgReport.lua, Rep.SeesNight)
----------------------------------------------------------------------
local UI = AmazingHub.UI
local Cc = AmazingHub.Colors or {}
local function colour(name, r, g, b)
    local c = Cc[name]
    if type(c) == "table" then return { c.r, c.g, c.b } end
    return { r, g, b }
end
local GREY, GOLD, WHITE = colour("label", 0.7, 0.7, 0.7), colour("gold", 1, 0.82, 0), { 1, 1, 1 }
local LEFT = 4
local WHY_H = 30        -- room under a raid's head for what the Invite button has to say (two lines)

-- Two pages (admin, 2026-12-15): Raid (when, where, with whom) and Loot (NightLoot.lua).
function AmazingHub:CreateOrgNight(frame)
    -- the colours of the look in use: this file loads before the look is chosen (Core/Style.lua, Style:Resolve)
    for t, name in pairs({ [GREY] = "label", [GOLD] = "gold" }) do
        local c = Cc[name]
        if type(c) == "table" then t[1], t[2], t[3] = c.r, c.g, c.b end
    end
    local pages, page, showPage = {}, "raid", nil
    local function newPage(key, label, i)
        local f = CreateFrame("Frame", nil, frame)
        f:SetPoint("TOPLEFT", 0, -(UI.GAP + 28))
        f:SetPoint("BOTTOMRIGHT", 0, 0)
        local b = UI:CreateButton(frame, label, 90, 22)
        b:SetPoint("TOPLEFT", 4 + (i - 1) * 96, -UI.GAP)
        b:SetScript("OnClick", function() showPage(key) end)
        pages[key] = { frame = f, button = b }
        return f
    end
    local raidPage = newPage("raid", "Raid", 1)
    local lootPage = AmazingHub.NightLoot and newPage("loot", "Loot", 2)
    if lootPage then pages.loot.refresh = AmazingHub.NightLoot.Build(lootPage) end
    if AmazingHub.RaidLead then   -- the small window for the raid itself (Features/RaidLead)
        local b = UI:CreateButton(frame, "Raid lead window", 140, 22)
        b:SetPoint("TOPLEFT", 216, -UI.GAP)
        b:SetScript("OnClick", function() AmazingHub.RaidLead.Window.Toggle() end)
    end

    local scroll, content = UI:CreateScrollFrame(raidPage, "AmazingHubOrgNightScroll")
    scroll:SetPoint("TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", -(UI.SCROLL_GUTTER or 26), 4)
    if UI.BindScrollChildWidth then UI:BindScrollChildWidth(scroll, content) end
    local refresh, note = nil, ""
    local texts, buttons, dds, steppers = {}, {}, {}, {}
    local nT, nB, nD, nS = 0, 0, 0, 0
    local function pooled(list, i, make)
        if not list[i] then list[i] = make() end
        return list[i]
    end
    local function line(str, x, y, w, col, size)
        nT = nT + 1
        local fs = pooled(texts, nT, function() local f = UI:CreateText(content, "", 12); f:SetJustifyH("LEFT"); return f end)
        if AmazingHub.ApplyFont then AmazingHub:ApplyFont(fs, size or 12) end
        col = col or WHITE
        fs:SetTextColor(col[1] or 1, col[2] or 1, col[3] or 1)
        fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", x, -y); fs:SetWidth(w or 740); fs:SetText(str); fs:Show()
        return (fs.GetStringHeight and fs:GetStringHeight() or 12)
    end
    local function button(label, x, y, w, onClick)
        nB = nB + 1
        local b = pooled(buttons, nB, function() return UI:CreateButton(content, "", w, 22) end)
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -y); b:SetWidth(w)
        b.label:SetText(label)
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
    local cards, nC, openRaids = {}, 0, {}      -- openRaids[id]: names shown or not, when somebody chose
    local function raise(b)      -- over the raid's head, which is a frame of its own
        if b.SetFrameLevel and content.GetFrameLevel then b:SetFrameLevel((content:GetFrameLevel() or 1) + 6) end
        return b
    end
    local function stepper(x, y, rosterFn, whyX, whyY, whyW)
        nS = nS + 1
        local s = pooled(steppers, nS, function()
            local holder = {}
            local b
            if UI.CreateRaidStepper then
                b = UI:CreateRaidStepper(content, { roster = function() return holder.fn and holder.fn() end, width = 200 })
            else
                b = UI:CreateButton(content, "Invite", 200, 22)
            end
            b.holder = holder
            return b
        end)
        s.holder.fn = rosterFn
        s:ClearAllPoints(); s:SetPoint("TOPLEFT", x, -y); s:Show()
        local why = rawget(s, "why")
        if why then
            why:ClearAllPoints(); why:SetPoint("TOPLEFT", whyX, -whyY); why:SetWidth(whyW); why:Show()
        end
        return s
    end

    function refresh()
        nT, nB, nD, nS, nC = 0, 0, 0, 0, 0
        local y, seenOne = 0, false
        local W = content.GetWidth and content:GetWidth() or 0
        W = W >= 480 and W - 8 or 740
        local cfg = Org.Cfg()
        local C = AmazingHub.Compat
        local members = (C and C.GroupRoster) and C.GroupRoster() or {}
        local function inGroup(key) return C and C.InGroup and C.InGroup(members, key) or false end
        local me = Org.MyKey()
        local roster = Org.Roster()
        local stats = Night.Stats()
        local today = Org.Today()
        local any = false
        y = y + line("Raid night", LEFT, y, 740, GOLD, 14) + 4
        y = y + line("Invite asks every seated raider who is online and not in your group; a click does one step "
            .. "(invite, make a raid, invite the rest, arrange the groups). Only the group's leader or an assistant can invite. "
            .. "Green light: online. Tick: in your group. Faint: offline.",
            LEFT, y, W, GREY, 11) + 10
        local boss = officer()   -- naming a loot leader, closing a night and a second night stay the officers'
        local LL = AmazingHub.LootLead   -- raid loot leaders (admin, 2026-12-28; Features/Loot/LootLead.lua)
        local function name(key, at)
            local doc, why = LL.Set(key, at)
            note = doc and (at and short(key) .. " is raid loot leader until " .. LL.UntilText(at) .. "."
                or short(key) .. " is no raid loot leader any more.") or (why or "")
            refresh()
        end
        for _, week in ipairs(Plan.WeeksNow()) do
            local plan = Plan.Published(week)
            local first = Org.WeekFirstDay(week)
            local answers = Plan.Answers(week)
            for _, raid in ipairs(plan and plan.raids or {}) do
                local day = first + raid.night - 1
                if day >= today - 1 then
                    any = true
                    local _, m, d = Org.CivilFromDays(day)
                    local r, tonight, closed = raid, day == today, stats.closed and stats.closed[raid.id]
                    local first1 = not seenOne
                    seenOne = true
                    -- The names of tonight's raid (or the next one) are open, the later ones folded, until a click says so.
                    local open = openRaids[raid.id]
                    if open == nil then open = tonight or first1 end
                    local people, online, of = { T = {}, H = {}, D = {} }, 0, 0
                    local away = {}
                    for _, x in ipairs(Night.Missing(raid, answers[raid.id], roster, inGroup, me)) do away[x.key] = x end
                    for _, s in ipairs(Night.Holders(raid, answers[raid.id])) do
                        local g, x = roster and roster[s.k], away[s.k]
                        local saved = AmazingHub.db and AmazingHub.db.members and AmazingHub.db.members[s.k]
                        local p = { name = short(s.k), class = g and g.class or saved and saved.class,
                            inGroup = x == nil and s.k ~= me, online = x == nil or x.online }
                        table.insert(people[s.r] or people.D, p)
                        of = of + 1
                        if p.online then online = online + 1 end
                    end
                    for _, list in pairs(people) do table.sort(list, function(a, b) return a.name < b.name end) end
                    nC = nC + 1
                    local card = cards[nC] or AmazingHub.NightCard.New(content)
                    cards[nC] = card
                    card:ClearAllPoints(); card:SetPoint("TOPLEFT", LEFT, -y); card:Show()
                    local h, bx, by = AmazingHub.NightCard.Fill(card, W - LEFT, {
                        title = Plan.RaidTitle(raid) .. (tonight and " \194\183 tonight" or ""), raid = Plan.raidName(raid.size),
                        sub = string.format("%s %02d.%02d. %s. Lead: %s. %d of %d online.", Org.WeekdayName(day), d, m,
                            Plan.TimeLabel(cfg, raid), raid.lead and short(raid.lead) or "none", online, of)
                            .. (raid.xt and string.format(" Could run %d hour%s longer.", raid.xt, raid.xt > 1 and "s" or "") or ""),
                        people = open and people or nil, gap = open and WHY_H or 0,
                        buttons = open and ((closed or not boss) and 308 or 420) or 104,
                    })
                    local x = LEFT + bx - 100
                    raise(button(open and "Hide names" or "Show names", x, y + by, 100, function()
                        openRaids[r.id] = not open
                        refresh()
                    end))
                    if open then
                        if boss and not closed then
                            x = x - 112
                            raise(button("Close the night", x, y + by, 108, function()
                                local doc, why = Night.Close(week, r.id)
                                note = doc and ("Closed " .. Plan.RaidTitle(r) .. ": who was in your group counts as came.") or (why or "")
                                refresh()
                            end))
                        end
                        local top = AmazingHub.NightCard.Beside(card, W - LEFT) and (card.pics and 64 or 52) or (card.pics and 94 or 84)
                        local s = raise(stepper(x - 204, y + by, function() return Night.Roster(r, answers[r.id]) end,
                            LEFT + 8, y + top + 2, W - 24))
                        -- One red button on the page: tonight's (or the next raid's) invite.
                        if UI.SetButtonVariant then UI:SetButtonVariant(s, first1 and "primary" or nil) end
                    end
                    y = y + h
                    if open then
                    local PS = AmazingHub.PlayerSetup   -- DBM or BigWigs (admin, 2026-12-15)
                    if PS then
                        local keys = {}
                        for _, s in ipairs(Night.Holders(raid, answers[raid.id])) do keys[#keys + 1] = s.k end
                        local none, unknown = PS.Without(keys)
                        for _, e in ipairs({ { "No raid addon (DBM or BigWigs): ", none }, { "Raid addon not known: ", unknown } }) do
                            local names = {}
                            for i, k in ipairs(e[2]) do names[i] = short(k) end
                            table.sort(names)
                            if #names > 0 then y = y + line(e[1] .. table.concat(names, ", "), LEFT + 12, y, W - 24, GREY, 11) + 2 end
                        end
                        y = y + 4
                    end
                    if closed then
                        y = y + line("Closed: the counts are kept.", LEFT + 12, y, W - 24, GREY, 11) + 6
                    end
                    local who = LL and boss and LL.Choices(raid) or {}
                    if #who > 0 then
                        dropdown("Raid loot leader for this raid ...", LEFT, y, 300, who, function(v) name(v, LL.RaidUntil(week, r)) end)
                        y = y + 28
                    end
                    if boss and cfg["second" .. raid.size] and not raid.second and not Plan.RaidOf(plan, raid.id .. "-2") then
                        local built = Plan.PoolFor(week)
                        local opts = {}
                        for _, n in ipairs(Night.SecondNights(plan, raid, built.all, answers[raid.id])) do
                            opts[#opts + 1] = { value = n.night, text = string.format("%s: %d of %d free",
                                Org.WeekdayName(first + n.night - 1), n.free, n.of) }
                        end
                        if #opts > 0 then
                            dropdown("Add a second night ...", LEFT, y, 260, opts, function(v)
                                local doc, why = Night.AddSecond(week, r.id, v)
                                note = doc and "Second night published, with its own calendar event." or (why or "")
                                refresh()
                            end)
                            y = y + 28
                        end
                    end
                    end   -- of the open raid
                    y = y + 14
                end
            end
        end
        if not any then
            y = y + line("No published raid this week or next.", LEFT, y, 740, GREY) + 4
        end
        if LL and boss then
            y = y + line("Raid loot leader", LEFT, y, 740, GOLD, 13) + 2
            y = y + line("The lead of a published raid" .. (LL.Limit() >= LL.Rank() and " and everybody with the rank " .. LL.RankName() or "") .. " can be loot master without this. "
                .. "Here you name somebody else, while both of you are online.", LEFT, y, 540, GREY, 11) + 4
            for _, l in ipairs(LL.Now()) do
                line(l.name .. ", until " .. LL.UntilText(l.t), LEFT + 12, y + 4, 300)
                button("Take back", LEFT + 320, y, 100, function() name(l.key) end)
                y = y + 26
            end
            dropdown("Until tomorrow, somebody online ...", LEFT, y, 300, LL.Choices(), function(v) name(v, GetServerTime() + 86400) end)
            y = y + 32
        end
        if note ~= "" then y = y + line(note, LEFT, y + 6, 740, GOLD) + 12 end
        for i = nT + 1, #texts do texts[i]:Hide() end
        for i = nB + 1, #buttons do buttons[i]:Hide() end
        for i = nD + 1, #dds do dds[i]:Hide() end
        for i = nC + 1, #cards do cards[i]:Hide() end
        for i = nS + 1, #steppers do
            steppers[i]:Hide()
            local why = rawget(steppers[i], "why")
            if why then why:Hide() end
        end
        content:SetHeight(y + 30)
        if AmazingHub.RefreshRaidSteppers then pcall(AmazingHub.RefreshRaidSteppers, AmazingHub) end
    end

    pages.raid.refresh = refresh
    function showPage(key, quiet)   -- quiet: built, not filled until it is shown (members never open it)
        page = pages[key] and key or "raid"
        for k, p in pairs(pages) do
            p.frame:SetShown(k == page)
            UI:SetSelected(p.button, k == page)
        end
        if not quiet then AmazingHub:SafeCall(pages[page].refresh) end
    end
    showPage("raid", true)
    frame.ShowPage = showPage
    local function again() showPage(page) end
    frame:HookScript("OnShow", again)
    -- The names' columns follow the window's width (drawn again once the dragging rests).
    local waiting, width = false, nil
    content:HookScript("OnSizeChanged", function(_, w)
        if waiting or not w or w == width or not raidPage:IsVisible() then return end
        waiting = true
        C_Timer.After(0.2, function()
            waiting, width = false, content:GetWidth()
            if raidPage:IsVisible() then AmazingHub:SafeCall(refresh) end
        end)
    end)
    return again
end

return Night
