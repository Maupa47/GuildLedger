----------------------------------------------------------------------
-- Amazing Hub - wishlists: Raids > Wishlists (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-26. Left: the items of the open raids (pick raid, boss, or type a name), each with a button and the
-- number of raiders who wish for it. Right: my own list, all raiders with a list, one raider's list, or who wishes for
-- one item. On my own list "Reserve" marks two a raid that go first (admin, 2026-12-29). Data and sync: Wishes.lua, Reserves.lua. CreateRaidHubPanel (Features/Roster/RosterFrame.lua) builds it.
----------------------------------------------------------------------
local W = AmazingHub.Wishes
local UI, C = AmazingHub.UI, AmazingHub.Colors
local Compat = AmazingHub.Compat
local R = AmazingHub.Reserves
if not (W and W.Raids and R and R.Of) then return end
local I, K = AmazingHub.ItemDB, AmazingHub.ItemCard

local ROW_H = 24
local WHITE = "Interface\\Buttons\\WHITE8x8"
local LEFT_SHARE = 0.57     -- of the width, for the items
local NARROW = 700          -- under this: half each, no "Up" and spec buttons, short hints

local function ink(quality) return AmazingHub.QualityColors[quality or 1] or C.text end
local function fromWhen() return R.Active() and "" or " from " .. AmazingHub.LootPack.START_TEXT end
local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end

-- One row for both lists: a line of text, or an item with its picture.
local function makeRow(parent)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetHeight(ROW_H - 2)
    b:SetBackdrop({ bgFile = WHITE })
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetSize(18, 18)
    b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.name = UI:CreateText(b, "", 12)
    b.side = UI:CreateText(b, "", 11, C.textSoft.r, C.textSoft.g, C.textSoft.b)
    b.side:SetJustifyH("RIGHT")
    for _, fs in ipairs({ b.name, b.side }) do fs:SetWordWrap(false) end
    b.name:SetJustifyH("LEFT")
    b:SetScript("OnClick", function(self)
        if self.item and K.Linked(self.item) then return end
        if self.open then self.open() elseif self.item then K.Show(self.item) end
    end)
    b:SetScript("OnEnter", function(self)
        if not (self.item or self.open) then return end
        self:SetBackdropColor(C.rowHover.r, C.rowHover.g, C.rowHover.b, C.rowHover.a or 1)
        if self.item then K.Tooltip(self, self.item) end
    end)
    b:SetScript("OnLeave", function(self)
        self:SetBackdropColor(self.back.r, self.back.g, self.back.b, self.back.a or 1)
        K.NoTooltip()
    end)
    return b
end
-- Text from `left` to `right` before the row's end, over a striped background.
local function layRow(b, i, left, right)
    b.back = i % 2 == 0 and C.row1 or C.row2
    b:SetBackdropColor(b.back.r, b.back.g, b.back.b, b.back.a or 1)
    b.name:ClearAllPoints()
    b.name:SetPoint("LEFT", left, 0)
    b.name:SetPoint("RIGHT", -right, 0)
end
local function setItem(b, item, x)
    local facts = I.Facts(item)
    local q = ink(facts.quality)
    b.tex:ClearAllPoints()
    b.tex:SetPoint("LEFT", x, 0)
    b.tex:SetTexture(K.Icon(item))
    b.name:SetText(facts.name)
    b.name:SetTextColor(q.r, q.g, q.b)
end

function AmazingHub.CreateWishPanel(_, p)
    local state = { raid = nil, boss = "", query = "", view = "mine", key = nil, item = nil }
    local left, right = CreateFrame("Frame", nil, p), CreateFrame("Frame", nil, p)
    left:SetPoint("TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", 0, 4)
    right:SetPoint("TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", 0, 4)
    right:SetPoint("LEFT", left, "RIGHT", 14, 0)
    local draw

    ------------------------------------------------------------------
    -- Left: the items
    ------------------------------------------------------------------
    local raid = UI:CreateDropdown(left, 150, 22)
    raid:SetPoint("TOPLEFT", 0, -2)
    local boss = UI:CreateDropdown(left, 180, 22)
    boss:SetPoint("LEFT", raid, "RIGHT", 6, 0)
    boss:SetPoint("RIGHT", left, "RIGHT", -20, 0)
    local box = UI:CreateInput(left, 150, 22, { placeholder = "Find an item", max = 40 })
    box:SetPoint("TOPLEFT", 0, -30)
    local note = UI:CreateText(left, "", 11, C.textSoft.r, C.textSoft.g, C.textSoft.b)
    note:SetPoint("LEFT", box, "RIGHT", 10, 0)
    note:SetPoint("RIGHT", left, "RIGHT", -20, 0)
    note:SetJustifyH("LEFT")
    note:SetWordWrap(false)
    local narrow = false
    local function tell(text)
        local col = text and C.warn or C.textSoft
        local rest = not R.Enabled() and (narrow and "It reserves nothing." or "A wish shows interest. It reserves nothing.")
        note:SetText(text or rest or narrow and "Reserve two a raid." or "Reserve two a raid" .. fromWhen() .. ": they go first.")
        note:SetTextColor(col.r, col.g, col.b)
    end
    tell()
    local function act(ok, why) tell(not ok and why or nil) draw() end

    local itemHolder = CreateFrame("Frame", nil, left)
    itemHolder:SetPoint("TOPLEFT", 0, -60)
    itemHolder:SetPoint("BOTTOMRIGHT", -20, 0)
    local function createItem(parent)
        local b = makeRow(parent)
        b.wish = UI:CreateButton(b, "", 66, 18)
        b.wish:SetPoint("RIGHT", -3, 0)
        b.wish:SetScript("OnClick", function()
            if W.On(b.item) then act(W.Remove(b.item)) else act(W.Add(b.item)) end
        end)
        b.count = UI:CreateButton(b, "", 62, 18)
        b.count:SetPoint("RIGHT", b.wish, "LEFT", -4, 0)
        b.count:SetScript("OnClick", function() state.view, state.item = "item", b.item draw() end)
        return b
    end
    local function fillItem(b, r, i)
        local item = r.item
        b.item = item
        b.tex:SetShown(item ~= nil)
        b.wish:SetShown(item ~= nil)
        b.count:SetShown(item ~= nil and r.n > 0)
        if not item then
            layRow(b, 2, 4, 6)
            b.name:SetText(r.head)
            b.name:SetTextColor(C.gold.r, C.gold.g, C.gold.b)
            return
        end
        layRow(b, i, 28, r.n > 0 and 140 or 74)
        setItem(b, item, 4)
        b.count.label:SetText(plural(r.n, "wish", "wishes"))
        b.wish.label:SetText(r.on and "Remove" or "Wish")
    end
    local items = UI.MakeVirtualList(itemHolder, "AmazingHubWishItemsScroll", ROW_H, createItem, fillItem)

    local function wanted(facts)
        local S = AmazingHub.PackSearch
        local text = (facts.name or "") .. " " .. (facts.slot or "") .. " " .. (facts.kind or "")
        if S and S.Match then return S.Match(text, state.query) end
        return text:lower():find(state.query:lower(), 1, true) ~= nil
    end
    local function drawItems(byItem)
        local rows, raids = {}, W.Raids()
        for _, r in ipairs(raids) do
            if r.id == state.raid then
                for _, b in ipairs(r.bosses) do
                    if state.boss == "" or state.boss == b.id then
                        local head = #rows + 1
                        for _, id in ipairs(b.items) do
                            if state.query == "" or wanted(I.Facts(id)) then
                                if not rows[head] then rows[head] = { head = b.name } end
                                rows[#rows + 1] = { item = id, n = #(byItem[id] or {}), on = W.On(id) }
                            end
                        end
                    end
                end
            end
        end
        if #rows == 0 then
            rows[1] = { head = #raids == 0 and "No raid drops are known yet." or "No item matches." }
        end
        items:SetData(rows)
        p.items = rows
    end
    local function fillBosses()
        local options = { { value = "", text = "All bosses" } }
        for _, r in ipairs(W.Raids()) do
            if r.id == state.raid then
                for _, b in ipairs(r.bosses) do options[#options + 1] = { value = b.id, text = b.name } end
            end
        end
        boss:SetOptions(options)
        state.boss = ""
        boss:SetValue("")
    end
    local function fillRaids()
        local options, found = {}, false
        for i, r in ipairs(W.Raids()) do
            options[i] = { value = r.id, text = r.name }
            found = found or r.id == state.raid
        end
        raid:SetOptions(options)
        if not found then
            state.raid = options[1] and options[1].value
            raid:SetValue(state.raid)
            fillBosses()
        end
    end
    raid.onSelect = function(_, value) state.raid = value fillBosses() tell() draw() end
    boss.onSelect = function(_, value) state.boss = value tell() draw() end
    local turn = 0
    box:HookScript("OnTextChanged", function(field)   -- a moment after the last letter
        turn = turn + 1
        local mine, q = turn, field:GetText() or ""
        Compat.After(0.25, function()
            if mine ~= turn or q == state.query then return end
            state.query = q
            draw()
        end)
    end)

    ------------------------------------------------------------------
    -- Right: the lists
    ------------------------------------------------------------------
    local mineTab = UI:CreateButton(right, "My wishlist", 110, 22)
    mineTab:SetPoint("TOPLEFT", 0, -2)
    local allTab = UI:CreateButton(right, "Raiders", 110, 22)
    allTab:SetPoint("LEFT", mineTab, "RIGHT", 6, 0)
    mineTab:SetScript("OnClick", function() state.view = "mine" draw() end)
    allTab:SetScript("OnClick", function() state.view = "all" draw() end)
    local title = UI:CreateText(right, "", 12, C.textSoft.r, C.textSoft.g, C.textSoft.b)
    title:SetPoint("TOPLEFT", 0, -34)
    title:SetPoint("RIGHT", right, "RIGHT", -20, 0)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    local listHolder = CreateFrame("Frame", nil, right)
    listHolder:SetPoint("TOPLEFT", 0, -60)
    listHolder:SetPoint("BOTTOMRIGHT", -20, 0)
    local function createEntry(parent)
        local b = makeRow(parent)
        b.drop = UI:CreateButton(b, "x", 20, 18)
        b.drop:SetPoint("RIGHT", -3, 0)
        b.up = UI:CreateButton(b, "Up", 30, 18)
        b.up:SetPoint("RIGHT", b.drop, "LEFT", -3, 0)
        b.spec = UI:CreateButton(b, "", 44, 18)
        b.spec:SetPoint("RIGHT", b.up, "LEFT", -3, 0)
        b.hold = UI:CreateButton(b, "", 64, 18)
        UI:AddTooltip(b.hold, "Reserve this item", { "Two for each raid. When it drops, press main or off spec: then only", "those who reserved it roll. The highest roll wins, for the", "price of off spec.",
            "Set it before the raid starts; later it counts for the next one." })
        b.hold:SetScript("OnClick", function() act(R.Set(b.item, not R.On(b.item))) end)
        UI:AddTooltip(b.drop, "Remove from my wishlist")
        UI:AddTooltip(b.up, "One place up")
        UI:AddTooltip(b.spec, "Main or off spec", { "Click to change it." })
        b.drop:SetScript("OnClick", function() act(W.Remove(b.item)) end)
        b.up:SetScript("OnClick", function() act(W.Up(b.item)) end)
        b.spec:SetScript("OnClick", function() act(W.Add(b.item, W.On(b.item) == "main")) end)
        b.side:SetPoint("RIGHT", -8, 0)
        return b
    end
    local function fillEntry(b, r, i)
        b.item, b.open = r.item, r.open
        b.tex:SetShown(r.item ~= nil)
        for _, part in ipairs({ b.drop, b.up, b.spec, b.hold }) do part:SetShown(r.edit == true) end
        if narrow then b.up:Hide() b.spec:Hide() end
        if not R.Enabled() then b.hold:Hide() end
        b.hold:SetPoint("RIGHT", narrow and b.drop or b.spec, "LEFT", -3, 0)
        b.hold.label:SetText(r.held and "Reserved" or "Reserve")
        UI:SetSelected(b.hold, r.held == true)
        b.side:SetShown(not r.edit)
        b.side:SetText(r.side or "")
        layRow(b, i, r.item and 46 or 8, r.edit and (narrow and 95 or 175) or r.item and (r.held and 100 or 60) or r.held and 128 or 84)
        if r.item then
            setItem(b, r.item, 24)
            b.spec.label:SetText(r.off and "Off" or "Main")
        else
            b.name:SetText(r.text)
            local red, green, blue = C.text.r, C.text.g, C.text.b
            if r.class then red, green, blue = AmazingHub:GetClassColor(r.class) end
            b.name:SetTextColor(red, green, blue)
        end
        if not b.place then
            b.place = UI:CreateText(b, "", 11, C.label.r, C.label.g, C.label.b)
            b.place:SetPoint("LEFT", 2, 0)
            b.place:SetWidth(20)
            b.place:SetJustifyH("CENTER")
        end
        b.place:SetText(r.item and tostring(r.place) or "")
    end
    local entries = UI.MakeVirtualList(listHolder, "AmazingHubWishListScroll", ROW_H, createEntry, fillEntry)

    local function openRaider(key) return function() state.view, state.key = "one", key draw() end end
    local VIEWS = {}
    function VIEWS.mine()
        local rows = {}
        local held = R.Of(W.MyKey())
        for i, e in ipairs(W.Mine()) do rows[i] = { item = e.item, off = e.off, place = i, edit = true, held = held[e.item] ~= nil } end
        local here
        for _, r in ipairs(W.Raids()) do if r.id == state.raid then here = r end end
        return rows, #rows == 0 and (narrow and "Press Wish beside an item." or "Empty. Press Wish beside an item on the left.")
            or here and R.Enabled() and string.format(narrow and "%d of %d reserved" or "Reserved %d of %d in " .. here.name .. ". Most wanted first.", R.Count(here.id), R.PER_RAID)
            or string.format("%d of %d", #rows, W.MAX)
    end
    function VIEWS.all(raiders)
        local rows = {}
        for i, r in ipairs(raiders) do
            rows[i] = { text = r.name, class = r.class, side = plural(r.n, "wish", "wishes"), open = openRaider(r.key) }
        end
        return rows, W.VISIBLE ~= "guild" and not AmazingHub:IsOfficer() and "Officers see the lists of the others."
            or #rows == 0 and "Nobody has a wishlist yet." or "Click a name to see the list."
    end
    function VIEWS.one(raiders)
        local name
        for _, r in ipairs(raiders) do if r.key == state.key then name = r.name end end
        if not name then return VIEWS.all(raiders) end
        local rows, held = {}, R.Of(state.key)
        for i, e in ipairs(W.Of(state.key)) do
            rows[i] = { item = e.item, place = i, held = held[e.item] ~= nil, side = held[e.item] and (e.off and "reserved, off" or "reserved") or e.off and "off spec" or "" }
        end
        return rows, "Wishlist of " .. name
    end
    function VIEWS.item(_, byItem)
        local rows = {}
        for _, first in ipairs({ true, false }) do   -- who reserved it on top
            for _, r in ipairs(byItem[state.item] or {}) do
                local held = R.Of(r.key)[state.item] ~= nil
                if held == first then
                    rows[#rows + 1] = { text = r.name, class = r.class, held = held, open = openRaider(r.key),
                        side = (held and "reserved, " or "") .. "no. " .. r.place .. (r.off and ", off" or "") }
                end
            end
        end
        return rows, "Who wishes for " .. tostring(I.Facts(state.item).name)
    end

    function draw()
        local raiders, byItem = W.Raiders(), W.Wanted()
        fillRaids()
        drawItems(byItem)
        local rows, text = VIEWS[state.view](raiders, byItem)
        mineTab.label:SetText(string.format("My wishlist (%d)", #W.Mine()))
        allTab.label:SetText(string.format("Raiders (%d)", #raiders))
        UI:SetSelected(mineTab, state.view == "mine")
        UI:SetSelected(allTab, state.view ~= "mine")
        title:SetText(text)
        entries:SetData(rows)
        p.entries, p.title = rows, title
    end
    p.Draw, p.state = draw, state

    -- Many lists arrive at once after a login: one redraw for all of them.
    local waiting = false
    function W.OnChanged()
        if waiting or not p:IsVisible() then return end
        waiting = true
        Compat.After(0.5, function()
            waiting = false
            if p:IsVisible() then AmazingHub:SafeCall(draw) end
        end)
    end
    p:SetScript("OnShow", function() tell() draw() end)
    UI:MakeResponsive(p, function(_, width)
        narrow = width < NARROW
        local share = narrow and 0.52 or LEFT_SHARE
        left:SetWidth(math.max(200, math.floor(width * share)))
        local half = math.max(80, math.floor((width * (1 - share) - 40) / 2))
        mineTab:SetWidth(math.min(120, half))
        allTab:SetWidth(math.min(120, half))
        if p:IsVisible() then tell() draw() end
    end)
end
