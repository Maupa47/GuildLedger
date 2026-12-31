----------------------------------------------------------------------
-- Amazing Hub - soft reserves when an item drops (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-29: "everybody just sees it normally and starts bidding for it, as soon as someone with it on the wishlist
-- starts bidding it overrides everyones else bid and tells them [...] then the timer starts and everybody that has it on the
-- wishlist can join [...] they just roll and the highest roll gets charged the os rate". On the wishlist = reserved there
-- (two a raid, Features/Wishes/Reserves.lua).
--   Announced: the master looter's addon settles whose reserve counts (set before the raid started, in the raid, not won
--   since) and tells the raid's addons (RES). No window shows it yet.
--   The first of them presses main or off spec: that is a /roll 1-100, and the raid's chat hears who reserved the item.
--   The master looter's addon starts the time again (JOIN); every window says who reserved it, those have one button to
--   roll, the others none. Highest roll wins, main and off spec alike, for the off-spec price.
--   Nobody of them presses: the item goes the usual way.
-- LootMaster.lua, LootBids.lua, LootRule.lua and LootPack.lua ask these by name, each behind `if AmazingHub.LootReserves`.
-- The formats: shared/schema.md 5b.
----------------------------------------------------------------------
local LV = {}
AmazingHub.LootReserves = LV
local R, LM, LP = AmazingHub.Reserves, AmazingHub.LootMaster, AmazingHub.LootPack
local LB = AmazingHub.LootBids

LV.WIRE = 240        -- bytes of one RES message

-- Do reserves give anything now? Not before the day they start, not when an officer switched them off.
function LV.Active() return R and R.Active and LP and LM and R.Active() or false end

-- Reserves set after this do not count tonight.
function LV.Lock()
    if LP.TEST and AmazingHubDevFeatures then return GetServerTime() end   -- a test with two clients does not wait
    local RT = AmazingHub.RaidTracker
    local raid = RT and RT.trackingActive and RT.currentRaid
    return raid and tonumber(raid.startTime) or GetServerTime() - R.LOCK
end

local function lowered(name) return (name or ""):lower() end
-- Two names of one player: the same, or the same first name when only one of them has the surname.
local function same(a, b)
    a, b = lowered(a), lowered(b)
    if a == b then return a ~= "" end
    if a:find(" ", 1, true) and b:find(" ", 1, true) then return false end
    return a:match("^%S+") == b:match("^%S+")
end
LV.Same = same

local function isMe(name) return same(name, AmazingHub.Compat.PlayerName()) end

----------------------------------------------------------------------
-- The master looter's side
----------------------------------------------------------------------
-- Items given since the login, so that a second one of the same goes to somebody else: { [item] = { { name, at } } }
local given = {}
function LV.Given(name, item)
    if not item then return end
    LV.NotGiven(name, item)   -- the master looter's client hears its own award too
    given[item] = given[item] or {}
    table.insert(given[item], { name = name, at = GetServerTime() })
end
function LV.NotGiven(name, item)
    for i = #(given[item] or {}), 1, -1 do
        if same(given[item][i].name, name) then table.remove(given[item], i) return end
    end
end

-- Whose reserve on `item` counts now: names as they are in the raid, by name.
function LV.Names(lm, item)
    local out = {}
    if not item or not LV.Active() then return out end
    for _, w in ipairs(R.Who(item, LV.Lock())) do
        local name, had = lm:RaidRollerName(w.name), false
        for _, g in ipairs(given[item] or {}) do had = had or (same(g.name, w.name) and g.at >= w.at) end
        if name and not had then out[#out + 1] = name end
    end
    local GR = AmazingHub.GuestReserves   -- players outside the guild, from softres.it (admin, 2026-12-31)
    for _, name in ipairs(GR and GR.Names(lm, item) or {}) do out[#out + 1] = name end
    return out
end

-- The item is announced: who goes first is settled for this roll.
function LV.Open(lm)
    local loot = lm.activeLoot
    if loot then loot.reserved = LV.Names(lm, loot.itemId) end
end

-- What a row of the roll carries for somebody who reserved it (`softRes`, as LootRule reads it), or nil.
local function among(names, name)
    for _, n in ipairs(names or {}) do if lowered(n) == lowered(name) then return true end end
    for _, n in ipairs(names or {}) do if same(n, name) then return true end end
    return false
end
function LV.Row(lm, name)
    return lm.activeLoot and among(lm.activeLoot.reserved, name) and { hard = false } or nil
end

-- "Ann, Bo and 3 more", short enough for a line.
function LV.List(names, most)
    local shown = {}
    for i = 1, math.min(#names, most or 5) do shown[i] = names[i] end
    return table.concat(shown, ", ") .. (#names > #shown and string.format(" and %d more", #names - #shown) or "")
end

-- To the raid's addons, after ASK and before ANNOUNCE.
function LV.Tell(lm)
    local loot = lm.activeLoot
    local names = loot and loot.reserved or {}
    if #names == 0 or not loot.sid then return end
    local head, line = "RES|" .. loot.sid .. "|", nil
    for _, n in ipairs(names) do
        if line and #head + #line + 1 + #n > LV.WIRE then
            lm:SafeSendAddon(LM.PREFIX, head .. line, "RAID")
            line = nil
        end
        line = line and (line .. "," .. n) or n
    end
    lm:SafeSendAddon(LM.PREFIX, head .. line, "RAID")
    if AmazingHub.GuestReserves then AmazingHub.GuestReserves.Say(lm, loot) end
end

-- The first roll of somebody who reserved the item: from here on only they can get it, and the time starts again.
function LV.Begin(lm)
    local loot = lm.activeLoot
    if not loot or loot.joined or loot.ended then return end
    loot.joined = true
    local seconds = lm:RollTime()
    loot.endTime = GetServerTime() + seconds
    lm:StartRollTimer(seconds)
    if loot.sid then lm:SafeSendAddon(LM.PREFIX, string.format("JOIN|%s|%d", loot.sid, seconds), "RAID") end
end

-- Is `name` too late, because somebody who reserved the item wants it?
function LV.Shut(lm, name)
    return lm.activeLoot and lm.activeLoot.joined and not LV.Row(lm, name) or false
end

-- The raid's chat, by the click of the first who rolls: "[Reserved] Ann, Bo: they roll for [item], the highest roll wins."
function LV.Say(lm, names, link)
    if #(names or {}) == 0 then return end
    lm:SafeSendChat(string.format("[Reserved] %s reserved %s. %s", LV.List(names, 6), link or "it",
        #names == 1 and "Other bids and rolls no longer count." or "Only they roll for it now, the highest roll wins."), "RAID")
end

-- What a reserved row pays, whatever the answer; nil for any other.
function LV.Price(row, rule)
    if rule and rule.pack and row and row.softRes then return LP.OsPrice() end
end

-- The loot table's line once one of them rolled, or nil.
function LV.TableLine(lm, item)
    local loot = lm.activeLoot
    if not (loot and loot.joined and item and loot.link == item.link) then return nil end
    return string.format("Reserved by %s: their highest roll wins, for %d points.", LV.List(loot.reserved), LP.OsPrice())
end

----------------------------------------------------------------------
-- The raider's side
----------------------------------------------------------------------
-- RES|sid|names, from the master looter whose ASK is waiting for its ANNOUNCE.
function LV.OnMessage(lm, rest, sender)
    local ask = lm.pendingAsk
    local sid, names = rest:match("^(%x+)|(.+)$")
    if not (ask and sid == ask.sid and sender == ask.sender) or #names > 255 then return end
    ask.spec.reserved = ask.spec.reserved or {}
    for n in names:gmatch("[^,|]+") do
        if #ask.spec.reserved < 40 and #n <= 64 then table.insert(ask.spec.reserved, n) end
    end
end

-- The announced item: may this player join its roll?
function LV.Ask(spec)
    for _, n in ipairs(spec.reserved or {}) do spec.mine = spec.mine or isMe(n) end
end

-- A click on an answer of somebody who reserved the item: the game's own /roll, whichever answer it was. True when it is
-- dealt with here.
function LV.Click(lm, f, ask, r, link)
    local heard = lm.heard
    if ask.practice or not (heard and heard.spec.mine) then return false end
    if heard.rolled then return true end
    if not heard.joined and LB.CanPay(LB.MinOf(heard.spec, "OS")) then LV.Say(lm, heard.spec.reserved, link) end
    if not LB.RollClick(lm, r.key, 1) then
        heard.rolled = true
        lm:SendAnswer(r.key, 0, "")   -- nobody could read the /roll line: the master looter's addon draws
    end
    lm:Answered(f)
    return true
end

-- JOIN|sid|seconds: the window again, with who reserved the item, the new time and the buttons that still count. Who
-- closed it or passed is not asked again.
function LV.OnJoin(lm, rest, sender)
    local heard = lm.heard
    local sid, seconds = rest:match("^(%x+)|(%d+)$")
    seconds = tonumber(seconds)
    if not (heard and sid == heard.sid and sender == heard.sender) or heard.joined or seconds < 1 or seconds > 300 then return end
    heard.joined = true
    local f = lm.rollPopup
    if not (f and f:IsShown()) or f.practice then return end
    local point, rel, relPoint, x, y = f:GetPoint(1)
    local mine = heard.spec.mine
    lm:ShowRollPopup(heard.link, seconds, heard.item, {
        joined = true, mine = mine, rolled = heard.rolled, reserved = heard.spec.reserved or {}, bids = false,
        price = LB.MinOf(heard.spec, "OS"), time = seconds, min = 0, step = 1,
        responses = mine and not heard.rolled and { { key = "MS", label = "Roll", ask = "roll" } } or {},
    })
    if point and lm.rollPopup then
        lm.rollPopup:ClearAllPoints()
        lm.rollPopup:SetPoint(point, rel, relPoint, x, y)
    end
end

function LV.Among(spec, name) return spec and among(spec.reserved, name) or false end

-- What the roll window says once one of them rolled, or nil; and its small print.
function LV.PopupLine(ask)
    if not (ask and ask.joined) then return nil end
    local who = LV.List(ask.reserved, 4)
    if ask.rolled then return "Reserved by " .. who .. ". You rolled: the highest roll wins." end
    if ask.mine then return string.format("Reserved by %s. You reserved it too: roll, the highest roll wins for %d points.", who, ask.price or 0) end
    return "Reserved by " .. who .. ". It goes to one of them: your bid or roll no longer counts."
end
LV.NOTE = "Reserved on the wishlist: two items a raid. The highest roll wins and pays the off spec price."

----------------------------------------------------------------------
-- An award, and one taken back, as every client hears it
----------------------------------------------------------------------
function LV.Awarded(name, item)
    if not item then return end
    LV.Given(name, item)
    if AmazingHub.GuestReserves then AmazingHub.GuestReserves.Won(name, item, true) end
    if isMe(name) and R and R.Won then R.Won(item) end
end
function LV.TakenBack(name, item)
    if not item then return end
    LV.NotGiven(name, item)
    if AmazingHub.GuestReserves then AmazingHub.GuestReserves.Won(name, item, nil) end
    if isMe(name) and R and R.Undone then R.Undone(item) end
end

return LV
