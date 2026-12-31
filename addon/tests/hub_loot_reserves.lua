-- Admin, 2026-12-29 (Features/Wishes/Reserves.lua, Features/Loot/LootReserves.lua): two wishes a raid are reserved; the first
-- of those who reserved an item starts a roll among them, the others' bids no longer count, the highest roll pays the
-- off-spec price. From 6 January 2027. On the whole hub loaded in TOC order, joined after hub_frames.lua (check,
-- CreateFrame, A, UI) by test_hub_loot.py. Synthetic names only.
GetRealmName = GetRealmName or function() return "Realm" end
local START = 1799190000
local now = START + 7200
GetServerTime = function() return now end
GetTime = function() return now end
IsInGroup = function() return true end
IsInRaid = function() return true end
UnitName = UnitName or function() return "Lead" end
UnitClass = UnitClass or function() return "Mage", "MAGE" end
UnitFullName = UnitFullName or function() return "Lead", "Realm" end
GetNumGroupMembers = function() return 0 end
GetInstanceInfo = GetInstanceInfo or function() return "Barrow Deeps", "raid", 0, "", 0, 0, false, 0 end
PlaySound = PlaySound or function() end
local roster = { { "Lead", "MAGE" }, { "Ann Smith", "MAGE" }, { "Bo Jones", "PRIEST" }, { "Cid Moss", "PRIEST" }, { "Gone Far", "MAGE" } }
GetNumGuildMembers = function() return #roster end
GetGuildRosterInfo = function(i)
  local r = roster[i]
  if r then return r[1], "Member", 5, 60, "Mage", "", "", "", true, 0, r[2] end
end
C_Timer = C_Timer or {}
C_Timer.After = function() end
C_Timer.NewTimer = function(s, fn) return { s = s, fn = fn, Cancel = function() end } end
C_Timer.NewTicker = function() return { Cancel = function() end } end
A.db.lootHistory = A.db.lootHistory or {}
A.db.lootMaster = A.db.lootMaster or { awardHistory = {} }
A.db.cores = A.db.cores or {}
A.db.raidTracker = A.db.raidTracker or { sessions = {}, attendance = {}, deletedSessions = {}, currentGroupTag = "" }
A.db.points = { mode = "dkp", config = { startingPoints = 30, cap = 90, itemCost = 30 }, standings = {}, log = {}, appliedOps = {}, appliedCount = 0 }
A.db.settings.packLoot = 1
local LM, LP, LV, R, W, LR, P = A.LootMaster, A.LootPack, A.LootReserves, A.Reserves, A.Wishes, A.LootRule, A.Points
local cfg = A.db.points.config
local undo = {}
local function spy(tbl, name, fn)
  local was, calls = tbl[name], {}
  tbl[name] = function(...) calls[#calls + 1] = { ... }; if fn then return fn(...) end end
  undo[#undo + 1] = function() tbl[name] = was end
  return calls
end
A.SyncService.Publish = function() return "id" end
local people = {}
for _, r in ipairs(roster) do people[A:GetPlayerKey(r[1])] = { name = r[1], class = r[2] } end
A.Org.Roster = function() return people end
local me = A:GetPlayerKey(A.Compat.PlayerName())
local function list(name, w, r) W.Book().lists[A:GetPlayerKey(name)] = { at = now, w = w, r = r } end

-- ── 1. Two a raid, from the wishlist ──
local items = {}
for _, b in ipairs(W.Raids()[1].bosses) do for _, i in ipairs(b.items) do if #items < 4 and not W.On(i) then items[#items + 1] = i end end end
for i = 1, 3 do check(W.Add(items[i]), "a wish") end
check(R.Set(items[4], true) == false, "only what is on the wishlist")
check(R.Set(items[1], true) and R.Set(items[2], true) and R.On(items[1]) and R.On(items[2]), "two")
local ok, why = R.Set(items[3], true)
check(ok == false and why:find("2 of 2 reserved", 1, true), "not a third in the same raid: " .. tostring(why))
W.Remove(items[1])
check(not R.On(items[1]) and R.Set(items[3], true), "off the wishlist, off the reserves, and there is room again")
check(R.Won(items[3]) and not R.On(items[3]) and W.On(items[3]), "won: used up, the wish stays")
check(R.Mark(items[2]) == "You reserved this item" and R.Mark(items[3]) == "On your wishlist" and R.Mark(items[4]) == nil, "what the roll window says")
check(R.Undone(items[3]) and R.On(items[3]), "taken back: it stands again")
do
  local flat = W.ReservesOf(me)
  list("Ann Smith", { items[1], items[2], items[3] }, { items[1], 1, items[2], 2, items[3], 3 })
  check(R.Of(A:GetPlayerKey("Ann Smith"))[items[3]] == nil and R.Of(A:GetPlayerKey("Ann Smith"))[items[2]], "a forged third does not count")
  check(#flat == 4, "mine: two pairs")
end
cfg.packReserves = 0
check(R.Set(items[1], true) == false and not LV.Active(), "switched off")
cfg.packReserves = nil
now = START - 1
check(not LV.Active() and R.Enabled(), "before 6 January: one can pick, nothing is given by it")
now = START + 7200
check(LV.Active(), "from then on it counts")
W.Book().lists = {}

-- ── 2. The master looter ──
local ID = items[1]
local LINK = "|cffa335ee|Hitem:" .. ID .. "::::::::60:::::|h[Nathrezim Mindblade]|h|r"
local before, late = now - 7200, now - 10
list("Ann Smith", { ID }, { ID, before }); list("Bo Jones", { -ID }, { ID, before })
list("Gone Far", { ID }, { ID, before }); list("Cid Moss", { ID }, { ID, late })
for _, n in ipairs({ "Ann Smith", "Bo Jones", "Cid Moss", "Lead" }) do
  P:ApplyEntry({ op = "s" .. n, key = A:GetPlayerKey(n), name = n, delta = 60, ts = now })
end
do
  spy(LM, "IsMasterLooter", function() return true end)
  spy(LM, "RaidRollerName", function(_, n) if n ~= "Gone Far" then return n end end)
  spy(A, "IsOfficer", function() return true end)
  spy(LM, "ShowRollFrame"); spy(LM, "ScheduleCountdownWarnings")
  local addon, echo, chat = spy(LM, "SafeSendAddon"), spy(LM, "SendEcho"), spy(LM, "SafeSendChat")
  spy(LM, "SafeSendChatAuto", LM.SafeSendChat)
  local timer = spy(LM, "StartRollTimer")
  local function announce()
    LM:DropRoll()
    LM.rolls, LM.activeLoot = {}, { sid = "A1", link = LINK, itemId = ID, core = "", pool = "", startTime = now, endTime = now + 30 }
    for i = #addon, 1, -1 do addon[i] = nil end
    LM:DoNormalAnnounce(LINK, nil, ID)
  end
  announce()
  check(addon[1][3]:find("^ASK|") and addon[2][3] == "RES|A1|Ann Smith,Bo Jones" and addon[3][3]:find("^ANNOUNCE|"),
    "the addons hear who reserved it in time and is here: " .. addon[2][3])
  for _, c in ipairs(chat) do check(not c[2]:find("eserved", 1, true), "the raid's chat does not yet") end
  -- everybody bids as always
  check(LM:TakeAnswer("Cid Moss", "MS", 80, ""), "a bid from somebody who reserved it too late")
  check(not LM.activeLoot.joined, "nothing changes")
  -- the first of them presses off spec; an older client would send a bid
  local n = #timer
  now = now + 25
  local row = LM:TakeAnswer("Bo Jones", "OS", 40, "")
  check(row and row.softRes and row.roll and row.roll >= 1 and not row.bid, "it is a roll")
  check(LM.activeLoot.joined and #timer == n + 1 and LM.activeLoot.endTime == now + LM:RollTime() and addon[#addon][3] == "JOIN|A1|" .. LM:RollTime(),
    "the time starts again: " .. addon[#addon][3])
  local no, reason = LM:TakeAnswer("Cid Moss", "MS", 90, "")
  check(no == nil and reason == "reserved", "no more bids from the others: " .. tostring(reason))
  check(LM:TakeAnswer("Bo Jones", "PASS", 0, "") == row, "a roll stands")
  row.roll = 50
  LM.rollFormat = "%s rolls %d (%d-%d)"
  LM:ProcessSystemRoll("Ann Smith rolls 49 (1-100)")
  local ann = LM.rolls[A:GetPlayerKey("Ann Smith")]
  check(ann and ann.roll == 49 and ann.softRes, "a second one joins by /roll, also where bids decide")
  LM:EndRolling(true)
  local s = LM.activeLoot.sortedResults
  check(s[1].name == "Bo Jones" and s[2].name == "Ann Smith" and s[3].name == "Cid Moss",
    "the highest roll among them, off spec too, before every bid: " .. s[1].name .. ", " .. s[2].name .. ", " .. s[3].name)
  check(chat[#chat][2]:find("Bo Jones - reserved (50)", 1, true), "the raid reads why: " .. chat[#chat][2])
  LM:AwardLoot("Bo Jones")
  check(P:Get(A:GetPlayerKey("Bo Jones")) == 90 - 40, "for the off-spec price: " .. P:Get(A:GetPlayerKey("Bo Jones")))
  -- the same item again: the winner's reserve is used up
  announce()
  check(addon[2][3] == "RES|A1|Ann Smith", "not twice: " .. addon[2][3])
  -- nobody of them presses: the item goes the usual way
  LM:TakeAnswer("Cid Moss", "MS", 61, "")
  LM:EndRolling(true)
  check(LM.activeLoot.sortedResults[1].name == "Cid Moss" and select(1, LR:PriceFor(LM.activeLoot.sortedResults[1], {}, 60, LM:Rule())) == 61,
    "the highest bid wins and is paid")
  -- too few points for the off-spec price
  announce()
  P:ApplyEntry({ op = "poor", key = A:GetPlayerKey("Ann Smith"), name = "Ann Smith", delta = -85, ts = now })
  no, reason, n = LM:TakeAnswer("Ann Smith", "MS", 0, "")
  check(no == nil and reason == "points" and n == 10 and not LM.activeLoot.joined, "the floor stays: 10 points for 40: " .. tostring(n))
  cfg.packReserves = 0
  announce()
  check(addon[2][3]:find("^ANNOUNCE|"), "switched off: nobody hears of it")
  cfg.packReserves = nil
  LM:DropRoll()
  LM.activeLoot, LM.rolls, LM.pendingTrades, LM.rollTimer = nil, {}, {}, nil
  for i = #undo, 1, -1 do undo[i]() end
  undo = {}
end

-- ── 3. The raider's window ──
do
  spy(LM, "IsMasterLooter", function() return false end)
  spy(LM, "IsFromMasterLooter", function() return true end)
  local ans, chat, rolled = spy(LM, "SendAnswer"), spy(LM, "SafeSendChat"), spy(A.Compat, "RandomRoll", function() return true end)
  spy(A.Names, "MyPoints", function() return 60 end)
  local mine = A.Compat.PlayerName()
  local function hear(msg, from) LM:OnAddonMessage(LM.PREFIX, msg, "RAID", from or "Mel-Realm") end
  local ask = LR:Encode(LR:Active(), 30)
  local function open(sid, names)
    hear("ASK|" .. sid .. "|" .. ask); hear("RES|" .. sid .. "|" .. names); hear("ANNOUNCE|" .. LINK .. "|30|" .. ID .. "|0")
    return LM.rollPopup
  end
  local function press(f, i) f.answerButtons[i]:GetScript("OnClick")(f.answerButtons[i]) end

  -- I reserved it: the window is the usual one, my press rolls and tells the raid
  local f = open("C1", "Bo Jones," .. mine)
  check(f.bidBox and not f.reservedText and #f.answerButtons == 3, "the usual window")
  press(f, 2)
  check(#rolled == 1 and rolled[1][2] == 100 and #ans == 0, "off spec too: /roll 1-100")
  check(chat[1][2] == "[Reserved] Bo Jones, " .. mine .. " reserved " .. LINK .. ". Only they roll for it now, the highest roll wins.",
    "the raid's chat: " .. tostring(chat[1][2]))
  hear("JOIN|C1|30")
  check(LM.rollPopup ~= f and LM.rollPopup:IsShown() and not f:IsShown(), "the window again")
  f = LM.rollPopup
  check(f.reservedText:GetText():find("You rolled", 1, true) and #f.answerButtons == 1, "no second roll: " .. f.reservedText:GetText())
  hear("ROLL|C1|" .. mine .. "|MS|33"); hear("BID|C1|Cid Moss|MS|90")
  check(f.liveRolls:GetText():find("1. " .. mine .. ", reserved, 33", 1, true) and f.liveRolls:GetText():find("2. Cid Moss, main spec, bid 90", 1, true),
    "the list: " .. f.liveRolls:GetText())

  -- somebody else was first: one button to join
  f = open("C2", "Bo Jones," .. mine)
  hear("JOIN|C2|30", "Eve-Realm")
  check(LM.rollPopup == f, "only from the master looter of this roll")
  hear("JOIN|C2|30"); hear("JOIN|C2|30")
  f = LM.rollPopup
  check(#f.answerButtons == 2 and not f.bidBox and f.reservedText:GetText():find("roll, the highest roll wins for 40", 1, true), "join: " .. f.reservedText:GetText())
  press(f, 1)
  check(#rolled == 2 and rolled[2][2] == 100 and #chat == 1, "a roll, and the raid is not told twice")

  -- I did not reserve it: my bid no longer counts
  f = open("C3", "Bo Jones,Ann Smith")
  press(f, 1)
  check(#ans == 1 and ans[1][3] == 60, "a bid as always")
  hear("JOIN|C3|30")
  f = LM.rollPopup
  check(#f.answerButtons == 1 and f.reservedText:GetText():find("Bo Jones, Ann Smith", 1, true) and f.reservedText:GetText():find("no longer counts", 1, true),
    "told who has it reserved: " .. f.reservedText:GetText())
  -- whoever passed is left alone
  f = open("C4", "Bo Jones")
  press(f, 3)
  hear("JOIN|C4|30")
  check(not LM.rollPopup:IsShown(), "a closed window stays closed")

  -- my reserve is used up when the master looter gives me the item, and stands again after an undo
  W.Book().lists[me] = { at = now, w = { ID }, r = { ID, before } }
  hear("AWARD|" .. mine .. "|" .. ID .. "|4|Raid|" .. LINK)
  check(not R.On(ID), "used up")
  LM.heardRolls, LM.heard = nil, nil
  for i = #undo, 1, -1 do undo[i]() end
end

return "ok"
