-- Admin, 2026-12-31: guests' soft reserves from softres.it (GuestReserves.lua), what is still to hand over (HandOver.lua),
-- the window of both (LootDesk.lua), and who reserved or wishes for an item on its tooltip (WishTips.lua). On the whole hub
-- loaded in TOC order, joined after hub_frames.lua (check, CreateFrame, A, UI) by test_hub_loot_desk.py, which puts a
-- made-up export before it (EXPORT, EXPORT_OBJECTS). Synthetic names only.
GetRealmName = GetRealmName or function() return "Realm" end
local now = 1799190000 + 7200
GetServerTime = function() return now end
GetTime = function() return now end
IsInGroup = function() return true end
IsInRaid = function() return true end
GetNumGuildMembers = GetNumGuildMembers or function() return 0 end
UnitName = UnitName or function() return "Lead" end
UnitClass = UnitClass or function() return "Mage", "MAGE" end
UnitFullName = UnitFullName or function() return "Lead", "Realm" end
GetInstanceInfo = GetInstanceInfo or function() return "Barrow Deeps", "raid", 0, "", 0, 0, false, 0 end
PlaySound = PlaySound or function() end
C_Timer = C_Timer or {}
C_Timer.After = function() end
C_Timer.NewTimer = function(s, fn) return { s = s, fn = fn, Cancel = function() end } end
C_Timer.NewTicker = function() return { Cancel = function() end } end
local LM, LP, LV, R, W, P = A.LootMaster, A.LootPack, A.LootReserves, A.Reserves, A.Wishes, A.Points
local GR, HO, WT, LD = A.GuestReserves, A.HandOver, A.WishTips, A.LootDesk
A.db.lootHistory, A.db.lootMaster = {}, { awardHistory = {} }
A.db.cores = A.db.cores or {}
A.db.raidTracker = A.db.raidTracker or { sessions = {}, attendance = {}, deletedSessions = {}, currentGroupTag = "" }
A.db.points = { mode = "dkp", config = { startingPoints = 30, cap = 90, itemCost = 30 }, standings = {}, log = {}, appliedOps = {}, appliedCount = 0 }
A.db.settings.packLoot = 1
A.SyncService.Publish = function() return "id" end
A.IsOfficer = function() return true end
local people = {}
for _, r in ipairs({ { "Lead", "MAGE" }, { "Ann Smith", "MAGE" }, { "Kim Storm", "PRIEST" } }) do
  people[A:GetPlayerKey(r[1])] = { name = r[1], class = r[2] }
end
A.Org.Roster = function() return people end
local raid = { "Lead", "Ann Smith", "Kim Vale", "Ora Finch", "Tam Reed", "Tam Moor" }
GetNumGroupMembers = function() return #raid end
A.Compat.UnitIdentity = function(u) return raid[tonumber(u:match("%d+$"))] end
LM.RaidRollerName = function(_, n) return n end
local function state(name)
  for _, r in ipairs(GR.Rows()) do if r.guest.name == name then return r.state, r.as, r.guest end end
end

-- ── 1. The export ──
local ok, why = GR.Import("this is no export")
check(not ok and why and not GR.Sheet(), "nonsense: a reason, no sheet")
ok, why = GR.Import(EXPORT)
check(ok, "the Gargul string: " .. tostring(why))
check(#GR.Sheet().guests == 5, "everybody once: " .. #GR.Sheet().guests)
check(GR.Sheet().till == RAID_START + GR.AFTER, "until 12 hours after the raid's start")
check(state("kim vale") == "raid" and select(2, state("kim vale")) == "Kim Vale", "found without the capitals, beside a member called Kim")
check(state("Ann Smith") == "member", "a member: the wishlist counts")
check(state("Tam") == "unclear", "two called Tam in the raid: nobody guesses")
check(state("Orra Finch") == "away", "a typo is not found")
local free = GR.Free()
check(#free == 3 and free[1] == "Ora Finch", "who an unknown name can be: guests in the raid, no members: " .. table.concat(free, ","))
check(#select(3, state("kim vale")).items == 2 and select(3, state("kim vale")).over == 1, "two a raid, as for members")

local first = select(3, state("kim vale")).items[1]
local function names(item) return table.concat(LV.Names(LM, item), ",") end
check(names(first) == "Kim Vale", "one guest goes first on it: " .. names(first))
GR.Assign(select(3, state("Orra Finch")), "Ora Finch")
check(state("Orra Finch") == "raid" and names(first) == "Kim Vale,Ora Finch", "the master looter said who it is: " .. names(first))
-- a member's own reserve and the guests' together
W.Book().lists[A:GetPlayerKey("Ann Smith")] = { at = now, w = { first }, r = { first, now - 7200 } }
check(names(first) == "Ann Smith,Kim Vale,Ora Finch", "with the members': " .. names(first))
-- the tooltip
WT.Forget()
local reserved, wished = WT.Lines(first)
check(reserved:find("Ann Smith", 1, true) and reserved:find("Kim Vale (guest)", 1, true) and not wished, "the tooltip: " .. tostring(reserved))
W.Book().lists[A:GetPlayerKey("Kim Storm")] = { at = now, w = { first } }
WT.Forget()
check(select(2, WT.Lines(first)):find("Kim Storm", 1, true), "and who only wishes for it")
check(WT.Lines(1) == nil, "nothing on other items")

-- won, taken back, imported again
LV.Awarded("Kim Vale", first)
check(names(first) == "Ann Smith,Ora Finch", "used up: " .. names(first))
check(GR.Import(EXPORT) and names(first) == "Ann Smith,Ora Finch", "the same sheet again: what was won and who is who stays: " .. names(first))
LV.TakenBack("Kim Vale", first)
check(names(first) == "Ann Smith,Kim Vale,Ora Finch", "taken back: it stands again")

-- the raid's chat, by the click that opens the roll
local chat, addon = {}, {}
local sayWas, sendWas = LM.SafeSendChat, LM.SafeSendAddon
LM.SafeSendChat = function(_, m, c) chat[#chat + 1] = c .. ":" .. m end
LM.SafeSendAddon = function(_, _, m) addon[#addon + 1] = m end
LM.activeLoot = { sid = "A1", itemId = first }
LV.Open(LM); LV.Tell(LM)
check(addon[1] == "RES|A1|Ann Smith,Kim Vale,Ora Finch", "the addons: " .. addon[1])
check(#chat == 1 and chat[1]:find("^RAID:%[Reserved%] Kim Vale, Ora Finch: you reserved this on softres.it, type /roll"), "only the guests are told: " .. tostring(chat[1]))
LM.activeLoot, LM.SafeSendChat, LM.SafeSendAddon = nil, sayWas, sendWas

-- switched off, not started, too old, no officer
A.db.points.config.packReserves = 0
check(names(first) == "", "the officers' switch counts for guests too")
A.db.points.config.packReserves = nil
now = RAID_START + GR.AFTER + 1
check(not GR.Sheet(), "an old sheet does not count for the next raid")
now = 1799190000 + 7200
A.IsOfficer = function() return false end
check(not GR.Import(EXPORT), "members cannot import")
A.IsOfficer = function() return true end

-- the other shapes: items as { id = }, the CSV with and without named columns
check(GR.Import(EXPORT_OBJECTS) and select(3, state("Kim Vale")).items[1] == first, "items as objects")
check(GR.Sheet().till == now + GR.KEEP, "no start in it: 48 hours")
check(GR.Import('Item,ItemId,From,Name,Class\n"Sword, Long",' .. first .. ',Boss,Kim Vale,Rogue\n') and state("Kim Vale") == "raid", "a CSV with named columns")
check(GR.Import("ItemId,Name,Class,Note,Plus\n" .. first .. ",Kim Vale,Rogue,,0") and names(first):find("Kim Vale", 1, true), "the short CSV")

-- ── 2. Still to hand over ──
A.db.handOver = { { player = "Ann Smith", link = "[Old]", itemId = 5, timestamp = now - HO.KEEP - 1 }, "damaged",
  { player = "Ann Smith", link = "[A]", itemId = 7, timestamp = now - 1500 }, { player = "Kim Vale", link = "[B]", itemId = 7, timestamp = now - 60 } }
LM.pendingTrades = HO.Load()
check(#LM.pendingTrades == 2 and A.db.handOver == LM.pendingTrades, "kept over a /reload, without the old and the damaged ones")
LM:QueueForTrade("Ora Finch", "[C]", 9)
check(#A.db.handOver == 3, "a new award is saved at once")
A.Compat.BagIDs = function() return { 0 } end
A.Compat.GetContainerNumSlots = function() return 2 end
A.Compat.GetContainerItemInfo = function() return { itemID = 7, isBound = true } end
A.Compat.TradeTimeLeft = function(_, slot) return "timed", slot == 1 and 5700 or 600 end
local list = HO.List()
check(list[1].text == "10 min left" and list[1].urgent and list[2].text == "1 h 35 min left" and not list[2].urgent, "the most urgent first: " .. list[1].text .. ", " .. list[2].text)
check(list[3].entry.link == "[C]" and list[3].text == "not in your bags", "one that is not here: " .. list[3].text)
A.Compat.TradeTimeLeft = function() return nil end
list = HO.List()
check(list[1].entry.link == "[A]" and list[1].text == "given 25 min ago", "a client that does not tell: " .. list[1].text)
LM.pendingTrades[1].by = "Somebody Else"
check(#HO.List() == 2, "another character's items are not in these bags")
LM.pendingTrades[1].by = nil

-- ── 3. The window ──
local f = LD.Show()
check(f and f:IsShown(), "opens")
f.Refresh()
HO.Done(LM.pendingTrades[1])
check(#A.db.handOver == 2, "Done takes it off")
f.Refresh()
f:Hide()
check(LP.Command("softres") and f:IsShown(), "/amazing softres opens it, also for a loot master who is no officer")
f:Hide()
A.IsOfficer = function() return false end
check(LD.Show() == nil, "not for members")
return "ok"
