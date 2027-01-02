----------------------------------------------------------------------
-- Amazing Hub - wishlists: the page Raids > Wishlists and Loot > Wishlists (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-26. Left: the items of the open raids (pick raid, boss, or type a name), each with a button, how many
-- raiders wish for it and how many reserved it. Right: my own list, all raiders with a list, one raider's list, or who
-- wishes for one item. On my own list "Reserve" marks two a raid that go first (admin, 2026-12-29). The search looks in all
-- raids; "Can wear" and "My class" are for the character being looked at (admin, 2026-12-31). A list on the right has its
-- own two filters, raid and slot (admin, 2027-01-01); those on the left do not touch it.
-- Data and sync: Wishes.lua, Reserves.lua, WearRules.lua. CreateRaidHubPanel (Features/Roster/RosterFrame.lua) and
-- CreateLootWindow (Features/Loot/LootWindow.lua) build one each. A guest sees only their own list (GuestWishes.lua).
----------------------------------------------------------------------
local W = AmazingHub.Wishes
local UI, C = AmazingHub.UI, AmazingHub.Colors
local Compat = AmazingHub.Compat
local R = AmazingHub.Reserves
if not (W and W.CanWear and R and R.Of) then return end
local I, K = AmazingHub.ItemDB, AmazingHub.ItemCard

local ROW_H = 24
local WHITE = "Interface\\Buttons\\WHITE8x8"
local LEFT_SHARE = 0.57     -- of the width, for the items
local NARROW = 730          -- under this: half each, short hints

local function ink(quality) return AmazingHub.QualityColors[quality or 1] or C.text end
local function fromWhen() return R.Active() and "" or " from " .. AmazingHub.LootPack.START_TEXT end
local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end
local function className(class)
    return type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE[class] or class:sub(1, 1) .. class:sub(2):lower()
end
local function called(r) return r.guest and r.name .. " (guest)" or r.name end
-- "Ann, Bo and 3 more"
local function namesOf(list)
    local shown = {}
    for i = 1, math.min(#list, 8) do shown[i] = called(list[i]) end
    return table.concat(shown, ", ") .. (#list > #shown and string.format(" and %d more", #list - #shown) or "")
end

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

local made = 0
function AmazingHub.CreateWishPanel(_, p)
    made = made + 1
    local function guest() return AmazingHub.Guest ~= nil and AmazingHub.Guest.Is() end
    local state = { raid = "", boss = "", query = "", slot = "", wear = false, same = false, view = "mine", key = nil, item = nil,
        listRaid = "", listSlot = "" }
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
    local box = UI:CreateInput(left, 150, 22, { placeholder = "Find in all raids", max = 40 })
    box:SetPoint("TOPLEFT", 0, -30)
    local slot = UI:CreateDropdown(left, 180, 22)
    slot:SetPoint("LEFT", box, "RIGHT", 6, 0)
    slot:SetPoint("RIGHT", left, "RIGHT", -20, 0)
    local wearBtn = UI:CreateButton(left, "Can wear", 72, 22)
    wearBtn:SetPoint("TOPLEFT", 0, -58)
    local sameBtn = UI:CreateButton(left, "My class", 72, 22)
    sameBtn:SetPoint("LEFT", wearBtn, "RIGHT", 6, 0)
    UI:AddTooltip(wearBtn, "Only what the class can wear", { "Your class, or the class of the raider whose list you are looking at." })
    UI:AddTooltip(sameBtn, "Only what the same class wishes for", { "Your class, or the class of the raider whose list you are looking at." })
    local note = UI:CreateText(left, "", 11, C.textSoft.r, C.textSoft.g, C.textSoft.b)
    note:SetJustifyH("LEFT")
    note:SetWordWrap(false)

    -- The class the filters are for: that of the raider on the right, else my own.
    local function classOf(raiders)
        for _, r in ipairs(state.view == "one" and raiders or {}) do if r.key == state.key then return r.class end end
        local me = AmazingHub.Org.Roster()[W.MyKey() or ""]
        return me and me.class or type(UnitClass) == "function" and select(2, UnitClass("player")) or nil
    end
    local narrow = false
    local shownFor          -- the class the filters are for
    local warned = false    -- the note says why a click did nothing
    local function tell(text)
        warned = text ~= nil
        local col = text and C.warn or C.textSoft
        local rest = guest() and "Reserve two a raid. The raid hears it in the group."
            or not R.Enabled() and (narrow and "It reserves nothing." or "A wish shows interest. It reserves nothing.")
        local filter = shownFor and (state.wear or state.same) and className(shownFor) .. (narrow and "" or " only")
        note:SetText(text or filter or rest or narrow and "Reserve two a raid." or "Reserve two a raid" .. fromWhen() .. ": they go first.")
        note:SetTextColor(col.r, col.g, col.b)
    end
    tell()
    local function act(ok, why) tell(not ok and why or nil) draw() end

    local itemHolder = CreateFrame("Frame", nil, left)
    itemHolder:SetPoint("TOPLEFT", 0, -88)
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
        b.count:HookScript("OnEnter", function(self)
            if not b.who then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine("Wished for by " .. namesOf(b.who), 1, 1, 1, true)
            if #b.who.held > 0 then GameTooltip:AddLine("Reserved by " .. namesOf(b.who.held), C.gold.r, C.gold.g, C.gold.b, true) end
            GameTooltip:Show()
        end)
        b.count:HookScript("OnLeave", function() GameTooltip:Hide() end)
        b.held = UI:CreateText(b, "", 11, C.gold.r, C.gold.g, C.gold.b)
        b.held:SetPoint("RIGHT", b.count, "LEFT", -6, 0)
        return b
    end
    local function fillItem(b, r, i)
        local item = r.item
        local held = item and #r.who.held or 0
        b.item, b.who = item, r.who
        b.held:SetText(held > 0 and not narrow and held .. " reserved" or "")
        b.tex:SetShown(item ~= nil)
        b.wish:SetShown(item ~= nil)
        b.count:SetShown(item ~= nil and #r.who > 0)
        if not item then
            layRow(b, 2, 4, 6)
            b.name:SetText(r.head)
            b.name:SetTextColor(C.gold.r, C.gold.g, C.gold.b)
            return
        end
        layRow(b, i, 28, #r.who == 0 and 74 or held > 0 and not narrow and 206 or 140)
        setItem(b, item, 4)
        b.count.label:SetText(narrow and held > 0 and held .. " res." or plural(#r.who, "wish", "wishes"))
        b.wish.label:SetText(r.on and "Remove" or "Wish")
    end
    local items = UI.MakeVirtualList(itemHolder, "AmazingHubWishItemsScroll" .. made, ROW_H, createItem, fillItem)

    -- Is the item among what search, slot and "Can wear" leave?
    local function wanted(item)
        local facts = I.Facts(item)
        if state.slot ~= "" and W.SlotGroup(facts) ~= state.slot then return false end
        if state.wear and shownFor and not W.CanWear(shownFor, facts) then return false end
        if state.query == "" then return true end
        local S = AmazingHub.PackSearch
        local text = (facts.name or "") .. " " .. (facts.slot or "") .. " " .. (facts.kind or "")
        if S and S.Match then return S.Match(text, state.query) end
        return text:lower():find(state.query:lower(), 1, true) ~= nil
    end
    -- Who wishes for an item and, in `held`, who reserved it; with "My class" only that class.
    local NOBODY = { held = {} }
    local function wishers(list, reserved)
        if not list or guest() then return NOBODY end
        local out = { held = {} }
        for _, r in ipairs(list) do
            if not state.same or not shownFor or r.class == shownFor then
                out[#out + 1] = r
                if reserved[r.key][list.item] then out.held[#out.held + 1] = r end
            end
        end
        return out
    end
    local function drawItems(byItem, reserved)
        local rows, raids = {}, W.Raids()
        local every = state.raid == "" or state.query ~= ""   -- the search looks in all raids
        for _, r in ipairs(raids) do
            for _, b in ipairs((every or r.id == state.raid) and r.bosses or {}) do
                if every or state.boss == "" or state.boss == b.id then
                    local head = #rows + 1
                    for _, id in ipairs(b.items) do
                        local list = byItem[id]
                        if list then list.item = id end
                        local who = wanted(id) and wishers(list, reserved)
                        if who and (not state.same or #who > 0) then
                            if not rows[head] then rows[head] = { head = every and r.name .. ": " .. b.name or b.name } end
                            rows[#rows + 1] = { item = id, who = who, on = W.On(id) }
                        end
                    end
                end
            end
        end
        if #rows == 0 then
            rows[1] = { head = #raids == 0 and "No raid drops are known yet." or state.same and "Nobody of that class wishes for such an item." or "No item matches." }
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
    local listRaid
    local function fillRaids()
        local options, found = { { value = "", text = "All raids" } }, state.raid == ""
        for _, r in ipairs(W.Raids()) do
            options[#options + 1] = { value = r.id, text = r.name }
            found = found or r.id == state.raid
        end
        raid:SetOptions(options)
        listRaid:SetOptions(options)
        listRaid:SetValue(state.listRaid)
        if not found then state.raid = "" end
        if not found or raid:GetValue() == nil then
            raid:SetValue(state.raid)
            fillBosses()
        end
    end
    raid.onSelect = function(_, value) state.raid = value fillBosses() tell() draw() end
    boss.onSelect = function(_, value) state.boss = value tell() draw() end
    local slots = { { value = "", text = "All slots" } }
    for i, g in ipairs(W.SLOTS) do slots[i + 1] = { value = g[1], text = g[2] } end
    slot:SetOptions(slots)
    slot:SetValue("")
    slot.onSelect = function(_, value) state.slot = value tell() draw() end
    wearBtn:SetScript("OnClick", function() state.wear = not state.wear tell() draw() end)
    sameBtn:SetScript("OnClick", function() state.same = not state.same tell() draw() end)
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
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    local listHolder = CreateFrame("Frame", nil, right)
    -- The filters of the list below them: my own or one raider's.
    listRaid = UI:CreateDropdown(right, 110, 22)
    local listSlot = UI:CreateDropdown(right, 110, 22)
    listRaid:SetPoint("TOPLEFT", 0, -30)
    listSlot:SetPoint("LEFT", listRaid, "RIGHT", 6, 0)
    listSlot:SetOptions(slots)
    listSlot:SetValue("")
    listRaid.onSelect = function(_, value) state.listRaid = value draw() end
    listSlot.onSelect = function(_, value) state.listSlot = value draw() end
    local filtersShown
    local function showFilters(on)
        if on == filtersShown then return end
        filtersShown = on
        listRaid:SetShown(on)
        listSlot:SetShown(on)
        title:ClearAllPoints()
        title:SetPoint("TOPLEFT", 0, on and -62 or -34)
        title:SetPoint("RIGHT", right, "RIGHT", -20, 0)
        listHolder:ClearAllPoints()
        listHolder:SetPoint("TOPLEFT", 0, on and -88 or -60)
        listHolder:SetPoint("BOTTOMRIGHT", -20, 0)
    end
    showFilters(true)
    local function listed(id)
        return (state.listRaid == "" or W.RaidsOf(id)[state.listRaid] ~= nil)
            and (state.listSlot == "" or W.SlotGroup(I.Facts(id)) == state.listSlot)
    end
    local function createEntry(parent)
        local b = makeRow(parent)
        b.drop = UI:CreateButton(b, "x", 20, 18)
        b.drop:SetPoint("RIGHT", -3, 0)
        b.hold = UI:CreateButton(b, "", 64, 18)
        b.hold:SetPoint("RIGHT", b.drop, "LEFT", -3, 0)
        UI:AddTooltip(b.hold, "Reserve this item", { "Two for each raid. When it drops, press main or off spec: then only", "those who reserved it roll. The highest roll wins, for the", "price of off spec.",
            "Set it before the raid starts; later it counts for the next one." })
        b.hold:SetScript("OnClick", function() act(R.Set(b.item, not R.On(b.item))) end)
        UI:AddTooltip(b.drop, "Remove from my wishlist")
        b.drop:SetScript("OnClick", function() act(W.Remove(b.item)) end)
        b.side:SetPoint("RIGHT", -8, 0)
        return b
    end
    local function fillEntry(b, r, i)
        b.item, b.open = r.item, r.open
        b.tex:SetShown(r.item ~= nil)
        for _, part in ipairs({ b.drop, b.hold }) do part:SetShown(r.edit == true) end
        if not R.Enabled() then b.hold:Hide() end
        b.hold.label:SetText(r.held and "Reserved" or "Reserve")
        UI:SetSelected(b.hold, r.held == true)
        b.side:SetShown(not r.edit)
        b.side:SetText(r.side or "")
        layRow(b, i, r.item and 28 or 8, r.edit and 95 or r.held and 70 or r.item and 8 or 84)
        if r.item then
            setItem(b, r.item, 4)
        else
            b.name:SetText(r.text)
            local red, green, blue = C.text.r, C.text.g, C.text.b
            if r.class then red, green, blue = AmazingHub:GetClassColor(r.class) end
            b.name:SetTextColor(red, green, blue)
        end
    end
    local entries = UI.MakeVirtualList(listHolder, "AmazingHubWishListScroll" .. made, ROW_H, createEntry, fillEntry)

    local function openRaider(key) return function() state.view, state.key = "one", key draw() end end
    local VIEWS = {}
    -- The list of a member key, the reserved ones first, then by raid and boss; what its filters leave of it.
    local function listOf(key, edit)
        local rows, held, list = {}, R.Of(key), W.Of(key)
        for _, id in ipairs(W.Sort(list, held)) do
            if listed(id) then
                rows[#rows + 1] = { item = id, edit = edit, held = held[id] ~= nil, side = held[id] and "reserved" or "" }
            end
        end
        return rows, #list
    end
    function VIEWS.mine()
        local rows, all = listOf(W.MyKey(), true)
        if all == 0 then return rows, narrow and "Press Wish beside an item." or "Empty. Press Wish beside an item on the left." end
        if state.listRaid ~= "" or state.listSlot ~= "" then
            return rows, string.format("%d of %d shown", #rows, all)
                .. (state.listRaid ~= "" and R.Enabled() and string.format(", %d of %d reserved", R.Count(state.listRaid), R.PER_RAID) or "")
        end
        return rows, string.format(narrow and "%d of %d" or "%d of %d wishes", all, W.MAX)
    end
    function VIEWS.all(raiders)
        local rows = {}
        for _, r in ipairs(raiders) do
            if not state.same or not shownFor or r.class == shownFor then
                rows[#rows + 1] = { text = called(r), class = r.class, side = plural(r.n, "wish", "wishes"), open = openRaider(r.key) }
            end
        end
        return rows, W.VISIBLE ~= "guild" and not AmazingHub:IsOfficer() and "Officers see the lists of the others."
            or #rows == 0 and "Nobody has a wishlist yet." or "Click a name to see the list."
    end
    function VIEWS.one(raiders)
        local name
        for _, r in ipairs(raiders) do if r.key == state.key then name = called(r) end end
        if not name then return VIEWS.all(raiders) end
        local rows, all = listOf(state.key)
        return rows, "Wishlist of " .. name .. (#rows < all and string.format(", %d of %d shown", #rows, all) or "")
    end
    function VIEWS.item(_, byItem, reserved)
        local rows, list = {}, byItem[state.item] or {}
        list.item = state.item
        local who = wishers(list, reserved)
        for _, first in ipairs({ true, false }) do   -- who reserved it on top
            for _, r in ipairs(who) do
                local held = reserved[r.key][state.item] ~= nil
                if held == first then
                    rows[#rows + 1] = { text = called(r), class = r.class, held = held, open = openRaider(r.key), side = held and "reserved" or "" }
                end
            end
        end
        return rows, "Who wishes for " .. tostring(I.Facts(state.item).name)
    end

    function draw()
        local alone = guest()
        if alone then state.view, state.same = "mine", false end
        allTab:SetShown(not alone)
        sameBtn:SetShown(not alone)
        note:ClearAllPoints()
        note:SetPoint("LEFT", alone and wearBtn or sameBtn, "RIGHT", 10, 0)
        note:SetPoint("RIGHT", left, "RIGHT", -20, 0)
        local raiders, byItem, reserved = W.Raiders(), W.Wanted(), {}
        for _, r in ipairs(raiders) do reserved[r.key] = R.Of(r.key) end
        shownFor = classOf(raiders)
        fillRaids()
        drawItems(byItem, reserved)
        local rows, text = VIEWS[state.view](raiders, byItem, reserved)
        UI:SetSelected(wearBtn, state.wear)
        UI:SetSelected(sameBtn, state.same)
        sameBtn.label:SetText(state.view == "one" and state.key ~= W.MyKey() and "Same class" or "My class")
        mineTab.label:SetText(string.format("My wishlist (%d)", #W.Mine()))
        allTab.label:SetText(string.format("Raiders (%d)", #raiders))
        UI:SetSelected(mineTab, state.view == "mine")
        UI:SetSelected(allTab, state.view ~= "mine")
        showFilters(state.view == "mine" or state.view == "one")
        title:SetText(text)
        entries:SetData(rows)
        p.entries, p.title = rows, title
        if not warned then tell() end
    end
    p.Draw, p.state = draw, state

    -- Many lists arrive at once after a login: one redraw for all of them.
    local waiting = false
    W.Listen(function()
        if waiting or not p:IsVisible() then return end
        waiting = true
        Compat.After(0.5, function()
            waiting = false
            if p:IsVisible() then AmazingHub:SafeCall(draw) end
        end)
    end)
    p:SetScript("OnShow", function() tell() draw() end)
    UI:MakeResponsive(p, function(_, width)
        narrow = width < NARROW
        local share = narrow and 0.52 or LEFT_SHARE
        left:SetWidth(math.max(200, math.floor(width * share)))
        local half = math.max(80, math.floor((width * (1 - share) - 40) / 2))
        mineTab:SetWidth(math.min(120, half))
        allTab:SetWidth(math.min(120, half))
        listRaid:SetWidth(math.min(190, half))
        listSlot:SetWidth(math.min(160, half))
        if p:IsVisible() then tell() draw() end
    end)
end
