----------------------------------------------------------------------
-- Amazing Hub - who reserved an item and who wishes for it, on its tooltip (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-31. Shown under the same setting as the hub's other lines on items (AmazingHub:ShowsItemTooltipInfo), and
-- only lists the player may see (W.Raiders; guests who have the addon are in it). Guests' reserves from softres.it are known to whoever imported them.
----------------------------------------------------------------------
local WT = {}
AmazingHub.WishTips = WT
local Compat = AmazingHub.Compat
local W, R = AmazingHub.Wishes, AmazingHub.Reserves
if not (W and W.Raiders and R and R.Of) then return end

WT.NAMES = 5               -- names in a line
WT.FRESH = 10              -- seconds the lists are kept: a tooltip in the bags is drawn again five times a second

local held
-- { [item] = { { name, class }, ... } } of the reserves and of the other wishes
local function lists()
    if held and GetTime() - held.at < WT.FRESH then return held end
    held = { at = GetTime(), reserved = {}, wished = {} }
    local on = R.Enabled()
    for _, r in ipairs(W.Raiders()) do
        local mine = on and R.Of(r.key) or {}
        for _, item in ipairs(W.Of(r.key)) do
            local to = mine[item] and held.reserved or held.wished
            to[item] = to[item] or {}
            table.insert(to[item], { name = r.name .. (r.guest and " (guest)" or ""), class = r.class })
        end
    end
    return held
end
function WT.Forget() held = nil end

-- "Ann, Bo and 3 more", in the class colours
local function line(people)
    local shown = {}
    for i = 1, math.min(#people, WT.NAMES) do
        local p = people[i]
        local c = p.class and (AmazingHub.ClassColors or {})[p.class]
        shown[i] = c and string.format("|cff%02x%02x%02x%s|r", c.r * 255, c.g * 255, c.b * 255, p.name) or p.name
    end
    return table.concat(shown, ", ") .. (#people > #shown and string.format(" and %d more", #people - #shown) or "")
end

-- The two lines of an item, or nil: reserved by, wished by.
function WT.Lines(item)
    local l, GR = lists(), AmazingHub.GuestReserves
    local reserved = {}
    for _, p in ipairs(l.reserved[item] or {}) do reserved[#reserved + 1] = p end
    for _, name in ipairs(R.Enabled() and GR and GR.Reserved and GR.Reserved(item) or {}) do
        reserved[#reserved + 1] = { name = name .. " (guest)" }
    end
    local wished = l.wished[item]
    return #reserved > 0 and line(reserved) or nil, wished and line(wished) or nil
end

local function add(tt)
    if not AmazingHub:ShowsItemTooltipInfo(tt) then return end
    local _, link = Compat.TooltipItem(tt)
    if Compat.IsSecret(link) or type(link) ~= "string" then return end
    local item = tonumber(link:match("item:(%d+)"))
    if not item then return end
    local reserved, wished = WT.Lines(item)
    if not (reserved or wished) then return end
    local g, t = AmazingHub.Colors.gold, AmazingHub.Colors.text
    if reserved then tt:AddLine("Reserved by: |r" .. reserved, g.r, g.g, g.b, true) end
    if wished then tt:AddLine("Wished for by: |r" .. wished, t.r, t.g, t.b, true) end
    tt:Show()
end
local function hook(tt) AmazingHub:SafeCall(add, tt) end
if Compat.HookTooltip then
    Compat.HookTooltip(GameTooltip, "OnTooltipSetItem", hook)
    Compat.HookTooltip(ItemRefTooltip, "OnTooltipSetItem", hook)
end
