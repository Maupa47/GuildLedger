-- Cleanup C4b, Loot: what the loot pack (and Roster's names, guests, Crafts' item card) add to the hub's loot functions,
-- through the real functions, with the whole hub loaded in TOC order. Joined after hub_frames.lua (check, CreateFrame,
-- A, UI) by test_hub_loot.py. Each check uses data or a spy that makes the pack's answer differ from the hub's own, and
-- each spy sits on a table the old wrappers read through too, so the checks held before the steps moved inside.

GetRealmName = GetRealmName or function() return "Realm" end
local serverTime = 0
GetServerTime = function() serverTime = serverTime + 1; return 1796900000 end
time = time or os.time
IsInGroup = IsInGroup or function() return false end
UnitName = UnitName or function() return "Lead" end
UnitFullName = UnitFullName or function() return "Lead", "Realm" end
UnitGUID = UnitGUID or function() return nil end
UnitIsPlayer = UnitIsPlayer or function() return true end
GetGuildRosterInfo = GetGuildRosterInfo or function() return nil end
GetNumGuildMembers = GetNumGuildMembers or function() return 0 end
IsInRaid = IsInRaid or function() return false end
GetNumGroupMembers = GetNumGroupMembers or function() return 0 end
UnitClass = UnitClass or function() return "Mage", "MAGE" end
GetLootMethod = GetLootMethod or function() return "master", 0 end
A.db.raidTracker = A.db.raidTracker or { sessions = {}, attendance = {}, deletedSessions = {}, currentGroupTag = "" }
A.db.points = { config = { startingPoints = 30, cap = 90, itemCost = 30 }, standings = {}, log = {}, appliedOps = {}, appliedCount = 0 }
A.db.lootMaster = A.db.lootMaster or { awardHistory = {} }
A.db.lootHistory = A.db.lootHistory or {}
A.db.cores = A.db.cores or {}
local LP, LS, LA, P, LM, LR = A.LootPack, A.LootScreens, A.LootAlts, A.Points, A.LootMaster, A.LootRule
local W, SR, CM, N = A.Wishlist, A.SoftRes, A.CoreManager, A.Names
check(LP and LS and LA and P and LM and LR and W and SR and CM and N, "the loot modules are loaded")
local function spy(tbl, name, fn)
  local was = tbl[name]
  local calls = {}
  tbl[name] = function(...) calls[#calls + 1] = { ... }; if fn then return fn(...) end end
  return calls, function() tbl[name] = was end
end

-- ── 1. LootPack: one system, one rule, one pool, no lists ──
for _, s in ipairs(A:LootSystemsHere()) do
  check((type(s) == "table" and (s.id or s.key or s[1]) or s) == "dkp", "only dkp is offered")
end
check(A:BaseLootSystem("Team") == "dkp", "every client answers dkp")
check(LR:For("Team").pack, "a raid team's rule is the pack's")
local times = serverTime
check(LR:Night() == nil and serverTime == times, "no night's rule, not even looked for")
check(LR:ExceptionFor({ exceptions = { { on = { cat = "unclaimed" }, to = "de" } } }, { id = 5 }, true) == nil,
  "nobody asked: no automatic destination")
check(LR:ExceptionFor({ exceptions = { { on = { cat = "unclaimed" }, to = "de" } } }, { id = 5 }, false) == nil,
  "an item somebody asked for: the hub's own answer (none here)")
local cfgCalls, undo = spy(CM, "GetLootConfig", function() return { autoAnnounce = false, wishlistOnlyMode = true, x = 1 } end)
local cfg = LM:GetCfg()
check(cfg.autoAnnounce == true and cfg.wishlistOnlyMode == false and cfg.x == 1 and #cfgCalls == 1,
  "the guild's config, with auto-announce on and no wishlist-only mode")
undo()
local pools, undo2 = spy(P, "PoolOf", function() return "Team" end)
check(LM:LootPool() == "" and LM:ActiveCore() == "" and #pools == 0, "the loot master's pool is the guild's")
undo2()
check(P:ActiveCore() == "" and P:PoolOf("Team") == "", "the points' pool is the guild's")
A.db.cores.Team = { members = {} }
local active, undoA = spy(CM, "GetActiveName", function() return "Team" end)
check(A:DefaultLootScope() == "", "the points screen starts on the guild's pool, not the active team's")
undoA()
A.db.cores.Team = nil
check(P:PriceOf("|Hitem:5|h[x]|h", "dkp") == LP.Price(), "one price per item")
check(next(P:ChargeEntry("MS", "Ann-Realm", "x", 5, 50)) == nil, "no cost to enter a roll")
A.db.lootPrios = { [5] = { { name = "Ann" } } }
check(LM:PrioListFor(5) == nil, "no priority list")
local prios, undo3 = spy(LM, "PrioListFor", function() return { { name = "Ann" } } end)
check(LM:ResolvePrioList(5) == nil and #prios == 0, "no priority shortcut")
undo3()
A.db.lootPrios = nil
local interest, undo4 = spy(W, "GetItemInterest", function() return { { name = "Ann", order = 1 } } end)
check(LM:ResolveWishlistCouncil(5) == nil and next(LM:InterestFor(5)) == nil and #interest == 0,
  "no wishlist shortcut, no wishlist rows")
undo4()
check(next(W:GetItemInterest(5)) == nil, "the wishlist gives nothing")
local site = A.SiteLoot
A.SiteLoot = { WishlistOf = function() return { 5 } end, Prios = function() end }
check(W:ListFor("Ann-Realm", "Ann") == nil, "nobody's wishlist")
A.SiteLoot = site
local items, undo5 = spy(SR, "ActiveItems", function() return { [5] = { { name = "Ann" } } } end)
check(next(SR:GetReserves(5)) == nil and #items == 0, "no soft reserves")
undo5()
local shown, undo6 = spy(SR, "GetReservesForDisplay", function() return { { name = "Ann", inRaid = true } } end)
check(next(SR:GetInRaidReserves(5)) == nil and #shown == 0, "no soft reserves in the raid")
undo6()
local said, undo7 = spy(LP, "Command", function() return true end)
SlashCmdList.AMAZINGHUB("wish 5")
check(#said == 1 and said[1][1] == "wish 5", "/amazing asks LootPack first")
undo7()

-- ── 2. The floor names the candidate while a roll is registered ──
local who
local least, undo8 = spy(LP, "Least", function(name) who = name; return 1000 end)
LM.activeLoot = { itemId = 5, link = "|Hitem:5|h[x]|h", told = {} }
LM.rolls = LM.rolls or {}
local rok, rerr = pcall(LM.RegisterRollNow, LM, "Ann Main", "MS", 50)
if not rok then error("RegisterRollNow: " .. tostring(rerr), 0) end
check(#least >= 1 and who == "Ann Main", "the candidate's name reaches the floor")
local answer, f = LR:AnswerFor({ dkp = 5, name = "Bo" }, "MS", LP.Rule())
check(answer == nil and f and f.k == "points", "below the floor: out of the roll")
undo8()
LM.activeLoot = nil

-- ── 3. Names: a first name, the loot table's name box, a guest's points ──
local typed, undo9 = spy(N, "InGroup", function() return "Ann Main" end)
LM:EnterAnswer("ann", nil)
check(#typed == 1 and typed[1][1] == "ann", "Answer for someone: the typed name goes through the group's names")
undo9()
local attached, undo10 = spy(N, "Attach")
local ok, ft = pcall(LM.BuildLootTable, LM)
check(ok and ft and ft.forBox and #attached == 1 and attached[1][1] == ft.forBox, "the loot table's name box gets the list")
undo10()
check(ft.packBankBtn ~= nil, "and the pack's To the guild bank button")
local guest = A.Guest
A.Guest = { Is = function() return true end, DB = function() return { info = { [A.Org.MyKey()] = { pts = 7 } } } end }
local st = LM:Standing()
check(type(st) == "table" and st.points == 7 and st.entry == nil, "a guest sees the points an officer told them")
A.Guest = guest

-- ── 4. The loot table refreshes with the pack's lines and the item card ──
LM.lootTable = ft
ft:Show()
ft.itemRows = {}
local known, undo11 = spy(A.ItemDB, "KnownBy", function() return nil end)
local refreshed, undo12 = spy(LS, "Unclaimed", function() return "" end)
ft.itemRows[1] = CreateFrame("Button"); ft.itemRows[1].item = { link = "|Hitem:5|h[x]|h" }
ft.itemRows[1].state = ft.itemRows[1]:CreateFontString()
local isOfficer = A.IsOfficer
A.IsOfficer = function() return true end
pcall(LM.RefreshRollFrame, LM)
check(ft.itemRows[1].packCard == true, "the loot table's rows open the item card")
undo11(); undo12()
A.IsOfficer = isOfficer
LM.lootTable = nil

-- ── 5. Points: tidy names first, the owner's balance, the raid night, the guests ──
local tidy, undo13 = spy(N, "Tidy", function() return 0 end)
P:Get("Ann-Realm"); P:GetStandings()
check(#tidy == 2, "Points:Get and GetStandings tidy the names first")
undo13()
local owners, undo14 = spy(LP, "Owner", function(k) return k end)
P:Room("Ann-Realm", 5, "raid"); P:WeeklyEarned("Ann-Realm", "raid")
check(#owners == 2 and owners[1][1] == "Ann-Realm" and owners[2][1] == "Ann-Realm",
  "Points:Room and WeeklyEarned read the owner's balance")
undo14()
local on, undo15 = spy(LS, "RaidEndOn")
pcall(P.OnRaidEnd, P, {})
check(#on == 1, "Points:OnRaidEnd switches the raid-night points on first")
undo15()
local later, undo16 = spy(A.Compat, "After")
A.IsOfficer = function() return true end
pcall(P.ApplyEntry, P, { key = "Ann-Realm", delta = 1, name = "Ann" })
check(#later == 1 and later[1][1] == 2, "an officer's applied entry: the guests hear their points 2 seconds later")
A.IsOfficer = isOfficer
undo16()

-- ── 6. The answers and rolls go with the loot history entry (admin, 2026-12-15) ──
do
  local LINK = "|cffa335ee|Hitem:28770::::::::60:::::|h[Nathrezim Mindblade]|h|r"
  local undoA = select(2, spy(LM, "IsMasterLooter", function() return false end))
  local undoB = select(2, spy(LM, "IsFromMasterLooter", function() return true end))
  local undoC = select(2, spy(LM, "ShowRollPopup"))
  local recorded, undoD = spy(A.LootTracker, "RecordMLAward")
  local wasOfficer = A.IsOfficerByName
  A.IsOfficerByName = function() return true end
  local function hear(msg) LM:OnAddonMessage(LM.PREFIX, msg, "RAID", "Mel-Realm") end   -- not this client (Lead)
  hear("ASK|B1|30,-,0,1;MS=r;OS=r")
  hear("ANNOUNCE|" .. LINK .. "|30|28770|0")
  check(LM.heard and LM.heard.sid == "B1", "a raider hears the roll")
  hear("ROLL|B1|Cid|OS|99")
  hear("ROLL|B1|Ann|MS|12")
  hear("ROLL|B1|Bo|MS|87")
  hear("ROLL|ZZ|Eve|MS|100")   -- another roll's
  hear("ROLL|B1|Dan|MS|50")
  hear("ACK|B1|Dan|PASS")   -- answered, then passed
  hear("AWARD|Bo|28770|4|Barrow Deeps|" .. LINK)
  local e = recorded[1] and recorded[1][2]
  check(e and e.player == "Bo" and type(e.rolls) == "table" and #e.rolls == 3, "the award keeps the three answers")
  check(e.rolls[1].n == "Bo" and e.rolls[1].k == "MS" and e.rolls[1].r == 87 and e.rolls[2].n == "Ann"
    and e.rolls[3].n == "Cid" and e.rolls[3].k == "OS", "main spec first, then the roll")
  local lines = LS.RollLines(e)
  check(lines[1] == "Bo, main spec, 87 (won)" and lines[3] == "Cid, off spec, 99", "the lines: " .. tostring(lines[1]))
  check(LS.RollLines({ player = "Bo" }) == nil, "no rolls kept: no lines (the item card opens)")
  hear("AWARD|Bo|28770|4|Barrow Deeps|" .. LINK)
  check(recorded[2] and recorded[2][2].rolls == nil, "one award per roll")
  -- the loot master's own: its rows in the order the rule put them
  LM.activeLoot = { link = LINK, sortedResults = { { name = "Bo", rollType = "MS", roll = 87 }, { name = "Ann", rollType = "MS", roll = 12 } } }
  local own = LM:OwnRollsFor(LINK)
  check(#own == 2 and own[1].n == "Bo" and own[2].r == 12 and LM:OwnRollsFor("other") == nil, "the loot master keeps its sorted rows")
  LM.activeLoot = nil
  A.IsOfficerByName = wasOfficer
  undoA(); undoB(); undoC(); undoD()
end

return "ok"
