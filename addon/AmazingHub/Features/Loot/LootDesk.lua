----------------------------------------------------------------------
-- Amazing Hub - the master looter's small window (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-31: what is still to hand over, with the time left (HandOver.lua), and the guests' reserves from softres.it
-- (GuestReserves.lua). Opened from the loot table and from Raids > Raid night > Loot; never by itself.
----------------------------------------------------------------------
local LD = {}
AmazingHub.LootDesk = LD
local HO, GR, LP = AmazingHub.HandOver, AmazingHub.GuestReserves, AmazingHub.LootPack
local UI, C = AmazingHub.UI, AmazingHub.Colors

LD.W, LD.H, LD.EVERY = 500, 440, 5
local ROW = 24
local WHITE, RED, GREEN = { r = 1, g = 1, b = 1 }, { r = 1, g = 0.35, b = 0.3 }, { r = 0.4, g = 0.9, b = 0.4 }
local WHO = { away = "not in your raid", unclear = "more than one in your raid has this first name",
    member = "in the guild: the wishlist counts instead", own = "reserved in the addon: that counts instead" }

local function itemName(id)
    local name, _, q = AmazingHub.Compat.GetItemInfo(id)
    local I = AmazingHub.ItemDB
    local facts = I and I.Facts and I.Facts(id)
    name = name or facts and facts.name or "item " .. id
    local c = (AmazingHub.QualityColors or {})[q or facts and facts.quality or 1]
    return c and string.format("|cff%02x%02x%02x%s|r", c.r * 255, c.g * 255, c.b * 255, name) or name
end

local frame
local function build()
    local f = UI:CreatePanel(UIParent, "AmazingHubLootDesk")
    f:SetSize(LD.W, LD.H)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    UI:StylePopup(f)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    local title = UI:CreateTitle(f, "Hand over and guests' reserves", 14)
    title:SetPoint("TOPLEFT", 12, -10)
    local close = UI:CreateCloseButton(f)
    close:SetPoint("TOPRIGHT", -6, -6)
    close:SetScript("OnClick", function() f:Hide() end)
    local scroll, content = UI:CreateScrollFrame(f, "AmazingHubLootDeskScroll")
    scroll:SetPoint("TOPLEFT", 12, -38)
    scroll:SetPoint("BOTTOMRIGHT", -(UI.SCROLL_GUTTER or 26) - 4, 12)
    if UI.BindScrollChildWidth then UI:BindScrollChildWidth(scroll, content) end
    f.content = content

    local pools, used = { text = {}, button = {}, dropdown = {} }, {}
    local function take(kind, make)
        used[kind] = (used[kind] or 0) + 1
        local o = pools[kind][used[kind]]
        if not o then
            o = make()
            pools[kind][used[kind]] = o
        end
        o:ClearAllPoints()
        o:Show()
        return o
    end
    local function text(str, x, y, w, c, size, wrap)
        local fs = take("text", function() return UI:CreateText(content, "", 12) end)
        if AmazingHub.ApplyFont then AmazingHub:ApplyFont(fs, size or 12) end
        c = c or WHITE
        fs:SetTextColor(c.r, c.g, c.b)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(wrap and true or false)
        fs:SetPoint("TOPLEFT", x, -y)
        fs:SetWidth(w)
        fs:SetText(str)
        return math.max(fs:GetStringHeight() or 0, size or 12)
    end
    local function button(label, x, y, w, click)
        local b = take("button", function() return UI:CreateButton(content, "", w, 20) end)
        b:SetPoint("TOPLEFT", x, -y)
        b:SetWidth(w)
        b.label:SetText(label)
        b:SetScript("OnClick", function() AmazingHub:SafeCall(click); f.Refresh() end)
        return b
    end

    local function handOver(y, room)
        local list = HO.List()
        text(string.format("Still to hand over (%d)", #list), 0, y, room, C.gold, 14)
        y = y + 20
        if #list == 0 then
            return y + text("Nothing. Items you award from your bags are listed here until you traded them.", 0, y, room, C.label, 11, true) + 6
        end
        y = y + text("Trade opens a trade with a winner who stands beside you and puts the item in.", 0, y, room, C.label, 11, true) + 6
        for _, e in ipairs(list) do
            text(e.entry.link .. "  " .. e.entry.player, 0, y + 1, room - 124)
            text(e.text, 0, y + 16, room - 124, e.urgent and RED or C.label, 11)
            local who = e.entry.player
            button("Trade", room - 118, y + 4, 60, function()
                if not AmazingHub.Compat.InitiateTrade(who) then f.note = "Target " .. who .. " and press Trade again." else f.note = nil end
            end)
            button("Done", room - 54, y + 4, 54, function() HO.Done(e.entry) end)
            y = y + 34
        end
        if f.note then y = y + text(f.note, 0, y, room, RED, 11, true) + 4 end
        return y
    end

    local function guests(y, room)
        text("Guests' reserves from softres.it", 0, y, room, C.gold, 14)
        y = y + 20
        y = y + text("For players outside the guild; members reserve on their wishlist. On your softres.it raid copy the export for Gargul "
            .. "and paste it here. Only the master looter's game needs it.", 0, y, room, C.label, 11, true) + 6
        local sheet = GR.Sheet()
        button(sheet and "Import again" or "Import", 0, y, 110, function() AmazingHub:ShowSoftResImportPopup(function(raw)
            local ok, why = GR.Import(raw)
            if ok then f.Refresh() end
            return ok, why
        end) end)
        if sheet then button("Clear", 116, y, 60, GR.Clear) end
        y = y + ROW + 4
        if not AmazingHub.LootReserves.Active() then
            local why = AmazingHub.Reserves.Enabled() and "Reserves count from 6 January 2027." or "Soft reserves are switched off (Loot > Rules)."
            y = y + text(why, 0, y, room, C.label, 11, true) + 4
        end
        if not sheet then return y end
        local rows = GR.Rows()
        local free = GR.Free(rows)
        text(string.format("%d players on the sheet. It counts until %s.", #rows, AmazingHub:DateText(sheet.till, " %H:%M")), 0, y, room, C.label, 11)
        y = y + 18
        for _, r in ipairs(rows) do
            local g, names = r.guest, {}
            for i, id in ipairs(g.items) do names[i] = itemName(id) .. (g.won[id] and " (won)" or "") end
            local state = r.state == "raid" and ("in your raid" .. (AmazingHub.FoldCase(r.as) ~= AmazingHub.FoldCase(g.name) and " as " .. r.as or "")) or WHO[r.state]
            local ask = (r.state == "away" or r.state == "unclear") and #free > 0
            text(g.name .. "  |cff999999" .. state .. "|r", 0, y, ask and room - 160 or room, r.state == "raid" and GREEN or WHITE)
            if ask then
                local dd = take("dropdown", function() return UI:CreateDropdown(content, 150, 20) end)
                dd:SetPoint("TOPLEFT", room - 152, -y)
                local options = {}
                for i, n in ipairs(free) do options[i] = { value = n, text = n } end
                dd:SetOptions(options)
                dd:SetPlaceholder("This is ...")
                dd:SetValue(nil)
                dd.onSelect = function(_, n) GR.Assign(g, n); f.Refresh() end
            end
            y = y + 16
            y = y + text(table.concat(names, ", ") .. (g.over and string.format("  |cffff5a4d%d more than %d a raid: not counted|r", g.over, AmazingHub.Reserves.PER_RAID) or ""),
                10, y, (ask and room - 160 or room) - 10, C.label, 11, true) + 8
        end
        return y
    end

    function f.Refresh()
        if not f:IsShown() then return end
        used = {}
        local room = content:GetWidth() or 0
        if room < 200 then room = LD.W - 46 end
        local y = handOver(0, room) + 12
        if GR and GR.Sheet then y = guests(y, room) end
        for kind, pool in pairs(pools) do
            for i = (used[kind] or 0) + 1, #pool do pool[i]:Hide() end
        end
        content:SetHeight(y + 12)
    end
    f:SetScript("OnShow", function() AmazingHub:SafeCall(f.Refresh) end)
    local since = 0
    f:SetScript("OnUpdate", function(_, dt)
        since = since + (tonumber(dt) or 0)
        if since < LD.EVERY then return end
        since = 0
        if UI.DropdownOpenFor and UI:DropdownOpenFor() then return end   -- somebody is choosing
        AmazingHub:SafeCall(f.Refresh)
    end)
    return f
end

function LD.Show()
    if not LP.Officer() then return end
    frame = frame or build()
    if frame:IsShown() then frame.Refresh() else frame:Show() end
    if frame.Raise then frame:Raise() end
    return frame
end

-- The loot table's button, left of its clock (LootScreens.LootTable), and its number (LootScreens.RollFrame).
function LD.TableButton(f)
    local b = UI:CreateButton(f, "Hand over", 110, 20)
    b:SetPoint("TOPRIGHT", -34, -7)
    f.timerText:ClearAllPoints()
    f.timerText:SetPoint("RIGHT", b, "LEFT", -10, 0)
    b:SetScript("OnClick", function() LD.Show() end)
    f.deskBtn = b
end
function LD.Count(f)
    if not f.deskBtn then return end
    local n = #(AmazingHub.LootMaster.pendingTrades or {})
    f.deskBtn.label:SetText(n > 0 and string.format("Hand over (%d)", n) or "Hand over")
    f.deskBtn:SetShown(LP.Officer())
end
