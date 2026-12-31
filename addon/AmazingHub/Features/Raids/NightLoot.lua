----------------------------------------------------------------------
-- Amazing Hub - the raid night's Loot page (Amazing Forever Guild Pack 0.13.0; our own file, not upstream)
-- Admin, 2026-12-15: "raidnight tab, quick overview when where with whom and second tab for quick overview/access to
-- the loot system". Raids > Raid night has two pages: Raid (OrgNight.lua) and this one: who loots, the
-- ways into the loot system, the points of everybody in the group, what dropped tonight and who got it.
-- It only reads and opens; nothing is awarded or sent from here. Built by AmazingHub:CreateOrgNight.
----------------------------------------------------------------------
local N = {}
AmazingHub.NightLoot = N

local UI, Colors = AmazingHub.UI, AmazingHub.Colors or {}
N.ROWS, N.COL_W, N.EVERY = 25, 220, 5

local function short(key) return type(key) == "string" and (key:match("^([^-]+)") or key) or "?" end

-- Everybody in my group and I, the most points first: { key, name, points, class }.
function N.Points()
    local C, P = AmazingHub.Compat, AmazingHub.Points
    if not (P and P.Get and AmazingHub.db and AmazingHub.db.points) then return {} end
    local members, out = (C and C.GroupRoster) and C.GroupRoster() or {}, {}
    local keys = {}
    for key in pairs(members) do if key:sub(1, 1) ~= "~" then keys[key] = true end end
    local me = AmazingHub.Org and AmazingHub.Org.MyKey and AmazingHub.Org.MyKey()
    if me then keys[me] = true end
    for key in pairs(keys) do
        local m = AmazingHub.db.members and AmazingHub.db.members[key]
        out[#out + 1] = { key = key, name = short(key), points = tonumber(P:Get(key)) or 0, class = m and m.class }
    end
    table.sort(out, function(a, b)
        if a.points ~= b.points then return a.points > b.points end
        return a.name < b.name
    end)
    return out
end

-- "|cff..Name|r" in the class colour.
local function classed(name, class)
    local c = class and (AmazingHub.ClassColors or {})[class]
    if not c then return name end
    return string.format("|cff%02x%02x%02x%s|r", c.r * 255, c.g * 255, c.b * 255, name)
end

-- One drop in a line: the item in its quality's colour, who has it, the boss.
function N.DropLine(r)
    local name = AmazingHub.Compat.GetItemInfo("item:" .. tostring(r.it)) or r.l or ("item " .. tostring(r.it))
    local q = (AmazingHub.QualityColors or {})[r.q or 1]
    if q then name = string.format("|cff%02x%02x%02x%s|r", q.r * 255, q.g * 255, q.b * 255, name) end
    return name .. (r.c and (" x" .. r.c) or "") .. "  " .. (r.w or "|cff999999nobody yet|r")
        .. ((r.b and r.b ~= "") and ("  |cff999999" .. r.b .. "|r") or "")
end

local BUTTONS = {
    { "Hand over", function() if AmazingHub.LootDesk then AmazingHub.LootDesk.Show() end end },   -- and guests' reserves (admin, 2026-12-31)
    { "Loot table", function() if AmazingHub.LootMaster and AmazingHub.LootMaster.ShowRollFrame then AmazingHub.LootMaster:ShowRollFrame() end end },
    { "Points", function() UI:OpenWindow("loot", "accounts") end },
    { "Loot rules", function() UI:OpenWindow("loot", "rule") end },
    { "Loot history", function()
        UI:OpenWindow("loot", "history")
        if AmazingHub.ShowLootHistoryPage then AmazingHub.ShowLootHistoryPage("history") end
    end },
    { "All drops", function()
        UI:OpenWindow("loot", "history")
        if AmazingHub.ShowLootHistoryPage then AmazingHub.ShowLootHistoryPage("drops") end
    end },
}

-- Builds the page into `frame`; returns its refresh.
function N.Build(frame)
    local scroll, content = UI:CreateScrollFrame(frame, "AmazingHubNightLootScroll")
    scroll:SetPoint("TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", -(UI.SCROLL_GUTTER or 26), 4)
    if UI.BindScrollChildWidth then UI:BindScrollChildWidth(scroll, content) end

    local grey, gold = Colors.label or { r = 0.7, g = 0.7, b = 0.7 }, Colors.gold or { r = 1, g = 0.82, b = 0 }
    local texts, used = {}, 0
    local function text(str, x, y, w, c, size)
        used = used + 1
        local fs = texts[used]
        if not fs then
            fs = UI:CreateText(content, "", 12)
            fs:SetJustifyH("LEFT")
            if fs.SetWordWrap then fs:SetWordWrap(false) end
            texts[used] = fs
        end
        if AmazingHub.ApplyFont then AmazingHub:ApplyFont(fs, size or 12) end
        c = c or { r = 1, g = 1, b = 1 }
        fs:SetTextColor(c.r, c.g, c.b)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", x, -y)
        fs:SetWidth(w)
        fs:SetText(str)
        fs:Show()
    end

    local buttons = {}
    for i, b in ipairs(BUTTONS) do
        buttons[i] = UI:CreateButton(content, b[1], 104, 22)
        buttons[i]:SetScript("OnClick", function() AmazingHub:SafeCall(b[2]) end)
    end

    local function refresh()
        used = 0
        local room = content:GetWidth() or 0
        if room < 200 then room = 740 end
        local y = 0
        local LM = AmazingHub.LootMaster
        text((LM and LM.IsMasterLooter and LM:IsMasterLooter()) and "You hand out the loot: the loot table opens when you loot a boss. Alt + click an item in your bags to start its roll."
            or "You are not the master looter.", 4, y, room - 8, grey, 11)
        y = y + 20
        local perRow = math.max(1, math.floor((room - 4) / 110))
        for i, b in ipairs(buttons) do
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 4 + ((i - 1) % perRow) * 110, -(y + math.floor((i - 1) / perRow) * 26))
        end
        y = y + math.ceil(#buttons / perRow) * 26 + 10

        local rows = N.Points()
        text(string.format("Points of your group (%d)", #rows), 4, y, room - 8, gold, 14)
        y = y + 22
        local cols = math.max(1, math.floor((room - 4) / N.COL_W))
        local tall = math.ceil(#rows / cols)
        for i, r in ipairs(rows) do   -- down each column, then the next
            local col, at = math.floor((i - 1) / tall), (i - 1) % tall
            text(string.format("%3d  %s", r.points, classed(r.name, r.class)), 8 + col * N.COL_W, y + at * 17, N.COL_W - 10)
        end
        y = y + tall * 17 + 12

        local D = AmazingHub.RaidDrops
        local drops = D and D.List(D.NightOf(GetServerTime())) or {}
        text(string.format("Dropped tonight (%d)", #drops), 4, y, room - 8, gold, 14)
        y = y + 22
        for i = 1, math.min(#drops, N.ROWS) do
            text(N.DropLine(drops[i]), 8, y, room - 12)
            y = y + 17
        end
        if #drops == 0 then
            text("Nothing yet. Green items and better are listed here, with who got them.", 8, y, room - 12, grey, 11)
            y = y + 17
        elseif #drops > N.ROWS then
            text(string.format("and %d more under All drops.", #drops - N.ROWS), 8, y, room - 12, grey, 11)
            y = y + 17
        end
        for i = used + 1, #texts do texts[i]:Hide() end
        content:SetHeight(y + 20)
    end

    -- Points and drops change while the raid runs; looked at again every few seconds, only while the page is shown.
    local since = 0
    frame:SetScript("OnUpdate", function(_, dt)
        since = since + (tonumber(dt) or 0)
        if since < N.EVERY then return end
        since = 0
        AmazingHub:SafeCall(refresh)
    end)
    if UI.MakeResponsive then UI:MakeResponsive(frame, function() if frame:IsVisible() then AmazingHub:SafeCall(refresh) end end) end
    return refresh
end

return N
