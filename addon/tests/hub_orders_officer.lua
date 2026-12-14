-- Officers may cancel anyone's open craft order (our patch of 2026-12-09, used by the admin's
-- data editor). Runs GuildOS's own craft-orders harness first, then: a guild with Dee as officer.
-- Synthetic names only. Run by addon/tests/test_hub_crafts.py.
dofile(ADDON .. "/../tests/hub-checks/craft-orders.lua")
local function check(c, what) if not c then error("FAIL: " .. what, 0) end end
local O = AmazingHub.CraftOrders
local K = O.KeyOf
local ROSTER = { { "Dee", 1 }, { "Bea", 5 }, { "Cid", 5 } }
function GetNumGuildMembers() return #ROSTER end
function GetGuildRosterInfo(i) return ROSTER[i][1], "Rank", ROSTER[i][2] end
AmazingHub.db = { settings = { officerMaxRank = 1 }, members = {} }
O:Apply("new", { id = "Q1", item = 100, n = 1, mode = "own" }, K("Bea"))
check(O:Apply("can", { id = "Q1" }, K("Cid")) == nil, "a member does not cancel another's order")
check(O:Apply("can", { id = "Q1" }, K("Dee")) and O:Get("Q1").st == "cancelled", "an officer does")
O:Apply("new", { id = "Q2", item = 100, n = 1, mode = "own" }, K("Bea"))
O:Apply("acc", { id = "Q2" }, K("Cid"))
O:Apply("done", { id = "Q2" }, K("Cid"))
check(O:Apply("can", { id = "Q2" }, K("Dee")) == nil, "not a finished one")
return "ok"
