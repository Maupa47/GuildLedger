-- Who plays with what: raid addons and the look (addon/AmazingHub/Features/Leadership/PlayerSetup.lua), with the real
-- ChatTag.lua. Synthetic names. Run by test_hub_leadership.py; returns "ok" or raises.
local function eq(a, b, what) if a ~= b then error("FAIL: " .. what .. ": " .. tostring(a) .. " instead of " .. tostring(b), 0) end end
local loaded, look, roster = { ["BigWigs"] = "v412|cff00ff00x" }, "amazinghub", {}
C_AddOns = { IsAddOnLoaded = function(n) return loaded[n] ~= nil end,
  GetAddOnMetadata = function(n, f) return f == "Version" and loaded[n] or nil end }
AmazingHub = { VERSION = "0.15.0", db = { members = {}, altLinks = {}, settings = {} }, Compat = {}, L = {},
  Style = { Current = function() return look end }, Org = { MyKey = function() return "Me-R" end, Roster = function() return roster end } }
function AmazingHub:GetSetting() end
dofile(ADDON .. "/Features/Roster/ChatTag.lua")
local S = dofile(ADDON .. "/Features/Leadership/PlayerSetup.lua")

local mine = S.Mine()
eq(mine.l, "m", "the Modern look"); eq(mine.a.dbm, nil, "no DBM"); eq(mine.a.bw, "v412cff00ff00x", "the version without colour codes")
loaded, look = {}, "forever"
eq(S.Mine().l, "c", "Classic"); eq(next(S.Mine().a), nil, "none runs: an empty list, not nothing")
local api = C_AddOns; C_AddOns = nil
eq(S.Mine().a, nil, "a client that cannot tell says nothing"); C_AddOns = api

-- what others send is checked
eq(S.Of({}), nil, "an older pack"); eq(S.Of({ setup = "x" }), nil, "not a table")
eq(S.Of({ setup = { l = "zz", a = { dbm = {}, evil = "1" } } }).look, nil, "an unknown look")
eq(S.AddonText(S.Of({ setup = { l = 4, a = { dbm = {}, evil = "1" } } })), "none", "only the two addons, only texts")
eq(#S.Of({ setup = { a = { dbm = string.rep("9", 500) } } }).addons[1].version, S.VERSION_MAX, "a version is short")
eq(S.AddonText(S.Of({ setup = { a = { dbm = "1.2", bw = "" } } })), "DBM 1.2, BigWigs", "both")

-- the list, the filters and the counts: a player once, with the character heard last
for k, n in pairs({ ["Me-R"] = "Me", ["Ann-R"] = "Ann", ["Twink-R"] = "Twink", ["Bob-R"] = "Bob", ["Old-R"] = "Old", ["No-R"] = "No" }) do
  roster[k] = { name = n, class = "MAGE", level = 60, online = k == "Ann-R" }
end
local db = AmazingHub.db
db.altLinks["Twink-R"] = "Ann-R"
db.members = {
  ["Ann-R"] = { name = "Ann", lastUpdate = 10, setup = { l = "c", a = { dbm = "1" } } },
  ["Twink-R"] = { name = "Twink", lastUpdate = 20, setup = { l = "m", a = {} } },
  ["Bob-R"] = { name = "Bob", lastUpdate = 5, setup = { l = "m", a = {} } },
  ["Old-R"] = { name = "Old", lastUpdate = 5, addonVersion = "0.11.0" },
}
local all = S.List()
eq(#all, 6, "the whole guild")
eq(#S.Filter(all, "all"), 5, "with the pack"); eq(#S.Filter(all, "all", true), 1, "online")
eq(#S.Filter(all, "none"), 3, "Me, Twink and Bob have none"); eq(S.Filter(all, "unknown")[1].name, "Old", "the older pack")
local n = S.Looks(all)
eq(n.Classic .. "/" .. n.Modern .. "/" .. n.unknown, "1/2/1", "Me Classic, Ann's newest Modern, Bob Modern, Old not known")
local none, unknown = S.Without({ "Ann-R", "Bob-R", "Old-R", "No-R", "Me-R" })
eq(table.concat(none, ","), "Bob-R,Me-R", "who has none"); eq(table.concat(unknown, ","), "Old-R,No-R", "not known")
return "ok"
