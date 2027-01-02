-- Raids > Organisation: "My sign-up" in steps (addon/AmazingHub/Features/Raids/OrgSteps.lua) and the views (OrgPanel.lua): built on fake frames, clicked through,
-- saved. Synthetic names only. Run by addon/tests/test_hub_raids.py with ADDON = the AmazingHub folder.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

local NOOP = { __index = function(_, k) if type(k) == "string" and k:match("^%u") then return function() end end end }
local all = {}
local function obj(parent, kind)
  local o = setmetatable({ parent = parent, kind = kind, shown = true, scripts = {}, hooks = {}, text = "", enabled = true }, NOOP)
  all[#all + 1] = o
  function o:SetShown(v) self.shown = v and true or false end
  function o:Show() self.shown = true end
  function o:Hide() self.shown = false end
  function o:IsShown() return self.shown end
  function o:IsVisible() return self.shown end
  function o:SetText(t) self.text = t; if kind == "EditBox" and self.hooks.OnTextChanged then self.hooks.OnTextChanged(self, false) end end
  function o:GetText() return self.text end
  function o:SetScript(k, fn) self.scripts[k] = fn end
  function o:HookScript(k, fn) self.hooks[k] = fn end
  function o:GetWidth() return 0 end
  function o:GetStringHeight() return 12 end
  function o:SetEnabled(v) self.enabled = v and true or false end
  function o:CreateTexture() return obj(self, "Texture") end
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
dofile(ADDON .. "/Features/Raids/OrgSeats.lua")
dofile(ADDON .. "/Features/Raids/Org.lua")
dofile(ADDON .. "/Features/Raids/OrgAlts.lua")
dofile(ADDON .. "/Features/Raids/OrgFix.lua")
dofile(ADDON .. "/Features/Raids/OrgPool.lua")
dofile(ADDON .. "/Features/Raids/OrgPlan.lua")
dofile(ADDON .. "/Features/Raids/OrgEdit.lua")
dofile(ADDON .. "/Features/Raids/OrgSecond.lua")
dofile(ADDON .. "/Features/Raids/OrgPlanning.lua")
dofile(ADDON .. "/Features/Raids/OrgDraft.lua")
dofile(ADDON .. "/Features/Raids/OrgWeek.lua")
dofile(ADDON .. "/Features/Raids/NightCard.lua")
dofile(ADDON .. "/Features/Raids/OrgNight.lua")
dofile(ADDON .. "/Features/Raids/OrgForm.lua")
dofile(ADDON .. "/Features/Raids/OrgSteps.lua")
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
check(not find("Next").parent.shown, "no steps below level 58")

-- At 60, not signed up: the steps, one question a page; Next waits for the answer.
all = {}
level = 60
panel = obj(nil, "Panel")
makePanel()
local F, S = AmazingHub.OrgForm, AmazingHub.OrgSteps.S
local function click(b, ...) b.scripts.OnClick(b, ...) end
-- a button of the page that shows now
local function on(text)
  local page = S.pages[S.mode == "view" and "view" or F.STEPS[S.step][1]].frame
  for _, o in ipairs(all) do
    if rawget(o, "label") and o.parent == page and o.label.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") == text then return o end
  end
end
local nextB = find("Next")
check(S.mode == "steps" and S.step == 1 and nextB.shown and not nextB.enabled, "step 1, Next waits")
check(findText("^Pick at least one role%.$") and not find("Cancel").shown, "and says why")
click(find("2  Raids") or find("|cff7d72632  Raids|r"))
check(S.step == 1, "a later step cannot be opened yet")
click(on("Healer"))
check(findText("Only one role: you get a raid seat less often"), "a healer alone is warned")
click(on("Damage"))
check(not findText("Only one role") and on("1 · Healer") and on("2 · Damage"), "roles show their order")
check(not nextB.enabled and findText("^Would you lead a raid%? Pick an answer%.$"), "the question about leading needs an answer")
click(on("Only in an emergency"))
check(nextB.enabled, "answered")
click(nextB)
check(S.step == 2 and S.pages.raids.frame.shown and not S.pages.role.frame.shown and not nextB.enabled, "one page at a time")
click(on("Hyjal Summit (20)")); click(on("Onyxia's Lair (40)")); click(on("Onyxia's Lair (40)"))
check(findText("^Pick how many nights a week%.$"), "no number of nights is taken for them")
click(on("3")); click(nextB)

-- My week: nothing filled in, every day answered by a click on the answer itself
local cells = {}
for _, o in ipairs(all) do if rawget(o, "day") then cells[o.day .. o.choice] = o end end
local function lit() local n = 0; for _, o in pairs(cells) do if o.selected then n = n + 1 end end; return n end
check(S.step == 3 and lit() == 0 and findText("^Every day needs an answer%.$"), "no day is filled in")
click(cells["1W"]); click(cells["2C"]); click(cells["3B"]); click(cells["3N"])
check(lit() == 3 and cells["3N"].selected and cells["1W"].state == "W" and S.form.w == "WCN????", "one answer a day: " .. S.form.w)
check(not nextB.enabled and findText("^4 days still need an answer%.$"), "counts what is left")
for i = 4, 7 do click(cells[i .. "N"]) end
check(nextB.enabled and findText("three or more days"), "all answered; the hint with fewer than three days")
-- raid hours (admin, 2026-12-15)
local other = find("I can only raid at other hours")
local dds = {}
for _, o in ipairs(all) do
  local opts = rawget(o, "options")
  if opts and #opts == 24 and opts[1].text == "10:00" and opts[24].text == "09:00" then dds[#dds + 1] = o end
end
local fromDD, toDD = dds[1], dds[2]
check(not fromDD.shown and S.form.h == nil, "hours: the guild's time at first")
other.checkbox.onChanged(other.checkbox, true)
check(fromDD.shown and fromDD.value == 20 and toDD.value == 23, "then from the guild's hours")
fromDD.onSelect(fromDD, 18)
check(toDD.value == 21, "from 18:00: to 21:00 (a raid's length)")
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
click(nextB)

-- Dates: "Nothing is different" or a date
check(S.step == 4 and not nextB.enabled and on("Nothing is different"), "the dates need an answer too")
click(on("Nothing is different"))
check(nextB.enabled, "nothing is different")
local cal = S.pages.dates.calendar
local function cell(key) for _, b in ipairs(cal.cells) do if b.dateKey == key then return b end end end
check(not cell("20261209") and not cal.cells[1].enabled, "a past date cannot be clicked")
local d = cell("20261224")   -- a Thursday: Can in the usual week
check(d and d.enabled and d.answer.text == "Can" and not d.selected, "filled in from the usual week")
click(d)
check(cal.menu.frame.shown and cal.menu.title.text == "Thu 24.12" and cal.menu.buttons.C.selected, "a click asks for the answer")
click(cal.menu.buttons.W)
check(not cal.menu.frame.shown and d.answer.text == "Want" and d.selected and d.state == "W" and S.form.d["20261224"] == "W", "a date is marked")
click(d); click(cal.menu.buttons.C)
check(S.form.d == nil, "the usual answer is no exception")
click(d); click(cal.menu.buttons.W); click(d); click(cal.menu.usual)
check(S.form.d == nil and d.answer.text == "Can", "as in my usual week")
click(d); click(cal.menu.buttons.W)
click(nextB)

-- Group: may be skipped; a wrong name is said here, not at the end
check(S.step == 5 and nextB.enabled, "the group can be skipped")
click(on("Competitive"))
S.form.b = "Nobody Known"
click(nextB)
check(S.step == 5 and not nextB.enabled and findText("^\"Nobody Known\" is not on the guild's member list%.$"), "a name nobody has")
S.form.b = "Ann Tester"
-- Left half way (admin, 2026-12-28): no sign-up, but the answers are there after a /reload
S.panel.hooks.OnHide(S.panel)
check(Org.Mine() == nil and AmazingHub.db.org.news["Me Myself-Realm"].draft, "an unfinished sign-up is kept, not sent")
do
  local form = F.Of(nil)
  check(F.TakeDraft(form) and form.w == "WCNNNNN" and form.r == "HD" and form.lead == "res" and form.b == "Ann Tester"
    and form.d["20261224"] == "W" and form.n == 3, "all its answers")
  local seen, keep, now, frame = all, AmazingHub.OrgSteps.S, #all, obj(nil, "Panel")
  AmazingHub.OrgSteps.Build(frame)
  local again = AmazingHub.OrgSteps.S
  check(again.mode == "steps" and again.step == 6 and again.dirty and again.form.w == "WCNNNNN"
    and findText("^Your answers from last time are filled in%.$"), "filled in again after a /reload: step " .. again.step)
  AmazingHub.OrgSteps.S = keep
  for i = #all, now + 1, -1 do all[i] = nil end
end
S.go("steps", 5)
click(nextB)
check(S.step == 6 and nextB.label.text == "Sign up" and Org.Mine() == nil, "Check, nothing saved yet")
check(findText("^Healer, then damage%. Leads a raid in an emergency%.$") and findText("^Hyjal Summit, 3 nights a week at most$")
  and findText("^Competitive, with Ann Tester$") and findText("^Thu 24%.12 .*want"), "the sign-up in words")
local change
for _, o in ipairs(all) do if rawget(o, "label") and o.label.text == "Change" and o.parent == S.pages.check.frame then change = change or o end end
click(change)
check(S.step == 1 and find("6  Check") == nil, "Change goes back to a step")
S.go("steps", 6)
click(nextB)
local mine = Org.Mine()
check(mine and mine.h == "1823" and mine.r == "HD" and mine.s == 2 and mine.n == 3 and mine.w == "WCNNNNN" and mine.d["20261224"] == "W"
  and mine.e == true and mine.l == nil and mine.m == "C" and mine.b == "Ann Tester", "saved: " .. tostring(mine and mine.w))
check(mine.lead == nil and mine.same == nil, "the form's own fields are not saved")
check(AmazingHub.db.org.news["Me Myself-Realm"].draft == nil, "signed up: no draft left")

-- Signed up: the overview.
check(S.mode == "view" and S.pages.view.frame.shown and findText("Not received by an officer yet"), "the overview and the status line")
check(not nextB.shown and not find("Still right").shown, "nothing to save, no Still right on the first day")
check(not findText("^New: the sign%-up goes step by step").shown, "who went through the steps is not asked to")
local vcal = S.pages.view.calendar
local v
for _, b in ipairs(vcal.cells) do if b.dateKey == "20261225" then v = b end end
click(v); click(vcal.menu.buttons.W)
check(S.dirty and nextB.shown and nextB.label.text == "Save" and find("Undo").shown and Org.Mine().d["20261225"] == nil, "a changed date waits for Save")
click(find("Undo"))
check(not S.dirty and not nextB.shown and S.form.d["20261225"] == nil, "Undo")
click(v); click(vcal.menu.buttons.W)
clock = clock + 5
click(nextB)
check(Org.Mine().d["20261225"] == "W" and Org.Mine().f == mine.f and not S.dirty, "saved, the place in the order kept")
-- Left without Save (admin, 2026-12-28): the changes are saved, and the page says so
click(v); click(vcal.menu.buttons.B)
clock = clock + 5
S.panel.hooks.OnHide(S.panel)
check(Org.Mine().d["20261225"] == "B" and Org.Mine().f == mine.f and not S.dirty, "leaving the page saves")
S.panel.hooks.OnShow(S.panel)
check(findText("^Your changes were saved when you left the page%.$") and S.mode == "view", "and says so")
click(v); click(vcal.menu.buttons.W); click(find("Undo"))
local at = Org.Mine().at
clock = clock + 5
S.panel.hooks.OnHide(S.panel)
check(Org.Mine().at == at, "after Undo there is nothing to save")
S.go("one", 5); S.form.b = "Nobody Known"; S.dirty = true
S.leave()
check(Org.Mine().at == at and S.dirty, "an answer that cannot be saved is not saved")
click(find("Cancel"))
S.go("one", 2); click(on("2"))
Org.Mine().at, Org.Mine().x = at + 1, "Officer"
S.leave()
check(Org.Mine().n == 3, "an officer's newer change is not overwritten")
Org.Mine().x = nil
S.go("view"); click(find("Undo"))
S.go("one", 2)
check(nextB.label.text == "Save" and find("Cancel").shown and on("2"), "Change opens one page")
click(on("2")); click(find("Cancel"))
check(S.mode == "view" and Org.Mine().n == 3 and S.form.n == 3, "Cancel changes nothing")
S.go("one", 2); click(on("2")); clock = clock + 5; click(nextB)
check(S.mode == "view" and Org.Mine().n == 2, "saved at once")
-- a day later: Still right; an older sign-up is asked to go through the steps
Org.Mine().ok = clock - 90000
AmazingHub.db.org.news = nil
S.go("view")
check(find("Still right").shown and findText("^New: the sign%-up goes step by step").shown, "Still right, and the steps once")
click(find("Still right"))
check(Org.Mine().ok == clock, "confirmed")
-- saved elsewhere (the reminder, the website): the overview follows
Org.Mine().at = Org.Mine().at + 1; Org.Mine().n = 5
S.go("view")
check(S.form.n == 5 and findText("5 nights a week at most"), "follows a sign-up saved elsewhere")
local asked
AmazingHub.ShowDialog = function(_, which, _, _, data) asked = { which = which, data = data } end
click(find("Withdraw"))
check(asked.which == "AMAZINGHUB_ORG_WITHDRAW" and not Org.Mine().off, "Withdraw asks first")
asked.data.go()
check(Org.Mine().off and S.mode == "steps" and S.step == 1 and S.form.w == F.OPEN and findText("Withdrawn%. Officers will not plan you"), "withdrawn: the steps again")
clock = clock + 5
-- the last page open with everything answered, and the window closed: that is a sign-up
S.form.r, S.form.s, S.form.n, S.form.w, S.form.same, S.dirty = "HD", 2, 3, "WCNNNNN", true, true
F.SetLead(S.form, "no")
S.go("steps", 5); S.leave()
check(Org.Mine().off and AmazingHub.db.org.news["Me Myself-Realm"].draft, "before the last page: a draft")
S.go("steps", 6); S.leave()
check(not Org.Mine().off and Org.Mine().w == "WCNNNNN" and S.mode == "view" and not AmazingHub.db.org.news["Me Myself-Realm"].draft,
  "on the last page: signed up")
clock = clock + 5
check(Org.Save({ r = "HD", s = 2, n = 3, w = "WCNNNNN" }) and not Org.Mine().off, "and signed up again")
-- All on one page and back (admin, 2027-01-01): the same questions under each other; what is filled in stays
do
  S.go("view")
  click(on("All on one page"))
  check(S.mode == "all" and AmazingHub.db.org.onePage, "remembered")
  for _, k in ipairs({ "role", "raids", "week", "dates", "group" }) do check(S.pages[k].frame.shown, k .. " is on it") end
  check(not S.pages.view.frame.shown and not S.pages.check.frame.shown and not nextB.shown, "nothing to save yet")
  check(findText("^For Me Myself%.\n"), "the status line is on it")
  S.form.n, S.dirty = 4, true; S.go("view")
  check(S.mode == "all" and nextB.shown and nextB.enabled and nextB.label.text == "Save", "a change can be saved")
  click(find("Step by step"))
  check(S.mode == "view" and S.form.n == 4 and S.dirty and not AmazingHub.db.org.onePage, "back, the change is still there")
  click(on("All on one page")); clock = clock + 5; click(nextB)
  check(Org.Mine().n == 4 and S.mode == "all" and not S.dirty, "saved, still one page")
  clock = clock + 5; click(find("Withdraw")); asked.data.go()
  check(Org.Mine().off and S.mode == "all" and nextB.label.text == "Sign up" and not nextB.enabled and findText("^Pick at least one role%.$"), "a new sign-up on one page")
  S.form.r, S.form.s, S.form.n = "HD", 2, 3
  S.dirty = true; S.leave()
  check(Org.Mine().off, "not finished: no sign-up")
  click(find("Step by step"))
  check(S.mode == "steps" and S.step == 1 and S.form.r == "HD" and findText("^Would you lead a raid%?"), "the steps go on where an answer is missing")
  click(find("All on one page"))
  F.SetLead(S.form, "no"); S.form.w = "WCNNNNN"; S.go("steps", 1)
  check(nextB.enabled, "the dates are not asked for here")
  clock = clock + 5; click(nextB)
  check(not Org.Mine().off and Org.Mine().n == 3, "signed up")
  click(find("Step by step"))
end
-- Several characters: a row each with roles and priority; linking the ones seen on the account
do
  local before, single = Org.Mine(), S.form.others
  check(#single == 0 and F.STEPS[1][2] == "Role" and find("1  Role"), "one character: as above")
  local A, roster = AmazingHub.OrgAlts, GetGuildRosterInfo
  function GetNumGuildMembers() return 2 end
  function GetGuildRosterInfo(i) return i == 1 and "Ann Tester" or "Alt Myself", "Member", 3, 60, nil, nil, nil, nil, true, nil, "MAGE" end
  clock = clock + 60
  AmazingHubDB = { accountChars = { ["Me Myself-Realm"] = { level = 60 }, ["Alt Myself-Realm"] = { level = 60 } } }
  AmazingHub.AltAutoDetect = { _GuildSet = function() return {} end,
    DetectOwnAlts = function() if not AmazingHub.db.altLinks then return { main = "Me Myself-Realm", group = { "Me Myself-Realm", "Alt Myself-Realm" } } end end,
    LinkOwnAlts = function(_, main, group) AmazingHub.db.altLinks = { [group[2]] = main } end }
  S.go("steps", 1)
  check(on("Link my characters").shown and findText("^Found on your account and not linked yet: Alt Myself%."), "offers to link")
  click(on("Link my characters"))
  check(not on("Link my characters").shown and findText("^Who do you raid with%?$") and find("1  Characters"), "linked: a row each")
  check(#S.form.others == 1 and S.form.p == 1 and S.form.others[1].p == 0 and nextB.enabled, "the other one is not raiding until they say so")
  local rows = {}
  for _, o in ipairs(all) do if rawget(o, "label") and o.parent == S.pages.role.frame and o.shown then
    local t = o.label.text
    rows[t] = rows[t] or {}; table.insert(rows[t], o)
  end end
  check(#rows["Only if needed"] == 2 and #rows["Not raiding"] == 2 and rows["Not raiding"][2].selected and rows["First choice"][1].selected, "priorities")
  click(rows["Also good"][2])
  check(not nextB.enabled and findText("^Pick a role for Alt Myself%.$"), "a raiding character needs a role")
  click(rows["Tank"][2])
  check(nextB.enabled and S.form.others[1].r == "T" and F.Words(S.form, "role"):find("Alt Myself: Tank %(also good%)"), "in words: " .. F.Words(S.form, "role"))
  click(rows["Not raiding"][1]); click(rows["Not raiding"][2])
  check(findText("^Pick at least one character to raid with%.$"), "at least one")
  click(rows["First choice"][1]); click(rows["Only if needed"][2])
  clock = clock + 5
  S.go("one", 1); click(nextB)
  check(Org.Mine().p == 1 and Org.Mine().a1 == "3T Alt Myself" and AmazingHub.db.org.mine["Alt Myself-Realm"].p == 3, "saved for both")
  check(findText("^For all your characters%. "), "the overview says so")
  AmazingHub.db.altLinks, AmazingHub.AltAutoDetect, AmazingHubDB = nil, nil, nil
  AmazingHub.db.org.mine["Alt Myself-Realm"], AmazingHub.db.org.signups["Alt Myself-Realm"] = nil, nil
  function GetNumGuildMembers() return 1 end
  GetGuildRosterInfo = roster
  clock = clock + 60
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
  check(form.cancel and form.cancel.shown and form.tank and form.save and n >= 1, "filled from the sign-up; Save and Cancel")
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
check(findText("^Barrow Deeps .- raid 1$"), "the raid card")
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
  -- the same group on another day, from the raid's own card (admin, 2026-12-28)
  do
    local ext = dd("Extend: add a second")
    check(ext and ext.options[1].text:find("of 9 can come", 1, true), "the days with how many can: " .. tostring(ext and ext.options[1].text))
    local later
    for _, o in ipairs(ext.options) do if o.value:find("^second:") then later = later or o end end
    ext.onSelect(ext, later.value)
    local draft = Plan.DB().drafts[W]
    check(#draft.raids == 2 and draft.raids[2].second and findText("raid 1, second night on "), "copied, and said so")
    check(not dd("Extend: add a second"), "one second night per raid")
    Plan.DropRaid(draft, draft.raids[2].id, {})
    find("Draft").scripts.OnClick()
  end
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
-- each name once, by role (Features/Raids/NightCard.lua), and folded away by a click
check(findText("^Tanks$") and findText("^Healers$") and findText("^Damage$"), "the raiders by role")
check(findText("^Tank Two$") and findText("^Heal One$"), "their names")
check(findText("%d+ of %d+ online%."), "how many are online")
find("Hide names").scripts.OnClick()
check(findText("^Tanks$").parent.shown == false and not find("Close the night").shown, "folded: only its head")
find("Show names").scripts.OnClick()
check(findText("^Tanks$").parent.shown and find("Close the night").shown, "open again")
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
