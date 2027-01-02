----------------------------------------------------------------------
-- Amazing Hub - bids, and every roll and bid in the raid's chat at once (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-28: "everyone that rolls in the ui has its roll directly posted into raidchat"; 60 and 40 are the least
-- bids, the highest bid wins. WoW: Forever lets a line into the raid's chat only from a click, so the player's own click
-- on the button says it:
--   a roll: the button makes the game's own /roll (Compat.RandomRoll), whose line the whole raid sees, addon or not. The
--   master looter's addon reads that line, as it reads every typed /roll.
--   a bid: the bidder's click sends the bid to the master looter (ANS, as before) and says it in raid chat.
-- LootMaster.lua asks these by name, each behind `if AmazingHub.LootBids`. The numbers: LootPack.lua.
----------------------------------------------------------------------
local LB = {}
AmazingHub.LootBids = LB
local LP, LS = AmazingHub.LootPack, AmazingHub.LootScreens

LB.EXTEND = 10       -- seconds everybody has at least after a new bid, so the last second does not decide
LB.ROLL_WAIT = 2     -- seconds until a roll the master looter did not read is answered by the addon instead

-- "main spec" for MS; any other answer by its key.
function LB.Word(key) return LS and LS.ANSWER_NAMES and LS.ANSWER_NAMES[key] or tostring(key) end

-- The least bid of an answer as the master looter's buttons say it: the number that ends its label ("MS · 60"), else
-- the rule's own. The label is the only place of the wire format with room for a number per answer.
function LB.MinOf(ask, key)
    for _, r in ipairs(ask and ask.responses or {}) do
        if r.key == key then return tonumber(tostring(r.label):match("(%d+)$")) or ask.min or 0 end
    end
    return ask and ask.min or 0
end

-- The highest bid heard for an answer: { n = bid, name, me = own, more = how many others bid the same }, or nil.
local function best(heard, key) return heard and heard.highs and heard.highs[key] end

-- The least this player may bid with `key` now: as much as the best one is enough, then a roll decides (admin, 2027-01-02).
function LB.Least(heard, ask, key)
    local top = best(heard, key)
    return math.max(LB.MinOf(ask, key), top and top.n + (top.me and 1 or 0) or 0)
end

-- What a button alone bids: one more than the best bid, or the same when this player's points reach no further.
function LB.Default(heard, ask, key)
    local top, least = best(heard, key), LB.Least(heard, ask, key)
    if not top or top.me or top.n < least then return least end
    return (LB.CanPay(top.n + 1) or not LB.CanPay(top.n)) and top.n + 1 or top.n
end

-- Does this player hold a bid in the open roll, or the roll of a reserve? It stands: a pass does not take it back. Nor
-- is one sent by whoever can no longer get the item (LootReserves.lua).
function LB.Holds(lm, ask)
    local heard = lm.heard
    return heard and (heard.mine ~= nil or heard.spec.mine and heard.rolled or ask and ask.joined and not ask.mine) and true or false
end

-- "[Bid] 70, main spec: [link]", from the bidder's own click.
function LB.Line(bid, key, link) return string.format("[Bid] %d, %s: %s", bid, LB.Word(key), link or "?") end

-- Can this player pay `bid`, as far as this client knows? The master looter's addon decides; this only keeps a bid
-- it will refuse out of the raid's chat.
function LB.CanPay(bid)
    local names, me = AmazingHub.Names, AmazingHub.Compat.PlayerName()
    if not (names and names.MyPoints) then return true end
    local guest = AmazingHub.Guest and AmazingHub.Guest.Is()
    local most = guest and names.MyPoints() - LP.Get("floorOutside") or LP.MaxBid(me, names.MyPoints())
    return most == nil or bid <= most
end

local function bidClick(lm, ask, r, box, reply, link)
    local heard = lm.heard
    local typed = box and tonumber(box:GetText())
    local top = best(heard, r.key)
    if not typed and top and top.me and not (top.more and LB.CanPay(top.n + 1)) then
        reply:SetText(top.more and "You share the highest bid: a roll decides." or "You already have the highest bid.")
        return
    end
    local least = LB.Least(heard, ask, r.key)
    local bid = typed or LB.Default(heard, ask, r.key)
    if bid < least then
        reply:SetText(string.format("At least %d for %s now.", least, LB.Word(r.key)))
        return
    end
    if heard and heard.mine and heard.mine ~= r.key and not (heard.mine == "OS" and r.key == "MS") then
        reply:SetText(string.format("Your bid for %s stands: you can only raise it.", LB.Word(heard.mine)))
        return
    end
    lm:SendAnswer(r.key, bid, "")
    if LB.CanPay(bid) then lm:SafeSendChat(LB.Line(bid, r.key, link), "RAID") end
    box:SetText("")
    reply:SetText(string.format("Bid of %d for %s sent.", bid, LB.Word(r.key)))
end

-- The game's own roll for the answer in place `place` (1 to 100 the first, 1 to 99 the second). False when it has to
-- go by the addon alone: outside a raid, in a chat lockdown (nobody could read the line), a third answer, or a second
-- click (the first number stands).
function LB.RollClick(lm, key, place)
    local C, heard = AmazingHub.Compat, lm.heard
    if not heard or heard.rolled or lm.testMode or (place or 9) > 2 or not IsInRaid() then return false end
    if C.InChatLockdown and C.InChatLockdown() then return false end
    if not C.RandomRoll(1, place == 2 and 99 or 100) then return false end
    heard.rolled = true
    -- The line was not read (another language, a name the game wrote differently): the answer goes by the addon. A
    -- number that was read stays, so this never makes a second roll.
    C_Timer.After(LB.ROLL_WAIT, function()
        if lm.heard == heard and not heard.echoed then lm:SendAnswer(key, 0, "") end
    end)
    return true
end

-- A click on an answer in the roll window (LootMaster:BuildAnswerControls). True when it is dealt with here.
function LB.Click(lm, f, ask, r, place, box, reply, link)
    if ask.practice then
        if r.ask ~= "bid" then return false end
        local least = ask.least and ask.least(r.key) or LB.MinOf(ask, r.key)
        local bid = tonumber(box:GetText()) or least
        if bid < least then
            reply:SetText(string.format("At least %d for %s now.", least, LB.Word(r.key)))
            return true
        end
        ask.practice(r.key, bid)
        lm:Answered(f)
        return true
    end
    local LV = AmazingHub.LootReserves
    if LV and LV.Click(lm, f, ask, r, link) then return true end
    if r.ask == "bid" and not r.note and not ask.sealed then
        bidClick(lm, ask, r, box, reply, link)
        return true
    end
    if r.ask == "roll" and not r.note and LB.RollClick(lm, r.key, place) then
        lm:Answered(f)
        return true
    end
    return false
end

-- A bid the master looter took, as every raider's client hears it: the best one per answer, and time to answer it.
function LB.Heard(heard, popup, name, key, bid, mine)
    heard.highs = heard.highs or {}
    local top = heard.highs[key]
    if not top or bid > top.n then
        heard.highs[key] = { n = bid, name = name, me = mine or nil }
    elseif bid == top.n and name ~= top.name then
        top.more, top.me = (top.more or 0) + 1, top.me or mine or nil
    end
    if mine then heard.mine = key end
    if not popup or popup.practice then return end
    if popup.extend then popup.extend(LB.EXTEND) end
    if popup.highText then popup.highText:SetText(LB.HighText(heard)) end
end

-- "Highest: 70 (Ann, main spec)": the bid that wins as it stands.
function LB.HighText(heard)
    for _, r in ipairs(heard.spec and heard.spec.responses or {}) do
        local top = best(heard, r.key)
        if top and top.more then return string.format("Highest: %d (%s and %d more, %s)", top.n, top.name, top.more, LB.Word(r.key)) end
        if top then return string.format("Highest: %d (%s, %s)", top.n, top.name, LB.Word(r.key)) end
    end
    return "No bid yet"
end

-- The small print under the buttons.
function LB.Note(ask)
    if ask.bids then return "A button without a number bids the least that wins. The winner pays the bid. Same bid: a roll decides." end
    return "The button makes a /roll: the whole raid sees it. Main spec 1 to 100, off spec 1 to 99."
end

----------------------------------------------------------------------
-- The master looter's side
----------------------------------------------------------------------
-- After a bid that counts: at least EXTEND seconds are left.
function LB.Extend(lm)
    local loot = lm.activeLoot
    if not (loot and loot.endTime and lm.rollTimer) then return end
    local now = GetServerTime()
    if loot.endTime - now >= LB.EXTEND then return end
    loot.endTime = now + LB.EXTEND
    lm:StartRollTimer(LB.EXTEND)
end

-- The least bid that counts now for `name`'s answer `key`, for an empty box in "Answer for someone". nil when the
-- answer asks for no bid.
function LB.LeastHere(lm, name, key)
    local LR, rule = AmazingHub.LootRule, lm:Rule()
    local r = LR:Response(key, rule)
    if not (r and r.ask == "bid") then return nil end
    local sealed, min, step = LR:BidRules(rule)
    local least, me = r.min or min, AmazingHub:GetPlayerKey(name)
    if sealed then return least end
    local other
    for k, row in pairs(lm.rolls or {}) do
        if row.bid and row.rollType == key then
            if k ~= me then other = math.max(other or 0, row.bid) end
            least = math.max(least, row.bid + (k == me and 1 or step))
        end
    end
    -- Their points do not reach over the best bid, but to it: the same bid, and a roll decides.
    local most = other and least == other + step and LP.MaxBid(name, AmazingHub.Points:Get(AmazingHub:GetPlayerKey(name, GetRealmName())))
    return most and most == other and other or least
end

-- The time is over: everybody who shares a bid for the same answer gets a roll from 1 to 100, and the higher one goes first
-- (admin, 2027-01-02: "if bidding ends in a tie with points there will be a roll"). The master looter's addon draws them;
-- the raiders' windows show them (ROLL), the raid's chat hears them with the award's click (LootMaster.RollLines).
function LB.DrawTies(lm, rule)
    local loot, LR = lm.activeLoot, AmazingHub.LootRule
    if not (loot and rule.pack and LR:HasBids(rule)) or loot.joined then return end
    local groups = {}
    for _, row in pairs(lm.rolls or {}) do
        if row.bid and row.rollType ~= "PASS" and not row.softRes then
            local id = row.rollType .. row.bid
            groups[id] = groups[id] or {}
            table.insert(groups[id], row)
        end
    end
    for _, rows in pairs(groups) do
        if #rows > 1 then
            table.sort(rows, function(a, b) return tostring(a.name) < tostring(b.name) end)
            local taken = {}
            for _, row in ipairs(rows) do
                local roll = math.random(1, 100)
                while taken[roll] do roll = math.random(1, 100) end   -- no second tie
                taken[roll] = true
                row.roll, row.drawn = roll, true
                if loot.sid then lm:SendEcho(string.format("ROLL|%s|%s|%s|%d", loot.sid, row.name, row.rollType, roll)) end
            end
        end
    end
end

-- Why the pack's floor kept an answer out: "points" and what is needed.
function LB.WhyOut(name, key, rule)
    local LV = AmazingHub.LootReserves
    return "points", math.max(0, LP.Least(name, key, rule, nil, LV and LV.Row(AmazingHub.LootMaster, name)) or 0)
end

-- A /roll that does not count, told to the roller's window once an answer.
function LB.RefusedRoll(lm, name, key)
    local loot, rule = lm.activeLoot, lm:Rule()
    if not (loot and loot.sid and rule.pack) then return end
    loot.told = loot.told or {}
    local id = AmazingHub:GetPlayerKey(name) .. "|no|" .. key
    if loot.told[id] then return end
    loot.told[id] = true
    lm:SendEcho(string.format("NO|%s|%s|%s|%d", loot.sid, name, LB.WhyOut(name, key, rule)))
end

-- An answer the master looter's own click entered: the raid's chat hears it at once. One that came from a raider's
-- window was said there, by the raider's click.
function LB.SayEntered(lm, name, row, byClick)
    if not byClick then return end
    local loot, LV = lm.activeLoot, AmazingHub.LootReserves
    if row.softRes and LV and loot and not loot.saidReserved then
        loot.saidReserved = true
        LV.Say(lm, loot.reserved, loot.link)
    end
    if row.bid then
        lm:SafeSendChat(string.format("[Loot] %s: %s, bid %d", name, LB.Word(row.rollType), row.bid), "RAID")
    elseif row.roll then
        row.said = true
        lm:SafeSendChat(string.format("[Loot] %s: %s, roll %d", name, LB.Word(row.rollType), row.roll), "RAID")
    end
end

-- The raid's line when an item opens for bids.
function LB.Announce(link, seconds)
    return string.format("[BID] %s  -  main spec from %d, off spec from %d, highest bid wins  -  bid in the Amazing Hub window or tell the master looter  -  %ds",
        link, LP.MinBid("MS"), LP.MinBid("OS"), seconds)
end

return LB
