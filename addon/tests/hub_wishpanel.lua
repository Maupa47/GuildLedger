-- The wishlist screen (Features/Wishes/WishPanel.lua) on the whole hub: search, filters, who reserved what. After hub_frames.lua, by test_hub_wishes.py.

GetRealmName = GetRealmName or function() return "Realm" end
GetServerTime = GetServerTime or function() return 1796900000 end
time = time or os.time
IsInGroup = IsInGroup or function() return false end
IsInRaid = IsInRaid or function() return true end
UnitName = UnitName or function() return "Lead" end
GetLootMethod = GetLootMethod or function() return "master", 0 end
PlaySound = PlaySound or function() end
GetNumGroupMembers = GetNumGroupMembers or function() return 0 end
UnitClass = UnitClass or function() return "Mage", "MAGE" end
UnitGUID = UnitGUID or function() return nil end
UnitIsPlayer = UnitIsPlayer or function() return true end
UnitFullName = UnitFullName or function() return "Lead", "Realm" end
GetNumGuildMembers = GetNumGuildMembers or function() return 0 end
GetGuildRosterInfo = GetGuildRosterInfo or function() return nil end
FauxScrollFrame_Update = FauxScrollFrame_Update or function() end
FauxScrollFrame_GetOffset = FauxScrollFrame_GetOffset or function() return 0 end
FauxScrollFrame_OnVerticalScroll = FauxScrollFrame_OnVerticalScroll or function() end
local ticks = {}
C_Timer = C_Timer or {}
C_Timer.After = C_Timer.After or function() end
C_Timer.NewTicker = function(_, fn) local t = { fn = fn, Cancel = function(self) self.cancelled = true end }
  ticks[#ticks + 1] = t; return t end
A.db.lootHistory = A.db.lootHistory or {}
A.db.calendar = A.db.calendar or { events = {} }
A.db.points = A.db.points or { config = { startingPoints = 30, cap = 90, itemCost = 30 }, standings = {}, log = {}, appliedOps = {}, appliedCount = 0 }
A.db.lootMaster = A.db.lootMaster or { awardHistory = {} }
A.db.raidTracker = A.db.raidTracker or { sessions = {}, attendance = {}, deletedSessions = {}, currentGroupTag = "" }
A.db.cores = A.db.cores or {}

A.IsOfficer = function() return true end
local W, R = A.Wishes, A.Reserves
local ME = A:GetPlayerKey(A.Compat.PlayerName())
local roster = { [ME] = { class = "MAGE" }, ["Ann-Realm"] = { class = "MAGE" }, ["Bo-Realm"] = { class = "WARRIOR" } }
A.Org.Roster = function() return roster end
local raids, now = W.Raids(), GetServerTime()
check(#raids >= 2, "raids")
-- one cloth and one plate item of the first raid, one item of the last
local cloth, plate
for _, raid in ipairs(raids) do for _, b in ipairs(raid.bosses) do for _, i in ipairs(b.items) do
  local f = A.ItemDB.Facts(i)
  if f.kind == "cloth" and f.slot == "chest" then cloth = cloth or i end
  if f.kind == "plate" and f.slot == "chest" then plate = plate or i end
end end end
check(cloth and plate, "a robe and a plate chest")
W.Book().lists = { [ME] = { at = now, w = { cloth, plate }, r = {} }, ["Ann-Realm"] = { at = now, w = { cloth }, r = { cloth, now } },
  ["Bo-Realm"] = { at = now, w = { plate, cloth }, r = { plate, now } } }
local p = CreateFrame("Frame")
A.CreateWishPanel(A, p)
local s = p.state
local function row(id) p.Draw(); for _, r in ipairs(p.items) do if r.item == id then return r end end end
local function names() p.Draw(); local o = {}; for i, r in ipairs(p.entries) do o[i] = r.item or r.text end; return table.concat(o, ",") end

check(#row(cloth).who == 3 and #row(cloth).who.held == 1 and row(cloth).who.held[1].name == "Ann", "three wish, Ann reserved it")
s.same = true
check(#row(cloth).who == 2 and #row(plate).who == 1 and #row(plate).who.held == 0, "my class only: two mages, and the warrior's reserve is not told")
s.same, s.wear = false, true
check(row(cloth) and not row(plate), "what a mage can wear")
-- a list has its own two filters (admin, 2027-01-01)
check(#p.entries == 2, "my own list stays whole")
s.listSlot = "chest"
check(#p.entries == 2 and names():find(tostring(cloth)), "both are chests")
s.listSlot = "neck"
check(names() == "" and p.title:GetText() == "0 of 2 shown", "by slot: " .. p.title:GetText())
s.listSlot, s.listRaid = "", raids[1].id
check(names():find(tostring(cloth)) and p.title:GetText() == "2 of 2 shown, 0 of 2 reserved", "by raid: " .. p.title:GetText())
s.listRaid = raids[#raids].id
check(names() == "" and row(cloth), "another raid: the left side stays")
s.listRaid = ""
s.view, s.key = "one", "Bo-Realm"
check(row(plate) and names() == plate .. "," .. cloth, "the warrior's list, for the warrior: the reserved one first")
s.view, s.wear = "mine", false
s.slot = "neck"
p.Draw()
check(#p.items > 0 and #p.entries == 2, "necklaces, and my list as it was")
for _, r in ipairs(p.items) do check(not r.item or A.ItemDB.Facts(r.item).slot == "neck", "only those") end
s.slot, s.raid = "", raids[1].id
local last = raids[#raids]
local far = last.bosses[1].items[1]
s.query = A.ItemDB.Facts(far).name
check(row(far) and p.items[1].head == last.name .. ": " .. last.bosses[1].name, "the search looks in the other raids and says where")
s.query, s.view, s.item = "", "item", cloth
check(names() == "Ann,Bo," .. (ME:match("^([^-]+)")) or names():find("^Ann,"), "who reserved it first: " .. names())
return "ok"
