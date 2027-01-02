----------------------------------------------------------------------
-- Amazing Hub - what the "Start here" list teaches (Amazing Forever Guild Pack; our own file, not upstream)
-- One entry per thing a member wants, each with a lesson of at most three steps (played by Tour.lua). StartHere.lua
-- draws the list. An entry:
--   id, title, text    what the row says;  button: its button (default "Show me")
--   tab                the tab the yellow ! sits on while the entry is open (none: what it teaches is on no tab)
--   for_()             whether this character gets the entry now
--   done()             whether the member has really done it, read from the hub's own data
--   keep               true: once done, it stays done for the account (else done() is asked each time: a raid
--                      sign-up belongs to one character)
--   busy()             a sentence when the lesson cannot start now
--   lesson             { id, steps, onEnd }
-- Texts: a few words, no abbreviations (addon/tests/test_hub_tour.py counts them).
----------------------------------------------------------------------
local UI = AmazingHub.UI
local Tour = AmazingHub.PackTour
local Lessons = {}
AmazingHub.Lessons = Lessons

local function T(k) local L = AmazingHub.L; return L and L[k] or k end
local function try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
end

-- Whether this player has the tab (on, allowed, not a guest's missing one).
function Lessons.HasTab(key)
    local def = UI.features and UI.features[key]
    if not def then return false end
    return try(UI.IsFeatureAllowed, UI, def) and true or false
end

----------------------------------------------------------------------
-- Raids: the sign-up, and the answer to a published raid
----------------------------------------------------------------------
local function orgView(key)
    local org = AmazingHub.OrgPanelFrame
    return org and org.views and org.views[key]
end
local function selectView(key)
    local org = AmazingHub.OrgPanelFrame
    if org and org.SelectView then org.SelectView(key) end
end
local function activeView()
    local org = AmazingHub.OrgPanelFrame
    return org and org.ActiveView and org.ActiveView()
end
local function oldEnough()
    local Org = AmazingHub.Org
    local cfg, level = Org and try(Org.Cfg), Org and try(Org.MyLevel)
    return type(cfg) == "table" and type(level) == "number" and level >= (tonumber(cfg.minLevel) or 58)
end
local function signUp() return AmazingHub.Org and try(AmazingHub.Org.Mine) or nil end

-- The raids I sit in, in the published weeks: how many, and how many I answered.
function Lessons.MyRaids()
    local Plan = AmazingHub.OrgPlan
    local seats, answers = 0, 0
    for _, week in ipairs(Plan and try(Plan.WeeksNow) or {}) do
        local mine = try(Plan.Mine, week)
        for _, s in ipairs(mine and mine.seats or {}) do
            seats = seats + 1
            if s.answer and s.answer.a then answers = answers + 1 end
        end
    end
    return seats, answers
end

local signedBefore, answeredBefore, linkedBefore

local RAID = { id = "raid", steps = {
    Tour.TabStep("raids", "Raids are planned here."),
    { id = "signup-tab", title = "My sign-up", text = "This is how you get into raids.", hint = "Click My sign-up.",
        needs = "raids", tab = "raids", sub = "organisation",
        target = function() local v = orgView("mine"); return v and v.button end,
        done = function() return activeView() == "mine" end,
        act = function() selectView("mine") end,
        at = { "below", "right", "above" } },
    { id = "signup", title = "Sign up", text = "Six short questions, one at a time. Take your time.",
        hint = "Answer, then Next. The last page signs you up.", later = true,
        needs = "raids", tab = "raids", sub = "mine",
        enter = function()
            local mine = signUp()
            signedBefore = mine and mine.at or 0
        end,
        target = function() local v = orgView("mine"); return v and v.frame end,
        done = function()
            local mine = signUp()
            return mine and not mine.off and (mine.at or 0) > (signedBefore or 0)
        end,
        at = { "left", "right", "inside" }, align = "bottom", corner = "BOTTOMRIGHT" },
} }

local ANSWER = { id = "answer", steps = {
    Tour.TabStep("raids", "Your raid is planned."),
    { id = "week", title = "This week", text = "Tell the raid lead if you come, so nobody waits for you.",
        hint = "Click I'll be there or Can't make it.", later = true,
        needs = "raids", tab = "raids", sub = "week",
        enter = function() answeredBefore = select(2, Lessons.MyRaids()) end,
        target = function() local v = orgView("week"); return v and v.frame end,
        done = function() return select(2, Lessons.MyRaids()) > (answeredBefore or 0) end,
        at = { "right", "left", "inside" }, corner = "BOTTOMRIGHT" },
} }

-- A wish for an item (Features/Wishes/): the player clicks the sub-tab and one Wish button.
local function wishes() return AmazingHub.Wishes end
local function wished() local W = wishes(); return #(W and try(W.Mine) or {}) end
local function wishTab()
    local w = AmazingHub.RosterFrame
    local raids = w and w.tabPanels and w.tabPanels.raids
    return raids and raids.SubTab and raids.SubTab("wishes")
end
local wishedBefore

local WISH = { id = "wish", steps = {
    Tour.TabStep("raids", "Wishlists are here."),
    { id = "wish-tab", title = "Wishlists", text = "What drops in our raids, boss by boss.", hint = "Click Wishlists.",
        needs = "raids", tab = "raids",
        target = function() local t = wishTab(); return t and t.button end,
        done = function() local t = wishTab(); return t and t.panel:IsVisible() end,
        act = function() local w = AmazingHub.RosterFrame; w.tabPanels.raids.SelectSub("wishes") end,
        at = { "below", "right", "above" } },
    { id = "wish", title = "Wish for an item", text = "A wish costs nothing. Two a raid can be reserved.",
        hint = "Click Wish beside an item.", later = true,
        needs = "raids", tab = "raids", sub = "wishes",
        enter = function() wishedBefore = wished() end,
        target = function() local t = wishTab(); return t and t.panel end,
        done = function() return wished() > (wishedBefore or 0) end,
        at = { "left", "right", "inside" }, align = "bottom", corner = "BOTTOMRIGHT" },
} }

----------------------------------------------------------------------
-- Officers: two walks through the pages they need. They press nothing, so nothing is planned or invited.
----------------------------------------------------------------------
local function officer() return try(AmazingHub.IsOfficer, AmazingHub) and true or false end
local function officerStep(id, view, title, text)
    return { id = id, title = title, text = text, needs = "raids", tab = "raids", sub = view,
        skip = function() return not officer() end,
        target = function() local v = orgView(view); return v and v.frame end,
        at = { "left", "right", "inside" }, corner = "BOTTOMRIGHT" }
end
local function markWhenFinished(id)
    return function(finished) if finished then AmazingHub.StartHere.MarkDone(id) end end
end

local PLAN = { id = "plan", steps = {
    officerStep("planning", "planning", "1. Planning", "Who signed up, and what is missing. Approve the raid leads here."),
    officerStep("draft", "draft", "2. Draft", "Propose builds the raids. Click a seat to change it. Nobody sees it until you press Publish."),
    officerStep("after", "week", "3. This week", "After publishing: who can't make it, and who can take the seat."),
}, onEnd = markWhenFinished("plan") }

local NIGHT = { id = "night", steps = {
    officerStep("invite", "night", "1. Before the raid", "Invite does one step per click. The list says who is missing."),
    { id = "table", title = "2. The loot", text = "Master looter: open the boss, the loot table comes up. Open Roll, then Award. The points land here.",
        needs = "loot", tab = "loot", sub = "accounts", skip = function() return not officer() end,
        target = function(w) return w.tabPanels and w.tabPanels.loot end,
        at = { "left", "right", "inside" }, corner = "BOTTOMRIGHT" },
    officerStep("close", "night", "3. After the raid", "Close the night while everybody is still in the group. It counts who came."),
}, onEnd = markWhenFinished("night") }

-- What came on 2026-12-28, for officers who read the two walks above before.
local FRESH = { id = "fresh", steps = {
    officerStep("extend", "draft", "1. A second night", "Extend, on a raid: the same group on one more day. The day that suits most stands first."),
    officerStep("leader", "night", "2. No officer there?", "The raid's lead and your Veterans can hand out the loot. For anybody else, name a raid loot leader here."),
    { id = "unusual", title = "3. Unusual sign-ups", text = "Who often says no, stopped signing up or does not answer. Each got a friendly line already.",
        needs = "management", tab = "management", sub = "data", skip = function() return not officer() end,
        target = function(w) return w.tabPanels and w.tabPanels.management end,
        at = { "left", "right", "inside" }, corner = "BOTTOMRIGHT" },
}, onEnd = markWhenFinished("fresh") }

----------------------------------------------------------------------
-- Loot: the practice roll (Features/Loot/PracticeRoll.lua)
----------------------------------------------------------------------
local function practice() return AmazingHub.PracticeRoll end
local function popup() return practice() and practice().Popup() end
local function gone() return popup() == nil end

function Lessons.WhoWins(answer)
    if practice() and practice().Bidding and practice().Bidding() and answer ~= "PASS" then
        if answer == "MS" then return "You win: main spec goes first, then the highest bid. You can raise a bid, not take it back." end
        return "Bramble wins with a lower bid: main spec goes before off spec."
    end
    if answer == "MS" then return "You win: main spec goes first, then the higher roll." end
    if answer == "OS" then return "Bramble wins with a lower roll: main spec goes before off spec." end
    return "You passed. You keep your points, and Bramble wins."
end
function Lessons.WhatItCosts()
    local P = practice()
    if P and P.Bidding and P.Bidding() then
        return string.format(T("The winner pays the bid. Bids start at %d for main spec, %d for off spec. This was practice: you paid nothing."),
            P.Price("MS") or 0, P.Price("OS") or 0)
    end
    return string.format(T("Only the winner pays: %d points for main spec, %d for off spec. This was practice: you paid nothing."),
        P and P.Price("MS") or 0, P and P.Price("OS") or 0)
end

local ROLL = { id = "roll", steps = {
    { id = "drop", title = "A boss dropped a sword", text = "You can use it. Only you see this window.",
        hint = "Main spec, off spec or pass: click one. No number needed.", free = true, later = true,
        enter = function() practice().Close(); practice().Open() end,   -- Back starts it over
        target = popup, lost = gone,
        done = function() return practice().answer ~= nil end,
        at = { "right", "left", "below" } },
    { id = "who", title = "Who gets it", text = function() return Lessons.WhoWins(practice().answer) end,
        free = true, target = popup, lost = gone, at = { "right", "left", "below" } },
    { id = "cost", title = "What it costs", text = function() return Lessons.WhatItCosts() end,
        free = true, target = popup, lost = gone, at = { "right", "left", "below" } },
}, onEnd = function(finished)
    practice().Close()
    if finished then AmazingHub.StartHere.MarkDone(practice().Bidding() and "bid" or "roll") end
end }

----------------------------------------------------------------------
-- Discord: the link code (GuildLedger sends it; Features/Ledger/LedgerPanel.lua has the box)
----------------------------------------------------------------------
local function link()
    local a = AmazingHub.Ledger and AmazingHub.Ledger.API and AmazingHub.Ledger.API()
    if not a then return nil end
    return try(a.GetLink) or {}
end

local DISCORD = { id = "discord", steps = {
    { id = "code", title = "Get your code", text = "In our Discord, type /link. It shows a code of 8 characters.",
        target = function(w) return w.footItems and w.footItems.discord end, at = { "above", "right" } },
    Tour.TabStep("ledger", "The code goes in here."),
    { id = "link", title = "Type the code", text = "It answers with a key. Enter that key in Discord.",
        hint = "Type it here, then click Link.", later = true, needs = "ledger", tab = "ledger",
        enter = function() local l = link(); linkedBefore = l and l.sentAt or 0 end,
        target = function() local r = AmazingHub.Ledger and AmazingHub.Ledger.linkRow; return r and r.box end,
        done = function() local l = link(); return l and (l.sentAt or 0) > (linkedBefore or 0) end,
        at = { "below", "right", "above" } },
} }

----------------------------------------------------------------------
-- Crafts
----------------------------------------------------------------------
local function crafts() return AmazingHub.craftsTab and AmazingHub.craftsTab.panel end

local openBefore

local CRAFTS = { id = "crafts", steps = {
    Tour.TabStep("recipes", "Every recipe, and who in the guild can make it."),
    { id = "recipe", title = "Find a recipe", text = "Pick a profession on the left, or search an item.",
        hint = "Click any recipe to open it.", later = true, needs = "recipes", tab = "recipes",
        enter = function() local p = crafts(); openBefore = p and p.state and p.state.open end,
        target = function(w) return w.tabPanels and w.tabPanels.recipes end,
        done = function()
            local p = crafts()
            if not (p and p.RecipeOpen and p.RecipeOpen()) then openBefore = nil return false end
            return p.state.open ~= openBefore   -- one left open from before does not count
        end,
        at = { "left", "right", "inside" }, align = "bottom", corner = "BOTTOMRIGHT" },
    { id = "order", title = "Order it", text = "Here is who can make it. Say who brings the materials. Send order is real: press it only if you want it.",
        needs = "recipes", tab = "recipes",
        target = function() local p = crafts(); return p and p.detail end,
        at = { "left", "right", "below", "above" } },
}, onEnd = markWhenFinished("crafts") }

----------------------------------------------------------------------
-- The search in the title bar (Features/Search/SearchBox.lua): type, click a result
----------------------------------------------------------------------
local function searchBox() local w = AmazingHub.RosterFrame; return w and w.packSearchBox end
local function picked() local S = AmazingHub.PackSearch; return S and S.picked or 0 end
local pickedBefore

local SEARCH = { id = "search", steps = {
    { id = "type", title = "Search everything", text = "Members, items, recipes, settings: one box for all.",
        hint = "Type two letters or more.", later = true,
        enter = function() local b = searchBox(); if b then b:SetText("") end end,
        target = searchBox,
        done = function()
            local b = searchBox()
            return b and #((b:GetText() or ""):gsub("%s+", "")) >= 2
        end,
        at = { "left", "above", "below" } },
    { id = "results", title = "Go there", text = "The results stand in groups: members, items, settings.",
        hint = "Click a line to go there.", later = true, free = true,
        enter = function() pickedBefore = picked() end,
        target = function()
            local drop = AmazingHub.PackSearch and AmazingHub.PackSearch.drop
            return drop and drop:IsShown() and drop or searchBox()
        end,
        done = function() return picked() > (pickedBefore or 0) end,
        at = { "left", "right", "inside" } },
    { id = "link", title = "One more thing", text = "Shift + click on an item in the results puts its link into your chat.",
        target = searchBox, at = { "left", "above", "below" } },
}, onEnd = function(finished)
    local b = searchBox()
    if b then b:SetText(""); b:ClearFocus() end
    if finished then AmazingHub.StartHere.MarkDone("search") end
end }

----------------------------------------------------------------------
-- The entries, in the order they stand in the list
----------------------------------------------------------------------
local function realRoll()   -- a real roll is on screen: that one first
    local p = AmazingHub.LootMaster.rollPopup
    return p and p:IsShown() and not p.practice and "A real loot roll is open. Practise when it is over." or nil
end
local function canPractise() return Lessons.HasTab("loot") and practice() ~= nil and AmazingHub.LootMaster ~= nil end

Lessons.ENTRIES = {
    -- Done by whoever reads it: the list starts with a tick, and says how to come back.
    { id = "open", title = "Open the hub", text = "Press J, or click the minimap button.",
        for_ = function() return true end, done = function() return true end },
    { id = "raid", tab = "raids", title = "Get into a raid", text = "Your roles, your nights. About 2 minutes.",
        for_ = function() return Lessons.HasTab("raids") and AmazingHub.CreateOrgPanel ~= nil and oldEnough() end,
        done = function() local mine = signUp(); return mine ~= nil and not mine.off end, lesson = RAID },
    { id = "answer", tab = "raids", title = "Say if you come", text = "You have a seat in a raid.", keep = true,
        for_ = function() return Lessons.HasTab("raids") and (Lessons.MyRaids()) > 0 end,
        done = function() return select(2, Lessons.MyRaids()) > 0 end, lesson = ANSWER },
    -- One of the two, as the guild gives its items out. Two ids: who practised the roll before has not bid yet.
    { id = "bid", tab = "loot", title = "Bid for your first item", text = "Practise a bid with a pretend item.",
        button = "Practise", keep = true, busy = realRoll,
        for_ = function() return canPractise() and practice().Bidding() end,
        done = function() return false end, lesson = ROLL },
    { id = "roll", tab = "loot", title = "Win your first item", text = "Practise a loot roll with a pretend item.",
        button = "Practise", keep = true, busy = realRoll,
        for_ = function() return canPractise() and not practice().Bidding() end,
        done = function() return false end, lesson = ROLL },
    { id = "discord", tab = "ledger", title = "Connect your Discord", text = "Opens the guild's channels and the website.",
        keep = true,
        for_ = function() return Lessons.HasTab("ledger") and link() ~= nil end,
        done = function() local l = link(); return l ~= nil and (l.requested or (l.code ~= nil and not l.expired)) or false end,
        lesson = DISCORD },
    { id = "wish", tab = "raids", title = "Wish for an item", text = "Show the raid what you hope for.", keep = true,
        for_ = function()
            local W = wishes()
            return Lessons.HasTab("raids") and W ~= nil and oldEnough() and #(try(W.Raids) or {}) > 0
        end,
        done = function() return wished() > 0 end, lesson = WISH },
    { id = "plan", tab = "raids", title = "Plan a raid week", text = "For officers: from sign-ups to raids.", keep = true,
        for_ = function() return officer() and Lessons.HasTab("raids") and AmazingHub.CreateOrgPanel ~= nil end,
        done = function() return false end, lesson = PLAN },
    { id = "night", tab = "raids", title = "Run a loot night", text = "For officers: invite, loot, close the night.", keep = true,
        for_ = function() return officer() and Lessons.HasTab("raids") and AmazingHub.CreateOrgPanel ~= nil end,
        done = function() return false end, lesson = NIGHT },
    { id = "fresh", tab = "raids", title = "New for officers", text = "Second night, loot leader, unusual sign-ups.", keep = true,
        for_ = function() return officer() and Lessons.HasTab("raids") and AmazingHub.CreateOrgPanel ~= nil end,
        done = function() return false end, lesson = FRESH },
    { id = "search", title = "Find anything", text = "One box for members, items, recipes, settings.", keep = true,
        for_ = function() return AmazingHub.PackSearch ~= nil end, done = function() return false end, lesson = SEARCH },
    { id = "crafts", tab = "recipes", title = "Have something crafted", text = "Who can make it, and how to order it.", keep = true,
        for_ = function() return Lessons.HasTab("recipes") end, done = function() return false end, lesson = CRAFTS },
}

----------------------------------------------------------------------
-- The "?" on every page (PageHelp.lua): what the page is for in one sentence, then up to three short points, and
-- the entry whose lesson its button plays. By tab id. addon/tests/test_hub_tour.py fails when a tab has no text.
----------------------------------------------------------------------
Lessons.PAGES = {
    home = { "What matters to you now: raids, orders, guild chat.", "Click the > on a box to open its page.",
        "Adjust widgets chooses which boxes you see.", "The search at the top finds everything.", entry = "search" },
    roster = { "Everybody in the guild.", "Click a member to see gear and professions.", "Click a column's title to sort by it.",
        "Search by name, class or rank." },
    raids = { "How you get into raids.", "My sign-up: your roles and your nights.",
        "This week: your raid. Say if you come.", "Wishlists: the items you hope for.", entry = "raid" },
    calendar = { "The guild's events, month by month.", "Click a day to see its events and say if you come.",
        "Going or Absent on a raid also answers for your seat in it." },
    loot = { "Your loot points and how items are given out.", "You earn points by raiding.", "Only the winner of an item pays points.",
        "Main spec goes first, then the highest bid.", entry = "bid", other = "roll" },
    recipes = { "Who in the guild can make what.", "Search an item, then click it to see its crafters.",
        "Order sends the crafter your request.", "The list on the right shows all open orders.", entry = "crafts" },
    bank = { "What the guild bank holds.", "It is as new as the last member who opened the bank.", "Needs: what the guild is collecting.",
        "Requests: ask the officers for an item." },
    guild = { "What is going on in the guild.", "Bulletin: news from the officers.", "Rules: how we play together.",
        "Polls: have your say." },
    groups = { "Find people to play with.", "See who is looking for a dungeon or a quest.", "Offer a group of your own." },
    management = { "Tools for officers.", "Data, Unusual: who may need a friendly word.", "Notes and marks: what officers know about a member.",
        "Members do not see this page.", entry = "fresh" },
    web = { "The link to a guild website.", "Our own website needs nothing from this page." },
    ledger = { "Connects the game with our Discord.", "Type your code from Discord here, once.",
        "Everything else runs by itself.", entry = "discord" },
    settings = { "Make the hub yours.", "Interface: look, size and widgets.", "The search at the top finds settings too.",
        "Officers: all your settings are on the page Officers." },
}

return Lessons
