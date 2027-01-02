----------------------------------------------------------------------
-- Amazing Hub - the Now page as widgets
-- (Amazing Forever Guild Pack 0.8.0; our own file, not upstream.)
--
-- Upstream's Now tab is a fixed column (next raid, needs me, bulletin, activity) beside a fixed grid of
-- cards. Here the whole page is one grid of widgets, and the player chooses in Settings > Interface >
-- "Now page" which ones show, how many sit in a row and how tall they are (admin's decision 2026-11-26).
--
-- What was the column is now four widgets, drawn here from the same data (UI.Agora:NextRaid, NeedsMe,
-- Notices, Activity). Upstream's cards (next event, readiness, guild pulse, recruitment, loot, guild chat)
-- stay upstream's: AmazingHub:CreateDashboardPanel builds and fills them, this file only places them (it
-- replaces the grid's Layout). Two widgets are new: craft orders and the guild bank.
--
----------------------------------------------------------------------
local UI = AmazingHub.UI
local C = AmazingHub.Colors

local Now = {}
AmazingHub.NowWidgets = Now

local WHITE = "Interface\\Buttons\\WHITE8x8"
local PAD, HDR_H, STACK = 12, 12, 8       -- as upstream's cards (Features/Now/Dashboard.lua)
local BODY_TOP = PAD + HDR_H + STACK
local GUTTER = 12
local MIN_W = 240                         -- a widget is never narrower: fewer sit in a row instead
local ROW_H = 22
local MARK = 6
local RECENT_ORDERS = 8
local DASH = "\226\128\148"
local DOT = " \194\183 "

-- In the order they are placed unless the player changed it (the admin's order, 2026-12-01). `on` is the default. Upstream's cards are named by `card`, their place in
-- the list CreateDashboardPanel keeps (panel.dash.cards).
Now.WIDGETS = {
    { id = "adjust",   label = "Adjust widgets (leads to these settings)", on = true },
    { id = "needs",    label = "Needs me",                            on = true },
    { id = "raid",     label = "Next raid",                           on = true },
    { id = "orders",   label = "Craft orders",                        on = true },
    { id = "chat",     label = "Guild chat",                          on = true,  card = 6 },
    { id = "activity", label = "Activity",                            on = true },
    { id = "myraids",  label = "My raids (Raids > This week)",     on = true },
    { id = "bulletin", label = "Bulletin (only while a notice runs)", on = true },
    { id = "event",    label = "Next event, with your answer",        on = true,  card = 1 },
    { id = "pulse",    label = "Guild pulse",                         on = true,  card = 3 },
    { id = "bank",     label = "Guild bank",                          on = true },
    { id = "loot",     label = "Your loot",                           on = true,  card = 5 },
    { id = "ready",    label = "Your readiness (the raids countdown)", on = true, card = 2 },
    { id = "recruit",  label = "Recruitment",                         on = false, card = 4 },
}
Now.SECTION = "Now page widgets"   -- the Settings section (SettingsPlus.lua), and what the search finds
Now.SIZES = { small = 150, medium = 190, large = 250 }
Now.SIZE_ORDER = { "small", "medium", "large" }
Now.MAX_PER_ROW = 4
Now.MAX_SPAN = 3   -- a widget can be 1, 2 or 3 places high

local function T(k) local L = AmazingHub.L; return L and L[k] or k end
local function now() return (GetServerTime and GetServerTime()) or time() end

----------------------------------------------------------------------
-- Settings
----------------------------------------------------------------------
local function saved()
    local s = AmazingHub:GetSetting("nowWidgets")
    if type(s) ~= "table" then
        s = {}
        AmazingHub:SetSetting("nowWidgets", s)
    end
    return s
end

function Now.IsOn(id)
    local v = saved()[id]
    if v ~= nil then return v == true end
    for _, w in ipairs(Now.WIDGETS) do
        if w.id == id then return w.on end
    end
    return false
end

function Now.SetOn(id, on)
    saved()[id] = on and true or false
    Now.Apply()
end

-- The widgets in the player's order: the saved order first (settings.nowOrder, a list of ids), then
-- any widget it does not name, in the order above.
function Now.Ordered()
    local byId, out, seen = {}, {}, {}
    for _, w in ipairs(Now.WIDGETS) do byId[w.id] = w end
    local order = AmazingHub:GetSetting("nowOrder")
    for _, id in ipairs(type(order) == "table" and order or {}) do
        if byId[id] and not seen[id] then
            seen[id] = true
            out[#out + 1] = byId[id]
        end
    end
    for _, w in ipairs(Now.WIDGETS) do
        if not seen[w.id] then out[#out + 1] = w end
    end
    return out
end

-- Moves a widget one place up (-1) or down (1). False at either end.
function Now.Move(id, by)
    local ids, at = {}, nil
    for i, w in ipairs(Now.Ordered()) do
        ids[i] = w.id
        if w.id == id then at = i end
    end
    local to = at and at + (by < 0 and -1 or 1)
    if not to or to < 1 or to > #ids then return false end
    ids[at], ids[to] = ids[to], ids[at]
    AmazingHub:SetSetting("nowOrder", ids)
    Now.Apply()
    return true
end

function Now.ResetOrder()
    AmazingHub:SetSetting("nowOrder", nil)
    Now.Apply()
end

function Now.PerRow()
    local n = math.floor(tonumber(AmazingHub:GetSetting("nowPerRow")) or 3)
    return math.max(1, math.min(Now.MAX_PER_ROW, n))
end

function Now.SetPerRow(n)
    AmazingHub:SetSetting("nowPerRow", math.max(1, math.min(Now.MAX_PER_ROW, math.floor(tonumber(n) or 3))))
    Now.Apply()
end

function Now.Size()
    local s = AmazingHub:GetSetting("nowSize")
    return Now.SIZES[s] and s or "medium"
end

function Now.SetSize(s)
    if Now.SIZES[s] then AmazingHub:SetSetting("nowSize", s) end
    Now.Apply()
end

-- How many places high one widget is (settings.nowSpan[id], 1 by default).
function Now.Span(id)
    local t = AmazingHub:GetSetting("nowSpan")
    local n = type(t) == "table" and tonumber(t[id]) or 1
    return math.max(1, math.min(Now.MAX_SPAN, math.floor(n or 1)))
end

function Now.SetSpan(id, n)
    local t = AmazingHub:GetSetting("nowSpan")
    if type(t) ~= "table" then
        t = {}
        AmazingHub:SetSetting("nowSpan", t)
    end
    n = math.max(1, math.min(Now.MAX_SPAN, math.floor(tonumber(n) or 1)))
    t[id] = n > 1 and n or nil
    Now.Apply()
end

-- Places widgets of the given heights (spans) in `cols` columns, reading order: each takes the first free place
-- (top left to bottom right) with room below it for its height. Returns { col, row } per widget (0-based) and
-- the rows used. Three columns, the second widget 2 high: it takes places 2 and 5.
function Now.Place(cols, spans)
    local taken, out, rows = {}, {}, 0
    local function free(r, c, h)
        for k = 0, h - 1 do if taken[(r + k) * cols + c] then return false end end
        return true
    end
    for i, h in ipairs(spans) do
        local at = 0
        while not free(math.floor(at / cols), at % cols, h) do at = at + 1 end
        local r, c = math.floor(at / cols), at % cols
        for k = 0, h - 1 do taken[(r + k) * cols + c] = true end
        out[i] = { col = c, row = r }
        rows = math.max(rows, r + h)
    end
    return out, rows
end

-- `n` widgets in a page `w` wide: columns, a widget's width and height, the height used (`rows` when the
-- placement is known, else n / cols).
function Now.Grid(w, n, gutter, rows)
    local g = gutter or GUTTER
    local cols = math.max(1, math.min(Now.PerRow(), math.floor((w + g) / (MIN_W + g))))
    local cw = math.floor((w - g * (cols - 1)) / cols)
    local ch = Now.SIZES[Now.Size()]
    rows = rows or math.ceil(n / cols)
    return cols, cw, ch, rows * ch + math.max(0, rows - 1) * g
end

----------------------------------------------------------------------
-- Pieces
----------------------------------------------------------------------
local function allowed(id) return UI:IsFeatureAllowed(UI:GetFeature(id)) end

local function clean(s)
    return AmazingHub.SanitizeUserText and AmazingHub:SanitizeUserText(s) or s
end

local function hex(c)
    return string.format("|cff%02x%02x%02x", math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5),
        math.floor(c.b * 255 + 0.5))
end

function Now.Money(copper)
    copper = tonumber(copper) or 0
    local g, s = math.floor(copper / 10000), math.floor((copper % 10000) / 100)
    if g > 0 then return string.format("%d%sg|r %d%ss|r", g, hex(C.gold), s, hex(C.textSoft)) end
    return string.format("%d%ss|r", s, hex(C.textSoft))
end

local function newText(parent, size, role, col)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    AmazingHub:ApplyFont(fs, size, role)
    fs:SetShadowOffset(0, 0)
    fs:SetTextColor(col.r, col.g, col.b)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

-- A widget of our own: a panel with a title and a body, as upstream's cards. `open` (optional) is what a
-- click on the ">" in its corner does.
local function makeCard(parent, title, open)
    local card = UI:CreatePanel(parent, nil, (parent:GetFrameLevel() or 1) + 1)
    card:SetBackdropColor(C.panel.r, C.panel.g, C.panel.b, 1)
    local hdr = UI:CreateHeaderText(card, title)
    hdr:SetPoint("TOPLEFT", PAD, -PAD)
    hdr:SetPoint("RIGHT", card, "RIGHT", -(PAD + 16), 0)
    hdr:SetWordWrap(false)
    hdr:SetJustifyH("LEFT")
    card.hdr = hdr
    local body = CreateFrame("Frame", nil, card)
    body:SetPoint("TOPLEFT", PAD, -BODY_TOP)
    body:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    card.body = body
    card.innerW, card.innerH = 1, 1
    if open then
        local arrow = UI:CreateText(card, ">", 12, C.label.r, C.label.g, C.label.b)
        arrow:SetPoint("TOPRIGHT", -PAD, -(PAD - 2))
        local hit = CreateFrame("Button", nil, card)
        hit:SetPoint("TOPRIGHT", -4, -4)
        hit:SetSize(28, 22)
        hit:SetScript("OnClick", open)
        hit:SetScript("OnEnter", function() arrow:SetTextColor(C.text.r, C.text.g, C.text.b) end)
        hit:SetScript("OnLeave", function() arrow:SetTextColor(C.label.r, C.label.g, C.label.b) end)
        card.arrow, card.open = arrow, hit
    end
    card.rows = {}
    if AmazingHub.Style then AmazingHub.Style:After("CardHead", card) end
    return card
end

local function acquireRow(card, i)
    local r = card.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, card.body)
    r:SetHeight(ROW_H)
    r.hover = r:CreateTexture(nil, "BACKGROUND")
    r.hover:SetTexture(WHITE)
    r.hover:SetAllPoints()
    r.hover:SetVertexColor(C.bg2.r, C.bg2.g, C.bg2.b, 1)
    r.hover:Hide()
    r.mark = r:CreateTexture(nil, "ARTWORK")
    r.mark:SetTexture(WHITE)
    r.mark:SetSize(MARK, MARK)
    r.mark:SetPoint("LEFT", 0, 0)
    r.right = newText(r, nil, "caption", C.label)
    r.right:SetPoint("RIGHT", 0, 0)
    r.right:SetJustifyH("RIGHT")
    r.text = newText(r, 12, nil, C.text)
    r:SetScript("OnEnter", function(self) if self.go then self.hover:Show() end end)
    r:SetScript("OnLeave", function(self) self.hover:Hide() end)
    r:SetScript("OnClick", function(self) if self.go then self.go() end end)
    card.rows[i] = r
    return r
end

-- Lines in a widget from `top` down, as many as fit: { text, right, mark (a colour), soft, go } each.
-- Returns how many were drawn.
local function drawRows(card, list, top)
    top = top or 0
    local fit = math.max(1, math.floor((card.innerH - top) / ROW_H))
    local n = math.min(#list, fit)
    for i = 1, n do
        local item, r = list[i], acquireRow(card, i)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -(top + (i - 1) * ROW_H))
        r:SetPoint("TOPRIGHT", 0, -(top + (i - 1) * ROW_H))
        r.go = item.go
        r.hover:Hide()
        r.mark:SetShown(item.mark ~= nil)
        if item.mark then r.mark:SetVertexColor(item.mark.r, item.mark.g, item.mark.b, 1) end
        r.right:SetText(item.right or "")
        local rightW = item.right and math.ceil(r.right:GetStringWidth() or 0) + 8 or 0
        r.text:ClearAllPoints()
        r.text:SetPoint("LEFT", r, "LEFT", item.mark and (MARK + 8) or 0, 0)
        r.text:SetPoint("RIGHT", r, "RIGHT", -rightW, 0)
        local col = item.soft and C.label or C.text
        r.text:SetTextColor(col.r, col.g, col.b)
        r.text:SetText(item.text or "")
        r:Show()
    end
    for i = n + 1, #card.rows do card.rows[i]:Hide() end
    return n
end

local function stamp(ts)
    if now() - ts < 86400 then return date("%H:%M", ts) end
    return AmazingHub:LocalDate("%a", ts)
end

-- A row of the Agora lists opens its screen, and the member it names.
local function opener(v)
    return function()
        UI:OpenWindow(v.id, v.sub, v.filter)
        local data = v.key and AmazingHub.db and AmazingHub.db.members and AmazingHub.db.members[v.key]
        if data and AmazingHub.ShowMemberDetail then AmazingHub:ShowMemberDetail(data) end
    end
end

----------------------------------------------------------------------
-- Our own widgets: build(parent) returns the card; card.Fill() draws it from live data.
-- `has` (optional) says whether the widget has anything to show at all right now.
----------------------------------------------------------------------
local OWN = {}

OWN.raid = { build = function(parent)
    local A = UI.Agora
    local raid
    local card = makeCard(parent, T("Next raid"):upper(), allowed("calendar") and function()
        UI:OpenWindow("calendar", nil, raid and raid.when)
    end or nil)
    local name = newText(card.body, nil, "memberName", C.text)
    name:SetPoint("TOPLEFT", 0, 0)
    name:SetPoint("TOPRIGHT", 0, 0)
    local meta = newText(card.body, nil, "caption", C.label)
    meta:SetPoint("TOPLEFT", 0, -20)
    meta:SetPoint("TOPRIGHT", 0, -20)
    local clock = newText(card.body, nil, "countdown", C.text)
    clock:SetPoint("BOTTOMLEFT", 0, 0)
    function card.Tick()
        clock:SetText(raid and A.Clock(raid.when - now()) or DASH)
    end
    function card.Fill()
        raid = A:NextRaid()
        if raid then
            local comp = AmazingHub.Calendar:GetComposition(raid)
            name:SetText(clean(raid.title or "?"))
            meta:SetText(AmazingHub:LocalDate(T("%a %d %b, %H:%M"), raid.when) .. DOT
                .. string.format(T("%d going"), comp.yes))
        else
            name:SetText("")
            meta:SetText(T("No raid scheduled."))
        end
        card.Tick()
    end
    return card
end }

-- My raids (organisation-instructions section 9): the seats this character holds in the published weeks,
-- with the answer given, and for an officer or raid lead the open seats of the raids they lead.
OWN.myraids = { has = function() return AmazingHub.OrgPlan ~= nil and allowed("raids") end, build = function(parent)
    local card = makeCard(parent, "MY RAIDS", function() UI:OpenWindow("raids", "organisation") end)
    function card.Fill()
        local Plan, Org = AmazingHub.OrgPlan, AmazingHub.Org
        local list, t = {}, now()
        local go = function() UI:OpenWindow("raids", "organisation") end
        local me = Org.MyKey()
        local cfg = Org.Cfg()
        for _, week in ipairs(Plan.WeeksNow()) do
            local first = Org.WeekFirstDay(week)
            for _, s in ipairs(Plan.Mine(week).seats) do
                local raid = s.raid
                if Plan.When(week, raid.night, cfg, raid) + cfg.hours * 3600 >= t then
                    local _, m, d = Org.CivilFromDays(first + raid.night - 1)
                    local a = s.answer and s.answer.a
                    list[#list + 1] = { text = string.format("%s, %s %02d.%02d", Plan.RaidTitle(raid),
                        Org.WeekdayName(first + raid.night - 1), d, m),
                        right = a == "yes" and "going" or (a == "no" and "can't" or "answer?"),
                        mark = a == nil and C.gold or nil, go = go }
                end
            end
            local plan = Plan.Published(week)
            if plan and AmazingHub:IsOfficer() then
                local answers = Plan.Answers(week)
                for _, raid in ipairs(plan.raids) do
                    if raid.lead == me then
                        local _, open = Plan.Counts(raid, cfg, answers[raid.id])
                        local n = open.T + open.H + open.D
                        if n > 0 then
                            list[#list + 1] = { text = string.format("Open in %s: %d", Plan.RaidTitle(raid), n),
                                mark = C.danger, go = go }
                        end
                    end
                end
            end
        end
        if #list == 0 then list[1] = { text = "No raid planned for you yet.", soft = true, go = go } end
        drawRows(card, list)
    end
    return card
end }

OWN.needs = { build = function(parent)
    local A = UI.Agora
    local card = makeCard(parent, T("Needs me"):upper())
    function card.Fill()
        local list = {}
        if A:RosterLoading() then
            list[1] = { text = "Loading the member list...", soft = true }
        else
            for _, v in ipairs(A:NeedsMe()) do
                list[#list + 1] = { text = v.text, right = ">", mark = v.urgent and C.danger or C.label, go = opener(v) }
            end
            if #list == 0 then list[1] = { text = T("All caught up"), soft = true } end
        end
        drawRows(card, list)
    end
    return card
end }

-- An officer who promotes ten members in a minute should not fill the widget with ten lines: three or
-- more rank changes in a row (the newest and the oldest at most FOLD_WITHIN apart) are one line, which
-- opens the same screen. `items` is UI.Agora:Activity's list; which of them are rank changes is read from
-- the roster log by time.
local FOLD_MIN, FOLD_WITHIN = 3, 600

function Now.FoldActivity(items)
    local ranks = {}
    local log = AmazingHub.db and AmazingHub.db.rosterLog and AmazingHub.db.rosterLog.events
    for _, e in ipairs(type(log) == "table" and log or {}) do
        if (e.action == "promote" or e.action == "demote") and e.timestamp then ranks[e.timestamp] = true end
    end
    local out, i = {}, 1
    while i <= #items do
        local j = i
        if ranks[items[i].ts] then
            while items[j + 1] and ranks[items[j + 1].ts] and items[i].ts - items[j + 1].ts <= FOLD_WITHIN do j = j + 1 end
        end
        if j - i + 1 >= FOLD_MIN then
            out[#out + 1] = { ts = items[i].ts, text = string.format("%d rank changes", j - i + 1),
                              id = items[i].id, sub = items[i].sub, folded = j - i + 1 }
        else
            j = i
            out[#out + 1] = items[i]
        end
        i = j + 1
    end
    return out
end

OWN.activity = { build = function(parent)
    local A = UI.Agora
    local card = makeCard(parent, T("Activity"):upper())
    function card.Fill()
        local list = {}
        for _, v in ipairs(Now.FoldActivity(A:Activity(40))) do
            list[#list + 1] = { text = v.text, right = stamp(v.ts), go = opener(v) }
        end
        if #list == 0 then list[1] = { text = T("Nothing in the last 48 hours."), soft = true } end
        drawRows(card, list)
    end
    return card
end }

OWN.bulletin = {
    has = function() return #UI.Agora:Notices(1) > 0 end,
    build = function(parent)
        local A = UI.Agora
        local card = makeCard(parent, T("Bulletin"):upper(), function() UI:OpenWindow("guild", "bulletin") end)
        function card.Fill()
            local list = {}
            for _, v in ipairs(A:Notices(5)) do
                list[#list + 1] = { text = v.text, right = stamp(v.ts), go = opener(v) }
            end
            drawRows(card, list)
        end
        return card
    end,
}

-- Craft orders: what waits for me first, then my own running orders.
function Now.OrderLines()
    local O = AmazingHub.CraftOrders
    local out, seen, t = {}, {}, now()
    if not (O and O.Rows) then return out, 0 end
    local function add(o, mine)
        if seen[o.id] or not O.IsActive(o, t) then return end
        seen[o.id] = true
        local st = O.StateOf(o, t)
        local who = mine and (o.cr and O.NameOf(o.cr) or (o.to and O.NameOf(o.to)) or "anyone") or O.NameOf(o.who)
        out[#out + 1] = { item = o.item, n = o.n or 1, state = st, mine = mine, who = who }
    end
    for _, o in ipairs(O:Rows("forme")) do add(o, false) end
    local waiting = #out
    for _, o in ipairs(O:Rows("mine")) do add(o, true) end
    return out, waiting
end

local ORDER_STATE = { open = "open", accepted = "accepted", mats = "materials sent" }

OWN.orders = {
    has = function() return AmazingHub.CraftOrders ~= nil and allowed("recipes") end,
    build = function(parent)
        local open = function() UI:OpenWindow("recipes") end
        local card = makeCard(parent, "CRAFT ORDERS", open)
        local head = newText(card.body, nil, "caption", C.label)
        head:SetPoint("TOPLEFT", 0, 0)
        head:SetPoint("TOPRIGHT", 0, 0)
        function card.Fill()
            local O = AmazingHub.CraftOrders
            local lines, waiting = Now.OrderLines()
            local inbox = O.InboxCount and O:InboxCount() or waiting
            head:SetText(inbox > 0 and string.format("%d waiting for you", inbox) or "Nothing waits for you")
            head:SetTextColor((inbox > 0 and C.gold or C.label).r, (inbox > 0 and C.gold or C.label).g,
                (inbox > 0 and C.gold or C.label).b)
            local list = {}
            for i, l in ipairs(lines) do
                if i > RECENT_ORDERS then break end
                local what = (O.ItemText and O.ItemText(l.item) or ("item:" .. tostring(l.item)))
                    .. (l.n > 1 and (" x" .. l.n) or "")
                list[#list + 1] = {
                    text = what .. DOT .. (l.mine and ("to " .. tostring(l.who)) or ("from " .. tostring(l.who))),
                    right = ORDER_STATE[l.state] or l.state, mark = l.mine and C.label or C.gold, go = open,
                }
            end
            if #list == 0 then list[1] = { text = "No running orders.", soft = true } end
            drawRows(card, list, 18)
        end
        return card
    end,
}

OWN.bank = {
    has = function() return AmazingHub.GuildBank ~= nil and AmazingHub.db ~= nil and allowed("bank") end,
    build = function(parent)
        local card = makeCard(parent, "GUILD BANK", function() UI:OpenWindow("bank") end)
        local gold = newText(card.body, nil, "sectionTitle", C.text)
        gold:SetPoint("TOPLEFT", 0, 0)
        gold:SetPoint("TOPRIGHT", 0, 0)
        function card.Fill()
            local B = AmazingHub.GuildBank
            local db = B:Store()
            local ts, by = B:Newest()
            gold:SetText(db.moneyNow and Now.Money(db.moneyNow) or DASH)
            local list = {}
            if (ts or 0) > 0 then
                local used, total = B:Fill()
                list[#list + 1] = { text = string.format("%d of %d slots used", used, total) }
                local asked = 0
                for _, r in pairs(db.requests or {}) do
                    if type(r) == "table" and (r.st == nil or r.st == "open") then asked = asked + 1 end
                end
                if asked > 0 then
                    list[#list + 1] = { text = string.format("%d request(s) waiting", asked), mark = C.gold, right = ">",
                        go = function() UI:OpenWindow("bank", "requests") end }
                end
                list[#list + 1] = { text = "Read " .. AmazingHub:TimeAgo(ts) .. (by and (" by " .. tostring(by)) or ""),
                    soft = true }
            else
                list[1] = { text = "Not read yet: open the guild bank in game once.", soft = true }
            end
            drawRows(card, list, 24)
        end
        return card
    end,
}

-- The way to the settings: Settings > Interface > Now page widgets.
function Now.OpenSettings()
    local Plus = AmazingHub.SettingsPlus
    if Plus and Plus.Reveal then return Plus.Reveal({ page = "interface", section = Now.SECTION }) end
    return UI:OpenWindow("settings", "interface")
end

OWN.adjust = { build = function(parent)
    local card = makeCard(parent, "ADJUST WIDGETS", Now.OpenSettings)
    local note = newText(card.body, 12, nil, C.textSoft)
    note:SetPoint("TOPLEFT", 0, 0)
    note:SetPoint("TOPRIGHT", 0, 0)
    note:SetWordWrap(true)
    note:SetText("Choose which widgets show on this page, their order, how many sit in a row and how tall they are.")
    local b = UI:CreateButton(card.body, "Adjust widgets", 130, 24)
    b:SetPoint("BOTTOMLEFT", 0, 0)
    b:SetScript("OnClick", Now.OpenSettings)
    card.button = b
    function card.Fill() end
    return card
end }

Now.OWN = OWN
-- Upstream draws no loot card without its tracker.
local CARD_HAS = { loot = function() return AmazingHub.LootTracker ~= nil end }

----------------------------------------------------------------------
-- The page
----------------------------------------------------------------------
local page   -- the built tab, for Now.Apply

function Now.Apply()
    if page and page.Repaint then AmazingHub:SafeCall(page.Repaint) end
end

-- The widgets to show now, in order: { id, card } each. `cards` holds what is built ([id] = frame).
function Now.Shown(cards)
    local out = {}
    for _, w in ipairs(Now.Ordered()) do
        local card = cards[w.id]
        local has = (OWN[w.id] and OWN[w.id].has) or CARD_HAS[w.id]
        if card and Now.IsOn(w.id) and (not has or has()) then
            out[#out + 1] = { id = w.id, card = card }
        end
    end
    return out
end

-- The Now page: AmazingHub:CreateNowPanel (Features/Now/Agora.lua) hands over to this when the hub's dashboard is
-- there (cleanup C4b, Now; this file replaced that function before).
function Now.Panel(panel, win)

    local scroll, content = UI:CreateScrollFrame(panel, "AmazingHubNowScroll")
    scroll:SetAllPoints(panel)
    UI:BindScrollChildWidth(scroll, content)
    panel.scroll, panel.content = scroll, content

    local home = CreateFrame("Frame", nil, content)
    home:SetPoint("TOPLEFT", 0, 0)
    panel.home = home

    -- Upstream's cards, built and filled by upstream; placed by home.Layout below.
    local fillCards
    AmazingHub:SafeCall(function() fillCards = AmazingHub:CreateDashboardPanel(home, win) end)
    local dash = home.dash or {}
    local cards, own = {}, {}   -- own[id]: one of ours, with Fill (and Tick)
    for _, w in ipairs(Now.WIDGETS) do
        if w.card then
            cards[w.id] = dash.cards and dash.cards[w.card] or nil
        elseif OWN[w.id] then
            AmazingHub:SafeCall(function() cards[w.id] = OWN[w.id].build(home) end)
            own[w.id] = cards[w.id]
        end
    end
    panel.widgets = cards

    -- Over the widgets, as wide as the page, while it has something to show: the "Start here" list (Features/Tour/).
    local banner
    if AmazingHub.StartHere then AmazingHub:SafeCall(function() banner = AmazingHub.StartHere.Banner(home) end) end
    panel.banner = banner
    -- The War table look: the next raid as a picture across the page (UI/Style/Banners.lua), in place of its widget.
    local hero
    local Looks = AmazingHub.StyleLooks
    if Looks and Looks.Banners then AmazingHub:SafeCall(function() hero = Looks.Banners.Hero(home) end) end
    panel.hero = hero

    local width, shown = 0, {}

    -- Replaces upstream's grid layout (it calls this before every fill).
    function home.Layout()
        if dash.setup then dash.setup:Hide() end   -- the guild website's setup steps: not part of this pack
        for _, card in pairs(cards) do card:Hide() end
        shown = Now.Shown(cards)
        local heroH = hero and hero.Height() or 0
        if heroH > 0 then
            local cal = AmazingHub.Calendar
            local sameEvent = cal and cal.NextEvent and cal:NextEvent() == hero.raid
            for i = #shown, 1, -1 do
                local id = shown[i].id
                if id == "raid" or (id == "event" and sameEvent) then table.remove(shown, i) end
            end
        end
        local w = math.max(MIN_W, width)
        local g = UI.Agora.Gutter and UI.Agora.Gutter(w) or GUTTER
        local top = 0
        if banner then
            local h = banner.Height(w)
            banner:SetShown(h > 0)
            if h > 0 then
                banner:ClearAllPoints()
                banner:SetPoint("TOPLEFT", 0, 0)
                banner:SetSize(w, h)
                banner.Fill()
                top = h + g
            end
        end
        if hero then
            hero:SetShown(heroH > 0)
            if heroH > 0 then
                hero:ClearAllPoints()
                hero:SetPoint("TOPLEFT", 0, -top)
                hero:SetSize(w, heroH)
                hero.Fill()
                top = top + heroH + g
            end
        end
        local cols = Now.Grid(w, #shown, g)
        local spans = {}
        for i, e in ipairs(shown) do spans[i] = Now.Span(e.id) end
        local places, rows = Now.Place(cols, spans)
        local _, cw, ch, used = Now.Grid(w, #shown, g, rows)
        for i, e in ipairs(shown) do
            local p, h = places[i], spans[i]
            local eh = h * ch + (h - 1) * g
            e.card:ClearAllPoints()
            e.card:SetPoint("TOPLEFT", p.col * (cw + g), -(top + p.row * (ch + g)))
            e.card:SetSize(cw, eh)
            e.card.innerW, e.card.innerH = math.max(1, cw - 2 * PAD), math.max(1, eh - BODY_TOP - PAD)
            e.card:Show()
        end
        used = used + top
        home:SetSize(w, math.max(1, used))
        content:SetHeight(math.max(1, used))
        dash.cols, dash.cardW, dash.cardH = cols, cw, ch
        return used
    end

    local function fillOwn()
        for _, e in ipairs(shown) do
            if own[e.id] then AmazingHub:SafeCall(own[e.id].Fill) end
        end
    end

    local function refresh()
        if width < 1 then return end
        local t = AmazingHub.Perf and AmazingHub.Perf:Start()
        home.Layout()
        local anyUpstream = false
        for _, e in ipairs(shown) do
            if not own[e.id] then anyUpstream = true end
        end
        -- Upstream's fill scans everyone's readiness: only when one of its cards shows.
        if anyUpstream and fillCards then AmazingHub:SafeCall(fillCards) end
        fillOwn()
        if t then AmazingHub.Perf:Stop("window now tab", t) end
    end
    panel.Refresh, panel.Repaint = refresh, refresh
    page = panel

    UI:MakeResponsive(panel, function(_, w)
        width = math.max(0, w - (UI.SCROLL_GUTTER or 0))
        content:SetWidth(math.max(1, width))
        home.Layout()
        fillOwn()   -- upstream's cards refill themselves when their grid changes width
    end)

    -- The countdown ticks every second while the tab is on screen; the rest every ten, and when the
    -- member list changes.
    local ticks = 0
    panel:HookScript("OnShow", function()
        refresh()
        if panel.ticker then return end
        panel.ticker = C_Timer.NewTicker(1, function()
            ticks = ticks + 1
            if ticks % 10 == 0 then
                refresh()
            elseif hero and hero:IsShown() then
                hero.Tick()
            elseif own.raid and own.raid:IsShown() then
                own.raid.Tick()
            end
        end)
    end)
    panel:HookScript("OnHide", function()
        if panel.ticker then
            panel.ticker:Cancel()
            panel.ticker = nil
        end
    end)
    AmazingHub.Compat.RegisterEvent(panel, "GUILD_ROSTER_UPDATE")
    panel:SetScript("OnEvent", function()
        AmazingHub:Coalesce("agora", AmazingHub.ROSTER_GAP, function()
            if panel:IsVisible() then refresh() end
        end)
    end)
end
