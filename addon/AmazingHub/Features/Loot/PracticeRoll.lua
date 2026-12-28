----------------------------------------------------------------------
-- Amazing Hub - the practice loot roll (Amazing Forever Guild Pack; our own file, not upstream)
-- The real roll window with a pretend item, so nobody meets it for the first time in a raid with the clock running
-- (admin, 2026-12-26; the "Start here" list, Features/Tour/). The member answers, made-up players roll, and the lesson
-- says who wins and what it would have cost.
-- Nothing leaves this PC and nothing is kept: the window's buttons call `ask.practice` instead of
-- LootMaster:SendAnswer (LootMaster.lua, BuildAnswerControls), no points move, no loot history is written. A real roll
-- that opens meanwhile takes the window over, as any next item does, and the practice ends.
----------------------------------------------------------------------
local Practice = {}
AmazingHub.PracticeRoll = Practice

Practice.TIME = 120   -- seconds: longer than a real roll, there is reading to do
Practice.LINK = "|cffa335ee[Practice Sword]|r"   -- plain coloured text, no item link: there is no such item

-- The others and their rolls. The member's own roll beats the main spec ones and not the off spec one, so the
-- lesson shows both rules: main spec goes first, then the higher roll.
Practice.OTHERS = { { n = "Bramble", k = "MS", r = 61 }, { n = "Oakley", k = "OS", r = 97 } }
Practice.ROLL = 84

-- Where bids decide (LootPack.Bids): the others' bids, off spec above main spec again for the same lesson. The member's
-- own is the lowest that still wins unless they type a number.
Practice.BIDS = { { n = "Bramble", k = "MS" }, { n = "Oakley", k = "OS", over = 45 } }

local function bidding() return AmazingHub.LootPack ~= nil and AmazingHub.LootPack.Bids() and AmazingHub.LootBids ~= nil end
Practice.Bidding = bidding

local function LM() return AmazingHub.LootMaster end

-- Everybody's rows once the member answered `key`, in the winner's order: the answer, then the roll.
function Practice.Rows(key, me, bid)
    local rows = {}
    if bidding() then
        for i, r in ipairs(Practice.BIDS) do rows[i] = { n = r.n, k = r.k, b = Practice.Price(r.k) + (r.over or 0) } end
        if key ~= "PASS" then rows[#rows + 1] = { n = me, k = key, b = bid or Practice.Least(key), me = true } end
        table.sort(rows, function(a, b)
            if a.k ~= b.k then return a.k == "MS" end
            if a.b ~= b.b then return a.b > b.b end
            return a.n < b.n
        end)
        return rows
    end
    for i, r in ipairs(Practice.OTHERS) do rows[i] = r end
    if key ~= "PASS" then rows[#rows + 1] = { n = me, k = key, r = Practice.ROLL, me = true } end
    table.sort(rows, function(a, b)
        if a.k ~= b.k then return a.k == "MS" end
        return a.r > b.r
    end)
    return rows
end

-- What an answer costs the winner in this guild.
function Practice.Price(key)
    local LP = AmazingHub.LootPack
    if not (LP and LP.Price and LP.OsPrice) then return nil end
    return key == "OS" and LP.OsPrice() or LP.Price()
end

-- The least bid that beats the others' with the same answer.
function Practice.Least(key)
    for _, r in ipairs(Practice.BIDS) do if r.k == key then return Practice.Price(key) + (r.over or 0) + 1 end end
    return Practice.Price(key)
end

local function answered(key, bid)
    local lm, LS = LM(), AmazingHub.LootScreens
    Practice.answer, Practice.bid = key, bid
    local popup = lm.rollPopup
    if not (popup and popup.practice and LS and LS.FillLiveRolls) then return end
    local me = AmazingHub.Compat.PlayerName() or "You"
    LS.FillLiveRolls(popup, Practice.Rows(key, me, bid), nil, function(name) return name == me end)
end

-- Opens the window. False when it cannot open now: no loot window on this client, or a real roll is on screen.
function Practice.Open()
    local lm, LR = LM(), AmazingHub.LootRule
    if not (lm and lm.ShowRollPopup and LR) then return false end
    if Practice.Popup() then return true end
    if lm.rollPopup and lm.rollPopup:IsShown() then return false end
    Practice.answer, Practice.bid = nil, nil
    local ask = bidding() and "bid" or "roll"
    lm:ShowRollPopup(Practice.LINK, Practice.TIME, nil, {
        time = Practice.TIME, least = Practice.Least, bids = ask == "bid", min = Practice.Price("OS") or 0, step = 1, practice = answered,
        responses = {
            { key = "MS", label = "MS \194\183 " .. tostring(Practice.Price("MS") or 0), ask = ask },
            { key = "OS", label = "OS \194\183 " .. tostring(Practice.Price("OS") or 0), ask = ask },
        },
    })
    local popup, LS = Practice.Popup(), AmazingHub.LootScreens
    if popup and bidding() and LS and LS.FillLiveRolls then LS.FillLiveRolls(popup, Practice.Rows("PASS")) end   -- bids are open
    return popup ~= nil
end

-- The practice window while it is on screen, else nil.
function Practice.Popup()
    local popup = LM() and LM().rollPopup
    if popup and popup.practice and popup:IsShown() then return popup end
end

function Practice.Close()
    local popup = Practice.Popup()
    if popup then popup:Hide() end
    Practice.answer, Practice.bid = nil, nil
end

return Practice
