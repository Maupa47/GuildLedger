-- Admin, 2026-12-26: the raid organisation's screens are the Raids tab's own sub-tabs, Audit and Raid Tools are gone,
-- Calendar is a tab of the window; "Call /roll" in the loot table, Shift + click on an item in the loot windows. On the
-- whole hub loaded in TOC order, joined after hub_frames.lua (check, CreateFrame, A, UI), by
-- test_hub_tabs.py. Synthetic names only.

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

local officer = true
A.IsOfficer = function() return officer end

-- ── 1. Raids: one level of sub-tabs ──
do
  A.CreateRaidsPanel, A.CreateRaiderPanel, A.CreateCoresPanel = function() end, function() end, function() end
  local shown
  A.CreateOrgPanel = function(_, panel)
    panel.viewList, panel.views = {}, {}
    for _, d in ipairs({ { "mine", "My sign-up" }, { "week", "This week" }, { "planning", "Planning", true } }) do
      local v = { key = d[1], label = d[2], officers = d[3], frame = CreateFrame("Frame", nil, panel) }
      panel.viewList[#panel.viewList + 1], panel.views[v.key] = v, v
    end
    shown = "week"
    panel.ActiveView = function() return shown end
    panel.SelectView = function(key) shown = key; if panel.OnView then panel.OnView(key == "edit" and "planning" or key) end end
    A.OrgPanelFrame = panel
  end
  local c = CreateFrame("Frame", nil, UIParent)
  A:CreateRaidHubPanel(c, c)
  local org = A.OrgPanelFrame
  local function active()
    local on = {}
    for _, v in ipairs(org.viewList) do if v.button.isActive then on[#on + 1] = v.key end end
    return table.concat(on, ",")
  end
  check(shown == "week" and active() == "week", "opens on the raid organisation's own first screen: " .. active())
  c.SelectSub("mine")
  check(shown == "mine" and active() == "mine", "a sub-tab opens its screen")
  c.SelectSub("organisation")
  check(shown == "mine" and active() == "mine", "a link to the old Organisation tab stays on the screen that shows")
  c.SelectSub("audit"); c.SelectSub("raidtools"); c.SelectSub("sessions")
  check(shown == "mine" and active() == "mine", "Audit and Raid Tools are gone, Sessions stays hidden")
  c.SelectSub("planning")
  check(active() == "planning", "an officer opens Planning")
  org.SelectView("edit")
  check(active() == "planning", "a member's sign-up opened from Planning keeps its tab")
  c.SelectSub("mine")
  officer = false
  c.SelectSub("planning")
  check(shown == "mine" and active() == "mine", "a member does not")
  officer = true
end

-- ── 2. Which tabs there are ──
do
  local cal, guild = UI:GetFeature("calendar"), UI:GetFeature("guild")
  check(cal and cal.tab and cal.order > UI:GetFeature("raids").order and cal.order < UI:GetFeature("loot").order, "Calendar is a tab, after Raids")
  check(guild.subs[1] == "activity", "Guild opens on Activity")
  check(table.concat(UI:GetFeature("raids").subs, ",") == "mine,week,wishes,planning,draft,night", "the Raids sub-tabs: "
    .. table.concat(UI:GetFeature("raids").subs, ","))
  check(A.CreateAuditPanel == nil and A.CreateRaidToolsPanel == nil and A.RaidTools == nil and A.BuildSyncSub, "Audit and Raid Tools are gone, Sync is left")
  check(A.GearAudit and A.Readiness and A.SpecChecker, "what other screens read is kept")
  local p, day = CreateFrame("Frame", nil, UIParent), nil
  A:CreateCalendarPanel(p)
  p.calendar.ApplyFilter = function(when) day = when end
  p.SelectSub(nil, nil)
  check(day == nil, "the calendar opened without a day")
  p.SelectSub(nil, 1796900000)
  check(day == 1796900000, "a link with a day opens it there")
end

-- ── 3. "Call /roll": a line, nothing else ──
do
  local LM = A.LootMaster
  local said, sent = {}, 0
  LM.SafeSendChat = function(_, msg, channel) said[#said + 1] = { msg, channel } end
  LM.SafeSendAddon = function() sent = sent + 1 end
  local LINK = "|cffa335ee|Hitem:28770::::::::60:::::|h[Nathrezim Mindblade]|h|r"
  local wasRaid, before = IsInRaid, LM.activeLoot
  LM.testMode = false
  IsInRaid = function() return true end
  GetNumGroupMembers = function() return 20 end
  UnitIsGroupLeader = function() return false end
  UnitIsGroupAssistant = function() return true end
  check(LM:CallForRolls(LINK) == true and #said == 1 and said[1][2] == "RAID_WARNING", "an assistant: a raid warning")
  check(said[1][1]:find(LINK, 1, true) == 1 and said[1][1]:find("/roll", 1, true) and #said[1][1] <= 255, "the item and /roll: " .. said[1][1])
  UnitIsGroupAssistant = function() return false end
  LM:CallForRolls(LINK)
  check(said[2][2] == "RAID", "without assist: the raid channel")
  check(LM.activeLoot == before and sent == 0, "no roll is opened and no addon message sent")
  IsInRaid = function() return false end
  check(LM:CallForRolls(LINK) == false and #said == 2 and LM:CallForRolls(nil) == false, "nothing outside a raid, nothing without an item")
  IsInRaid = wasRaid

  -- ── 4. Shift + click on the item in the roll popup ──
  local linked, shift = {}, false
  HandleModifiedItemClick = function(link) linked[#linked + 1] = link end
  IsShiftKeyDown = function() return shift end
  LM:ShowRollPopup(LINK, 30, 28770, nil)
  local hit = LM.rollPopup.itemHit
  hit.scripts.OnClick(hit)
  check(#linked == 0, "a plain click does nothing")
  shift = true
  hit.scripts.OnClick(hit)
  check(#linked == 1 and linked[1] == LINK, "Shift + click hands the link to the game's own handler")
end

return "ok"
