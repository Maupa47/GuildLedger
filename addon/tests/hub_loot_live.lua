-- Admin, 2026-12-20: everybody sees the rolls (the raider's roll popup lists every answer live and stays open after
-- the player's own; an item's card lists the times it was given out, each opening who rolled what) and the calendar
-- starts on Monday. On the whole hub loaded in TOC order, joined after hub_frames.lua (check, CreateFrame, A, UI) by
-- test_hub_loot.py. Synthetic names only.

GetRealmName = GetRealmName or function() return "Realm" end
GetServerTime = GetServerTime or function() return 1796900000 end
time = time or os.time
IsInGroup = IsInGroup or function() return false end
IsInRaid = IsInRaid or function() return true end
UnitName = UnitName or function() return "Lead" end
GetLootMethod = GetLootMethod or function() return "master", 0 end
PlaySound = PlaySound or function() end
GetNumGuildMembers = GetNumGuildMembers or function() return 0 end
GetGuildRosterInfo = GetGuildRosterInfo or function() return nil end
local ticks = {}
C_Timer = C_Timer or {}
C_Timer.After = C_Timer.After or function() end
C_Timer.NewTicker = function(_, fn) local t = { fn = fn, Cancel = function(self) self.cancelled = true end }
  ticks[#ticks + 1] = t; return t end
A.db.lootHistory = A.db.lootHistory or {}
A.db.calendar = A.db.calendar or { events = {} }
local LM, LS, K = A.LootMaster, A.LootScreens, A.ItemCard
check(LM and LS and LS.LiveLines and K, "the loot modules are loaded")
local function spy(tbl, name, fn)
  local was, calls = tbl[name], {}
  tbl[name] = function(...) calls[#calls + 1] = { ... }; if fn then return fn(...) end end
  return calls, function() tbl[name] = was end
end
local LINK = "|cffa335ee|Hitem:28770::::::::60:::::|h[Nathrezim Mindblade]|h|r"

-- ── 1. The lines (pure) ──
do
  local l = LS.LiveLines({})
  check(#l == 1 and l[1] == "No answers yet.", "no answers yet")
  local list = {}
  for i = 1, 12 do list[i] = { n = "P" .. i, k = "MS", r = 100 - i } end
  list[3].k, list[3].r = "BIS", nil
  l = LS.LiveLines(list, { BIS = "Best in slot" }, function(n) return n == "P2" end)
  check(l[1] == "1. P1, main spec, 99" and l[3] == "3. P3, Best in slot", "numbered, answer in words, roll: " .. l[1] .. " / " .. l[3])
  check(l[2]:find("^|cff") and l[2]:find("2. P2, main spec, 98", 1, true), "the player's own row in green")
  check(#l == LS.LIVE_LINES + 1 and l[#l] == "and 2 more", "at most ten, then how many more: " .. l[#l])
end

-- ── 2. The raider's popup: the answers as the loot master's addon echoes them ──
do
  local undoA = select(2, spy(LM, "IsMasterLooter", function() return false end))
  local undoB = select(2, spy(LM, "IsFromMasterLooter", function() return true end))
  local sentA, undoS = spy(LM, "SendAnswer")
  local function hear(msg) LM:OnAddonMessage(LM.PREFIX, msg, "RAID", "Mel-Realm") end   -- not this client (Lead)
  hear("ASK|C1|30,-,0,1;MS=r;OS=r")
  hear("ANNOUNCE|" .. LINK .. "|30|28770|0")
  local f = LM.rollPopup
  check(f and f.liveRolls and f.liveRolls:GetText() == "No answers yet.", "the popup lists the answers: none yet")
  check(type(f.liveBase) == "number" and f.liveBase > 0, "and knows its height without them")
  local height
  f.SetHeight = function(_, h) height = h end
  hear("ROLL|C1|Cid|OS|99")
  hear("ROLL|C1|Ann|MS|12")
  hear("ROLL|C1|Bo|MS|87")
  hear("ROLL|ZZ|Eve|MS|100")   -- another roll's
  check(f.liveRolls:GetText() == "1. Bo, main spec, 87\n2. Ann, main spec, 12\n3. Cid, off spec, 99",
    "main spec first, then the higher roll: " .. tostring(f.liveRolls:GetText()))
  check(height == f.liveBase + 3 * LS.LIVE_LINE_H, "the popup grows by a line an answer")
  hear("ACK|C1|Ann|PASS")
  check(f.liveRolls:GetText() == "1. Bo, main spec, 87\n2. Cid, off spec, 99", "a pass after an answer leaves the list")
  -- the player answers: it goes, the popup stays, its buttons off
  local off = 0
  for _, b in ipairs(f.answerButtons) do b.Disable = function() off = off + 1 end end
  f.answerButtons[1]:GetScript("OnClick")(f.answerButtons[1])
  check(#sentA == 1 and sentA[1][2] == "MS" and f:IsShown() and off == #f.answerButtons and off == 3,
    "an answer is sent and the popup stays, its three buttons off")
  hear("ROLL|C1|Lead|MS|40")
  check(f.liveRolls:GetText():find("2. Lead, main spec, 40", 1, true) and f.liveRolls:GetText():find("|cff", 1, true),
    "the player's own roll shows, in green")
  -- the time runs out: with answers listed the popup stays, says so, and stops its clock
  local t = ticks[#ticks]
  for _ = 1, 400 do if t.cancelled then break end t.fn() end
  check(t.cancelled and f:IsShown(), "at the end of the time it stays with the answers")
  -- a roll nobody answered closes at the end of its time, as before
  hear("ASK|C2|30,-,0,1;MS=r;OS=r")
  hear("ANNOUNCE|" .. LINK .. "|30|28770|0")
  local g = LM.rollPopup
  check(g ~= f and not f:IsShown(), "the next item replaces the popup")
  local t2 = ticks[#ticks]
  for _ = 1, 400 do if not g:IsShown() then break end t2.fn() end
  check(not g:IsShown(), "with no answers it closes at the end of its time")
  -- a loot master from before (no buttons, /roll): no list
  hear("ANNOUNCE|" .. LINK .. "|30|28770|0")
  check(LM.rollPopup.liveRolls == nil, "the /roll popup has no list (a /roll has no echo)")
  LM.rollPopup:Hide()
  LM.heardRolls, LM.heard = nil, nil
  undoA(); undoB(); undoS()
end

-- ── 3. The item card: the times the item was given out, each opening its rolls ──
do
  local hist = A.db.lootHistory
  local saved = {}
  for i, e in ipairs(hist) do saved[i] = e end
  for i = #hist, 1, -1 do hist[i] = nil end
  for i = 1, 7 do
    hist[#hist + 1] = { itemLink = LINK, player = "P" .. i, timestamp = 1796900000 - i * 86400,
      rolls = i == 2 and { { n = "P2", k = "MS", r = 50 }, { n = "Q", k = "OS", r = 70 } } or nil }
  end
  hist[#hist + 1] = { itemLink = "|cffa335ee|Hitem:99::::::::60:::::|h[Other]|h|r", player = "Z", timestamp = 1 }
  local list, n = LS.DropsOf(28770)
  check(#list == LS.DROPS_SHOWN and n == 7 and list[1].player == "P1", "the newest five of seven, newest first")
  check(LS.DropLine(list[2]):find("^P2, .+ %(2 answered%)$") and LS.DropLine(list[1]):find("^P1, [^(]+$"), "a drop in words: " .. LS.DropLine(list[2]))
  check(not K.Text(28770, true):find("WON BY", 1, true) and K.Text(28770):find("WON BY", 1, true),
    "the card's text leaves WON BY to the lines it draws")
  check(select(2, LS.DropsOf(12345)) == 0, "an item never given out: none")
  local shown, undoR = spy(LS, "ShowRolls")
  K.Show(28770)
  local card = K.frame
  check(card.dropsHead:IsShown() and card.drops[5]:IsShown() and card.drops[5].text:GetText():find("2 more in Loot > History", 1, true),
    "the card lists them, the last line saying how many more: " .. tostring(card.drops[5].text:GetText()))
  card.drops[2]:GetScript("OnClick")(card.drops[2])
  check(#shown == 1 and shown[1][1] == list[2], "a click on a drop shows who rolled what")
  K.Show(12345)
  check(not card.dropsHead:IsShown() and not card.drops[1]:IsShown(), "an item never given out: no section")
  card:Hide()
  undoR()
  for i = #hist, 1, -1 do hist[i] = nil end
  for i, e in ipairs(saved) do hist[i] = e end
end

-- ── 4. The calendar starts on Monday ──
do
  local panel = CreateFrame("Frame", nil, UIParent)
  local ok, err = pcall(A.CreateCalendarSub, A, panel)
  check(ok, "the calendar builds: " .. tostring(err))
  local f
  for _, kid in ipairs(panel.kids) do if kid.wdFS then f = kid end end
  f = f or panel
  check(f.wdFS and f.wdFS[1].text == A.L["Mon"] and f.wdFS[7].text == A.L["Sun"], "Monday first, Sunday last: "
    .. tostring(f.wdFS and f.wdFS[1].text))
  -- March 2026 begins on a Sunday: six empty cells, the 1st in the last column; June 2026 on a Monday: the first
  f.viewYear, f.viewMonth = 2026, 3
  ok, err = pcall(f.Render)
  check(ok, "the month draws: " .. tostring(err))
  check(f.cells[7].dayFS.text == 1, "March 2026: the 1st is a Sunday, in the last column")
  check(f.cells[6].dayFS.text == "", "with six empty cells before it")
  f.viewYear, f.viewMonth = 2026, 6
  f.Render()
  check(f.cells[1].dayFS.text == 1, "June 2026: the 1st is a Monday, in the first column")
end

return "ok"
