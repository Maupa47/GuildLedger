-- Settings > Officers (Features/Pack/OfficerSettings.lua) on the whole hub, loaded in the order of its TOC. Run by
-- test_hub_pack.py after the frames of hub_pack_hooks.lua (its part before "local A, UI"), which remember texts and scripts.
local A = AmazingHub
local OS, Org, LP, D = A.OfficerSettings, A.Org, A.LootPack, A.Discipline
local officer = true
local printed = {}
A.db = { settings = { officerMaxRank = 3, officerMaxRankAt = 5, modules = {} }, members = {}, altLinks = {}, org = {},
  points = { mode = "dkp", config = { bossAward = 10, packDE = { "Dora" } }, standings = {}, log = {} },
  mentions = { enabled = true, officer = false }, lootMaster = {}, profile = {} }
function A:IsOfficer() return officer end
function A:Print(m) printed[#printed + 1] = m end
function A:SafeCall(fn, ...) return fn(...) end
function GetServerTime() return 1798800000 end
function strtrim(s) return (tostring(s):gsub("^%s+", ""):gsub("%s+$", "")) end

function UnitName() return "Maupa" end
function GetRealmName() return "Realm" end
function UnitClass() return "Mage", "MAGE" end
function UnitFactionGroup() return "Alliance" end
function IsInGuild() return true end
A.SyncService.Publish = function() return true end

local function visible(o, top)
  while o and o ~= top do if not o.shown then return false end o = o.parent end
  return o == top
end
local function tagged(top, field, value)
  local out = {}
  for _, o in ipairs(made) do
    if rawget(o, field) ~= nil and (value == nil or o[field] == value) and visible(o, top) then out[#out + 1] = o end
  end
  return out
end
local function labelled(top, text)
  for i = #made, 1, -1 do
    local o = made[i]
    if o.label and o.label.text == text and visible(o, top) then return o end
  end
end
local content = CreateFrame("Frame", nil, UIParent)
local F = A:RefreshSettingsPanel(content, "officers")

-- ── The closed page is the overview ───────────────────────────────────────
local titles, head = {}, {}
for _, h in ipairs(F.__amzHeads) do
  titles[#titles + 1], head[h.title] = h.title, h
  check(h.fs.text == "+  " .. h.title, "starts closed: " .. h.title)
end
for _, t in ipairs({ "Loot: points", "Loot: bidding, reserves and rolls", "Loot: disenchanters and bank characters",
  "Loot: special items", "Raids: sign-up and times", "Raids: seats", "Raids: weights of the draft",
  "Raids: second nights and old screens", "Calendar events", "Warnings", "Notes, safe list and history (this PC)",
  "Officer messages (this PC)", "More officer pages" }) do
  check(head[t], "has the section: " .. t .. " (" .. table.concat(titles, " | ") .. ")")
end
check(#tagged(content, "orgKey") == 0 and #tagged(content, "packKey") == 0, "closed sections draw nothing")
for _, h in ipairs(F.__amzHeads) do h.btn:Fire("OnClick") end

-- ── Nothing officers can change is missing ────────────────────────────────
for key, def in pairs(Org.DEFAULTS) do
  if key == "stillRightDays" then   -- kept for older clients only
  elseif type(def) == "boolean" then
    local there = false
    for _, s in ipairs(A.OrgSettings.switches) do there = there or (s[1] == key and labelled(content, s[2]) ~= nil) end
    check(there, "the raid switch " .. key)
  else
    check(#tagged(content, "orgKey", key) == 1, "the raid number " .. key)
  end
end
for key in pairs(LP.KEYS) do check(#tagged(content, "packKey", key) == 1, "the loot number " .. key) end
for _, f in ipairs(A.PointsFields) do
  local hidden = f.epgp or A.LootHidden(f.key)
  if not hidden then check(#tagged(content, "pointsKey", f.key) == 1, "the points number " .. f.key) end
end
check(#tagged(content, "packName", "de:Dora") == 1 and #tagged(content, "packItemBox") == 1, "the lists of names and items")

-- ── The raid numbers: one Save a section, over what is in force ───────────
local box = tagged(content, "orgKey", "w_want")[1]
check(box.text == "10", "a weight shows its value")
Org.SetCfg({ tries = 20, staleDays = 30 })
local rev = Org.DB().cfgDoc.rev
box:SetText("12"); box:Fire("OnTextChanged", true)
F:Refresh()
check(box.text == "12", "a typed number survives a refresh")
check(tagged(content, "orgKey", "staleDays")[1].text == "30", "another section shows what another officer set")
local function saveOf(b)   -- the Save button of the box's section
  local y
  for i, r in ipairs(F.rows) do if r.obj == b.parent.parent then y = i end end
  return F.rows[y + 1].obj.buttons[1], F.rows[y + 2].obj
end
local save, status = saveOf(box)
save:Fire("OnClick")
check(Org.Cfg().w_want == 12 and Org.Cfg().staleDays == 30 and Org.Cfg().tries == 20, "Save keeps every other setting")
check(Org.DB().cfgDoc.rev == rev + 1 and status.text == "Saved and sent to the guild.", "in one message to the guild")
box:SetText("99"); box:Fire("OnTextChanged", true)
save:Fire("OnClick")
check(Org.Cfg().w_want == 12 and status.text:find('Seated on a "want" night', 1, true), "a refusal names the setting: " .. status.text)
box:SetText("x"); box:Fire("OnTextChanged", true); save:Fire("OnClick")
check(Org.Cfg().w_want == 12 and status.text:find("is not a number", 1, true), "a word is no number")
local second = labelled(content, "A second night for an unfinished 20")
second.checkbox.onChanged(second.checkbox, true)
check(Org.Cfg().second20 == true and Org.Cfg().staleDays == 30, "a switch saves at once")

-- ── A form drawn by the Loot tab's own function ───────────────────────────
local boss = tagged(content, "pointsKey", "bossAward")[1]
F:Refresh()
check(tagged(content, "pointsKey", "bossAward")[1] == boss, "nothing changed: not drawn again")
A.db.points.config.bossAward = 15
F:Refresh()
check(tagged(content, "pointsKey", "bossAward")[1].text == "15", "a number another officer changed is drawn")
check(tagged(content, "packKey", "floorOutside")[1].text == "0", "a floor of zero reads 0, not -0")

-- ── Warnings ──────────────────────────────────────────────────────────────
local step = labelled(content, "Suggest a ban for 7 days")
check(step, "step 4 shows the ladder's ban")
step.onSelect(step, 14)
local l = D:GetLadder()
check(#l == 4 and l[1].action == "none" and l[3].action == "rank" and l[4].action == "tempban" and l[4].days == 14, "a step is changed alone")
local long = OS.WithStep({ { action = "rank" } }, 2, "none")
check(#long == 4 and long[1].action == "rank" and long[2].action == "none" and long[4].action == "rank", "a short ladder keeps its meaning")

-- ── The search, and everybody else ────────────────────────────────────────
local function found(label, page)
  local n = 0
  for _, e in ipairs(A.SettingsPlus.Index()) do if e.label == label and (not page or e.page == page) then n = n + 1 end end
  return n
end
check(found("Points per boss", "officers") == 1 and found("Seats per raid") == 0, "the search finds a number here")
officer = false
check(found("Points per boss") == 0 and found("Officers", "officers") == 0, "a member's search does not")
local other = CreateFrame("Frame", nil, UIParent)
A:RefreshSettingsPanel(other, "officers")
check(#tagged(other, "orgKey") == 0 and not labelled(other, "Undo changes") and other.__settingsShape:find("^rules:member"),
  "a member who follows a link lands on Guild rules")
return "ok"
