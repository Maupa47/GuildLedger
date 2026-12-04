-- Loot L2 (docs/dev/loot-instructions.md): the Loot window with hub-extra/LootPack.lua, as a member and as an
-- officer. Appended by addon/tests/test_hub.py to the client stub of upstream's tools/loot-window.lua (its part
-- before "local function lootTab"), so the real UI files run on the real modules.

local UI = load("amazinghub")
loadModules()
AmazingHub.Wishlist = { GetItemInterest = function() return { { name = "Ann" } } end, ListFor = function() return { 1 } end }
AmazingHub.SoftRes = { GetReserves = function() return { { name = "Ann" } } end, GetInRaidReserves = function() return { 1 } end }
local printed = {}
AmazingHub.Print = function(_, msg) printed[#printed + 1] = msg end
local LP = dofile(ADDON .. "/UI/LootPack.lua")
check(LP and AmazingHub.LootHidden, "LootPack loaded")

local HIDDEN_RULE = { "Wishlist Auto-Council", "Attendance tiebreaker", "Penalize Players", "Auto-announce loot",
  "Add answer", "How raiders answer", "RULE OF" }
local HIDDEN_POINTS = { "Weekly decay", "Cost to enter a roll", "Back to whoever loses", "Decay rounding", "Mode:",
  "GP of a chest piece", "Reference item level", "Base GP", "Minimum EP" }

for _, who in ipairs({ true, false }) do
  officer = who
  local role = who and "officer" or "member"
  local win = lootWindow()
  -- the sub-tabs: Rules, Points, History; no Lists
  local tabs = {}
  walk(win, function(f) if f.key and f.IsVisible and f:IsVisible() and (f.key == "rule" or f.key == "accounts" or f.key == "lists" or f.key == "history") then tabs[f.key] = f end end)
  check(tabs.rule and tabs.accounts and tabs.history and not tabs.lists, role .. ": no Lists tab")
  check(shows(win, "Rules") and shows(win, "Points"), role .. ": the pack's names for the tabs")
  win.SelectSub("lists")
  check(win.ActiveSub() == "rule", role .. ": a link to Lists lands on Rules")

  local rule = win.panels.rule
  rule.Draw("")
  for _, label in ipairs(HIDDEN_RULE) do check(not shows(rule, label), role .. ": hidden on Rules: " .. label) end
  check(#tagged(rule, "isScope") == 0, role .. ": no choice of core")
  check(#buttons(rule, "MS > OS +1") == 0 and #buttons(rule, "DKP / Points") == 0, role .. ": no model picker")
  check(shows(rule, "Who may ask.") and shows(rule, "Who takes it."), role .. ": the rule as players read it")
  if who then
    for _, key in ipairs({ "rollDuration", "minAttendancePct", "lootThreshold", "disenchanter", "bank" }) do
      check(#tagged(rule, "lootKey", key) == 1, "officer: kept on Rules: " .. key)
    end
    for _, key in ipairs({ "autoAnnounce", "wishlistOnlyMode", "attTiebreaker", "recvPenalty" }) do
      check(#tagged(rule, "lootKey", key) == 0, "officer: hidden switch: " .. key)
    end
  end

  win.SelectSub("accounts")
  local acc = win.panels.accounts
  sized(win, 640)
  if acc.Refresh then acc.Refresh() end
  check(#buttons(acc, "Apply Decay") == 0 or not buttons(acc, "Apply Decay")[1]:IsShown(), role .. ": no Apply Decay")
  check(not shows(acc, "CORE") or #tagged(acc, "isScope") == 0, role .. ": no choice of core on Points")
  if who then
    for _, label in ipairs({ "Award", "Charge", "Award Raid", "Sync" }) do
      check(#buttons(acc, label) >= 1, "officer: kept on Points: " .. label)
    end
    click(acc, "Account settings")
    for _, label in ipairs(HIDDEN_POINTS) do check(not shows(acc, label), "officer: hidden in the points' settings: " .. label) end
    for _, label in ipairs({ "Points per boss:", "Points per raid:", "On time:", "Late:", "Stayed until the end:", "Left early:",
      "Starting points:", "Points cap:", "Cost per item:" }) do
      check(shows(acc, label), "officer: kept in the points' settings: " .. label)
    end
  end
end

-- the loot table's attendance column only while a minimum is set; no lists anywhere
check(AmazingHub.LootHidden("att") == true, "no minimum attendance: no ATT% column")
AmazingHub.db.points.config.packAtt = 50
check(AmazingHub.LootHidden("att") == false, "with a minimum: the column shows")
AmazingHub.db.points.config.packAtt = nil
check(#AmazingHub.Wishlist:GetItemInterest(1) == 0 and AmazingHub.Wishlist:ListFor("k") == nil, "no wishlist lines")
check(#AmazingHub.SoftRes:GetReserves(1) == 0 and #AmazingHub.SoftRes:GetInRaidReserves(1) == 0, "no reserves")
check(#AmazingHub.LootMaster:InterestFor(1) == 0, "no lists in the loot table")

-- the commands answer one line and open nothing
printed = {}
for _, cmd in ipairs({ "wish", "wish add 123", "softres", "open wishlist", "open loot lists" }) do
  check(LP.Command(cmd) == true, "answered: " .. cmd)
end
check(#printed == 5 and printed[1] == "Not part of this guild's loot rules.", "one line each")
check(LP.Command("points") == false and LP.Command("lm") == false and LP.Command("open loot") == false, "other commands pass")
AmazingHub:ShowWishlistFrame()
check(printed[6] == "Not part of this guild's loot rules.", "the wishlist window answers the line too")

io.write("ok\n")
os.exit(0)
