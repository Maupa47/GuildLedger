----------------------------------------------------------------------
-- Amazing Hub - what the "Start here" list teaches (Amazing Forever Guild Pack; our own file, not upstream)
-- One entry per thing a member wants, each with a lesson of at most three steps (played by Tour.lua). StartHere.lua
-- draws the list. An entry:
--   id, title, text    what the row says;  button: its button (default "Show me")
--   tab                the tab the yellow ! sits on while the entry is open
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

----------------------------------------------------------------------
-- Loot: the practice roll (Features/Loot/PracticeRoll.lua)
----------------------------------------------------------------------
local function practice() return AmazingHub.PracticeRoll end
local function popup() return practice() and practice().Popup() end
local function gone() return popup() == nil end

function Lessons.WhoWins(answer)
    if answer == "MS" then return "You win: main spec goes first, then the higher roll." end
    if answer == "OS" then return "Bramble wins with a lower roll: main spec goes before off spec." end
    return "You passed. You keep your points, and Bramble wins."
end
function Lessons.WhatItCosts()
    local P = practice()
    return string.format(T("Only the winner pays: %d points for main spec, %d for off spec. This was practice: you paid nothing."),
        P and P.Price("MS") or 0, P and P.Price("OS") or 0)
end

local ROLL = { id = "roll", steps = {
    { id = "drop", title = "A boss dropped a sword", text = "You can use it. Only you see this window.",
        hint = "Main spec, off spec or pass: click one.", free = true, later = true,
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
    if finished then AmazingHub.StartHere.MarkDone("roll") end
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
    { id = "link", title = "Type the code", text = "Afterwards Discord asks you to confirm.",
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

local CRAFTER = { id = "crafter", steps = {
    Tour.TabStep("recipes", "Every recipe the guild can make."),
    { id = "recipe", title = "Find a crafter", text = "Search an item. The names beside it can make it for you.",
        hint = "Click any recipe to open it.", later = true, needs = "recipes", tab = "recipes",
        target = function() local p = crafts(); return p and p.searchBox end,
        done = function() local p = crafts(); return p and p.RecipeOpen and p.RecipeOpen() end,
        at = { "above", "left", "below" } },
}, onEnd = function(finished)
    if finished then AmazingHub.StartHere.MarkDone("crafter") end
end }

----------------------------------------------------------------------
-- The entries, in the order they stand in the list
----------------------------------------------------------------------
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
    { id = "roll", tab = "loot", title = "Win your first item", text = "Practise a loot roll with a pretend item.",
        button = "Practise", keep = true,
        busy = function()   -- a real roll is on screen: that one first
            local p = AmazingHub.LootMaster.rollPopup
            return p and p:IsShown() and not p.practice and "A real loot roll is open. Practise when it is over." or nil
        end,
        for_ = function() return Lessons.HasTab("loot") and practice() ~= nil and AmazingHub.LootMaster ~= nil end,
        done = function() return false end, lesson = ROLL },
    { id = "discord", tab = "ledger", title = "Connect your Discord", text = "Opens the guild's channels and the website.",
        keep = true,
        for_ = function() return Lessons.HasTab("ledger") and link() ~= nil end,
        done = function() local l = link(); return l ~= nil and (l.requested or (l.code ~= nil and not l.expired)) or false end,
        lesson = DISCORD },
    { id = "crafter", tab = "recipes", title = "Find a crafter", text = "Who in the guild can make what.", keep = true,
        for_ = function() return Lessons.HasTab("recipes") and not oldEnough() end,
        done = function() return false end, lesson = CRAFTER },
}

----------------------------------------------------------------------
-- The "?" on every page (PageHelp.lua): what the page is for in one sentence, then up to three short points, and
-- the entry whose lesson its button plays. By tab id. addon/tests/test_hub_tour.py fails when a tab has no text.
----------------------------------------------------------------------
Lessons.PAGES = {
    home = { "What matters to you right now.", "Your next raid, craft orders and guild chat are here.",
        "Click the > on a box to open its page.", "Adjust widgets chooses which boxes you see." },
    roster = { "Everybody in the guild.", "Click a member to see gear and professions.", "Click a column's title to sort by it.",
        "Search by name, class or rank." },
    raids = { "How you get into raids.", "My sign-up: your roles and your nights.",
        "The officers build the groups from the sign-ups.", "This week: your raid. Say if you come.", entry = "raid" },
    calendar = { "The guild's events, month by month.", "Click a day to see its events and say if you come.",
        "Your raid seats are in Raids, under This week." },
    loot = { "Your loot points and how items are given out.", "You earn points by raiding.", "Only the winner of an item pays points.",
        "Main spec goes first, then the higher roll.", entry = "roll" },
    recipes = { "Who in the guild can make what.", "Search an item, then click it to see its crafters.",
        "Order sends the crafter your request.", "The list on the right shows all open orders.", entry = "crafter" },
    bank = { "What the guild bank holds.", "It is as new as the last member who opened the bank.", "Needs: what the guild is collecting.",
        "Requests: ask the officers for an item." },
    guild = { "What is going on in the guild.", "Bulletin: news from the officers.", "Rules: how we play together.",
        "Polls: have your say." },
    groups = { "Find people to play with.", "See who is looking for a dungeon or a quest.", "Offer a group of your own." },
    management = { "Tools for officers.", "Inactivity: who has not been online for a while.", "Notes and marks: what officers know about a member.",
        "Members do not see this page." },
    web = { "The link to a guild website.", "Our own website needs nothing from this page." },
    ledger = { "Connects the game with our Discord.", "Type your code from Discord here, once.",
        "Everything else runs by itself.", entry = "discord" },
    settings = { "Make the hub yours.", "Interface: look, size and widgets.", "The search at the top finds settings too.",
        "Officers set the guild rules here too." },
}

return Lessons
