-- Admin, 2026-12-31: the wishlist takes the place of Loot > Items, and guests have one too (Features/Wishes/GuestWishes.lua).
-- On the whole hub loaded in TOC order, joined after hub_frames.lua (check, CreateFrame, A, UI) by test_hub_wishes.py. One
-- client plays both sides: as a guest its messages are caught, as a member it hears them. Synthetic names only.
GetRealmName = GetRealmName or function() return "Realm" end
local now = 1799200000 + 7200     -- after 6 January 2027
GetServerTime = function() return now end
GetTime = function() return now end
UnitFullName = UnitFullName or function() return UnitName("player"), "Realm" end
UnitLevel = function() return 60 end
UnitGUID = UnitGUID or function() return nil end
GetGuildRosterInfo = GetGuildRosterInfo or function() return nil end
GetNumGuildMembers = GetNumGuildMembers or function() return 0 end
local class = "MAGE"
UnitClass = function() return class, class end
local size = 0
IsInGroup = function() return size > 0 end
IsInRaid = function() return size > 0 end
GetNumGroupMembers = function() return size end
C_Timer = { After = function() end, NewTimer = function() return { Cancel = function() end } end,
  NewTicker = function() return { Cancel = function() end } end }
FauxScrollFrame_Update = FauxScrollFrame_Update or function() end
FauxScrollFrame_GetOffset = FauxScrollFrame_GetOffset or function() return 0 end
FauxScrollFrame_OnVerticalScroll = FauxScrollFrame_OnVerticalScroll or function() end
PlaySound = PlaySound or function() end
AmazingHubDB = AmazingHubDB or {}
A.db.lootHistory = A.db.lootHistory or {}
A.db.lootMaster = A.db.lootMaster or { awardHistory = {} }
local W, R, G, C, GR, LV, LM = A.Wishes, A.Reserves, A.Guest, A.Compat, A.GuestReserves, A.LootReserves, A.LootMaster
A.db.settings.packLoot = 1
A.db.points = { mode = "dkp", config = {}, standings = {}, log = {}, appliedOps = {}, appliedCount = 0 }
A.db.raidTracker = A.db.raidTracker or { sessions = {}, attendance = {}, deletedSessions = {}, currentGroupTag = "" }
A.db.cores = A.db.cores or {}
A.SyncService.Publish = function() error("a guest says nothing to a guild", 0) end
local guildName = GetGuildInfo
local wire = {}
C.SendAddonMessage = function(p, m, ch) wire[#wire + 1] = { p, m, ch } end
C.After = function() end
local people, accounts = {}, {}
A.Org.Roster = function() return people end
local function player(name, cls, guest)
  class = cls
  UnitName = function() return name end
  C.PlayerName = function() return name end
  if guest then
    IsInGuild = function() return false end
    people = {}
    accounts[name] = accounts[name] or {}
    AmazingHubDB.packGuest = accounts[name]
  else
    IsInGuild = function() return true end
    GetGuildInfo = guildName
    people = { [A:GetPlayerKey("Lead")] = { class = "MAGE" }, [A:GetPlayerKey("Ann Brook")] = { class = "PRIEST" } }
  end
end
local function deliver(from, channel)
  local msgs = wire
  wire = {}
  for _, m in ipairs(msgs) do
    check(m[1] == G.PREFIX and m[3] == "RAID", "the guests' prefix, into the group: " .. m[3])
    G.OnAddonMessage(m[1], m[2], channel or m[3], from .. "-Realm")
  end
  return #msgs
end
A.IsOfficer = function() return false end
player("Lead", "MAGE")
local raids = W.Raids()
local first, second, third = raids[1].bosses[1].items[1], nil, nil
for _, b in ipairs(raids[1].bosses) do for _, i in ipairs(b.items) do
  if i ~= first and not second then second = i elseif i ~= first and i ~= second then third = third or i end
end end
check(first and second and third, "three items")

-- 1. A guest's own list, in the guest's data
player("Gil Vale", "ROGUE", true)
check(G.Is() and W.Book() == AmazingHubDB.packGuest.wishBook, "a guest's list lies apart from any guild's")
check(W.Add(first) and W.Add(second) and W.Add(third), "wishes")
check(R.Set(first, true) and R.Set(second, true), "two reserved")
check(R.Set(third, true) == false, "not three")
check(R.Mark(first) == "You reserved this item" and R.Mark(third) == "On your wishlist", "the roll window says it")
local GIL = W.MyKey()
check(W.SendMine() == false and #wire == 0, "alone: nobody to tell")
now = now + 10
check(W.Ask() == false and W.FromWebsite({}) == 0, "no question to the guild")

-- 2. Into the group: at once when joining, again only for who came since
size = 5
check(W.GuestTick() and #wire > 0 and #wire <= 4, "a new group hears it: " .. #wire)
local sent = wire
check(not W.GuestTick(), "once")
size = 9
check(not W.GuestTick(), "somebody joins: not at once")
now = now + W.GUEST_GAP
check(W.GuestTick(), "but within five minutes")
now = now + 5000
check(not W.GuestTick(), "nothing new: quiet")
C.InChatLockdown = function() return true end
size = 12
check(not W.GuestTick(), "never in a lockdown")
C.InChatLockdown = function() return false end
check(W.GuestTick(), "after it")

-- 3. A guest hears no other guest's list
wire = sent
size = 0; W.GuestTick(); size = 5
player("Kim Storm", "MAGE", true)
deliver("Gil Vale")
check(#W.Of(GIL) == 0 and #W.Raiders() == 0, "a guest keeps nobody's list")

-- 4. The members' hubs keep it beside the guild's lists
player("Lead", "MAGE")
local n0, h0 = W.Sum()
local heard = 0
W.Listen(function() heard = heard + 1 end)
wire = sent
deliver("Gil Vale", "WHISPER")
check(#W.Of(GIL) == 0, "from the group only")
wire = sent
deliver("Gil Vale")
check(#W.Of(GIL) == 3 and heard == 1, "kept")
wire = sent
deliver("Gil Vale")
check(heard == 1, "the same again changes nothing")
local n1, h1 = W.Sum()
check(n0 == n1 and h0 == h1 and not W.Book().lists[GIL], "not part of the guild's lists or their sync")
local gil = W.Raiders()[1]
check(gil.name == "Gil Vale" and gil.guest and gil.class == "ROGUE" and gil.n == 3, "among the raiders, as a guest")
wire = sent
deliver("Ann Brook")
check(not W.Book().guests[A:GetPlayerKey("Ann Brook")], "a member's name is no guest")
check(not W.TakeGuest({ a = "w", c = "NONSENSE", at = now, w = { first } }, "Zed-Realm", "RAID")
  and not W.TakeGuest({ a = "w", c = "MAGE", at = now + 5000, w = { first } }, "Zed-Realm", "RAID")
  and not W.TakeGuest({ a = "w", c = "MAGE", at = now, w = "x" }, "Zed-Realm", "RAID"), "nonsense is dropped")

-- 5. Their reserve goes first when the item drops, in the raid only
local raid = { "Lead", "Gil Vale" }
LM.RaidRollerName = function(_, n) for _, r in ipairs(raid) do if r == n then return n end end end
now = now + R.LOCK
check(table.concat(LV.Names(LM, first), ",") == "Gil Vale" and #LV.Names(LM, third) == 0, "two reserves, a wish gives nothing")
raid = { "Lead" }
check(#LV.Names(LM, first) == 0, "not in the raid: not in the roll")
raid = { "Lead", "Gil Vale" }
A.WishTips.Forget()
local reserved = A.WishTips.Lines(first)
check(reserved:find("Gil Vale (guest)", 1, true), "the tooltip: " .. tostring(reserved))
-- the softres.it sheet of the same guest gives way
C.UnitIdentity = function(u) return raid[tonumber(u:match("%d+$"))] end
size = 2
A.db.guestReserves = { at = now, till = now + 9000, guests = { { name = "gil vale", items = { third }, won = {} }, { name = "Ora Finch", items = { third }, won = {} } } }
check(GR.Rows()[1].state == "own" and GR.Rows()[2].state == "away", "who has the addon is not read from the sheet")
check(#LV.Names(LM, third) == 0 and #GR.Reserved(third) == 1, "not two sources for one guest")
W.Book().guests[GIL].r = {}
check(GR.Rows()[1].state == "own", "the last one was won: still the addon")
W.Book().guests[GIL].h = now - W.GUEST_SHEET - 1
check(GR.Rows()[1].state == "raid", "the next raid: the sheet again")

-- 6. The windows
local function subs(sub)
  local w = CreateFrame("Frame", nil, UIParent)
  A:CreateLootWindow(w)
  w.SelectSub(sub)
  return w
end
local win = subs("wishes")
check(win.ActiveSub() == "wishes" and not win.panels.items, "Loot > Wishlists, where Items was")
local page = win.panels.wishes.page
page.Draw()
local other = CreateFrame("Frame", nil, UIParent)
A:CreateWishPanel(other)
other.Draw()
check(#page.items > 10 and #page.items == #other.items, "the same page as Raids > Wishlists")
local counted
for _, r in ipairs(page.items) do if r.item == first then counted = r.who end end
check(#counted == 1 and counted[1].guest, "the guest's wish is counted")
page.state.view = "all"
page.Draw()
check(page.entries[1].text == "Gil Vale (guest)", "and named as a guest's: " .. tostring(page.entries[1].text))
for _, p in ipairs(A.PackSearch.PLACES) do check(p[2] ~= "loot" or p[3] ~= "items", "the search does not lead to the old page") end
player("Gil Vale", "ROGUE", true)
check(not A.RaidSubsHidden().wishes and not A.LootHidden("sub:wishes"), "a guest has both")
win = subs("wishes")
page = win.panels.wishes.page
page.state.view = "all"
page.Draw()
check(win.ActiveSub() == "wishes" and #page.entries == 3 and page.entries[1].held and page.entries[1].edit, "their own list")
for _, r in ipairs(page.items) do check(not r.who or #r.who == 0, "no counts of others") end

-- 7. Won: the guest's own hub takes the reserve back
LV.Awarded("Gil Vale", first)
check(not R.On(first) and W.On(first) and R.Count(raids[1].id) == 1, "used up")

-- 8. The guest joins the guild: the list comes along
A.SyncService.Publish = function() return "id" end
player("Gil Vale", "ROGUE")
AmazingHubDB.packGuest = accounts["Gil Vale"]
people[GIL] = { class = "ROGUE" }
A.IsGuildmate = function(_, k) return people[k] ~= nil end
check(#W.Raiders() == 0, "no guest any more")
W.Start()
check(#W.Book().lists[GIL].w == 3 and not W.Book().guests[GIL] and not AmazingHubDB.packGuest.wishBook.lists[GIL], "moved over")
-- and who was not heard for two weeks goes
W.TakeGuest({ a = "w", c = "MAGE", at = now, w = { first } }, "Zed-Realm", "RAID")
now = now + W.GUEST_KEEP + 1
W.Start()
check(next(W.Book().guests) == nil, "forgotten")
return "ok"
