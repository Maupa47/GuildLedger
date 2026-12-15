----------------------------------------------------------------------
-- Amazing Hub - who plays with what (Amazing Forever Guild Pack; our own file, not upstream; admin, 2026-12-15)
--   Each client says in its member data (Core/DataCollector.lua, GetBroadcastData: field `setup`, shared/schema.md 5b)
--   which of the raid addons in ADDONS runs, with its version, and whether the hub wears the Classic or the Modern
--   look. Nothing about any other addon is read or sent. A member on an older pack sends no `setup`: "not known".
--   Shown to officers: Leadership > Addons and look, and on Raid night's Raid page (who in the raid has none).
----------------------------------------------------------------------
local Setup = {}
AmazingHub.PlayerSetup = Setup

-- key on the wire, the addon's folder, the name shown
Setup.ADDONS = { { key = "dbm", folder = "DBM-Core", name = "DBM" }, { key = "bw", folder = "BigWigs", name = "BigWigs" } }
Setup.LOOKS = { c = "Classic", m = "Modern" }
Setup.VERSION_MAX = 24

-- A version as it may be kept and shown: printable, short, no colour codes; "" when it says nothing.
function Setup.CleanVersion(v)
    if type(v) ~= "string" then return "" end
    v = v:gsub("|", ""):gsub("[^%w%.%-_+ ]", "")
    return (v:sub(1, Setup.VERSION_MAX):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- This client's own, as it goes out.
function Setup.Mine()
    local out, A = { l = "c", a = {} }, C_AddOns
    local Style = AmazingHub.Style
    if Style and Style.Current and Style:Current() == "amazinghub" then out.l = "m" end
    if not (A and A.IsAddOnLoaded) then out.a = nil return out end   -- cannot tell: not known, rather than "none"
    for _, d in ipairs(Setup.ADDONS) do
        if A.IsAddOnLoaded(d.folder) then
            out.a[d.key] = Setup.CleanVersion(A.GetAddOnMetadata and A.GetAddOnMetadata(d.folder, "Version") or "")
        end
    end
    return out
end

-- What a member's data says, checked: { look = "Classic"|"Modern"|nil, addons = { { name, version } }|nil }, or nil
-- when it says nothing (an older pack). addons = {} means: none of them runs.
function Setup.Of(member)
    local s = type(member) == "table" and member.setup or nil
    if type(s) ~= "table" then return nil end
    local out = { look = type(s.l) == "string" and Setup.LOOKS[s.l] or nil }
    if type(s.a) == "table" then
        out.addons = {}
        for _, d in ipairs(Setup.ADDONS) do
            if type(s.a[d.key]) == "string" then
                out.addons[#out.addons + 1] = { name = d.name, version = Setup.CleanVersion(s.a[d.key]) }
            end
        end
    end
    return out
end

local function members() return AmazingHub.db and AmazingHub.db.members or {} end
local function myKey() return AmazingHub.Org and AmazingHub.Org.MyKey and AmazingHub.Org.MyKey() or nil end

function Setup.OfKey(key)
    if key == myKey() then return Setup.Of({ setup = Setup.Mine() }) end
    return Setup.Of(members()[key])
end

-- "DBM 1.2.3, BigWigs 400", "none", or nil when it is not known.
function Setup.AddonText(of)
    if not (of and of.addons) then return nil end
    if #of.addons == 0 then return "none" end
    local out = {}
    for _, a in ipairs(of.addons) do out[#out + 1] = a.name .. (a.version ~= "" and (" " .. a.version) or "") end
    return table.concat(out, ", ")
end

-- Every guild character: { key, name, class, level, online, look, addons (text or nil), hub (has the pack), version }.
function Setup.List()
    local out = {}
    local roster = AmazingHub.Org and AmazingHub.Org.Roster and AmazingHub.Org.Roster() or {}
    local me = myKey()
    for key, r in pairs(roster) do
        local m, of = members()[key], Setup.OfKey(key)
        local hub = key == me or (type(m) == "table" and m.lastUpdate ~= nil)
        out[#out + 1] = { key = key, name = tostring(r.name):match("^([^-]+)") or r.name, class = r.class, level = r.level or 0, online = r.online and true or false,
            hub = hub, look = of and of.look, addons = Setup.AddonText(of), at = key == me and math.huge or (m and m.lastUpdate) or 0,
            version = key == me and AmazingHub.VERSION or (m and type(m.addonVersion) == "string" and m.addonVersion) or nil }
    end
    table.sort(out, function(a, b)
        if a.name ~= b.name then return tostring(a.name) < tostring(b.name) end
        return a.key < b.key
    end)
    return out
end

-- The filters of the officers' list.
Setup.FILTERS = {
    { value = "all", text = "Everyone with the pack", keep = function(r) return r.hub end },
    { value = "none", text = "No raid addon", keep = function(r) return r.hub and r.addons == "none" end },
    { value = "unknown", text = "Not known yet (older pack)", keep = function(r) return r.hub and not r.addons end },
}
function Setup.Filter(list, which, online)
    local keep = Setup.FILTERS[1].keep
    for _, f in ipairs(Setup.FILTERS) do if f.value == which then keep = f.keep end end
    local out = {}
    for _, r in ipairs(list) do if keep(r) and (not online or r.online) then out[#out + 1] = r end end
    return out
end

-- How many players wear which look: a player counts once, with the character heard last (the look is the account's).
function Setup.Looks(list)
    local of = {}
    for _, r in ipairs(list) do
        if r.hub then
            local T = AmazingHub.ChatTag   -- the main's name (Features/Roster/ChatTag.lua)
            local main = T and T.MainName and T.MainName(r.key) or r.key
            local had = of[main]
            if not had or (r.look and not had.look) or ((r.look ~= nil) == (had.look ~= nil) and r.at > had.at) then of[main] = r end
        end
    end
    local n = { Classic = 0, Modern = 0, unknown = 0 }
    for _, r in pairs(of) do local k = r.look or "unknown"; n[k] = n[k] + 1 end
    return n
end

-- Of these member keys: who runs no raid addon, and of whom it is not known (Raid night's Raid page).
function Setup.Without(keys)
    local none, unknown = {}, {}
    for _, key in ipairs(keys) do
        local text = Setup.AddonText(Setup.OfKey(key))
        if text == "none" then none[#none + 1] = key elseif not text then unknown[#unknown + 1] = key end
    end
    return none, unknown
end

----------------------------------------------------------------------
-- Leadership > Addons and look (ManagementPanel.lua builds its sub-tabs by name)
----------------------------------------------------------------------
function AmazingHub.BuildSetupSub(_, panel)
    local UI, C = AmazingHub.UI, AmazingHub.Colors
    local refresh
    local title = UI:CreateSectionTitle(panel, "ADDONS AND LOOK", true)
    title:SetPoint("TOPLEFT", 0, -2)
    local function text(size, y, col)
        local fs = UI:CreateText(panel, "", size, col.r, col.g, col.b)
        fs:SetPoint("TOPLEFT", 0, y)
        fs:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, y)
        fs:SetJustifyH("LEFT")
        return fs
    end
    text(11, -24, C.silver):SetText("Which raid addon (DBM or BigWigs) runs for whom, and which look of the hub they use. Only "
        .. "members whose pack is newer than 0.11.0 say it.")
    local looks = text(12, -56, C.text)
    local filter = UI:CreateDropdown(panel, 210, 22)
    filter:SetPoint("TOPLEFT", 0, -78)
    filter:SetOptions(Setup.FILTERS)
    filter:SetValue("all")
    filter.onSelect = function() refresh() end
    local online = UI:CreateCheckbox(panel, "Online only", 18)
    online:SetPoint("LEFT", filter, "RIGHT", 12, 0)
    online.checkbox.onChanged = function() refresh() end
    local count = text(11, -108, C.textSoft)

    local holder = CreateFrame("Frame", nil, panel)
    holder:SetPoint("TOPLEFT", 0, -128)
    holder:SetPoint("BOTTOMRIGHT", 0, 0)
    local function createRow(parent)
        local row = CreateFrame("Frame", nil, parent, "BackdropTemplate")
        row:SetHeight(22)
        row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
        row.nameFS = UI:CreateText(row, "", 11)
        row.lookFS = UI:CreateText(row, "", 10, C.textSoft.r, C.textSoft.g, C.textSoft.b)
        row.addonFS = UI:CreateText(row, "", 11, C.text.r, C.text.g, C.text.b)
        row.nameFS:SetPoint("LEFT", 8, 0); row.nameFS:SetWidth(170)
        row.lookFS:SetPoint("LEFT", 184, 0); row.lookFS:SetWidth(70)
        row.addonFS:SetPoint("LEFT", 260, 0); row.addonFS:SetPoint("RIGHT", -8, 0)
        for _, fs in ipairs({ row.nameFS, row.lookFS, row.addonFS }) do fs:SetJustifyH("LEFT"); fs:SetWordWrap(false) end
        return row
    end
    local function fillRow(row, r, i)
        local alt = (i % 2 == 0) and C.row1 or C.row2
        row:SetBackdropColor(alt.r, alt.g, alt.b, alt.a)
        row.nameFS:SetText(r.name)
        row.nameFS:SetTextColor(AmazingHub:GetClassColor(r.class))
        row.lookFS:SetText(r.look or "")
        local known = r.addons ~= nil
        local col = (not known and C.label) or (r.addons == "none" and C.danger) or C.text
        row.addonFS:SetText(not known and ("not known" .. (r.version and (" (pack " .. r.version .. ")") or ""))
            or (r.addons == "none" and "no raid addon" or r.addons))
        row.addonFS:SetTextColor(col.r, col.g, col.b)
    end
    local list = UI.MakeVirtualList(holder, "AmazingHubMgmtSetupScroll", 24, createRow, fillRow)

    function refresh()
        local all = Setup.List()
        local n = Setup.Looks(all)
        looks:SetText(string.format("Look: %d Classic, %d Modern, %d not known (each player once)", n.Classic, n.Modern, n.unknown))
        local rows = Setup.Filter(all, filter:GetValue() or "all", online.checkbox:GetChecked() and true or false)
        local with, none, unknown = 0, 0, 0
        for _, r in ipairs(all) do
            if r.hub then
                if not r.addons then unknown = unknown + 1 elseif r.addons == "none" then none = none + 1 else with = with + 1 end
            end
        end
        count:SetText(string.format("Characters: %d with a raid addon, %d without, %d not known. Shown: %d", with, none, unknown, #rows))
        list:SetData(rows)
    end
    Setup.uiRefresh = function() if panel:IsVisible() then refresh() end end
    return refresh
end

return Setup
