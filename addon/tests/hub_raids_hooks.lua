-- Cleanup C4b, Raids and Roster: what the raid organisation, the raid fixes and Roster's join dates, chat tag and names
-- add to the hub's functions, through the real functions, with the whole hub loaded in TOC order. Joined after
-- hub_frames.lua (check, CreateFrame, A, UI) by test_hub_raids.py. Each spy sits on a table the old wrappers read
-- through too, so the checks held before the steps moved inside (except where a line says "new").

GetRealmName = GetRealmName or function() return "Realm" end
GetServerTime = GetServerTime or function() return 1796900000 end
time = time or os.time
local unitName = { "Ann", "Brook" }
UnitName = function() return unitName[1], unitName[2] end
UnitFullName = UnitFullName or function() return "Lead", "Realm" end
UnitClass = UnitClass or function() return "Mage", "MAGE" end
UnitGUID = UnitGUID or function() return nil end
UnitIsPlayer = UnitIsPlayer or function() return true end
UnitIsUnit = UnitIsUnit or function() return false end
GetNumGuildMembers = GetNumGuildMembers or function() return 0 end
GetGuildRosterInfo = GetGuildRosterInfo or function() return nil end
C_Timer = C_Timer or { After = function() end, NewTicker = function() return { Cancel = function() end } end }
local function spy(tbl, name, fn)
  local was = tbl[name]
  local calls = {}
  tbl[name] = function(...) calls[#calls + 1] = { ... }; if fn then return fn(...) end end
  return calls, function() tbl[name] = was end
end
local Compat, LM, Org = A.Compat, A.LootMaster, A.Org

-- ── 1. Raid fixes: a secret tooltip answer is no answer; loot trades by the whole name ──
local secret, undo = spy(Compat, "IsSecret", function(...) return select("#", ...) == 2 and select(2, ...) == "SECRET" end)
local tip = { GetItem = function() return "Sword", "SECRET" end, GetSpell = function() return "Bolt", "SECRET" end,
  GetUnit = function() return "Ann", "SECRET" end }
check(Compat.TooltipItem(tip) == nil and Compat.TooltipSpell(tip) == nil and Compat.TooltipUnit(tip) == nil,
  "a secret item, spell or unit in a tooltip is no answer")
tip.GetItem = function() return "Sword", "|Hitem:5|h" end
local n, l, extra = Compat.TooltipItem(tip)
check(n == "Sword" and l == "|Hitem:5|h" and extra == nil, "a readable one is the name and the link")
undo()
local has = A.Client.has.surnames
A.Client.has.surnames = true
check(Compat.TradePartner() == "Ann Brook", "new: the trade partner's whole name, on a client with surnames")
A.Client.has.surnames = has
LM.packTradeWith = "Somebody"
LM.pendingTrades = {}
unitName = { nil, nil }
LM:OnTradeShow()
check(LM.packTradeWith == nil, "a trade with nobody known: no winner")
LM.packTradeWith = "Ann Brook"
LM.pendingTrades = { { player = "Ann Brook", itemId = 5, link = "[Sword]" } }
local links, undo2 = spy(Compat, "TradeItemLinks", function() return { "|Hitem:5:|h" } end)
LM:OnTradeAcceptUpdate(1, 1)
check(#LM.pendingTrades == 0, "both accepted: the item handed over is delivered")
undo2()
unitName = { "Ann", "Brook" }

-- ── 2. Roster: join dates from GuildLedger, role icons, the whole name ──
local MH = A.MemberHistory
local fromLedger, undo3 = spy(A.PackJoined, "FromLedger", function() return 1000 end)
local mate = A.IsGuildmate
A.IsGuildmate = function() return true end
local t, est = MH:JoinedAt("Nobody-Realm")
check(t == 1000 and est == true and #fromLedger == 1, "no join known: GuildLedger's date, marked as estimated")
A.IsGuildmate = mate
undo3()
local on, undo4 = spy(A.ChatTag, "RoleIconsOn", function() return true end)
local icons, undo5 = spy(A.ChatTag, "RolePrefix", function() return "[T]" end)
local prefix = A.ChatTweaks:_BuildPrefix({ fullKey = "Ann Brook-Realm", level = 60 }, {})
check(type(prefix) == "string" and prefix:sub(1, 3) == "[T]", "the role icons come first in a guild chat line")
undo4(); undo5()
A.Client.has.surnames = true
check(Compat.UnitIdentity("party1") == "Ann Brook", "a group member's whole name, never a realm")
A.Client.has.surnames = has

-- ── 3. The raid organisation in the hub's member data and answers ──
local outgoing, undo6 = spy(Org, "Outgoing", function() return { s = 1 } end)
A.db.myData = A.db.myData or { name = "Lead", class = "MAGE", level = 60 }
local ok, data = pcall(A.DataCollector.GetBroadcastData, A.DataCollector)
check(ok and type(data) == "table" and type(data.org) == "table" and data.org.s == 1, "my sign-ups ride in my member data")
undo6()
local own, undo7 = spy(Org, "ReceiveOwn")
A.db.members = A.db.members or {}
local sent = { name = "Ann Brook", class = "MAGE", level = 60, org = { s = 2 } }
pcall(A.DataCollector.StoreReceivedData, A.DataCollector, "Ann Brook-Realm", sent)
check(sent.org == nil and #own == 1 and own[1][1] == "Ann Brook-Realm" and own[1][2].s == 2,
  "a member's sign-ups go to the organisation, the rest to the hub")
undo7()
local later, undo8 = spy(Compat, "After")
local officer = A.IsOfficer
A.IsOfficer = function() return true end
A.CommSystem:_Answer()
local relay
for _, c in ipairs(later) do if type(c[1]) == "number" and c[1] >= 9 and c[1] <= 11 then relay = true end end
check(relay, "an officer answering also sends the relay and digest about 10 seconds later")
A.IsOfficer = officer
undo8()
local hide, undo9 = spy(A, "OrgHideEvent", function() return true end)
A.db.calendar = A.db.calendar or {}
local events = A.Calendar.GetEvents
A.Calendar.GetEvents = function() return { { id = "e1", when = 1796990000 } } end
check(#A.Calendar:GetUpcoming() == 0 and #hide == 1, "the upcoming list leaves out what the organisation hides")
A.Calendar.GetEvents = events
undo9()
local lead, undo10 = spy(Compat, "IsLeaderOrAssist", function() return false end)
local can, why = A.CompanionImport:CanInvite({ amzOrg = true, members = {} })
check(can == false and type(why) == "string" and why:find("leader or an assistant", 1, true), "only a leader or assistant invites")
undo10()

return "ok"
