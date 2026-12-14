-- Cleanup C4b, Roster: what guest mode (Features/Roster/Guest.lua) changes in the hub's functions, through the real
-- functions, with the whole hub loaded in TOC order: a member first (all as before), then a guest. Joined after
-- hub_frames.lua (check, CreateFrame, A, UI) by test_hub_roster.py. Guest.lua wrapped or replaced these functions
-- before; each spy sits on a table the old wrappers read through too, so the checks held before the steps moved inside.
-- Synthetic names only.

GetRealmName = GetRealmName or function() return "Realm" end
GetServerTime = GetServerTime or function() return 1796900000 end
time = time or os.time
UnitName = function() return "Gil", nil end
UnitFullName = UnitFullName or function() return "Gil", "Realm" end
UnitClass = function() return "Mage", "MAGE" end
UnitLevel = function() return 60 end
UnitGUID = UnitGUID or function() return nil end
GetNumGuildMembers = GetNumGuildMembers or function() return 0 end
GetGuildRosterInfo = GetGuildRosterInfo or function() return nil end
C_Timer = C_Timer or { After = function() end, NewTicker = function() return { Cancel = function() end } end }
AmazingHubDB = AmazingHubDB or {}
local function spy(tbl, name, fn)
  local was = tbl[name]
  local calls = {}
  tbl[name] = function(...) calls[#calls + 1] = { ... }; if fn then return fn(...) end end
  return calls, function() tbl[name] = was end
end
local Compat, Org, Plan, Guest, CS = A.Compat, A.Org, A.OrgPlan, A.Guest, A.CommSystem
local guildName = GetGuildInfo
local function member() IsInGuild = function() return true end; GetGuildInfo = guildName end
local function guest() IsInGuild = function() return false end end
local function ids(list) local s = {} for _, d in ipairs(list) do s[d.id] = true end return s end

-- ── 1. A member: all as before ──
member()
check(not Guest.Is(), "the stub's guild is ours")
local all = UI:AllFeatures()
check(ids(all).raids and ids(all).loot and #all > 2, "a member's menu holds more than raids and loot")
check(Compat.AllowedOutbound("GUILD") == true, "a member's guild line goes out")
check(not A.LootHidden("sub:accounts"), "a member sees loot accounts")
check(not A.RaidSubsHidden().raidtools, "a member keeps the raid tools")

-- the sign-up of a guest who has joined the guild comes along into the member's data
local myKey = Org.MyKey()
check(type(myKey) == "string", "a key for this character")
AmazingHubDB.packGuest = { mine = { [myKey] = { v = 1, at = 5, r = "D", s = 1, gc = "MAGE", gl = 60 } } }
local db = Org.DB()
check(db == A.db.org and type(db.mine[myKey]) == "table" and db.mine[myKey].r == "D" and db.mine[myKey].gc == nil,
  "a guest's sign-up comes along when they join, without class and level")
check(AmazingHubDB.packGuest.mine[myKey] == nil, "and leaves the guest's data")
db.mine[myKey] = nil

-- accepting a guest tells them at once
local pushed, undoPush = spy(Guest, "Push", function() return true end)
local wasOfficer = A.IsOfficer
A.IsOfficer = function() return true end
local okSet = pcall(Org.SetGuest, "Stranger-Elsewhere", true)
A.IsOfficer = wasOfficer
undoPush()
check(okSet and #pushed == 1 and pushed[1][1] == "Stranger-Elsewhere", "Org.SetGuest pushes to the guest")

-- member data only from the guild
local counted, undoCount = spy(CS, "_CountPayload")
CS:HandleBroadcast("Stranger-Elsewhere", "not data", "WHISPER")
check(#counted == 0, "a whispered broadcast from outside the guild is not even read")
CS:HandleBroadcast("Stranger-Elsewhere", "not data", "GUILD")
check(#counted == 1, "one over GUILD is read")
undoCount()

-- ── 2. A guest: their tabs only, quiet, their own data ──
guest()
check(Guest.Is(), "no guild: a guest")
all = UI:AllFeatures()
check(#all >= 1, "a guest has a menu")
for _, d in ipairs(all) do check(Guest.TABS[d.id], "a guest's menu: raids and loot only, not " .. tostring(d.id)) end
check(UI:IsFeatureAllowed({ id = "home" }) == false and UI:IsFeatureAllowed("x") == false, "no other tab for a guest")
check(A:IsOfficer() == false, "a guest is no officer here")
check(A:IsGuildButtonHijacked() == false, "J is the game's")
check(A.RaidSubsHidden().raidtools == true and A.RaidSubsHidden().audit == true, "a guest's raid sub-tabs")
check(A.LootHidden("sub:accounts") == true and A.LootHidden("sub:lists") == true, "a guest's loot sub-tabs")
check(A.PackTour.Start() == false, "no tour for a guest")
check(A.PackTour.MaybeStart() == nil and not A.PackTour.running, "the tour does not start on its own")
A.onboardingFrame = nil
A:ShowOnboarding(); A:MaybeShowOnboarding()
check(A.onboardingFrame == nil, "no first-run wizard for a guest")

local opened, undoMain = spy(UI, "ToggleMain")
A:ToggleRoster()
undoMain()
check(#opened == 1, "J opens the window, not a guild finder")
local wnd, undoOpen = spy(UI, "OpenWindow")
A:OpenGuildFinder()
undoOpen()
check(#wnd == 1 and wnd[1][2] == "raids" and wnd[1][3] == "organisation", "the guild finder is the raid sign-up")

check(Compat.AllowedOutbound("GUILD") == false and Compat.AllowedOutbound("OFFICER") == false
  and Compat.AllowedOutbound("WHISPER", "Anyone") == false, "a guest's hub is quiet")
check(Compat.AllowedOutbound("PARTY") == true, "a guest still talks to the group")

local gdb = Org.DB()
check(gdb == AmazingHubDB.packGuest and type(gdb.receipts) == "table", "a guest's data is apart")
check(Org.Outgoing() == nil, "a guest's sign-up never rides in member data")
check(Org.FindMember("  Someone Else ") == "Someone Else", "a name is taken as typed")
check(type(Org.StatusLine()) == "string" and Org.StatusLine():find("guest", 1, true) ~= nil, "a guest's status line")

local soon, undoSoon = spy(Guest, "Soon")
local rec, why = Org.Save({ r = "D", s = 1, n = 1, w = "WWNNNNN" })
if not rec then error("SAVE: " .. tostring(why), 0) end
check(rec and rec.gc == "MAGE" and rec.gl == 60, "a guest's sign-up is stamped with class and level")
check(#soon >= 1, "and goes out soon")
local n = #soon
local off = Org.Withdraw()
check(off and off.off and off.gc == "MAGE" and #soon > n, "a withdrawal too")
undoSoon()

-- the window falls back to Raids, not Now, and has no search field
local win = UI:GetMainWindow()
if win and win.SetActiveTab then
  local asked, undoTab = spy(Guest, "TabKey", function(key) return key == "raids" and key or "raids" end)
  win:SetActiveTab("home")
  undoTab()
  check(#asked == 1 and asked[1][1] == "home", "the window asks guest mode for the tab (new)")
end

-- ── 3. A guest of another guild, there with an officer's rank: still no officer here, no wizard, no tour ──
IsInGuild = function() return true end
GetGuildInfo = function() return "Others Guild", "Leader", 0 end
check(Guest.Is(), "another guild: a guest")
check(A:IsOfficer() == false, "an officer elsewhere is none here")
local shown, undoShow = spy(A, "ShowOnboarding")
local wasSetting = A.GetSetting
A.GetSetting = function(self, k) if k == "onboarded" then return false end return wasSetting(self, k) end
A:MaybeShowOnboarding()
A.GetSetting = function(self, k) if k == "onboarded" then return true end return wasSetting(self, k) end
local wasSeen = AmazingHubDB.packTour
AmazingHubDB.packTour = nil
local later, undoAfter = spy(Compat, "After")
local started, undoStart = spy(A.PackTour, "Start")
A.PackTour.MaybeStart()
undoStart(); undoAfter(); undoShow()
A.GetSetting = wasSetting
AmazingHubDB.packTour = wasSeen
check(#shown == 0, "no first-run wizard for a guest of another guild")
check(#later == 0 and #started == 0, "no tour for a guest of another guild")

member()
return "ok"
