-- The admin's data editor (addon/AmazingHubDev/Fix.lua): fields, points, orders, loot, drops, sessions.
-- Synthetic names only. Run by addon/tests/test_hub.py.
local function check(c, what) if not c then error("FAIL: " .. what, 0) end end
function GetServerTime() return 1796900000 end
function date() return "10.12. 20:00" end

local officer, published, adjusted, deleted = true, {}, {}, {}
local db = {
  members = { ["Ann Brook-Realm"] = { name = "Ann Brook" } },
  craftOrders = { o1 = { id = "o1", who = "Ann Brook-Realm", item = 100, n = 1, st = "open", ts = 1 },
    o2 = { id = "o2", who = "Ann Brook-Realm", item = 101, n = 2, st = "done", ts = 2 } },
  lootHistory = { { itemId = 5, itemName = "Old Ring", playerKey = "Ann Brook-Realm", timestamp = 1 } },
  packSeen = { drops = { { t = 1, i = 409, n = "Molten Core", e = 663, b = "Lucifron", items = { { 777, 4, "Belt" } } } },
    heard = { ["409:663:777"] = { i = 409, e = 663, item = 777, t = 1 } } },
  raidTracker = { sessions = { [100] = { name = "Molten Core", startTime = 100, players = { a = true } } } },
  nested = { level = 3, flag = true, text = "hi", list = { "a", "b", "c" } },
}
local pool = { standings = { ["Ann Brook-Realm"] = { current = 50, earned = 60, spent = 10, name = "Ann Brook" } }, log = {
  { ts = 1, key = "Ann Brook-Realm", name = "Ann Brook", delta = 20, reason = "raid" } } }
AmazingHub = {
  db = db, IsOfficer = function() return officer end,
  Compat = { GetItemInfo = function(id) return "Item" .. id, "|Hitem:" .. id .. "|h", 4 end },
  SyncService = { Publish = function(_, dom, act, data) published[#published + 1] = dom .. "/" .. act .. "/" .. data.id end },
  CraftOrders = {
    MyKey = function() return "Me-Realm" end,
    StateOf = function(o) return o.st end,
    Apply = function(_, act, data, by)
      local o = db.craftOrders[data.id]
      if act == "can" and o and (o.st == "open" or o.st == "accepted") then o.st = "cancelled"; return o end
    end,
  },
  Points = {
    Pool = function() return pool end,
    Get = function(_, key) return pool.standings[key].current end,
    KeyOf = function(_, name) return name:gsub(" ", " ") .. "-Realm" end,
    GetStandings = function() return { { key = "Ann Brook-Realm", name = "Ann Brook", current = 50, earned = 60, spent = 10 } } end,
    Adjust = function(_, key, amount, reason)
      if not officer then return nil end
      adjusted[#adjusted + 1] = key .. " " .. amount .. " " .. reason
      return {}
    end,
  },
  Names = { Resolve = function(t) if t:lower() == "ann" or t == "Ann Brook" then return "Ann Brook" end end },
  RaidTracker = { DeleteSession = function(_, id) deleted[#deleted + 1] = id; db.raidTracker.sessions[id] = nil end },
}
local keep = 0
AmazingHub.DropShare = { Keep = function() keep = keep + 1; return true end }
local F = dofile(ADDON .. "/../AmazingHubDev/Fix.lua")

local function rowsOf(id) return F.Views[id].rows() end
local function act(row, label, inputs, set)
  for _, a in ipairs(row.actions) do if a.label == label then return a.run(inputs or {}, set or function() end) end end
  error("FAIL: no action " .. label .. " on " .. row.text, 0)
end
local function top(id, label, inputs)
  for _, a in ipairs(F.Views[id].top) do if a.label == label then return a.run(inputs or {}) end end
  error("FAIL: no top action " .. label, 0)
end

-- names
check(F.KeyOf("ann") == "Ann Brook-Realm" and F.KeyOf("Nobody") == nil, "names")

-- the field browser
check(F.SetField(db.nested, "level", "5") and db.nested.level == 5, "a number stays a number")
check(not F.SetField(db.nested, "level", "five"), "not a number")
check(F.SetField(db.nested, "flag", "false") and db.nested.flag == false, "a boolean")
check(not F.SetField(db.nested, "flag", "maybe"), "true or false only")
check(F.SetField(db.nested, "text", "12") and db.nested.text == "12", "a string stays a string")
check(F.SetField(db.nested, "new", "7") and db.nested.new == 7, "a new number")
check(F.SetField(db.nested, "new", "nil") and db.nested.new == nil, "nil deletes")
check(not F.SetField(db.nested, "list", "x"), "a table is opened, not set")
F.Delete(db.nested.list, 2)
check(#db.nested.list == 2 and db.nested.list[2] == "c", "an array closes the gap")
F.path = {}
F.Open(db.nested, "nested")
local rows = rowsOf("browse")
check(#rows == 4 and rows[1].text == "flag = false", "browse: " .. rows[1].text)
check(F.PathText() == "saved data > nested", "path")
for _, r in ipairs(rows) do if r.text:find("^level") then act(r, "Set", { value = "9" }) end end
check(db.nested.level == 9, "Set from the value box")
F.Up(); check(F.Here() == db, "up")

-- craft orders: cancel for everyone, delete here, Fields opens the browser
rows = rowsOf("orders")
check(#rows == 2, "two orders")
local open = rows[1].text:find("Item100") and rows[1] or rows[2]
check(act(open, "Cancel") == "Cancelled for everyone." and db.craftOrders.o1.st == "cancelled"
  and published[1] == "craftorder/can/o1", "cancel published")
local _, switch = act(open, "Fields")
check(switch == "browse" and F.Here() == db.craftOrders.o1, "fields of a row")
officer = false
db.craftOrders.o1.st = "open"
check(top("orders", "Cancel every open order") == "0 orders cancelled for everyone.", "officers only")
officer = true
check(top("orders", "Cancel every open order") == "1 orders cancelled for everyone.", "all open")
act(rowsOf("orders")[1], "Delete here")
local left = 0
for _ in pairs(db.craftOrders) do left = left + 1 end
check(left == 1, "deleted here")

-- points
check(top("points", "Add/take (Name, Points)", { who = "Ann", amount = "-15", reason = "" }) == "Booked."
  and adjusted[1] == "Ann Brook-Realm -15 by hand", "take: " .. tostring(adjusted[1]))
check(top("points", "Set to (Name, Points)", { who = "Ann", amount = "80", reason = "" }) == "Booked."
  and adjusted[2] == "Ann Brook-Realm 30 set to 80", "set to: " .. tostring(adjusted[2]))
check(top("points", "Add/take (Name, Points)", { who = "Zed", amount = "5" }) == "Name not found.", "unknown name")
rows = rowsOf("points")
local picked
act(rows[1], "Pick", {}, function(k, v) picked = k .. "=" .. v end)
check(picked == "who=Ann Brook", "pick a name")
check(act(rows[3], "Reverse") == "Reversed." and adjusted[3] == "Ann Brook-Realm -20 reversed: raid", "reverse")
act(rows[3], "Remove here")
check(#pool.log == 0, "log row removed here")

-- loot history
check(top("loot", "Add (Name, Item ID)", { who = "Ann", item = "900" }) == "Added on this PC.", "add loot")
check(db.lootHistory[1].itemId == 900 and db.lootHistory[1].playerKey == "Ann Brook-Realm" and #db.lootHistory == 2, "loot row")
act(rowsOf("loot")[2], "Delete")
check(#db.lootHistory == 1 and db.lootHistory[1].itemId == 900, "loot deleted")

-- drops: delete forgets, and the keeper no longer takes it
F.HookDrops()
act(rowsOf("drops")[1], "Delete")
check(#db.packSeen.drops == 0 and db.packSeen.heard["409:663:777"] == nil and db.packSeen.forget["409:663:777"], "drop forgotten")
check(AmazingHub.DropShare.Keep({ i = 409, e = 663 }, 777) == false and keep == 0, "not taken again")
check(AmazingHub.DropShare.Keep({ i = 409, e = 663 }, 778) == true and keep == 1, "others still taken")

-- sessions
check(act(rowsOf("sessions")[1], "Delete") == "Deleted for every officer." and deleted[1] == 100, "session deleted")
return "ok"
