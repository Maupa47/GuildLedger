-- Features/Tour/ on the whole hub loaded in TOC order, through the real functions. Joined after hub_frames.lua (check,
-- CreateFrame, A, UI) by test_hub_tour.py: the /amazing command, the "Start here" list and its ticks, the ! on the
-- tabs, the texts, the "?" card, the first-run welcome, and the practice roll, which sends nothing and keeps nothing.
local Tour, Start, Lessons, Practice, Help = A.PackTour, A.StartHere, A.Lessons, A.PracticeRoll, A.PageHelp
check(Tour and Start and Lessons and Practice and Help, "all loaded")
IsInGuild = function() return true end
GetServerTime = GetServerTime or function() return 1796900000 end
GetRealmName = GetRealmName or function() return "Realm" end
UnitName = UnitName or function() return "Gil", nil end
UnitFullName = UnitFullName or function() return "Gil", "Realm" end
UnitClass = UnitClass or function() return "Mage", "MAGE" end
UnitLevel = UnitLevel or function() return 60 end

local win = UI:GetMainWindow()
win:SetActiveTab("raids")   -- builds the raid screens
check(A.OrgPanelFrame and A.OrgPanelFrame.views, "the raid screens are built")

-- ── What the member did, and which tabs they have ──
local level, mine, seats, linked = 60, nil, {}, {}
A.Org.MyLevel = function() return level end
A.Org.Mine = function() return mine end
A.OrgPlan.WeeksNow = function() return { 1 } end
A.OrgPlan.Mine = function() return { seats = seats } end
A.Ledger.API = function() return { GetLink = function() return linked end } end
local hasTab = Lessons.HasTab
Lessons.HasTab = function() return true end
local wishlist, openRaids, officer = {}, {}, false
A.Wishes.Mine = function() return wishlist end
A.Wishes.Raids = function() return openRaids end
A.IsOfficer = function() return officer end
AmazingHubDB = AmazingHubDB or {}
AmazingHubDB.startHere = nil
check(not Practice.Bidding(), "no lesson for bids before they start")
A.LootPack.START = 0   -- the lessons below: as from 6 January 2027 on
local function shows(want, what)
  local list, ticked, all = Start.List()
  local out = {}
  for _, x in ipairs(list) do out[#out + 1] = x.entry.id .. (x.done and "+" or "") end
  local got = table.concat(out, ",")
  check(got == want, what .. ": " .. got)
  return ticked, all
end

AmazingHubDB.startHere = nil
shows("raid,bid,discord,search", "a new member: four open ones, the crafts when one of them is done")
-- The two for everybody at any level have their own part below (1b); here the list without them.
local everybody = {}
for _, id in ipairs({ "search", "crafts" }) do
  local e = Start.Entry(id)
  everybody[e], e.for_ = e.for_, function() return false end
end
AmazingHubDB.startHere = nil

-- ── 1. The list: ticked by what was really done ──
local ticked, all = shows("open+,raid,bid,discord", "a new member at 60")
check(ticked == 1 and all == 4, "1 of 4 done")
seats = { { raid = {} } }
shows("raid,answer,bid,discord", "a seat in a raid adds an entry; four at most, no open one pushed out by a tick")
mine = { at = 5 }
seats = { { raid = {}, answer = { a = "no" } } }
ticked, all = shows("open+,raid+,bid,discord", "signed up and answered, also with a no")
check(ticked == 3 and all == 5, "3 of 5 done: " .. ticked .. " of " .. all)
mine = { at = 6, off = true }
shows("open+,raid,bid,discord", "a sign-up taken back is open again")
mine = { at = 7 }
seats = {}
linked = { requested = 123 }
shows("open+,raid+,bid,discord+", "a code sent ticks Discord")
linked = {}
shows("open+,raid+,bid,discord+", "and it stays ticked for the account")
AmazingHubDB.startHere = nil
linked = { code = "ABCDEFGH", expired = true }
shows("open+,raid+,bid,discord", "a code that ran out does not count")
Start.TakeOff("discord")
shows("open+,raid+,bid", "the x takes an entry off")
Start.MarkDone("bid")
check(#Start.List() == 0 and #Start.Pending() == 0, "nothing open: no list at all, no ticks left standing")
openRaids = { { id = 1, name = "Barrow Deeps", bosses = {} } }
AmazingHubDB.startHere = { done = { bid = 1, discord = 1 } }
shows("open+,raid+,bid+,wish", "nothing wished for yet")
wishlist = { { item = 1 } }
officer = true
shows("open+,plan,night,fresh", "an officer has three more")
officer = false
check(#Start.List() == 0, "a member does not")
AmazingHubDB.startHere = { done = { bid = 1 }, off = { discord = true } }
level, openRaids = 20, {}
for e, for_ in pairs(everybody) do e.for_ = for_ end
shows("open+,bid+,search,crafts", "below the sign-up level: the search and the crafts, no raid")
Start.PutAway()
check(#Start.List() == 0, "/amazing tour skip puts the list away")
Start.Open()
shows("bid+,discord,search,crafts", "/amazing tour shows every lesson, the done ones too")
check(Start.all, "until the window closes"); win:Fire("OnHide"); check(not Start.all, "closed: the short list again")
shows("open+,discord,search,crafts", "and what was put away is back on it")
do   -- a guild that gives items to the highest roll practises a roll
  local bids = Practice.Bidding
  Practice.Bidding = function() return false end
  shows("roll,discord,search,crafts", "the roll instead of the bid")
  Practice.Bidding = bids
end
IsInGuild = function() return false end
check(#Start.Pending() == 0, "no guild, no list")
IsInGuild = function() return true end
A.OrgPlan.WeeksNow = function() error("broken") end
check(#Start.Pending() == 3, "an error in one entry's data leaves the others standing")
A.OrgPlan.WeeksNow = function() return { 1 } end

-- ── 2. The ! sits on the tabs of the open entries ──
local function marked()
  local out = {}
  for _, tab in ipairs(win.tabs) do if tab.startMark and tab.startMark:IsShown() then out[#out + 1] = tab.key end end
  return table.concat(out, ",")
end
Start.PaintTabs()
check(marked():find("recipes") and not marked():find("raids"), "the ! on Crafts, not on Raids: " .. marked())
Start.PutAway()
check(marked() == "", "gone with the list")
Lessons.HasTab = hasTab

-- ── 2b. The search lesson and the Crafts lesson, played by what the player does ──
AmazingHubDB.startHere = nil
Lessons.HasTab = function() return true end
win:Show()
local box, S = win.packSearchBox, A.PackSearch
local jumped
S.Query = function() return { { title = "Tabs", rows = { { text = "Raids", go = function() jumped = true end } } } } end
local lessonBox
local make = CreateFrame
CreateFrame = function(kind, name, ...) local f = make(kind, name, ...) if name == "AmazingHubTour" then lessonBox = f end return f end
local function count() return tonumber(((lessonBox.count:GetText() or ""):match("^(%d+)"))) end
Start.Play("search")
CreateFrame = make
S.picked = nil
local function at(n, what) Tour.Tick() check(Tour.running and count() == n, what .. ": " .. tostring(count())) end
at(1, "waits for the typing")
box:SetText("r"); at(1, "one letter is not enough")
box:SetText("ra"); at(2, "two letters: on to the results")
S.Render("ra")
at(2, "waits for the click")
check(S.drop:IsShown(), "the results are open")
box:Fire("OnEnterPressed")   -- opens the marked line, as a click does
at(3, "a result clicked: the last box")
check(jumped, "and the search did its own job")
Tour.Advance(true)
check(not Tour.running and Start.IsDone(Start.Entry("search")) and box:GetText() == "", "read to the end: ticked, the box empty")
Start.Play("search"); Tour.Advance(true)
check(not Tour.running, "Later ends it")

-- ── 3. Texts: every tab has its "?", a few words each ──
for _, def in ipairs(UI:AllFeatures()) do
  if def.tab ~= false then check(Lessons.PAGES[def.id], "the ? has a text for the tab " .. def.id .. " (Lessons.PAGES)") end
end
for key, page in pairs(Lessons.PAGES) do
  check(#page >= 2 and #page <= 4, key .. ": a sentence and up to three points")
  for _, line in ipairs(page) do check(#line <= 60, key .. ": a few words, not " .. #line .. ": " .. line) end
  check((not page.entry or Start.Entry(page.entry)) and (not page.other or Start.Entry(page.other)), key .. ": its lesson exists")
end
for _, e in ipairs(Lessons.ENTRIES) do
  check(#e.title <= 24 and #e.text <= 50, e.id .. ": short enough for its row")
  check(e.lesson or e.id == "open", e.id .. ": has a lesson")
  check(not e.lesson or #e.lesson.steps <= 3, e.id .. ": three steps at most")
  for _, s in ipairs(e.lesson and e.lesson.steps or {}) do
    if type(s.text) == "string" then check(#s.text + #(type(s.hint) == "string" and s.hint or "") <= 110, e.id .. "/" .. s.id .. ": a few words") end
    if s.sub then check(s.sub == "organisation" or A.OrgPanelFrame.views[s.sub] or s.sub == "accounts" or s.sub == "data" and s.tab == "management" or win.tabPanels.raids.SubTab(s.sub), e.id .. "/" .. s.id .. ": the sub-tab exists") end
  end
end

-- the card
win.activeTab = "raids"
local card = CreateFrame("Frame")
card.title, card.go, card.lines = card:CreateFontString(), CreateFrame("Button"), {}
card.go.label = card:CreateFontString()
for i = 1, 4 do card.lines[i] = card:CreateFontString() end
check(Help.Fill(card, "raids") and card.lines[1]:GetText() == Lessons.PAGES.raids[1], "the ? card says what the page is for")
check(Help.Fill(card, "nothing") == false, "no card for a page without a text")

-- ── 4. The practice roll: nothing is sent, no points move, nothing is kept ──
local sent = {}
for _, spot in ipairs({ { A.LootMaster, "SendAnswer" }, { A.SyncService, "Publish" }, { A.CommSystem, "Broadcast" },
  { A.CommSystem, "Send" }, { A.Compat, "GuardedChat" } }) do
  local tbl, name = spot[1], spot[2]
  if tbl and tbl[name] then tbl[name] = function() sent[#sent + 1] = name end end
end
SendChatMessage = function() sent[#sent + 1] = "chat" end
if C_ChatInfo then C_ChatInfo.SendAddonMessage = function() sent[#sent + 1] = "addon message" end end
local function winner(key) return Practice.Rows(key, "Me")[1].n end
check(winner("MS") == "Me" and winner("OS") == "Bramble" and winner("PASS") == "Bramble", "main spec first, then the roll")
check(#Practice.Rows("PASS", "Me") == 2 and #Practice.OTHERS == 2, "a pass has no roll")
check(Lessons.WhoWins("MS"):find("You win") and Lessons.WhoWins("OS"):find("Bramble") and Lessons.WhoWins("PASS"):find("passed"),
  "the lesson says the same")
check(Practice.Open(), "the practice window opens")
local popup = Practice.Popup()
check(popup and popup.practice and Practice.answer == nil, "marked as practice")
check(#popup.answerButtons >= 3, "main spec, off spec and pass")
popup.answerButtons[1]:Fire("OnClick")
check(Practice.answer == "MS" and Practice.Popup() == popup, "answered, and it stays to show the result")
check(Lessons.WhatItCosts():find(tostring(A.LootPack.Price()), 1, true), "the price is the guild's")
Practice.Close()
check(Practice.Popup() == nil and Practice.answer == nil, "closed: nothing is kept")
check(#sent == 0, "nothing was sent: " .. table.concat(sent, ","))

-- ── 5. The first-run welcome: two pages at most, then the list ──
A:ShowOnboarding()
local wiz = A.onboardingFrame
check(wiz and wiz.shown and #wiz.steps <= 2, "two pages at most")
local went
local openWindow = UI.OpenWindow
UI.OpenWindow = function(_, id) went = id return true end
for _ = 1, #wiz.steps do wiz.nextBtn:Fire("OnClick") end
UI.OpenWindow = openWindow
check(not wiz.shown and went == "home", "the last button opens the Now page: " .. tostring(went))
check(not Tour.running, "and starts nothing on its own")

-- ── 6. /amazing tour and /amazing tour skip, before the hub's own commands ──
local calls = {}
Tour.Restart, Tour.Stop = function() calls[#calls + 1] = "list" end, function() calls[#calls + 1] = "stop" end
local function took(msg)
  calls = {}
  SlashCmdList.AMAZINGHUB(msg)
  return table.concat(calls, ",")
end
check(took("tour") == "list" and took("  Tour  ") == "list", "/amazing tour, in any case and with spaces")
check(took("tour skip") == "stop" and took("TOUR SKIP") == "stop", "/amazing tour skip")
check(took("tour later") == "" and took("tours") == "", "other words are not the tour's")
return "ok"
