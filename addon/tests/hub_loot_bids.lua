-- Admin, 2026-12-28 (Features/Loot/LootBids.lua): the highest bid wins from 60 and 40; every roll and bid made in the
-- window is in the raid's chat at once, by the player's own click; guests start with 60. On the whole hub loaded in TOC
-- Bids start on 6 January 2027 (admin, 2026-12-29); until then, and switched off, the highest roll wins for 30 and 20.
-- order, joined after hub_frames.lua (check, CreateFrame, A, UI) by test_hub_loot.py. Synthetic names only.

GetRealmName = GetRealmName or function() return "Realm" end
local now = 1799190000 - 1   -- the last second before the bids
GetServerTime = function() return now end
GetTime = GetTime or function() return now end
IsInGroup = function() return true end
IsInRaid = function() return true end
UnitName = UnitName or function() return "Lead" end
UnitClass = UnitClass or function() return "Mage", "MAGE" end
UnitFullName = UnitFullName or function() return "Lead", "Realm" end
GetNumGroupMembers = function() return 0 end
GetInstanceInfo = GetInstanceInfo or function() return "Barrow Deeps", "raid", 0, "", 0, 0, false, 0 end
PlaySound = PlaySound or function() end
local roster = { { "Lead", "MAGE" }, { "Ann Smith", "MAGE" }, { "Bo Jones", "PRIEST" } }
GetNumGuildMembers = function() return #roster end
GetGuildRosterInfo = function(i)
  local r = roster[i]
  if r then return r[1], "Member", 5, 60, "Mage", "", "", "", true, 0, r[2] end
end
local later, ticks = {}, {}
C_Timer = C_Timer or {}
C_Timer.After = function(_, fn) later[#later + 1] = fn end
C_Timer.NewTimer = function(s, fn) return { s = s, fn = fn, Cancel = function() end } end
C_Timer.NewTicker = function(_, fn) local t = { fn = fn, Cancel = function(self) self.cancelled = true end }
  ticks[#ticks + 1] = t; return t end
A.db.lootHistory = A.db.lootHistory or {}
A.db.lootMaster = A.db.lootMaster or { awardHistory = {} }
A.db.cores = A.db.cores or {}
A.db.raidTracker = A.db.raidTracker or { sessions = {}, attendance = {}, deletedSessions = {}, currentGroupTag = "" }
A.db.points = { mode = "dkp", config = { startingPoints = 30, cap = 90, itemCost = 30 }, standings = {}, log = {}, appliedOps = {}, appliedCount = 0 }
A.db.settings.packLoot = 1
local LM, LP, LB, LS, LR, P = A.LootMaster, A.LootPack, A.LootBids, A.LootScreens, A.LootRule, A.Points
local LINK = "|cffa335ee|Hitem:28770::::::::60:::::|h[Nathrezim Mindblade]|h|r"
local undo = {}
local function spy(tbl, name, fn)
  local was, calls = tbl[name], {}
  tbl[name] = function(...) calls[#calls + 1] = { ... }; if fn then return fn(...) end end
  undo[#undo + 1] = function() tbl[name] = was end
  return calls
end
local cfg = A.db.points.config
A.SyncService.Publish = function() end   -- nothing leaves here

-- ── 1. The day and the switch ──
local function cardText()
  local t = {}
  for _, block in ipairs(LS.Card(LS.Numbers())) do for _, l in ipairs(block) do t[#t + 1] = l end end
  return table.concat(t, "\n")
end
LP.ApplyDefaults(A.db)
check(not LP.Bids() and LP.Price() == 30 and LP.OsPrice() == 20 and not LR:HasBids(LR:Active()), "before 6 January: the highest roll, 30 and 20")
check(P:Get(A:GetPlayerKey("Stranger")) == 30, "and guests start as members")
check(cardText():find("Main spec: 30 points. Off spec: 20", 1, true)
  and cardText():find("From 6 January bids decide: main spec from 60 points, off spec from 40", 1, true), "the card says both: " .. cardText())
AmazingHubDevFeatures, LP.TEST = true, true
check(LP.Bids(), "the developer can try it before")
AmazingHubDevFeatures = nil
check(not LP.Bids(), "nobody else")
LP.TEST = nil
do   -- the test version had raised the saved price; one that officers on 0.15.0 read must be 30
  cfg.itemCost, cfg.packV = 60, 2
  LP.ApplyDefaults(A.db)
  check(LP.Price() == 30 and cfg.itemCost == 30 and cfg.packV == nil, "a PC that ran the test version charges 30 again")
  spy(A.SyncService, "ShouldApply", function() return true end)
  P:OnSync({ act = "snapshot", rev = 5, data = { core = "", config = { startingPoints = 30, cap = 90, itemCost = 60, packV = 2 } } }, "Bo Jones-Realm")
  cfg = A.db.points.config
  check(cfg.itemCost == 30 and LP.Price() == 30, "also when it comes from one")
  local own = { itemCost = 45, packV = 2 }
  LP.Upgrade(own)
  check(own.itemCost == 45, "a price of their own stays")
end
now = now + 1
check(LP.Bids() and LP.Price() == 60 and LP.OsPrice() == 40 and cfg.itemCost == 30, "from midnight on: bids from 60 and 40, the saved price stays")
cfg.packBids = 0
check(not LP.Bids() and LP.Price() == 30 and not cardText():find("bids decide", 1, true), "switched off: the highest roll, 30 and 20")
cfg.packBids = nil

-- ── 2. Guests start with 60, members with 30 ──
check(P:Get(A:GetPlayerKey("Ann Smith")) == 30 and P:Get(A:GetPlayerKey("Stranger")) == 60, "guests at 60")
P:ApplyEntry({ op = "x1", key = A:GetPlayerKey("Stranger"), name = "Stranger", delta = 10, ts = now })
check(P:Get(A:GetPlayerKey("Stranger")) == 70, "and earn from there")
local text = cardText()
check(text:find("highest bid", 1, true) and text:find("Lowest bid for main spec: 60 points, for off spec: 40", 1, true)
  and text:find("guests with 60", 1, true) and not text:find("higher roll", 1, true), "the rules card: " .. text)

-- ── 3. The rule ──
local rule = LR:Active()
check(rule.pack and rule.order[1].k == "softres" and rule.order[2].k == "response" and rule.order[3].k == "bid" and LR:HasBids(rule), "bids decide")
do
  local list = { { name = "A", rollType = "OS", bid = 90 }, { name = "B", rollType = "MS", bid = 60 }, { name = "C", rollType = "MS", bid = 75 } }
  LR:Sort(list, rule)
  check(list[1].name == "C" and list[2].name == "B" and list[3].name == "A", "main spec first, then the higher bid")
  check(LR:PriceFor(list[1], list, 60, rule) == 75 and LR:PriceFor(list[3], list, 60, rule) == 90, "the winner pays the bid, off spec too")
  check(LR:PriceFor(nil, {}, 60, rule) == 60 and LR:PriceFor({ rollType = "OS" }, {}, 60, rule) == 40, "no bid: the least one")
end
local spec = LR:Decode(LR:Encode(rule, 30))
check(spec and spec.bids and not spec.sealed and LB.MinOf(spec, "MS") == 60 and LB.MinOf(spec, "OS") == 40,
  "each answer's least bid is read from its button")
local line = LB.Announce(LINK, 30)
check(#line <= 255, "the raid's line fits: " .. #line)

-- ── 4. The master looter takes bids ──
do
  spy(LM, "IsMasterLooter", function() return true end)
  spy(LM, "RaidRollerName", function(_, n) return n end)
  spy(A.Compat, "NeedsClick", function() return true end)
  spy(A, "IsOfficer", function() return true end)
  local echo, chat = spy(LM, "SendEcho"), spy(LM, "SafeSendChat")
  spy(LM, "SafeSendAddon"); spy(LM, "SafeSendChatAuto")
  local timer = spy(LM, "StartRollTimer")
  local function open(sid)
    LM.activeLoot = { sid = sid, link = LINK, itemId = 28770, core = "", pool = "", startTime = now, endTime = now + 30 }
    LM.rolls, LM.rollTimer = {}, { Cancel = function() end }
  end
  open("A1")
  local row, why, n = LM:TakeAnswer("Ann Smith", "MS", 59, "")
  check(not row and why == "bid" and n == 60, "below 60 for main spec: refused")
  check(LM:TakeAnswer("Ann Smith", "OS", 40, ""), "40 for off spec")
  check(#timer == 0, "early in the time: no more time")
  now = now + 25
  check(LM:TakeAnswer("Ann Smith", "MS", 60, ""), "from off spec up to main spec, with 30 points: down to -30")
  check(#timer == 1 and timer[1][2] == 10 and LM.activeLoot.endTime == now + 10, "5 seconds left: 10 more")
  row, why, n = LM:TakeAnswer("Ann Smith", "MS", 61, "")
  check(not row and why == "balance" and n == 60, "61 would be below -30: " .. tostring(why))
  row, why = LM:TakeAnswer("Ann Smith", "OS", 60, "")
  check(not row and why == "held", "and not back to off spec")
  row, why = LM:TakeAnswer("Ann Smith", "PASS", 0, "")
  check(not row and why == "held", "nor a pass")
  row, why, n = LM:TakeAnswer("Stranger", "MS", 59, "")
  check(not row, "not under the least")
  check(LM:TakeAnswer("Stranger", "MS", 60, ""), "the same bid as the best one counts: a roll decides (admin, 2027-01-02)")
  row, why, n = LM:TakeAnswer("Stranger", "MS", 60, "")
  check(not row and why == "low" and n == 61, "but one's own is only raised")
  check(LM:TakeAnswer("Stranger", "MS", 70, ""), "a guest with 70 points: 70")
  row, why, n = LM:TakeAnswer("Newcomer", "MS", 71, "")
  check(not row and why == "balance" and n == 60, "a new guest may bid 60, no more")
  check(LM:WhyNot("balance", 60) == "You can bid at most 60.", "in words")
  -- somebody with too few points hears how many it takes
  P:ApplyEntry({ op = "x2", key = A:GetPlayerKey("Bo Jones"), name = "Bo Jones", delta = -40, ts = now })   -- at -10
  LM:OnAnswerMessage("A1|MS|71", "Bo Jones")
  check(echo[#echo][2] == "NO|A1|Bo Jones|points|41" or echo[#echo][2] == "NO|A1|Bo Jones|points|30", "too few points: " .. echo[#echo][2])
  -- entered by the master looter's click: an empty box is the least bid, and raid chat hears it
  P:ApplyEntry({ op = "x3", key = A:GetPlayerKey("Lead"), name = "Lead", delta = 60, ts = now })   -- at 90
  local c = #chat
  check(LB.LeastHere(LM, "Lead", "MS") == 71, "the least that wins")
  LM.testMode = true
  row = LM:EnterAnswer("Lead", "MS", nil)
  LM.testMode = false
  check(row and row.bid == 71 and #chat == c + 1 and chat[#chat][2] == "[Loot] Lead: main spec, bid 71", "said at once: " .. tostring(chat[#chat][2]))
  LM:EndRolling()
  check(LM.activeLoot.sortedResults[1].name == "Lead", "the highest bid wins")
  for _, r in ipairs(LM.activeLoot.sortedResults) do check(not r.roll, "nobody shares a bid: no roll") end
  LM:AwardLoot("Lead")
  check(P:Get(A:GetPlayerKey("Lead")) == 19, "and pays 71 of 90: " .. P:Get(A:GetPlayerKey("Lead")))
  local h = A.db.lootHistory[1]
  check(h and h.rolls and h.rolls[1].b == 71 and LS.RollLines(h)[1]:find("bid 71 (won)", 1, true), "the history keeps the bids")
  -- the same bid twice: a roll decides, whoever bid first or holds more points (admin, 2027-01-02)
  do
    local was = math.random
    local draws = { 20, 20, 90 }
    math.random = function(a, b) return table.remove(draws, 1) or was(a, b) end
    open("A3")
    check(LM:TakeAnswer("Ann Smith", "MS", 60, "") and LM:TakeAnswer("Newcomer", "MS", 60, ""), "two at 60")
    check(LM:TakeAnswer("Stranger", "OS", 65, ""), "and a higher one for off spec")
    local said = LM:DecisionText({ LM.rolls[A:GetPlayerKey("Ann Smith")], LM.rolls[A:GetPlayerKey("Newcomer")] }, LR:Active(), false)
    check(said:find("the same bid as Newcomer: a roll decides at the end", 1, true), "in words: " .. said)
    local e, c2 = #echo, #chat
    LM:EndRolling()
    math.random = was
    local s = LM.activeLoot.sortedResults
    check(s[1].name == "Newcomer" and s[1].roll == 90 and s[2].name == "Ann Smith" and s[2].roll == 20 and s[3].name == "Stranger" and not s[3].roll,
      "the higher roll first, never the same number twice; main spec before off spec")
    check(#echo == e + 2 and echo[e + 1][2] == "ROLL|A3|Ann Smith|MS|20" and echo[e + 2][2] == "ROLL|A3|Newcomer|MS|90", "the raid's windows hear both")
    check(LR:PriceFor(s[1], s, 60, LR:Active()) == 60, "the winner pays the bid")
    LM:AwardLoot("Newcomer")
    local rolls
    for i = c2 + 1, #chat do rolls = rolls or chat[i][2]:match("^%[Rolls%] (.+)$") end
    check(rolls == "Newcomer MS 90, Ann Smith MS 20", "raid chat hears them with the award's click: " .. tostring(rolls))
    check(LS.RollLines(A.db.lootHistory[1])[1]:find("bid 60, roll 90 (won)", 1, true), "the history keeps both")
    check(P:Get(A:GetPlayerKey("Newcomer")) == 0, "60 of a guest's 60")
    -- points that reach only as far as the best bid
    open("A4")
    LM:TakeAnswer("Ann Smith", "MS", 60, "")
    check(LB.LeastHere(LM, "Other", "MS") == 60 and LB.LeastHere(LM, "Stranger", "MS") == 61, "an empty box: the same bid when one more is too much")
  end
  -- a roll the master looter enters by hand is said once, not again at the end
  cfg.packBids = 0
  open("A2")
  LM.testMode = true
  c = #chat
  LM:EnterAnswer("Ann Smith", "MS", nil)
  LM.testMode = false
  check(#chat == c + 1 and chat[#chat][2]:find("^%[Loot%] Ann Smith: main spec, roll %d+$"), "a roll too: " .. tostring(chat[#chat][2]))
  LM:EndRolling(true)
  for i = c + 2, #chat do check(not chat[i][2]:find("[Rolls]", 1, true), "not listed again") end
  cfg.packBids = 1
  LM.activeLoot, LM.rolls, LM.pendingTrades, LM.rollTimer = nil, {}, {}, nil
  for i = #undo, 1, -1 do undo[i]() end
  undo = {}
end

-- ── 5. The raider's window ──
do
  spy(LM, "IsMasterLooter", function() return false end)
  spy(LM, "IsFromMasterLooter", function() return true end)
  local ans, chat, rolled = spy(LM, "SendAnswer"), spy(LM, "SafeSendChat"), spy(A.Compat, "RandomRoll", function() return true end)
  spy(A.Names, "MyPoints", function() return 30 end)
  local function hear(msg) LM:OnAddonMessage(LM.PREFIX, msg, "RAID", "Mel-Realm") end
  local function open(sid, encoded) hear("ASK|" .. sid .. "|" .. encoded); hear("ANNOUNCE|" .. LINK .. "|30|28770|0"); return LM.rollPopup end
  local function press(f, i) f.answerButtons[i]:GetScript("OnClick")(f.answerButtons[i]) end

  -- rolls: the game's own /roll, seen by the whole raid
  local f = open("B1", "30,-,0,1;MS=r;OS=r")
  press(f, 2)
  check(#rolled == 1 and rolled[1][1] == 1 and rolled[1][2] == 99 and #ans == 0, "off spec rolls 1-99 in the game itself")
  check(f:IsShown() and #later > 0, "the window stays to watch")
  hear("ROLL|B1|Lead|OS|57")
  later[#later]()
  check(#ans == 0, "the master looter read it: nothing more is sent")
  f = open("B2", "30,-,0,1;MS=r;OS=r")
  press(f, 1)
  check(rolled[2][2] == 100, "main spec 1-100")
  later[#later]()
  check(#ans == 1 and ans[1][2] == "MS", "not read within two seconds: the answer goes by the addon")

  -- bids
  ans[1] = nil
  f = open("B3", LR:Encode(LR:Active(), 30))
  check(f.bidBox and f.highText, "a box for the bid")
  f.bidBox:SetText("50"); press(f, 1)
  check(#ans == 0 and f.replyText:GetText() == "At least 60 for main spec now.", "50 is too low: " .. tostring(f.replyText:GetText()))
  f.bidBox:SetText(""); press(f, 1)
  check(#ans == 1 and ans[1][3] == 60 and chat[1][2] == "[Bid] 60, main spec: " .. LINK and chat[1][3] == "RAID",
    "an empty box bids 60, and raid chat hears it: " .. tostring(chat[1] and chat[1][2]))
  check(f:IsShown(), "the window stays")
  hear("BID|B3|Lead|MS|60")
  check(f.highText:GetText() == "Highest: 60 (Lead, main spec)" and f.liveRolls:GetText():find("1. Lead, main spec, bid 60", 1, true),
    "the bid shows: " .. f.highText:GetText() .. " / " .. f.liveRolls:GetText())
  press(f, 1)
  check(#ans == 1 and f.replyText:GetText() == "You already have the highest bid.", "no second click against oneself")
  hear("BID|B3|Cid|OS|85")
  check(f.highText:GetText() == "Highest: 60 (Lead, main spec)", "off spec does not beat main spec")
  -- a bid in the last seconds gives time to answer it
  local t = ticks[#ticks]
  for _ = 1, 270 do t.fn() end
  hear("BID|B3|Bo Jones|MS|66")
  for _ = 1, 80 do t.fn() end
  check(not t.cancelled and f:IsShown() and f.highText:GetText():find("66 (Bo Jones", 1, true), "ten more seconds after 27 of 30")
  press(f, 1)
  check(#ans == 2 and ans[2][3] == 67 and #chat == 1, "67 is sent, but not said: with 30 points the master looter refuses it")
  f.bidBox:SetText("65"); press(f, 1)
  check(#ans == 2 and f.replyText:GetText() == "At least 66 for main spec now.", "as much as the best one is the least")
  f.bidBox:SetText("")
  hear("BID|B3|Cid|MS|66")
  check(f.highText:GetText() == "Highest: 66 (Bo Jones and 1 more, main spec)", "a shared bid: " .. f.highText:GetText())
  hear("ROLL|B3|Cid|MS|44")
  check(f.liveRolls:GetText():find("Cid, main spec, bid 66, roll 44", 1, true), "and its roll: " .. f.liveRolls:GetText())
  local sent = #ans
  press(f, 3)
  check(#ans == sent and not f:IsShown(), "Pass closes the window and does not take the bid back")
  -- with points for 60 and no more: the button alone goes up to the best bid
  f = open("B4", LR:Encode(LR:Active(), 30))
  hear("BID|B4|Bo Jones|MS|60")
  press(f, 1)
  check(ans[#ans][3] == 60 and chat[#chat][2] == "[Bid] 60, main spec: " .. LINK, "60 as well")
  hear("BID|B4|Lead|MS|60")
  sent = #ans
  press(f, 1)
  check(#ans == sent and f.replyText:GetText() == "You share the highest bid: a roll decides.", "no second click: " .. tostring(f.replyText:GetText()))
  press(f, 3)
  LM.heardRolls, LM.heard = nil, nil
  for i = #undo, 1, -1 do undo[i]() end
end

-- ── 6. The practice window ──
do
  local PR = A.PracticeRoll
  check(PR.Open(), "opens")
  local f = PR.Popup()
  check(f.liveRolls:GetText():find("1. Bramble, main spec, bid 60", 1, true), "the others' bids: " .. f.liveRolls:GetText())
  f.answerButtons[1]:GetScript("OnClick")(f.answerButtons[1])
  check(PR.answer == "MS" and f.liveRolls:GetText():find("bid 61", 1, true), "one click bids and wins: " .. f.liveRolls:GetText())
  PR.Close()
end

return "ok"
