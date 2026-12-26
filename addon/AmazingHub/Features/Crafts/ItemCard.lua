----------------------------------------------------------------------
-- Amazing Hub - the item database: the screens (Amazing Forever Guild Pack 0.9.4; our own file, not upstream)
-- docs/dev/archive/database-instructions.md B5. One card for an item (opened from the search, Loot > Items, Loot > History, the
-- bank's list and the loot table), the Loot > Items browser, the tooltip line "Drops: raid · boss" (a setting, on by
-- default), and for officers the loot table's word on a recipe: who knows it already. Facts: ItemDB.lua.
-- No wishlist, no reserve, no price on the card: wishes are information only and have their own place (Raids > Wishlists).
----------------------------------------------------------------------
local I = AmazingHub.ItemDB
local UI, C = AmazingHub.UI, AmazingHub.Colors
local Compat = AmazingHub.Compat
local K = {}
AmazingHub.ItemCard = K

local WHITE = "Interface\\Buttons\\WHITE8x8"
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local W, PAD = 340, 12
local DROP_ROWS, DROP_H = 5, 16   -- LootScreens.DROPS_SHOWN

local function icon(id) return select(10, Compat.GetItemInfo(id)) or QUESTION end
local function ink(quality) return AmazingHub.QualityColors[quality or 1] or C.text end

local function tooltip(frame, id)
    if not GameTooltip then return end
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink("item:" .. id)
    GameTooltip:Show()
end
local function noTooltip() if GameTooltip then GameTooltip:Hide() end end

-- Shift + click: the item's link into chat. True when it was one.
local function linked(id)
    if not (IsShiftKeyDown and IsShiftKeyDown()) then return false end
    local link = select(2, Compat.GetItemInfo(id))
    if link and HandleModifiedItemClick then HandleModifiedItemClick(link) end
    return true
end
K.Icon, K.Tooltip, K.NoTooltip, K.Linked = icon, tooltip, noTooltip, linked   -- the wishlists (Features/Wishes/WishPanel.lua)

----------------------------------------------------------------------
-- The card
----------------------------------------------------------------------
local card
local function build()
    local f = CreateFrame("Frame", "AmazingHubItemCard", UIParent, "BackdropTemplate")
    f:SetSize(W, 160)
    f:SetPoint("CENTER", 260, 0)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = UI:Edge(f) })
    f:SetBackdropColor(C.popup.r, C.popup.g, C.popup.b, 1)
    UI:StylePopup(f)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    table.insert(UISpecialFrames, "AmazingHubItemCard")
    local close = UI:CreateCloseButton(f)
    close:SetPoint("TOPRIGHT", -6, -6)
    close:SetScript("OnClick", function() f:Hide() end)

    local b = CreateFrame("Button", nil, f)
    b:SetSize(36, 36)
    b:SetPoint("TOPLEFT", PAD, -PAD)
    f.icon = b:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints()
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b:SetScript("OnEnter", function(self) tooltip(self, f.item) end)
    b:SetScript("OnLeave", noTooltip)
    b:SetScript("OnClick", function() linked(f.item) end)
    f.iconButton = b
    f.name = UI:CreateText(f, "", 14)
    f.name:SetPoint("TOPLEFT", b, "TOPRIGHT", 8, -2)
    f.name:SetPoint("RIGHT", -30, 0)
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    f.what = UI:CreateText(f, "", 11, C.textSoft.r, C.textSoft.g, C.textSoft.b)
    f.what:SetPoint("BOTTOMLEFT", b, "BOTTOMRIGHT", 8, 2)
    f.what:SetPoint("RIGHT", -PAD, 0)
    f.what:SetJustifyH("LEFT")
    f.what:SetWordWrap(false)
    f.body = UI:CreateText(f, "", 12)
    f.body:SetPoint("TOPLEFT", PAD, -(PAD + 46))
    f.body:SetWidth(W - 2 * PAD)
    f.body:SetJustifyH("LEFT")
    f.body:SetWordWrap(true)
    -- WON BY: the times the item was given out in this PC's loot history; a click shows who rolled what (admin,
    -- 2026-12-20). Drawn here, not in the text, so each line can be clicked.
    f.dropsHead = UI:CreateHeaderText(f, "WON BY", 9)
    f.drops = {}
    for i = 1, DROP_ROWS do
        local row = CreateFrame("Button", nil, f)
        row:SetSize(W - 2 * PAD, DROP_H)
        row.text = UI:CreateText(row, "", 11, C.text.r, C.text.g, C.text.b)
        row.text:SetPoint("LEFT", 0, 0)
        row.text:SetPoint("RIGHT", 0, 0)
        row.text:SetJustifyH("LEFT")
        row.text:SetWordWrap(false)
        row:SetScript("OnClick", function(self)
            local LS = AmazingHub.LootScreens
            if self.entry and LS and LS.ShowRolls then LS.ShowRolls(self.entry) end
        end)
        f.drops[i] = row
    end
    f.craft = UI:CreateButton(f, "Show in Crafts", 130, 22)
    f.craft:SetPoint("BOTTOMLEFT", PAD, PAD)
    f.craft:SetScript("OnClick", function()
        f:Hide()
        if AmazingHub.ShowCraftFor then AmazingHub:ShowCraftFor(f.item) end
    end)
    f:Hide()
    return f
end

-- `noWinners`: without "WON BY", which the card draws itself as lines to click (K.ShowDrops).
function K.Text(id, noWinners)
    local out = {}
    local grey = string.format("|cff%02x%02x%02x", C.textSoft.r * 255, C.textSoft.g * 255, C.textSoft.b * 255)
    for _, part in ipairs(I.Card(id)) do
        if not (noWinners and part[1] == "WON BY") then
            if #out > 0 then out[#out + 1] = " " end
            out[#out + 1] = grey .. part[1] .. "|r"
            for i = 2, #part do out[#out + 1] = part[i] end
        end
    end
    return table.concat(out, "\n")
end

function K.Show(id)
    id = tonumber(id)
    if not id then return end
    card = card or build()
    K.frame = card
    local f = I.Facts(id)
    card.item = id
    card.icon:SetTexture(icon(id))
    card.name:SetText(f.name or "")
    local q = ink(f.quality)
    card.name:SetTextColor(q.r, q.g, q.b)
    card.what:SetText(I.What(f))
    local LS = AmazingHub.LootScreens
    card.body:SetText(K.Text(id, LS ~= nil and LS.DropsOf ~= nil))
    local crafted = I.Crafted(id) ~= nil
    card.craft:SetShown(crafted)
    local bodyH = math.ceil(card.body:GetStringHeight() or 60)
    local dropsH = K.ShowDrops(card, id, PAD + 46 + bodyH + 10)
    card:SetHeight(PAD + 46 + bodyH + dropsH + PAD + (crafted and 32 or 0))
    card:Show()
    if card.Raise then card:Raise() end
end

-- The card's WON BY lines for `id`, from `y` down (LootScreens.DropsOf: this PC's loot history; the rolls are kept since
-- 2026-12-15, for the raids this player was in); the height they take, 0 with none. A line without rolls kept shows,
-- and its click does nothing.
function K.ShowDrops(f, id, y)
    local LS = AmazingHub.LootScreens
    local list, n = {}, 0
    if LS and LS.DropsOf then list, n = LS.DropsOf(id) end
    f.dropsHead:SetShown(#list > 0)
    for i, row in ipairs(f.drops) do
        local e = list[i]
        row.entry = e
        row:SetShown(e ~= nil)
        if e then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", PAD, -(y + 16 + (i - 1) * DROP_H))
            local more = (i == #list and n > #list) and string.format(" · %d more in Loot > History", n - #list) or ""
            row.text:SetText(LS.DropLine(e) .. more)
        end
    end
    if #list == 0 then return 0 end
    f.dropsHead:ClearAllPoints()
    f.dropsHead:SetPoint("TOPLEFT", PAD, -y)
    return 10 + 16 + #list * DROP_H
end

----------------------------------------------------------------------
-- Loot > Items (a patch puts the sub-tab into Features/Loot/LootWindow.lua)
----------------------------------------------------------------------
local ROW_H = 20

function AmazingHub:BuildLootItems(p)
    local state = { slot = "", query = "" }
    local box = UI:CreateInput(p, 220, 22, { placeholder = "Find an item", max = 40 })
    box:SetPoint("TOPLEFT", 4, -10)
    local slot = UI:CreateDropdown(p, 150, 22)
    slot:SetPoint("LEFT", box, "RIGHT", 8, 0)
    local hint = UI:CreateText(p, "Click an item for its card. Shift + click links it.", 11, C.textSoft.r, C.textSoft.g, C.textSoft.b)
    hint:SetPoint("LEFT", slot, "RIGHT", 12, 0)
    hint:SetPoint("RIGHT", -8, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(false)
    local scroll, content = UI:CreateScrollFrame(p, "AmazingHubLootItemsScroll")
    scroll:SetPoint("TOPLEFT", 0, -42)
    scroll:SetPoint("BOTTOMRIGHT", -24, 8)
    UI:BindScrollChildWidth(scroll, content)
    local rows = {}

    local function row(i)
        local b = rows[i]
        if b then return b end
        b = CreateFrame("Button", nil, content, "BackdropTemplate")
        b:SetHeight(ROW_H)
        b:SetBackdrop({ bgFile = WHITE })
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetSize(16, 16)
        b.tex:SetPoint("LEFT", 22, 0)
        b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.name = UI:CreateText(b, "", 12)
        b.name:SetJustifyH("LEFT")
        b.name:SetWordWrap(false)
        b.what = UI:CreateText(b, "", 11, C.textSoft.r, C.textSoft.g, C.textSoft.b)
        b.what:SetPoint("LEFT", b, "CENTER", 10, 0)
        b.what:SetPoint("RIGHT", -6, 0)
        b.what:SetJustifyH("LEFT")
        b.what:SetWordWrap(false)
        b:SetScript("OnClick", function(self)
            if self.item and not linked(self.item) then K.Show(self.item) end
        end)
        b:SetScript("OnEnter", function(self)
            if not self.item then return end
            self:SetBackdropColor(C.rowHover.r, C.rowHover.g, C.rowHover.b, C.rowHover.a or 1)
            tooltip(self, self.item)
        end)
        b:SetScript("OnLeave", function(self)
            self:SetBackdropColor(0, 0, 0, 0)
            noTooltip()
        end)
        rows[i] = b
        return b
    end

    function p.Draw()
        local list = I.Rows(state.query, state.slot)
        for i, r in ipairs(list) do
            local b = row(i)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
            b:SetPoint("RIGHT", content, "RIGHT", 0, 0)
            b:SetBackdropColor(0, 0, 0, 0)
            b.item = r.item
            b.tex:SetShown(r.item ~= nil)
            b.name:ClearAllPoints()
            if r.item then
                local q = ink(r.facts.quality)
                b.tex:SetTexture(icon(r.item))
                b.name:SetPoint("LEFT", 44, 0)
                b.name:SetPoint("RIGHT", b, "CENTER", 4, 0)
                b.name:SetText(r.facts.name)
                b.name:SetTextColor(q.r, q.g, q.b)
                b.what:SetText(I.What(r.facts))
            else
                local col = r.level == 1 and C.gold or C.text
                b.name:SetPoint("LEFT", r.level == 1 and 4 or 14, 0)
                b.name:SetPoint("RIGHT", -6, 0)
                b.name:SetText(r.head)
                b.name:SetTextColor(col.r, col.g, col.b)
                b.what:SetText("")
            end
            b:Show()
        end
        for i = #list + 1, #rows do rows[i]:Hide() end
        if not p.none then
            p.none = UI:CreateText(content, "No item matches.", 12, C.textSoft.r, C.textSoft.g, C.textSoft.b)
            p.none:SetPoint("TOPLEFT", 6, -4)
        end
        p.none:SetShown(#list == 0)
        content:SetHeight(math.max(1, #list * ROW_H))
        p.list = list
    end

    local options = { { value = "", text = "All slots" } }
    for _, s in ipairs(I.Slots()) do options[#options + 1] = { value = s, text = s:sub(1, 1):upper() .. s:sub(2) } end
    slot:SetOptions(options)
    slot:SetValue("")
    function slot:onSelect(value)
        state.slot = value or ""
        p.Draw()
    end
    -- the list is long: redrawn a moment after the last letter, not at each
    local turn = 0
    box:HookScript("OnTextChanged", function(self)
        turn = turn + 1
        local mine, q = turn, self:GetText() or ""
        Compat.After(0.25, function()
            if mine ~= turn or q == state.query then return end
            state.query = q
            p.Draw()
        end)
    end)
    p.box, p.slot = box, slot
    p:SetScript("OnShow", p.Draw)
    p.Draw()
end

----------------------------------------------------------------------
-- The loot table: officers see who knows a recipe; a right click on an item opens its card.
----------------------------------------------------------------------
-- LootMaster:RefreshRollFrame ends with this, after Loot's own step (cleanup C4b; this file wrapped it before).
function K.RollFrame(lm)
    local f = lm.lootTable
    if not (f and f:IsShown() and f.itemRows) then return end
    local officer = AmazingHub.IsOfficer and AmazingHub:IsOfficer()
    for _, row in ipairs(f.itemRows) do
        if not row.packCard and row.HookScript then
            row.packCard = true
            row:HookScript("OnMouseUp", function(self2, button)
                local link = button == "RightButton" and self2.item and self2.item.link
                if link then K.Show(tonumber(link:match("item:(%d+)"))) end
            end)
        end
        local link = officer and row.item and row.item.link
        local known = type(link) == "string" and row:IsShown() and I.KnownBy(tonumber(link:match("item:(%d+)")) or 0)
        if known then row.state:SetText((row.state:GetText() or "") .. " \194\183 " .. I.KnownText(known)) end
    end
end

----------------------------------------------------------------------
-- The tooltip line
----------------------------------------------------------------------
function K.TooltipOn() return AmazingHub:GetSetting("packItemSource") ~= false end

local function addLine(tt)
    if not K.TooltipOn() or not AmazingHub:ShowsItemTooltipInfo(tt) then return end
    local _, link = Compat.TooltipItem(tt)
    if Compat.IsSecret(link) or type(link) ~= "string" then return end
    local id = tonumber(link:match("item:(%d+)"))
    local s = id and I.Sources(id)[1]
    if not s then return end
    tt:AddDoubleLine("Drops", I.Place(s), C.gold.r, C.gold.g, C.gold.b, C.text.r, C.text.g, C.text.b)
    tt:Show()
end
local function hook(tt) AmazingHub:SafeCall(addLine, tt) end
if AmazingHub.Client and AmazingHub.Client.game == "FOREVER" and Compat.HookTooltip then
    Compat.HookTooltip(GameTooltip, "OnTooltipSetItem", hook)
    Compat.HookTooltip(ItemRefTooltip, "OnTooltipSetItem", hook)
end

return K
