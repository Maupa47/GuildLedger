----------------------------------------------------------------------
-- Amazing Hub - soft reserves: two wishes a raid that go first (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-29: "from the wishlist, for every raid, people are able to add 2 items to soft reserve ... if anyone with
-- ms or os rolls and has the item on wish list they are prioritized", "should only start working on the 6.1.".
-- Here: which items are reserved, by whom and since when. They are kept and sent with the wishlist (Wishes.lua, `r`).
-- What they do when an item drops: Features/Loot/LootReserves.lua. The button: WishPanel.lua.
----------------------------------------------------------------------
local R = {}
AmazingHub.Reserves = R
local W = AmazingHub.Wishes
if not (W and W.ReservesOf) then return R end

R.PER_RAID = 2             -- items a raid instance and character
R.LOCK = 3600              -- a master looter who tracks no raid: reserves older than so many seconds count

local function now() return GetServerTime() end
local LP = AmazingHub.LootPack
-- Can items be reserved (an officer's switch in Loot > Rules)? And does a reserve count now: not before the day the new
-- loot rules start (LP.START, 6 January 2027).
function R.Enabled() return LP ~= nil and LP.Get("reserves") == 1 end
function R.Active() return R.Enabled() and LP.Started() end

-- What a member reserved, { [item] = since when }: the first PER_RAID of each raid; more (a damaged or a forged list)
-- do not count.
function R.Of(key)
    local flat, list, used, out = W.ReservesOf(key), {}, {}, {}
    for i = 1, #flat - 1, 2 do list[#list + 1] = { item = flat[i], at = flat[i + 1], i = i } end
    table.sort(list, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.i < b.i
    end)
    for _, e in ipairs(list) do
        local room = true
        for raid in pairs(W.RaidsOf(e.item)) do room = room and (used[raid] or 0) < R.PER_RAID end
        if room then
            for raid in pairs(W.RaidsOf(e.item)) do used[raid] = (used[raid] or 0) + 1 end
            out[e.item] = e.at
        end
    end
    return out
end

-- Of a guest's items (softres.it, Features/Loot/GuestReserves.lua) the first PER_RAID of each raid, and how many were too
-- many. Items no list knows count together as one more raid.
function R.Cap(items)
    local out, used, over = {}, {}, 0
    for _, item in ipairs(items) do
        local raids, room = {}, true
        for raid in pairs(W.RaidsOf(item)) do raids[#raids + 1] = raid end
        if #raids == 0 then raids[1] = "?" end
        for _, raid in ipairs(raids) do room = room and (used[raid] or 0) < R.PER_RAID end
        if room then
            out[#out + 1] = item
            for _, raid in ipairs(raids) do used[raid] = (used[raid] or 0) + 1 end
        else
            over = over + 1
        end
    end
    return out, over
end

function R.On(item) return R.Of(W.MyKey())[item] ~= nil end

-- How many I reserved in the raid `id`.
function R.Count(id)
    local n = 0
    for item in pairs(R.Of(W.MyKey())) do if W.RaidsOf(item)[id] then n = n + 1 end end
    return n
end

-- My reserves without `item`, as W.SaveReserves takes them.
local function without(item)
    local out = {}
    for other, at in pairs(R.Of(W.MyKey())) do
        if other ~= item then out[#out + 1], out[#out + 2] = other, at end
    end
    return out
end

-- Reserves an item of my wishlist, or takes that back. False and the reason when it cannot.
function R.Set(item, on)
    if (on and true or false) == R.On(item) then return true end
    if on and not R.Enabled() then return false, "Soft reserves are switched off." end
    if not on then return W.SaveReserves(without(item)) end
    if not W.On(item) then return false, "Put it on your wishlist first." end
    for raid, name in pairs(W.RaidsOf(item)) do
        if R.Count(raid) >= R.PER_RAID then return false, string.format("%d of %d reserved in %s.", R.PER_RAID, R.PER_RAID, name) end
    end
    local list = without(item)
    list[#list + 1], list[#list + 2] = item, now()
    return W.SaveReserves(list)
end

-- Who reserved `item` (before the time `by`, when given), members and guests: { { key, name, at, guest }, ... } by name.
function R.Who(item, by)
    local out = {}
    for key, p in pairs(W.People()) do
        local at = #W.ReservesOf(key) > 0 and R.Of(key)[item]
        if at and (not by or at <= by) then out[#out + 1] = { key = key, name = key:match("^([^-]+)") or key, at = at, guest = p.guest } end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Did the guest `name` reserve in the addon? Then that counts, not the softres.it sheet (Features/Loot/GuestReserves.lua).
function R.GuestHas(name) return W.GuestReserved ~= nil and W.GuestReserved(AmazingHub:GetPlayerKey(name)) end

-- What the roll and bid window says about an item (admin, 2026-12-31): whether I reserved it or wish for it, or nil.
function R.Mark(item)
    if not item or not W.On(item) then return nil end
    return R.Enabled() and R.On(item) and "You reserved this item" or "On your wishlist"
end

----------------------------------------------------------------------
-- Won: the reserve is used up and the player may pick another item. Taken back by the master looter: it stands again, as
-- old as it was. The wish itself stays on the list.
----------------------------------------------------------------------
local used
function R.Won(item)
    local at = R.Of(W.MyKey())[item]
    if not at then return false end
    used = { item = item, at = at }
    return R.Set(item, false)
end
function R.Undone(item)
    if not (used and used.item == item) or R.On(item) or not W.On(item) then return false end
    for raid in pairs(W.RaidsOf(item)) do if R.Count(raid) >= R.PER_RAID then return false end end
    local list = without(item)
    list[#list + 1], list[#list + 2] = item, used.at
    used = nil
    return W.SaveReserves(list)
end

return R
