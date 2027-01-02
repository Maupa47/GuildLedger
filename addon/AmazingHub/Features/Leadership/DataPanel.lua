----------------------------------------------------------------------
-- Amazing Hub - Leadership > Data (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-26: "add a data tab in the leadership tab where officers can see all data like those, maybe we also have
-- other data that isnt showing up anywhere". Five tables (the fifth, Unusual: OrgUnusual.lua, 2026-12-28), each with a copyable export: Raiders (declines, no-shows and
-- strikes: Features/Raids/OrgStrikes.lua), Raid nights, Loot and points, Sign-ups. A click on a raider or a night opens
-- it raid by raid or raider by raider; there an officer excuses somebody or corrects what was recorded.
-- Reads only, except those corrections (OrgRecord.lua, Record.Say).
----------------------------------------------------------------------
local Data = {}
AmazingHub.DataPanel = Data

local function serverNow() return type(GetServerTime) == "function" and GetServerTime() or time() end
local function short(key) return tostring(key):match("^([^-]+)") or tostring(key) end
local function day(ts) return ts and ts > 0 and AmazingHub:LocalDate("%d %b", ts) or "" end
local function owner(key)
    local LP = AmazingHub.LootPack
    return LP and LP.Owner and LP.Owner(key) or key
end
local function classOf(key)
    local r = AmazingHub.Org and AmazingHub.Org.Roster()[key]
    local m = AmazingHub.db and AmazingHub.db.members and AmazingHub.db.members[key]
    return r and r.class or (type(m) == "table" and m.class) or nil
end
local function raidLabel(rec) return AmazingHub.OrgPlan.raidName(rec.size) end

----------------------------------------------------------------------
-- The tables. A column: { key, title, width, tip }; a row: a table with those keys (numbers stay numbers, for sorting and
-- the export), `show[key]` = other words on the screen.
----------------------------------------------------------------------
Data.PAGES = {
    { key = "raiders", text = "Raiders", sort = "strikes",
        note = "Every raid, by player (alts count for their main). A no-show stays until raids attended have taken it away. Propose seats raiders with "
            .. "strikes later (its weight: Raids > Planning). Click a raider for each raid.",
        empty = "No published raid is recorded yet. Raids are recorded by themselves from this version on.",
        cols = { { "name", "Raider", 150 }, { "strikes", "Strikes", 72 }, { "seats", "Seats", 50 }, { "came", "Came", 50 },
            { "late", "Late", 44 }, { "declined", "Declined", 66 }, { "noshow", "No-show", 64 }, { "excused", "Excused", 62 },
            { "last", "Last raid", 70 } } },
    { key = "nights", text = "Raid nights", sort = "st",
        note = "Every published raid of the last weeks. Not recorded: nobody with the pack who may report it was in it, so nobody is counted as missing. "
            .. "Click a raid for each raider.",
        empty = "No published raid is recorded yet.",
        cols = { { "st", "Date", 60 }, { "name", "Raid", 170 }, { "came", "Came", 50 }, { "extra", "Extra", 48 }, { "late", "Late", 44 },
            { "declined", "Declined", 66 }, { "noshow", "No-show", 64 }, { "bosses", "Bosses", 56 }, { "length", "Length", 60 } } },
    { key = "loot", text = "Loot and points", sort = "raids",
        note = "Raids: guild raids tracked on the officers' PCs. Items: what was given out on this PC. Everything that dropped: Loot > History.",
        empty = "No raid, item or point is recorded yet.",
        cols = { { "name", "Raider", 150 }, { "raids", "Raids", 50 }, { "items", "Items", 50 }, { "lastItem", "Last item", 70 },
            { "earned", "Earned", 60 }, { "spent", "Spent", 56 }, { "points", "Points", 56 } } },
    { key = "signups", text = "Sign-ups", sort = "order", up = true,
        note = "Every player with a character of raid level. A sign-up counts for the player, whichever character carries it.",
        empty = "The guild's list is not here yet. Open the Roster once.",
        cols = { { "name", "Player", 150 }, { "state", "Sign-up", 130 }, { "since", "Since", 70 }, { "ok", "Confirmed", 80 },
            { "nights", "Nights", 54 }, { "seen", "Last online", 90 } } },
    { key = "unusual", text = "Unusual", sort = "name", up = true,
        note = "Who may need a friendly word: often no to raids that were set, regulars who are not signed up any more, no answer a day "
            .. "before the raid, no on every day. The players see a friendly line about it themselves.",
        empty = "Nothing unusual.",
        cols = { { "name", "Player", 120 }, { "what", "What", 380 }, { "last", "Date", 60 }, { "seen", "Last online", 80 } } },
}

function Data.Raiders()
    local out = {}
    for key, p in pairs(AmazingHub.OrgStrikes.Now()) do
        if p.seats > 0 then
            out[#out + 1] = { id = key, name = short(key), class = classOf(key), seats = p.seats, came = p.came, late = p.late,
                declined = p.declined, noshow = p.noshow, excused = p.excused, strikes = p.strikes, last = p.last or 0,
                show = { last = day(p.last) } }
        end
    end
    return out
end

-- The tracker's session of a planned raid: the longest one whose group is this raid's.
local function sessionOf(rec)
    local best
    local RT = AmazingHub.db and AmazingHub.db.raidTracker
    for _, s in pairs(RT and RT.sessions or {}) do
        if type(s) == "table" and type(s.players) == "table" and tonumber(s.startTime) and tonumber(s.endTime)
            and s.startTime <= rec.en and s.endTime >= rec.st
            and AmazingHub.OrgRecord.Find(s.size, math.max(s.startTime, rec.st), s.players) == rec
            and (not best or s.endTime - s.startTime > best.endTime - best.startTime) then best = s end
    end
    return best
end

function Data.Nights()
    local out, now = {}, serverNow()
    local R = AmazingHub.OrgRecord
    for id, rec in pairs(R.Nights()) do
        local n = { came = 0, extra = 0, late = 0, declined = 0, noshow = 0 }
        for _, row in pairs(rec.r) do
            local what, d = R.Result(rec, row, now)
            if n[what] then n[what] = n[what] + 1 end
            if what and d.late then n.late = n.late + 1 end
        end
        local s, kills = sessionOf(rec), 0
        for _, e in ipairs(s and s.encounters or {}) do if e.success == true or e.success == 1 then kills = kills + 1 end end
        local mins = s and math.floor((s.endTime - s.startTime) / 60) or 0
        local called = rec.gone and rec.gone > rec.at and not rec.b
        local row = { id = id, name = raidLabel(rec), st = rec.st, came = n.came, extra = n.extra, late = n.late, declined = n.declined,
            noshow = n.noshow, bosses = kills, length = mins,
            show = { st = day(rec.st), bosses = s and tostring(kills) or "", length = s and string.format("%d:%02d", math.floor(mins / 60), mins % 60) or "" } }
        if not rec.b then
            local why = called and "called off" or now <= rec.en and "to come" or "not recorded"
            row.show.name = raidLabel(rec) .. " (" .. why .. ")"
            row.show.came, row.show.extra, row.show.late, row.show.noshow = "", "", "", ""
        end
        out[#out + 1] = row
    end
    return out
end

function Data.Loot()
    local by = {}
    local function of(key)
        local k = owner(key)
        by[k] = by[k] or { id = k, name = short(k), class = classOf(k), raids = 0, items = 0, lastItem = 0, earned = 0, spent = 0, points = 0 }
        return by[k]
    end
    local db = AmazingHub.db or {}
    for _, s in pairs(db.raidTracker and db.raidTracker.sessions or {}) do
        if type(s) == "table" and s.isGuildRaid ~= false and type(s.players) == "table" then
            local seen = {}
            for k in pairs(s.players) do
                local r = of(k)
                if not seen[r] then seen[r] = true; r.raids = r.raids + 1 end
            end
        end
    end
    for _, e in ipairs(db.lootHistory or {}) do
        if type(e.playerKey) == "string" then
            local r = of(e.playerKey)
            r.items = r.items + (tonumber(e.quantity) or 1)
            r.lastItem = math.max(r.lastItem, tonumber(e.timestamp) or 0)
        end
    end
    local P = AmazingHub.Points
    for _, s in ipairs(P and P.GetStandings and db.points and P:GetStandings() or {}) do
        local r = of(s.key)
        r.earned, r.spent, r.points = s.earned, s.spent, s.current
        if s.class ~= "" then r.class = r.class or s.class end
    end
    local out = {}
    for _, r in pairs(by) do
        r.show = { lastItem = day(r.lastItem) }
        out[#out + 1] = r
    end
    return out
end

function Data.Signups()
    local Org, now = AmazingHub.Org, serverNow()
    local cfg, db = Org.Cfg(), Org.DB()
    local T = AmazingHub.ChatTag
    local by = {}
    for key, m in pairs(Org.Roster()) do
        local main = T and T.MainName and T.MainName(key) or short(owner(key))
        local p = by[main] or { id = main, name = main, order = 1, nights = 0, since = 0, ok = 0, seen = 0, state = "Not signed up" }
        by[main] = p
        if short(key) == main then p.class = m.class end
        if type(m.level) == "number" and m.level >= cfg.seatLevel then p.raids = true; p.class = p.class or m.class end
        p.seen = math.max(p.seen, m.seen or 0)
        local e = db and db.signups and db.signups[key]
        local rec = type(e) == "table" and e.rec
        if type(rec) == "table" then
            local stale = Org.IsStale(rec, now, m.seen, cfg)
            local order = rec.off and 2 or stale and 3 or 4
            if order > p.order or (order == p.order and (rec.ok or rec.at) > p.ok) then
                p.order, p.ok, p.nights = order, rec.ok or rec.at, rec.off and 0 or rec.n or 0
                p.since = Org.SignedAt(rec) or 0
                p.state = ({ [2] = "Withdrawn", [3] = "Out of date", [4] = "Signed up" })[order]
            end
        end
    end
    local out = {}
    for _, p in pairs(by) do
        if p.raids or p.order > 1 then
            p.show = { since = day(p.since), ok = day(p.ok), seen = p.seen >= now - 300 and "online" or day(p.seen),
                nights = p.nights > 0 and tostring(p.nights) or "" }
            out[#out + 1] = p
        end
    end
    return out
end

local READ = { raiders = Data.Raiders, nights = Data.Nights, loot = Data.Loot, signups = Data.Signups,
    unusual = function() return AmazingHub.OrgUnusual.Rows(Data.Signups()) end }

-- The rows of a page in order: by `key`, the largest first unless `up`; the same value by name.
function Data.Rows(page, key, up)
    local rows = READ[page]()
    table.sort(rows, function(a, b)
        local x, y = a[key], b[key]
        if x ~= y then
            if type(x) == "string" then x, y = x:lower(), tostring(y):lower() end
            if up then return x < y end
            return x > y
        end
        if a.name ~= b.name then return a.name < b.name end
        return tostring(a.id) < tostring(b.id)
    end)
    return rows
end

-- One raider's raids, newest first, or one raid's raiders, by result. { rec, key, name, what, words, cost, day }.
local ORDER = { noshow = 1, declined = 2, excused = 3, moved = 4, unknown = 5, pending = 6, came = 7, extra = 8 }
function Data.Detail(page, id)
    local out, S = {}, AmazingHub.OrgStrikes
    for who, p in pairs(S.Now()) do
        if page == "nights" or who == id then
            for _, e in ipairs(p.list) do
                if page ~= "nights" or e.rec.id == id then
                    out[#out + 1] = { rec = e.rec, key = e.key, what = e.what, words = S.Words(e), cost = e.cost, day = day(e.rec.st),
                        name = page == "nights" and short(e.key) or raidLabel(e.rec), class = page == "nights" and classOf(e.key) or nil,
                        said = e.row.x and e.row.x.s ~= "auto" }
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if page ~= "nights" and a.rec.st ~= b.rec.st then return a.rec.st > b.rec.st end
        if ORDER[a.what] ~= ORDER[b.what] then return (ORDER[a.what] or 9) < (ORDER[b.what] or 9) end
        if a.name ~= b.name then return a.name < b.name end
        return a.rec.id .. a.key < b.rec.id .. b.key
    end)
    return out
end

-- A page as text for a spreadsheet: a line per row, semicolons between, as a spreadsheet in our countries reads it.
function Data.Export(page, key, up)
    local cols
    for _, p in ipairs(Data.PAGES) do if p.key == page then cols = p.cols end end
    local function cell(v)
        v = tostring(v == nil and "" or v)
        if v:match("^[=+@]") or (v:match("^%-") and not tonumber(v)) then v = "'" .. v end   -- text, never a formula
        if v:find('[;"\n]') then v = '"' .. v:gsub('"', '""') .. '"' end
        return v
    end
    local DATES = { st = true, last = true, lastItem = true, since = true, ok = true, seen = true }
    local lines, head = {}, {}
    for i, c in ipairs(cols) do head[i] = cell(c[2]) end
    lines[1] = table.concat(head, ";")
    for _, r in ipairs(Data.Rows(page, key, up)) do
        local t = {}
        for i, c in ipairs(cols) do
            local v = r[c[1]]
            if DATES[c[1]] then v = v and v > 0 and date("%Y-%m-%d", v) or ""
            elseif r.show and r.show[c[1]] and (c[1] == "name" or r.show[c[1]] == "") then v = r.show[c[1]] end
            t[i] = cell(v)
        end
        lines[#lines + 1] = table.concat(t, ";")
    end
    return table.concat(lines, "\n")
end

----------------------------------------------------------------------
-- The screen (ManagementPanel.lua builds its sub-tabs by name)
----------------------------------------------------------------------
local ROW_H, HEAD_Y, LIST_Y = 24, 74, 94
local UP, DOWN = "|TInterface\\BUTTONS\\Arrow-Up-Up:12:12|t", "|TInterface\\BUTTONS\\Arrow-Down-Up:12:12|t"   -- as TableSort.lua

function AmazingHub.BuildDataSub(_, panel)
    local UI, C = AmazingHub.UI, AmazingHub.Colors
    local page, sort, up, open = Data.PAGES[1], "strikes", false, nil   -- open = the raider or raid looked at
    local refresh

    local tabs, x = {}, 0
    for _, p in ipairs(Data.PAGES) do
        local w = p.key == "loot" and 112 or 88
        local b = UI:CreateButton(panel, p.text, w, 22)
        b:SetPoint("TOPLEFT", x, -2)
        b:SetScript("OnClick", function() page, sort, up, open = p, p.sort, p.up or false, nil; refresh() end)
        tabs[p.key], x = b, x + w + 6
    end
    local export = UI:CreateButton(panel, "Export", 70, 22)
    export:SetPoint("TOPRIGHT", 0, -2)
    export:SetScript("OnClick", function()
        AmazingHub:ShowExportPopup(page.text .. ": copy into a spreadsheet", Data.Export(page.key, sort, up))
    end)
    local back = UI:CreateButton(panel, "Back", 70, 22)
    back:SetPoint("TOPLEFT", 0, -34)
    back:SetScript("OnClick", function() open = nil; refresh() end)
    local note = UI:CreateText(panel, "", 11, C.silver.r, C.silver.g, C.silver.b)
    note:SetJustifyH("LEFT")

    local function holderAt(y)
        local h = CreateFrame("Frame", nil, panel)
        h:SetPoint("TOPLEFT", 0, -y)
        h:SetPoint("BOTTOMRIGHT", 0, 0)
        return h
    end
    local function band(row, i)
        local alt = (i % 2 == 0) and C.row1 or C.row2
        row:SetBackdropColor(alt.r, alt.g, alt.b, alt.a)
    end
    local function cellText(row, left, w)
        local fs = UI:CreateText(row, "", 11, C.text.r, C.text.g, C.text.b)
        fs:SetPoint("LEFT", left, 0)
        if w then fs:SetWidth(w) end
        fs:SetJustifyH("LEFT"); fs:SetWordWrap(false)
        return fs
    end

    -- the tables: one header and one list, filled by the page's columns
    local function fits(right)   -- a narrow window shows the first columns only; the export has them all
        local w = panel:GetWidth() or 0
        return w <= 0 or right <= w
    end
    local heads = {}
    for i = 1, 9 do
        local b = CreateFrame("Button", nil, panel)
        b:SetHeight(18)
        b.fs = UI:CreateHeaderText(b, "", 10)
        b.fs:SetPoint("LEFT", 0, 0)
        b:SetScript("OnClick", function()
            local col = page.cols[i]
            if not col then return end
            if sort == col[1] then up = not up else sort, up = col[1], col[1] == "name" or col[1] == "state" end
            refresh()
        end)
        heads[i] = b
    end
    local tableHolder = holderAt(LIST_Y)
    local list = UI.MakeVirtualList(tableHolder, "AmazingHubMgmtDataScroll", ROW_H, function(parent)
        local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
        row:SetHeight(ROW_H - 2)
        row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
        row.cells = {}
        for i = 1, 9 do row.cells[i] = cellText(row, 8) end
        row:SetScript("OnClick", function(self)
            if self.id and (page.key == "raiders" or page.key == "nights") then open = { id = self.id, title = self.title }; refresh() end
        end)
        return row
    end, function(row, r, i)
        band(row, i)
        row.id, row.title = r.id, (r.show and r.show.st and r.show.st .. ", " or "") .. (r.show and r.show.name or r.name)
        local left = 8
        for j, fs in ipairs(row.cells) do
            local col = page.cols[j]
            fs:SetShown(col ~= nil and fits(left + col[3]))
            if col then
                local k = col[1]
                fs:ClearAllPoints(); fs:SetPoint("LEFT", left, 0); fs:SetWidth(col[3] - 6)
                fs:SetText(tostring(r.show and r.show[k] or r[k] or ""))
                local c = C.text
                if (k == "noshow" or k == "strikes") and r[k] > 0 then c = C.danger
                elseif (k == "declined" or k == "late") and r[k] > 0 then c = C.warn
                elseif r[k] == 0 or (k == "state" and r.order < 4) then c = k == "state" and C.warn or C.label end
                if k == "name" and r.class then fs:SetTextColor(AmazingHub:GetClassColor(r.class)) else fs:SetTextColor(c.r, c.g, c.b) end
                left = left + col[3]
            end
        end
    end)

    -- one raider, or one raid
    local detailHolder = holderAt(66)
    local function say(row, word)
        AmazingHub.OrgRecord.Say(row.item.rec.id, row.item.key, word)
        refresh()
    end
    local detail = UI.MakeVirtualList(detailHolder, "AmazingHubMgmtDataDetailScroll", ROW_H + 2, function(parent)
        local row = CreateFrame("Frame", nil, parent, "BackdropTemplate")
        row:SetHeight(ROW_H)
        row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
        row.dayFS, row.nameFS, row.whatFS = cellText(row, 8, 48), cellText(row, 60, 110), cellText(row, 176)
        row.second = UI:CreateButton(row, "", 74, 18)
        row.second:SetPoint("RIGHT", -4, 0)
        row.first = UI:CreateButton(row, "", 74, 18)
        row.first:SetPoint("RIGHT", row.second, "LEFT", -4, 0)
        row.costFS = cellText(row, 0, 40)
        row.costFS:ClearAllPoints(); row.costFS:SetPoint("RIGHT", row.first, "LEFT", -6, 0)
        row.whatFS:SetPoint("RIGHT", row.costFS, "LEFT", -6, 0)
        row.first:SetScript("OnClick", function() say(row, "excused") end)
        row.second:SetScript("OnClick", function() say(row, row.item.said and "auto" or "came") end)
        return row
    end, function(row, r, i)
        band(row, i)
        row.item = r
        row.dayFS:SetText(r.day)
        row.nameFS:SetText(r.name)
        if r.class then row.nameFS:SetTextColor(AmazingHub:GetClassColor(r.class)) else row.nameFS:SetTextColor(C.text.r, C.text.g, C.text.b) end
        row.whatFS:SetText(r.words)
        local c = r.what == "noshow" and C.danger or r.what == "declined" and C.warn or C.text
        row.whatFS:SetTextColor(c.r, c.g, c.b)
        row.costFS:SetText(r.cost and string.format("%+.1f", r.cost) or "")
        local bad = r.what == "noshow" or r.what == "declined"
        row.first.label:SetText("Excuse")
        row.first:SetShown(bad and not r.said)
        row.second.label:SetText(r.said and "Undo" or "Was there")
        row.second:SetShown(r.said or bad)
    end)

    local empty = UI:CreateText(panel, "", 11, C.silver.r, C.silver.g, C.silver.b)
    empty:SetPoint("TOPLEFT", 0, -(LIST_Y + 6))

    function refresh()
        for k, b in pairs(tabs) do UI:SetSelected(b, k == page.key) end
        for i, b in ipairs(heads) do b:SetShown(not open and page.cols[i] ~= nil) end
        tableHolder:SetShown(not open)
        detailHolder:SetShown(open ~= nil)
        back:SetShown(open ~= nil)
        export:SetShown(not open)
        note:ClearAllPoints()
        if open then
            local rows = Data.Detail(page.key, open.id)
            note:SetPoint("TOPLEFT", 80, -38)
            note:SetPoint("TOPRIGHT", 0, -38)
            local total = ""
            if page.key == "raiders" then
                local p = AmazingHub.OrgStrikes.Now()[open.id]
                total = p and string.format(": %s strikes. Each raid shows what it added or took away.", tostring(p.strikes)) or ""
            end
            if page.key == "nights" then   -- a raid without an officer (OrgReport.lua)
                local rec, by = AmazingHub.OrgRecord.Nights()[open.id], {}
                for name in pairs(rec and rec.rp or {}) do by[#by + 1] = name end
                table.sort(by)
                if #by > 0 then total = ". Reported by " .. table.concat(by, ", ") .. "." end
            end
            note:SetText((page.key == "raiders" and short(open.id) or open.title) .. total)
            empty:SetShown(false)
            detail:SetData(rows)
            return
        end
        note:SetPoint("TOPLEFT", 0, -32)
        note:SetPoint("TOPRIGHT", 0, -32)
        note:SetText(page.note)
        local left = 8
        for i, col in ipairs(page.cols) do
            local b = heads[i]
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", left, -HEAD_Y); b:SetWidth(col[3] - 2)
            b:SetShown(fits(left + col[3]))
            b.fs:SetText(col[2] .. (sort == col[1] and (up and UP or DOWN) or ""))
            left = left + col[3]
        end
        local rows = Data.Rows(page.key, sort, up)
        empty:SetText(page.empty)
        empty:SetShown(#rows == 0)
        list:SetData(rows)
    end
    Data.uiRefresh = function() if panel:IsVisible() then refresh() end end
    return refresh
end

return Data
