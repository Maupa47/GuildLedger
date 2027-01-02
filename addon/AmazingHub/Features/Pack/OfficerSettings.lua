----------------------------------------------------------------------
-- Amazing Hub - Settings > Officers: every setting only officers can change, on one page
-- (Amazing Forever Guild Pack; our own file, not upstream; admin, 2027-01-01: "a complete overview over all officer
-- settings".)
--
-- The settings stay where they were too: Loot > Rules, Loot > Points, Raids > Planning, Guild rules, a member's
-- window, Leadership > Notes and marks. Both places call the same setters, and where a form already existed the same
-- drawing function; nothing here stores anything of its own. A new officer setting gets a line here as well.
--
-- UI/SettingsPanel.lua makes the page for officers only and calls OS.Build(F, rules) on its Form; `rules` adds the
-- sections of Guild rules. Every section starts closed: the page is then the list of what there is.
----------------------------------------------------------------------
local UI = AmazingHub.UI
local C = AmazingHub.Colors

local OS = {}
AmazingHub.OfficerSettings = OS

local TITLE = {
    points = "Loot: points",
    rules = "Loot: bidding, reserves and rolls",
    names = "Loot: disenchanters and bank characters",
    items = "Loot: special items",
    switches = "Raids: second nights and old screens",
    warnings = "Warnings",
    notes = "Notes, safe list and history (this PC)",
    alerts = "Officer messages (this PC)",
    reports = "Raids without an officer: who may pass on what",
    more = "More officer pages",
}
-- The planning numbers' sections, by their name in Raids > Planning (OrgPlanning.lua).
local GROUP_TITLE = { ["Sign-up and times"] = "Raids: sign-up and times", ["Seats per raid"] = "Raids: seats",
    ["The solver's weights"] = "Raids: weights of the draft" }
local function groupTitle(name) return GROUP_TITLE[name] or ("Raids: " .. name) end

local function hidden(key) return AmazingHub.LootHidden and AmazingHub.LootHidden(key) or false end

----------------------------------------------------------------------
-- Rows
----------------------------------------------------------------------
-- What a form shows, as one string: a form that draws itself is drawn again only when this changed.
local function signature(v)
    if type(v) ~= "table" then return tostring(v) end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for i, k in ipairs(keys) do keys[i] = tostring(k) .. "=" .. signature(v[k]) end
    return "{" .. table.concat(keys, ",") .. "}"
end

-- A row another screen's function draws: draw(frame, redraw) answers the height it took. Drawn when its section is
-- open, and again when the width or what `state` answers changed.
local function drawn(F, state, draw)
    local f = CreateFrame("Frame", nil, F.content)
    f:SetSize(1, 1)
    local last, height
    local function redraw() last = nil; F:Layout() end
    F:Row(f, { wide = true, gap = 12, place = function(_, w)
        local now = w .. "|" .. signature(state())
        if now ~= last then
            last = now
            for _, child in pairs({ f:GetChildren() }) do child:Hide() end
            for _, region in pairs({ f:GetRegions() }) do region:Hide() end
            height = math.max(1, draw(f, redraw) or 1)
            f:SetHeight(height)
        end
        return height
    end })
    return f
end

-- A label and a dropdown. options = { { value, text }, ... } or a function that answers them.
local function choice(F, label, options, get, set)
    local f = CreateFrame("Frame", nil, F.content)
    f:SetSize(1, 24)
    local lbl = UI:CreateText(f, label, 12, C.text.r, C.text.g, C.text.b)
    lbl:SetPoint("LEFT", 0, 0)
    lbl:SetJustifyH("LEFT")
    local dd = UI:CreateDropdown(f, 230, 22)
    dd.onSelect = function(_, v) set(v); F:Refresh() end
    F:Sync(function()
        local list = {}
        for i, o in ipairs(type(options) == "function" and options() or options) do list[i] = { value = o[1], text = o[2] } end
        dd:SetOptions(list)
        dd:SetValue(get())
    end)
    F:Row(f, { wide = true, place = function(_, w)
        local lw = math.min(260, math.floor(w * 0.4))
        lbl:SetWidth(lw)
        dd:ClearAllPoints()
        dd:SetPoint("LEFT", f, "LEFT", lw + 8, 0)
        return 24
    end })
    f.dropdown, f.choiceLabel = dd, label
    return f
end

-- A box with Save whose setter may refuse: what is in force comes back into the box, and the player reads why.
local function saved(F, label, opts)
    return F:Field(label, { w = opts.w or 60, max = opts.max or 3, numeric = opts.numeric, hint = opts.hint, get = opts.get,
        save = function(box)
            if opts.set(box:GetText()) == false and opts.refused then AmazingHub:Print(opts.refused) end
            box:SetText(tostring(opts.get() or ""))
        end })
end

----------------------------------------------------------------------
-- Loot
----------------------------------------------------------------------
local function buildLoot(F)
    local P, LS, LM, LP = AmazingHub.Points, AmazingHub.LootScreens, AmazingHub.LootMaster, AmazingHub.LootPack
    local function config()
        local p = AmazingHub.db and AmazingHub.db.points
        return type(p) == "table" and type(p.config) == "table" and p.config or {}
    end
    if P and AmazingHub.DrawPointsSettings then
        if LS and LS.RaidEndOn then LS.RaidEndOn() end   -- paid unless switched off, as Loot > Points shows it
        F:Section(TITLE.points)
        F:Note("For the whole guild. Also in Loot > Points > Account settings.")
        drawn(F, config, function(f, redraw) AmazingHub.DrawPointsSettings(f, "", redraw); return f:GetHeight() end)
    end
    if not (LS and LS.DrawRules and LM and LP) then return end
    local function state() return { config(), LM:LootSettings("") } end
    F:Section(TITLE.rules)
    F:Note("Also in Loot > Rules.")
    drawn(F, state, function(f, redraw) return LS.DrawRules(f, 0, redraw) end)
    F:Section(TITLE.names)
    F:Note("Also in Loot > Rules.")
    drawn(F, state, function(f, redraw) return LS.DrawNames(f, 0, redraw, true) end)
    F:Section(TITLE.items)
    F:Note("Also in Loot > Rules.")
    drawn(F, state, function(f, redraw) return LS.DrawItems(f, 0, redraw) end)
end

----------------------------------------------------------------------
-- Raids: the planning's numbers. One Save per section, because every save is one message to the whole guild.
----------------------------------------------------------------------
local LABEL_W, BOX_W = 348, 50

-- The settings in force with `values` over them, saved and sent. Answers true, or nil and a sentence.
function OS.SaveRaids(values)
    local Org = AmazingHub.Org
    local all, label = Org.Cfg(), {}
    for k, v in pairs(values) do all[k] = v end
    local doc, why = Org.SetCfg(all)
    if doc then return true end
    for _, group in ipairs(AmazingHub.OrgSettings.groups) do
        for _, item in ipairs(group[2]) do label[item[1]] = item[2] end
    end
    return nil, (tostring(why or "Not saved."):gsub('"([%w_]+)"', function(k) return '"' .. (label[k] or k) .. '"' end))
end

local function buildGroup(F, group)
    local Org = AmazingHub.Org
    F:Section(groupTitle(group[1]))
    F:Note("For the whole guild. Also in Raids > Planning.")
    local boxes, typedIn, said = {}, {}, ""   -- typedIn: by key, a box holding something not saved yet
    local status
    local function say(text) said = text; if status then status:SetText(text) end end
    F:Grid(function(holder, item)
        local cell = CreateFrame("Frame", nil, holder)
        cell:SetSize(LABEL_W + BOX_W, 22)
        local lbl = UI:CreateText(cell, item[2], 11, C.text.r, C.text.g, C.text.b)
        lbl:SetPoint("LEFT", 0, 0)
        lbl:SetWidth(LABEL_W - 6)
        lbl:SetJustifyH("LEFT")
        if lbl.SetWordWrap then lbl:SetWordWrap(false) end
        local box = UI:CreateInput(cell, BOX_W, 20, { max = 4 })
        box:SetPoint("LEFT", cell, "LEFT", LABEL_W, 0)
        box:HookScript("OnTextChanged", function(_, typed)
            if typed then typedIn[item[1]] = true; say("Changed, not saved yet.") end
        end)
        box.orgKey = item[1]
        boxes[item[1]] = box
        return cell
    end, group[2], 22, { gap = 10 })
    local function save()
        local values = {}   -- only what was typed: what another officer changed meanwhile stays
        for _, item in ipairs(group[2]) do
            if typedIn[item[1]] then
                local v = tonumber(boxes[item[1]]:GetText())
                if v == nil then say('"' .. item[2] .. '" is not a number.'); return end
                values[item[1]] = v
            end
        end
        if next(values) == nil then say("Nothing changed."); return end
        local ok, why = OS.SaveRaids(values)
        if ok then typedIn = {} end
        say(ok and "Saved and sent to the guild." or why)
        F:Refresh()
    end
    F:Buttons({ { "Save", save, w = 100 }, { "Undo changes", function() typedIn = {}; say(""); F:Refresh() end, w = 130 } },
        { gap = 12 })
    status = F:Note("", { gap = 6 })
    F:Sync(function()
        status:SetText(said)
        local cfg = Org.Cfg()
        for k, box in pairs(boxes) do
            if not typedIn[k] then box:SetText(tostring(cfg[k])) end
        end
    end)
end

local function buildRaids(F)
    local lists = AmazingHub.OrgSettings
    if not (AmazingHub.Org and lists) then return end
    for _, group in ipairs(lists.groups) do buildGroup(F, group) end
    F:Section(TITLE.switches)
    F:Note("For the whole guild. Also in Raids > Planning.")
    for _, item in ipairs(lists.switches) do
        F:Check(item[2], nil, function() return AmazingHub.Org.Cfg()[item[1]] end, function(on)
            local ok, why = OS.SaveRaids({ [item[1]] = on })
            if not ok then AmazingHub:Print(why) end
        end)
    end
end

-- Who may hand out loot and report a raid without an officer (Features/Raids/OrgReport.lua; admin, 2027-01-02).
local function buildReports(F)
    local Rep = AmazingHub.OrgReport
    if not Rep then return end
    F:Section(TITLE.reports)
    F:Note("For the whole guild: the lowest rank whose addon passes it on to the officers, and so to the collectors. The lead of a"
        .. " published raid and a raid loot leader always may, for that raid.")
    for _, k in ipairs(Rep.KINDS) do
        choice(F, k[2] .. ":", function() return Rep.Choices(k[1]) end, function() return Rep.Limit(k[1]) end, function(v)
            local ok, why = Rep.SetLimit(k[1], v)
            if not ok and why then AmazingHub:Print(why) end
        end)
    end
end

----------------------------------------------------------------------
-- Warnings (Discipline.lua)
----------------------------------------------------------------------
local BAN_DAYS = { 1, 3, 7, 14, 30 }
local STEPS = 4

-- The step `i` of the guild's ladder as the dropdown's value: "none", "rank" or the days of a ban.
function OS.Step(ladder, i)
    local r = ladder[math.min(i, #ladder)]
    return r.action == "tempban" and r.days or r.action
end
-- The ladder with step `i` changed; a shorter one is first filled up with its last step, which is what it meant.
function OS.WithStep(ladder, i, value)
    local out = {}
    for n = 1, math.max(STEPS, #ladder) do
        local v = n == i and value or OS.Step(ladder, n)
        out[n] = type(v) == "number" and { action = "tempban", days = v } or { action = v }
    end
    return out
end

local function buildWarnings(F)
    local D = AmazingHub.Discipline
    if not D then return end
    F:Section(TITLE.warnings)
    F:Note("For the whole guild. An officer writes a warning in a member's window; what a step suggests is never done"
        .. " by itself.")
    saved(F, "A warning counts for (days):", { numeric = true, hint = D.MIN_TERM .. " to " .. D.MAX_TERM,
        get = function() return D:GetTerm() end, set = function(v) return (D:SetTerm(v)) end,
        refused = string.format("The days must be a whole number from %d to %d.", D.MIN_TERM, D.MAX_TERM) })
    saved(F, "Punishment rank:", { w = 160, max = 48, hint = "Empty: none",
        get = function() return D:GetPunishRank() or "" end, set = function(v) return D:SetPunishRank(strtrim(v or "")) end })
    for i = 1, STEPS do
        choice(F, i == STEPS and ("Warning " .. i .. " and every later one:") or ("Warning " .. i .. ":"), function()
            local list, now, known = { { "none", "Only write it down" }, { "rank", "Suggest the punishment rank" } },
                OS.Step(D:GetLadder(), i), false
            for _, d in ipairs(BAN_DAYS) do
                known = known or d == now
                list[#list + 1] = { d, string.format("Suggest a ban for %d %s", d, d == 1 and "day" or "days") }
            end
            if type(now) == "number" and not known then list[#list + 1] = { now, string.format("Suggest a ban for %d days", now) } end
            return list
        end, function() return OS.Step(D:GetLadder(), i) end,
        function(v) D:SetLadder(OS.WithStep(D:GetLadder(), i, v)) end)
    end
end

----------------------------------------------------------------------
-- This officer's own PC
----------------------------------------------------------------------
local LEVEL_TEXT = { milestones = "Milestones only", all = "Every level", off = "None" }

local function buildNotes(F)
    local ND, MM, MH = AmazingHub.NoteDates, AmazingHub.MemberMarks, AmazingHub.MemberHistory
    if not (ND or MM or MH) then return end
    F:Section(TITLE.notes)
    F:Note("Saved on this PC only: every officer chooses for themselves. Also in Leadership > Notes and marks.")
    if ND then
        choice(F, "Join dates go into:", { { "officer", "The officer note" }, { "public", "The public note" } },
            function() return ND:Target() end, function(v) ND:SetTarget(v) end)
        choice(F, "Dates are written as:", function()
            local list = {}
            for i, f in ipairs(ND.FORMATS) do list[i] = { f, f } end
            return list
        end, function() return ND:FormatId() end, function(v) ND:SetFormat(v) end)
        choice(F, "Dates in notes are read:", { { "auto", "By language" }, { "dmy", "Day first" }, { "mdy", "Month first" } },
            function() return ND:OrderSetting() end, function(v) ND:SetOrder(v) end)
        F:Check("Write \"" .. tostring(ND.LABEL) .. "\" in front of the date", nil,
            function() return ND:UseLabel() end, function(on) ND:SetLabel(on) end)
        F:Check("Also write dates the hub only saw", "The first time it looked at the guild, for example.",
            function() return ND:WithSeen() end, function(on) ND:SetWithSeen(on) end)
    end
    if MM then
        saved(F, "Safe tag in notes:", { w = 100, max = MM.TAG_MAX, hint = "A member with it is on the safe list",
            get = function() return MM:SafeTag() end, set = function(v) return MM:SetSafeTag(strtrim(v or "")) end })
    end
    if MH then
        saved(F, "Tell me who comes back after:", { numeric = true, hint = "Days offline. 0 = never",
            get = function() return MH:BackDays() end, set = function(v) return MH:SetBackDays(tonumber(v) or -1) end,
            refused = string.format("The days must be a whole number from 0 to %d.", MH.BACK_MAX) })
        local modes = {}
        for i, m in ipairs(MH.LEVEL_MODES) do modes[i] = { m, LEVEL_TEXT[m] or m } end
        choice(F, "Level-ups in the audit log:", modes, function() return MH:GetLevelMode() end, function(v) MH:SetLevelMode(v) end)
    end
end

local function buildAlerts(F)
    local BD, mentions = AmazingHub.Birthdays, AmazingHub.db and AmazingHub.db.mentions
    if not (BD or mentions) then return end
    F:Section(TITLE.alerts)
    F:Note("Saved on this PC only. Also in Profile and in Chat and alerts.")
    if BD then
        F:Check("Announce birthdays in guild chat", "One line on the day for each member, however many officers are online.",
            function() return BD:AnnounceOn() end, function(on) BD:SetAnnounce(on) end)
    end
    if mentions then
        local function on() return mentions.enabled and true or false end
        F:Check("Alert me when my name or a watch-word comes up in officer chat",
            "Needs the alert for my name, in Chat and alerts.", function() return mentions.officer end,
            function(v) mentions.officer = v end, { enabled = on })
        F:Check("Alert me when somebody calls the officers in guild chat", nil, function() return mentions.officerCall end,
            function(v) mentions.officerCall = v end, { enabled = on })
    end
end

----------------------------------------------------------------------
-- What is work, not a setting: where it is
----------------------------------------------------------------------
local MORE = {
    { "Points", "Give or take points, pay the raid, confirm alts", "loot", "accounts" },
    { "Planning", "Sign-ups, approve raid leads and guests", "raids", "planning" },
    { "Draft", "Close nights, add raids, propose and publish", "raids", "draft" },
    { "Raid night", "Invite, name a raid loot leader, close the night", "raids", "night" },
    { "Raid data", "Declines, no-shows and unusual sign-ups", "management", "data" },
    { "Presets", "Limits for lists of members: inactive, regulars", "management", "presets" },
    { "Ban list", "Who may not come back, and until when", "management", "ban" },
    { "Message of the day", "And the guild information", "management", "motd" },
    { "Written guild rules", "What members read in Guild > Rules", "guild", "rules" },
}
local function buildMore(F)
    F:Section(TITLE.more)
    for _, m in ipairs(MORE) do
        local id, sub = m[3], m[4]
        F:Action(m[1], m[2], function() UI:OpenWindow(id, sub) end)
    end
end

----------------------------------------------------------------------
-- The page
----------------------------------------------------------------------
-- A part that cannot be built (a module off or missing) leaves the others standing.
local function part(F, build, ...)
    local ok, err = pcall(build, F, ...)
    if not ok and AmazingHub.Debug then AmazingHub:Debug("Settings officers: " .. tostring(err)) end
end

function OS.Build(F, rules)
    F.allClosed, F.tight = true, true   -- SettingsPlus.Fold, Form:Section: the closed page is the overview
    F:Note("Everything only officers can change, in one place. Click a line to open it. The settings are also still"
        .. " where they were.", { gap = 0 })
    part(F, buildLoot)
    part(F, buildRaids)
    part(F, buildReports)
    if rules then part(F, rules, true) end
    part(F, buildWarnings)
    part(F, buildNotes)
    part(F, buildAlerts)
    if AmazingHub.SettingsPlus then part(F, AmazingHub.SettingsPlus.BuildCollector) end
    part(F, buildMore)
end

-- What the title bar's search finds here besides switches (SettingsPlus.Index): { label, section }.
function OS.Lines()
    local out = {}
    local function add(section, label) out[#out + 1] = { section = section, label = (label:gsub(":$", "")) } end
    if AmazingHub.LootScreens and AmazingHub.LootScreens.DrawRules then
        for _, f in ipairs(AmazingHub.PointsFields or {}) do
            if not f.epgp and not hidden(f.key) then add(TITLE.points, f.label) end
        end
        for _, l in ipairs({ "Off spec pays (%)", "Lowest main spec bid", "Guests start with" }) do add(TITLE.points, l) end
        for _, l in ipairs({ "Attendance for main spec (%)", "Bidding", "Soft reserves", "Time to answer (seconds)" }) do add(TITLE.rules, l) end
    end
    for _, group in ipairs(AmazingHub.OrgSettings and AmazingHub.OrgSettings.groups or {}) do
        for _, item in ipairs(group[2]) do add(groupTitle(group[1]), item[2]) end
    end
    for _, k in ipairs(AmazingHub.OrgReport and AmazingHub.OrgReport.KINDS or {}) do add(TITLE.reports, k[2]) end
    if AmazingHub.Discipline then
        add(TITLE.warnings, "A warning counts for (days)")
        add(TITLE.warnings, "Punishment rank")
    end
    return out
end
