-- Loot L2 (docs/dev/archive/loot-instructions.md): the Loot window with Features/Loot/LootPack.lua, as a member and as an
-- officer. Appended by addon/tests/test_hub_loot.py to the client stub of upstream's hub-checks/loot-window.lua (its part
-- before "local function lootTab"), so the real UI files run on the real modules.

local UI = load("amazinghub")
loadModules()
-- the real list modules: their lookups ask LootPack first (cleanup C4b, Loot; LootPack replaced them before)
dofile(ADDON .. "/Features/Loot/WishlistSystem.lua")
dofile(ADDON .. "/Features/Loot/SoftResSystem.lua")
local printed = {}
AmazingHub.Print = function(_, msg) printed[#printed + 1] = msg end
local LP = dofile(ADDON .. "/Features/Loot/LootPack.lua")
check(LP and AmazingHub.LootHidden, "LootPack loaded")
do   -- the highest roll wins, at 30 points: what this file was written for; bids are in hub_loot_bids.lua
  LP.DEFAULTS.bids, LP.DEFAULTS.itemCost, LP.DEFAULTS.startOutside = 0, 30, 30
end
local LS = dofile(ADDON .. "/Features/Loot/LootScreens.lua")
local LA = dofile(ADDON .. "/Features/Loot/LootAlts.lua")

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
  check(shows(rule, "YOUR POINTS") and shows(rule, "You have ") and shows(rule, "Main spec: ") and shows(rule, "Then the higher roll."),
    role .. ": the rules card and the own points")
  check(shows(rule, "SETTINGS FOR OFFICERS") == who and #tagged(rule, "packItemBox") == (who and 1 or 0), role .. ": settings for officers only")
  if who then
    for _, key in ipairs({ "rollDuration", "lootThreshold" }) do
      check(#tagged(rule, "lootKey", key) == 1, "officer: kept on Rules: " .. key)
    end
    check(#tagged(rule, "packKey", "minAttendancePct") == 1, "officer: the shared attendance minimum")
    tagged(rule, "packItemBox")[1].text = "|Hitem:777|h[Thing]|h"
    click(rule, "Add: bank")
    check(LP.Items()[1].id == 777 and LP.Items()[1].to == "bank", "an item added from its link")
    check(LP.Rule().exceptions[1].on.items[1] == 777 and shows(rule, "to the bank character"), "in the rule and on the list")
    click(rule, "Remove")
    check(#LP.Items() == 0 and #LP.Rule().exceptions == 1, "taken off again")
    -- disenchanters and bank characters: one list each for the guild (admin, 2026-12-15)
    check(#tagged(rule, "packNameBox", "de") == 1 and #tagged(rule, "packNameBox", "bank") == 1, "officer: the two lists")
    tagged(rule, "packNameBox", "de")[1].text = "Dora"
    local addDe = tagged(rule, "packNameAdd", "de")[1]
    addDe.scripts.OnClick(addDe)
    check(LP.Names("de")[1] == "Dora" and AmazingHub.db.points.config.packDE[1] == "Dora", "a disenchanter added for the guild")
    local del = tagged(rule, "packName", "de:Dora")
    check(#del == 1, "listed with a Remove button")
    del[1].scripts.OnClick(del[1])
    check(#LP.Names("de") == 0, "and removed")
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
    -- points per player: the Alts button, the list, the row
    local a, m = AmazingHub:GetPlayerKey("Zed Alt"), AmazingHub:GetPlayerKey("Zed Main")
    AmazingHub.db.altLinks = { [a] = m }
    acc.Refresh()
    check(#buttons(acc, "Alts (1 new)") == 1, "officer: the Alts button says how many wait")
    UISpecialFrames = UISpecialFrames or {}
    click(acc, "Alts (1 new)")
    check(LA.frame:IsShown() and shows(LA.frame, "Zed Alt belongs to Zed Main"), "the list")
    click(LA.frame, "Confirm")
    check(LP.Owner(a) == m and shows(LA.frame, "Zed Alt uses the points of Zed Main"), "confirmed")
    acc.Refresh()
    check(shows(acc, "Zed Main |cff9d9d9d+1|r"), "the row: one player, one more character")
    click(LA.frame, "Separate")
    check(LP.Owner(a) == a, "separated")
    AmazingHub.db.altLinks, AmazingHub.db.points.config.packAlts = {}, nil
    AmazingHub.db.points.standings[a], AmazingHub.db.points.standings[m] = nil, nil
    LA.frame:Hide()
    acc.Refresh()
    click(acc, "Account settings")
    for _, label in ipairs(HIDDEN_POINTS) do check(not shows(acc, label), "officer: hidden in the points' settings: " .. label) end
    for _, label in ipairs({ "Points per boss:", "Points per raid:", "On time:", "Late:", "Stayed until the end:", "Left early:",
      "Starting points:", "Points cap:", "Cost per item:" }) do
      check(shows(acc, label), "officer: kept in the points' settings: " .. label)
    end
    for _, key in ipairs({ "osPercent", "bidMin", "floor", "floorOutside" }) do
      check(#tagged(acc, "packKey", key) == 1, "officer: the pack's number: " .. key)
    end
    check(tagged(acc, "packKey", "floor")[1]:GetText() == "30", "the floor reads as how far below zero")
    typeAndSave(tagged(acc, "packKey", "floor")[1], "40")
    check(LP.Get("floor") == -40, "and is kept as a floor")
    AmazingHub.db.points.config.packFloor = nil
    check(AmazingHub.db.points.config.raidEndAwards == true, "the raid-night points are on")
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

-- the texts
local function card(n)
  local out = {}
  for _, b in ipairs(LS.Card(n)) do for _, l in ipairs(b) do out[#out + 1] = l end end
  return table.concat(out, "\n")
end
local function has(t, s) return t:find(s, 1, true) ~= nil end
local base = { boss = 10, auto = true, raid = 20, onTime = 0, late = 0, stayed = 0, leftEarly = 0, raidEnd = true, start = 30, cap = 90,
  ms = 30, os = 20, floor = -30, floorOutside = 0, attendance = 0, reasons = { { name = "Standby", value = 10 } }, special = 0 }
local function with(t) local n = {}; for k, v in pairs(base) do n[k] = v end; for k, v in pairs(t) do n[k] = v end; return n end
local t = card(base)
check(has(t, "Every boss: 10 points.") and has(t, "Every raid night: 20 points") and has(t, "Standby: 10") and has(t, "up to 90")
  and has(t, "Main spec: 30 points. Off spec: 20") and has(t, "below -30 points: you need 0 for main spec, -10") and has(t, "not below 0, so 30 for main spec, 20"), "the card: " .. t)
t = card(with({ cap = 0, os = 15, floor = -1000, auto = false, attendance = 50, special = 2 }))
check(has(t, "no limit to how many") and has(t, "Off spec: 15") and has(t, "may go below zero") and has(t, "given by an officer")
  and has(t, "Below 50%") and has(t, "2 items go"), "other numbers")
check(not has(card(with({ raidEnd = false })), "raid night"), "switched off: not promised")
check(LS.Preview("Anna", 30, 80) == "Anna pays 30 points: 80 now, 50 after.", "the preview")
check(LS.MyLine(50, { earned = 60, spent = 40 }, 3, 25) == "You have 50 points (earned 60, spent 40). Place 3 of 25.", "my line")
check(has(LS.Unclaimed(true, "", "x"), "bank character") and LS.Unclaimed(false, "", "Dora") == "Nobody asked. Press Disenchant.", "nobody asked")
check(LS.ItemId("123") == 123 and LS.ItemId("abc") == nil, "item numbers")
officer = false
check(LP.SetItem(5, "bank") == nil and #LP.Items() == 0, "a member changes nothing")
officer = true
AmazingHub.db.points.config.packItems = { { id = "x", to = "bank" }, { id = 5, to = "mars" }, 7, { id = 9, to = "de" } }
check(#LP.Items() == 1 and LP.Items()[1].id == 9, "a list from the network is checked")
-- the lists of names (admin, 2026-12-15): checked as they came, the first one in the raid gets the item
AmazingHub.db.points.config.packDE = { "Dora", 5, "x|cff", "dora", "Ezra", "Finn" }
check(table.concat(LP.Names("de"), ",") == "Dora,Ezra,Finn", "a name list from the network is checked")
local C = AmazingHub.Compat
local roster, inGroup, pname = C.GroupRoster, C.InGroup, C.PlayerName
C.GroupRoster = function() return { [AmazingHub:GetPlayerKey("Ezra")] = true } end
C.InGroup = function(m, k) return m[k] == true end
check(LP.Pick("de") == "Ezra", "the first one in the raid")
C.GroupRoster = function() return {} end
check(LP.Pick("de") == false and AmazingHub.LootMaster:GetDisenchanter() == "" and LP.Missing("de"):find("Nobody on the guild"), "nobody of the list in the raid: no disenchanter, the loot master is told")
AmazingHub.db.points.config.packBank = { "Bea", "Cal" }
check(LP.Pick("bank") == "Bea" and LP.Missing("bank") == nil, "the bank: the first on the list (the item waits for a trade)")
AmazingHub.db.points.config.packBank = nil
C.PlayerName = function() return "Finn" end
check(LP.Pick("de") == "Finn", "the loot master themself counts")
C.GroupRoster, C.InGroup, C.PlayerName = roster, inGroup, pname
check(LP.Pick("bank") == nil, "an empty list picks nobody")
officer = false
check(LP.SetName("de", "Gil", true) == nil, "a member changes no list")
officer = true
AmazingHub.db.points.config.packDE = nil
check(LP.Missing("de") == nil and LP.Pick("de") == nil, "no list: nothing to say, the old setting counts")
AmazingHub.db.points.config.packItems = nil
check(AmazingHub:DefaultLootScope() == "", "always the guild's pool")

-- the loot table: the preview, and an item nobody asked for
do
  local LM = AmazingHub.LootMaster
  LM.IsMasterLooter = function() return true end
  AmazingHub.db.points.config.itemCost, AmazingHub.db.points.config.startingPoints = 30, 30
  GetInstanceInfo = GetInstanceInfo or function() return "", "none", 0, "", 0, 0, false, 0 end
  LM.SafeSendChat, LM.SafeSendChatAuto, LM.SafeSendAddon = function() end, function() end, function() end
  local link = "|cffa335ee|Hitem:500|h[Blade]|h|r"
  LM.lootItems = { { link = link, slot = 1, quality = 4 } }
  LM.activeLoot = { link = link, slot = 1, itemId = 500, core = "", ended = true, rule = LP.Rule(), system = "dkp" }
  LM.rolls = {}
  local f = LM:LootTable()
  f.selected = LM.lootItems[1]
  f:Show()
  LM:RefreshRollFrame()
  check(f.packBankBtn:IsShown() and not f.awardBtn:IsShown() and has(f.decision:GetText(), "Nobody asked"), "nobody asked: the bank button and the line")
  local sentTo
  LM.SendToDestination = function(_, x, l) sentTo = x.to .. l; return true end
  f.packBankBtn.scripts.OnClick(f.packBankBtn)
  check(sentTo == "bank" .. link, "sent on the click")
  LM.rolls[AmazingHub:GetPlayerKey("Anna")] = { name = "Anna", rollType = "OS", roll = 50, dkp = 30 }
  LM:RefreshRollFrame()
  check(not f.packBankBtn:IsShown() and f.awardBtn:IsShown() and has(f.decision:GetText(), "Anna pays 20 points: 30 now, 10 after."),
    "the preview: " .. tostring(f.decision:GetText()))
  LM.rolls[AmazingHub:GetPlayerKey("Anna")].rollType = "MS"
  local get = AmazingHub.Points.Get
  AmazingHub.Points.Get = function() return -5 end
  LM:RefreshRollFrame()
  check(not f.awardBtn:IsShown() and has(f.decision:GetText(), "needs 0 for this item"), "too few points: no Award")
  AmazingHub.Points.Get = get
  officer = false
  LM:RefreshRollFrame()
  check(f.awardBtn:IsShown(), "Award is back")
  check(has(f.decision:GetText(), "no points are charged"), "a loot master who is no officer is told")
  officer = true
  check(LM:BlockedLine("Anna", { k = "points", min = -10 }, { dkp = -30 }) == "[Loot] Anna: not in this roll (-30 points; needs -10)", "the floor in words")
end

-- Loot > Items and the item card (docs/dev/archive/database-instructions.md B5), on the real window
do
  officer = false
  local game = AmazingHub.Client.game
  AmazingHub.Client.game = "FOREVER"
  local catalog = AmazingHub.Wishlist
  AmazingHub.Wishlist = { catalog = { [41] = { name = "Blade of Tests", quality = 4, slot = "one-hand", kind = "sword", ilvl = 66, bind = 1 },
    [42] = { name = "Unseen Helm", quality = 4, slot = "head", kind = "plate", ilvl = 66, bind = 1 } } }
  AmazingHubItemSources = { instances = { [900] = { "Cave", "raid" } }, bosses = { [1] = { "First", 900, 1 } }, items = { [41] = { { 900, 1, 2, 5, 1 } } } }
  AmazingHub.QualityColors = AmazingHub.QualityColors or {}
  dofile(ADDON .. "/Features/Crafts/ItemDB.lua")
  local K = dofile(ADDON .. "/Features/Crafts/ItemCard.lua")
  local win = lootWindow()
  win.SelectSub("items")
  check(win.ActiveSub() == "items", "Loot > Items opens")
  local p2 = win.panels.items
  check(shows(p2, "Cave") and shows(p2, "First") and shows(p2, "Blade of Tests") and shows(p2, "Source not seen yet"), "the browser's rows")
  local b
  walk(p2, function(f) if f.item == 41 and f.scripts and f.scripts.OnClick then b = f end end)
  check(b, "the item's row")
  b.scripts.OnClick(b)
  check(K.frame:IsShown() and has(K.frame.name:GetText(), "Blade of Tests") and has(K.frame.body:GetText(), "seen 2 times"), "its card")
  p2.slot:Select("head")
  check(#p2.list == 2 and p2.list[2].item == 42, "the slot filter")
  K.Show(777777)
  check(has(K.frame.name:GetText(), "777777"), "a card for an item nobody knows")
  AmazingHub.Wishlist, AmazingHub.Client.game = catalog, game
end

-- Loot > History > All drops (admin, 2026-12-15), on the real window
do
  local RD = AmazingHub.RaidDrops
  local rows = { { t = 500, it = 41, q = 4, l = "Blade of Tests", b = "First", w = "Anna", c = 2 }, { t = 400, it = 42, q = 2, l = "Green Helm", n = "Cave" } }
  local asked
  AmazingHub.RaidDrops = { List = function(night) asked = night; return night and { rows[2] } or rows end,
    Nights = function() return { { key = "20261216", n = 1, raid = "Cave" } } end }
  local win = lootWindow()
  win.SelectSub("history")
  local p = win.panels.history
  check(shows(p, "Awarded") and shows(p, "All drops"), "two pages of the history")
  click(p, "All drops")
  check(shows(p, "Blade of Tests x2") and shows(p, "Anna") and shows(p, "Green Helm") and shows(p, "not seen"), "the drops and who has them")   -- the boss column needs a wider window
  check(not shows(p, "Export"), "no export of the drops")
  AmazingHub.ShowLootHistoryPage("history")
  check(shows(p, "Export") and not shows(p, "Green Helm"), "back to the awards")
  AmazingHub.RaidDrops = RD
end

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
