-- Raids > Organisation, "My sign-up" (addon/AmazingHub/Features/Raids/OrgPanel.lua): built on fake frames, clicked through,
-- saved. Synthetic names only. Run by addon/tests/test_hub_raids.py with ADDON = the AmazingHub folder.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

local NOOP = { __index = function() return function() end end }
local all = {}
local function obj(parent, kind)
  local o = setmetatable({ parent = parent, kind = kind, shown = true, scripts = {}, hooks = {}, text = "", enabled = true }, NOOP)
  all[#all + 1] = o
  function o:SetShown(v) self.shown = v and true or false end
  function o:Show() self.shown = true end
  function o:Hide() self.shown = false end
  function o:IsShown() return self.shown end
  function o:IsVisible() return self.shown end
  function o:SetText(t) self.text = t end
  function o:GetText() return self.text end
  function o:SetScript(k, fn) self.scripts[k] = fn end
  function o:HookScript(k, fn) self.hooks[k] = fn end
  function o:SetEnabled(v) self.enabled = v and true or false end
  function o:HasFocus() return false end
  return o
end
function CreateFrame(kind, _, parent) return obj(parent, kind) end

local clock = 1796900000
function GetServerTime() return clock end
function GetTime() return clock end
function time() return clock end
local level = 60
function UnitLevel() return level end
function GetRealmName() return "Realm" end
function GetNumGuildMembers() return 1 end
function GetGuildRosterInfo() return "Ann Tester", "Member", 3, 60, nil, nil, nil, nil, true, nil, "MAGE" end

local UI = { GAP = 8, SCROLL_GUTTER = 14 }
local function button(parent, text)
  local b = obj(parent, "Button")
  b.label = obj(b, "FontString"); b.label.text = text
  return b
end
function UI:CreateScrollFrame(parent) return obj(parent, "Scroll"), obj(parent, "Content") end
function UI:BindScrollChildWidth() end
function UI:CreateSectionTitle(parent, text) local t = obj(parent, "FontString"); t.text = text; return t end
function UI:CreateText(parent, text) local t = obj(parent, "FontString"); t.text = text; return t end
function UI:CreateHeaderText(parent, text) local t = obj(parent, "FontString"); t.text = text; return t end
function UI:CreateButton(parent, text) return button(parent, text) end
function UI:SetSelected(b, on) b.selected = on and true or false end
function UI:SetStateLine(b, state, dim) b.state, b.dim = state, dim and true or false end
function UI:SetButtonVariant() end
function UI:CreateInput(parent) return obj(parent, "EditBox") end
function UI:CreateCheckbox(parent, text)
  local f = obj(parent, "Frame"); f.label = obj(f, "FontString"); f.label.text = text
  local cb = obj(f, "CheckButton")
  function cb:SetChecked(v) self.checked = v and true or false end
  function cb:GetChecked() return self.checked end
  f.checkbox = cb
  return f
end
function UI:CreateDropdown(parent)
  local dd = button(parent, "")
  function dd:SetOptions(o) self.options = o end
  function dd:SetValue(v) self.value = v end
  function dd:GetValue() return rawget(self, "value") end
  function dd:SetPlaceholder(t) self.placeholder = t end
  return dd
end
function UI:GetFeature() return nil end

AmazingHub = {
  db = { profile = {}, members = {} },
  UI = UI,
  Colors = {},
  Compat = { PlayerName = function() return "Me Myself" end, RealmOffset = function() return 3600 end, After = function() end },
}
function AmazingHub:GetPlayerKey(name) return name .. "-Realm" end
function AmazingHub:KeyOfRosterName(full) return full .. "-Realm" end
function AmazingHub:LocalMemberKey(key) return key end
function AmazingHub:WholeRoster() return { "Ann Tester" } end
local officer = false
function AmazingHub:IsOfficer() return officer end
function AmazingHub:IsOfficerByName() return officer end
AmazingHub.SyncService = { OFFICER_DOMAINS = {}, MEMBER_ACTIONS = {}, On = function() end, Publish = function() return "id" end }
function AmazingHub:SafeCall(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then error(err, 0) end
  return ok
end

dofile(ADDON .. "/Features/Raids/OrgSolver.lua")
dofile(ADDON .. "/Features/Raids/Org.lua")
dofile(ADDON .. "/Features/Raids/OrgFix.lua")
dofile(ADDON .. "/Features/Raids/OrgPool.lua")
dofile(ADDON .. "/Features/Raids/OrgPlan.lua")
dofile(ADDON .. "/Features/Raids/OrgEdit.lua")
dofile(ADDON .. "/Features/Raids/OrgPlanning.lua")
dofile(ADDON .. "/Features/Raids/OrgDraft.lua")
dofile(ADDON .. "/Features/Raids/OrgWeek.lua")
dofile(ADDON .. "/Features/Raids/OrgNight.lua")
dofile(ADDON .. "/Features/Raids/OrgPanel.lua")
local Org = AmazingHub.Org

-- The screens' tabs are the Raids tab's (Features/Roster/RosterFrame.lua, addon/tests/hub_tabs.lua): a button each here.
local panel
local function makePanel()
  AmazingHub:CreateOrgPanel(panel)
  for _, v in ipairs(panel.viewList) do
    v.button = button(panel, v.label)
    v.button:SetShown(not v.officers or officer)
    v.button.scripts.OnClick = function() panel.SelectView(v.key) end
  end
end

local function find(text)
  for _, o in ipairs(all) do
    if rawget(o, "label") and o.label.text == text then return o end
  end
end
local function findText(pattern)
  for _, o in ipairs(all) do
    if o.kind == "FontString" and type(o.text) == "string" and o.text:find(pattern) then return o end
  end
end

-- Below level 58: one line, no form.
level = 57
panel = obj(nil, "Panel")
makePanel()
check(findText("^Sign%-up opens at level 58%. You are level 57%.$"), "the level line")
check(not find("Save").shown, "no form below level 58")

-- At 60: the form; click roles, a raid, a day, a date; save.
all = {}
level = 60
panel = obj(nil, "Panel")
makePanel()
check(find("Save").shown, "the form at level 60")
find("Healer").scripts.OnClick()
check(findText("Only one role: you get a raid seat less often"), "a healer alone is warned")
find("Damage").scripts.OnClick()
check(not findText("Only one role") and findText("a second role gives you more seats"), "two roles: the plain hint")
check(find("1 · Healer") and find("2 · Damage"), "roles show their order")
local days = {}
for _, o in ipairs(all) do
  if rawget(o, "label") and o.label.text:find("^%a%a%a · No$") then days[#days + 1] = o end
end
check(#days == 7 and days[1].label.text == "Wed · No", "seven days from Wednesday: " .. tostring(days[1] and days[1].label.text))
days[1].scripts.OnClick()
days[2].scripts.OnClick(); days[2].scripts.OnClick()
check(days[1].label.text == "Wed · Want" and days[2].label.text == "Thu · Can", "days step")
check(days[1].state == "W" and days[2].state == "C" and days[3].state == "N", "each day carries its answer's colour")
days[3].scripts.OnClick(); days[3].scripts.OnClick(); days[3].scripts.OnClick()
check(days[3].label.text == "Fri · Backup only" and days[3].state == "B", "backup")
days[3].scripts.OnClick()
check(days[3].state == "N", "and back to no")
check(findText("three or more nights"), "the hint with fewer than three nights")
local raid
for _, o in ipairs(all) do
  if rawget(o, "label") and o.label.text == "Hyjal Summit (20)" then raid = o end
end
raid.checkbox.checked = true
raid.checkbox.onChanged(raid.checkbox, true)
-- how they like to raid (admin, 2026-12-16)
local comp, relaxed = find("Competitive"), find("Relaxed")
check(comp and relaxed and comp.shown and not comp.checkbox.checked, "two boxes, neither ticked")
comp.checkbox.onChanged(comp.checkbox, true); relaxed.checkbox.onChanged(relaxed.checkbox, true)
check(comp.checkbox.checked and relaxed.checkbox.checked, "both may be ticked")
relaxed.checkbox.onChanged(relaxed.checkbox, false)
local dateBtn
for _, o in ipairs(all) do
  if rawget(o, "label") and o.label.text == "24.12" then dateBtn = o end
end
check(dateBtn and dateBtn.enabled, "a date six weeks ahead is offered")
dateBtn.scripts.OnClick(dateBtn)
check(dateBtn.label.text == "24.12 W" and dateBtn.state == "W" and not dateBtn.dim, "a date override is marked")
for _, o in ipairs(all) do
  if rawget(o, "label") and o.label.text == "25.12" then check(rawget(o, "state") == nil, "a date like its weekday has no line") end
end
-- raid hours (admin, 2026-12-15)
local fromDD, toDD
for _, o in ipairs(all) do
  local opts = rawget(o, "options")
  if opts and opts[1] and opts[1].text == "20:00 to 23:00" then fromDD = o end
  if opts and opts[1] and opts[1].text == "10:00" and opts[24] and opts[24].text == "09:00" and #opts == 24 then toDD = o end
end
check(fromDD and toDD and fromDD.value == -1 and findText("The guild raids 20:00 to 23:00"), "hours: the guild's time, by its hours, at first")
fromDD.onSelect(fromDD, 18)
check(toDD.value == 21, "from 18:00: to 21:00 (a raid's length) at first")
toDD.onSelect(toDD, 1)
check(toDD.value == 1, "to 01:00, past midnight")
fromDD.onSelect(fromDD, 2)
check(findText("^02:00 is after midnight: for Friday that is the night from Friday to Saturday%.$"), "a start after midnight is explained")
fromDD.onSelect(fromDD, 18)
toDD.onSelect(toDD, 19)
check(findText("rarely fit"), "a window shorter than a raid warns")
toDD.onSelect(toDD, 23)
local Plan = AmazingHub.OrgPlan
check(Plan.TimeLabel({ hours = 3, slotHour = 20, slotMinute = 0 }, { st = 17 }, true) == "17:00 to 20:00 server time", "a raid's own time")
find("Save").scripts.OnClick()
local mine = Org.Mine()
check(mine and mine.h == "1823" and mine.r == "HD" and mine.s == 2 and mine.w == "WCNNNNN" and mine.d["20261224"] == "W",
  "saved: " .. tostring(mine and mine.w))
check(mine.m == "C", "saved as competitive")
check(findText("Not received by an officer yet"), "the status line")
check(find("Withdraw").shown and not find("Still right").shown, "withdraw shown, still right only after 14 days")

-- A past date is not offered.
for _, o in ipairs(all) do
  if rawget(o, "label") and o.label.text == "09.12" then check(not o.enabled, "a past date cannot be clicked") end
end
-- Members see no Planning button; officers see Planning with the numbers, the nights and the list.
check(not find("Planning").shown, "no Planning for a member")
AmazingHub.db.org.signups["Ann Tester-Realm"] = { rec = { v = 1, at = clock, ok = clock, r = "TD", l = true, s = 1, n = 2,
  w = "WWNNNNN" }, src = "own", got = clock }
officer = true
all = {}
panel = obj(nil, "Panel")
makePanel()
check(find("Planning").shown, "officers see Planning")
find("Planning").scripts.OnClick()
check(find("Next week, from Wed 16.12") and find("This week, from Wed 09.12"), "the week to plan")
check(findText("^Signed up: 1%. Not counted: 0 stale, 0 below level 58, 0 withdrawn, 1 gone"), "pool numbers: " .. tostring((findText("^Signed up") or {}).text))
check(findText("approved leads?: enough for") or findText("can tank: enough") or findText("can heal: enough"), "the bottleneck line")
check(findText("^Wed 16%.12$"), "nights against roles")
local approve = find("Approve lead")
check(approve and approve.shown and approve.key == "Ann Tester-Realm", "an offer to lead can be approved")
approve.scripts.OnClick(approve)
check(AmazingHub.Org.Leads()["Ann Tester-Realm"] and find("Remove lead"), "approved")
-- Edit and Remove a member's sign-up (admin, 2026-12-16)
do
  local held = function() return AmazingHub.db.org.signups["Ann Tester-Realm"].rec end
  local e = find("Edit")
  check(e and e.shown and e.key == "Ann Tester-Realm", "each sign-up has Edit")
  e.scripts.OnClick(e)
  check(panel.ActiveView() == "edit" and findText("^Correct a sign%-up$") and findText("^For Ann Tester%. They see that you changed it"), "the form of that member")
  local n = 0
  local form = {}
  for _, o in ipairs(all) do
    if rawget(o, "label") and o.label.text == "Cancel" then form.cancel = o end
    if rawget(o, "label") and o.label.text == "1 \194\183 Tank" then form.tank = o end
    if rawget(o, "label") and o.label.text == "Save" then form.save = o; n = n + 1 end
  end
  check(form.cancel and form.cancel.shown and form.tank and n == 2, "filled from the sign-up; Save and Cancel")
  form.cancel.scripts.OnClick()
  check(panel.ActiveView() == "planning" and held().x == nil, "Cancel changes nothing")
  find("Edit").scripts.OnClick(find("Edit"))
  form.tank.scripts.OnClick()
  form.save.scripts.OnClick()
  check(panel.ActiveView() == "planning" and held().r == "D" and held().x == "Me Myself" and held().l == true, "saved: " .. tostring(held().r) .. tostring(held().x))
  check(findText("^Saved and sent: Ann Tester's sign%-up%.$") and findText("changed by Me Myself"), "and said over the list and in it")
  local dialog
  AmazingHub.ShowDialog = function(_, which, text, _, data) dialog = { which = which, text = text, data = data } end
  local r = find("Remove")
  r.scripts.OnClick(r)
  check(dialog.which == "AMAZINGHUB_ORG_REMOVE" and dialog.text:find("^Take Ann Tester off the raid sign%-up") and not held().off, "asks first")
  dialog.data.go()
  check(held().off and findText("^Ann Tester is off the sign%-up%.$") and not r.shown, "removed: " .. tostring(held().off) .. " " .. tostring(r.shown) .. " " .. tostring((findText("is off the") or {}).text))
end
find("Save settings").scripts.OnClick()
check(findText("^Saved and sent to the guild%.$") and AmazingHub.db.org.cfgDoc.rev == 1, "settings saved")

-- O4: Draft (officers) and This week (everyone). A 10 of synthetic raiders who all want Wednesday.
local people = { { "Ann Tester", "TD", "WARRIOR", true }, { "Tank Two", "TD", "DRUID" }, { "Heal One", "HD", "PRIEST" },
  { "Heal Two", "HD", "SHAMAN" } }
for i, c in ipairs({ "MAGE", "ROGUE", "HUNTER", "WARLOCK", "PALADIN", "MAGE" }) do people[#people + 1] = { "Dps N" .. i, "D", c } end
function GetNumGuildMembers() return #people end
function GetGuildRosterInfo(i) local r = people[i]; return r[1], "Member", 3, 60, nil, nil, nil, nil, true, nil, r[3] end
clock = clock + 60   -- the roster is read again after 30 s
for _, r in ipairs(people) do
  AmazingHub.db.org.signups[r[1] .. "-Realm"] = { rec = { v = 1, at = clock, ok = clock, r = r[2], l = r[4], s = 1, n = 1,
    w = "WNNNNNN" }, src = "own", got = clock }
end
AmazingHub.Compat.EpochOfRealm = function() return clock + 86400 * 7 end
function AmazingHub:ShowDialog(_, _, _, data) if data and data.go then data.go() end end
local events, made = {}, 0
AmazingHub.Calendar = { GetEvents = function() return events end,
  Create = function(_, title, when, size, note) made = made + 1; events["E" .. made] = { id = "E" .. made, title = title, note = note }; return events["E" .. made] end,
  Update = function() end, Cancel = function() end, Rsvp = function() end }
all = {}
panel = obj(nil, "Panel")
makePanel()
check(find("This week") and find("Draft").shown, "This week and Draft views")
find("Draft").scripts.OnClick()
check(findText("^No draft for this week%. 10 raiders in the pool%. Propose makes one%.$"), "no draft yet")
find("Propose").scripts.OnClick()
check(findText("^Draft %(only you see it%): 1 raids, 10 seats, 0 rule problems%.$"), "a draft of one raid: " .. tostring((findText("^Draft") or {}).text))
check(findText("^Barrow Deeps .- group 1$"), "the raid card")
local seat
for _, o in ipairs(all) do if rawget(o, "placeholder") and tostring(o.placeholder):find("Dps N1") then seat = o end end
check(seat and seat.options and #seat.options >= 2, "a seat is a menu")
-- both roles of a player, replace, the Add lists and a raid by hand (admin, 2026-12-16)
do
  local Plan = AmazingHub.OrgPlan
  local W = AmazingHub.Org.WeekNum(clock) + 1
  local function dd(words)
    for _, o in ipairs(all) do if rawget(o, "placeholder") and o.shown and tostring(o.placeholder):find(words, 1, true) then return o end end
  end
  check(dd("Tank Two +D"), "a seat names the other role")
  local tank, has = dd("Tank Two +D"), {}
  for _, o in ipairs(tank.options) do has[o.value] = o end
  check(has["role:D"] and has["role:D"].text == "Play as damage" and has["-by"].disabled, "its menu: the other role, and who can replace")
  check(dd("+ tank") and dd("+ healer") and dd("+ damage"), "an Add list per role")
  check(dd("+ tank").options[1].disabled, "which says when nobody is left")
  tank.onSelect(tank, "out")
  check(dd("+ damage").options[1].value == "Tank Two-Realm" and dd("+ tank").options[1].text == "Tank Two (Want), also damage", "taken out: in both lists")
  dd("Dps N1").onSelect(dd("Dps N1"), "by:TTank Two-Realm")
  check(dd("T  Tank Two") and not dd("Dps N1"), "replaced in one step")
  -- a second night
  local what, night
  for _, o in ipairs(all) do
    if rawget(o, "placeholder") == "Add a raid ..." then what = o elseif rawget(o, "placeholder") == "on ..." then night = o end
  end
  find("Add").scripts.OnClick()
  check(findText("^Pick the raid and the night first%.$"), "asks for both")
  what:SetValue("second:" .. Plan.RaidId(W, 10, 0)); night:SetValue(2)
  find("Add").scripts.OnClick()
  check(findText("^Added: Barrow Deeps .- second night on Thu 17%.12"), "added: " .. tostring((findText("^Added") or {}).text))
  check(#Plan.DB().drafts[W].raids == 2 and findText("second night$"), "its card")
  Plan.DB().drafts[W] = nil
  find("Draft").scripts.OnClick()
  find("Propose").scripts.OnClick()
end
find("Publish").scripts.OnClick()
check(made == 1 and findText("^Published%. Members see it"), "published with one calendar event")
-- O5: the raid night view lists the published raid with Invite, who is missing, Close the night.
find("Raid night").scripts.OnClick()
check(find("Invite") or find("Start raid"), "the invite button")
check(findText("^Missing, online: "), "who is missing")
-- DBM or BigWigs (Features/Leadership/PlayerSetup.lua): who has none, and of whom it is not known
AmazingHub.PlayerSetup = { Without = function(keys) return { keys[1] }, {} end }
find("Raid night").scripts.OnClick()
check(findText("^No raid addon %(DBM or BigWigs%): "), "who runs no raid addon")
check(not findText("^Raid addon not known"), "nobody unknown: no line")
find("Close the night").scripts.OnClick()
check(findText("^Closed Barrow Deeps"), "closed: " .. tostring((findText("^Closed") or {}).text))
check(AmazingHub.db.org.statsDoc and AmazingHub.db.org.statsDoc.rev == 1, "the counts are kept")
-- This week, as a seated member
AmazingHub.Compat.PlayerName = function() return "Heal One" end
officer = false
all = {}
panel = obj(nil, "Panel")
makePanel()
find("This week").scripts.OnClick()
check(findText("^Next week, from Wed 16%.12$"), "next week's plan shown")
check(findText("Your role: healer%.$"), "my seat and role")
find("Can't make it").scripts.OnClick()
check(AmazingHub.OrgPlan.MyAnswer(AmazingHub.Org.WeekNum(clock) + 1, AmazingHub.OrgPlan.Published(AmazingHub.Org.WeekNum(clock) + 1).raids[1].id).a == "no",
  "the answer is stored")
check(findText("^Healers: Heal One %(no%), Heal Two$") or findText("^Healers: Heal Two, Heal One %(no%)$") or findText("Heal One %(no%)"), "the whole plan shows the answer")
-- a member with no seat: no rosters of other raids (admin, 2026-12-09)
AmazingHub.Compat.PlayerName = function() return "Nobody Here" end
all = {}
panel = obj(nil, "Panel")
makePanel()
find("This week").scripts.OnClick()
check(not findText("^Healers: ") and not findText("^The whole plan") and not findText("^Your raids"), "no other raids' rosters")
print("ok")
