----------------------------------------------------------------------
-- Amazing Hub - the raid sign-up's answers (Amazing Forever Guild Pack; our own file, not upstream; admin, 2026-12-26)
--   The form behind "My sign-up" (OrgSteps.lua), the reminder (OrgRemind.lua) and the officers' "Edit" (OrgPanel.lua):
--   what a page still needs, the sign-up in words, and two shared parts: the menu with a day's four answers and the
--   calendar of the next weeks. Nothing here saves; Org.Save does. Loads after Org.lua.
----------------------------------------------------------------------
local UI = AmazingHub.UI
local C = AmazingHub.Colors or {}
local Org = AmazingHub.Org
local F = {}
AmazingHub.OrgForm = F

F.STEPS = { { "role", "Role" }, { "raids", "Raids" }, { "week", "My week" }, { "dates", "Dates" }, { "group", "Group" },
    { "check", "Check" } }
F.STATES = { "W", "C", "B", "N" }
F.SHORT = { W = "Want", C = "Can", B = "Backup", N = "No" }
F.HEX = { W = "59c75c", C = "fadb47", B = "f5851f", N = "e05a50" }
F.WEEKS = 12   -- of the calendar (admin, 2027-01-02; 6 before)
F.OPEN = "???????"   -- a first sign-up's week: no day answered yet

local floor = math.floor
local function soft() local c = C.label; if type(c) == "table" then return c.r, c.g, c.b end return 0.7, 0.7, 0.7 end
local function paint(state, text) return "|cff" .. (F.HEX[state] or "ffffff") .. text .. "|r" end
local function guest() return AmazingHub.Guest and AmazingHub.Guest.Is and AmazingHub.Guest.Is() and true or false end
F.Paint, F.IsGuest = paint, guest

----------------------------------------------------------------------
-- The answers
----------------------------------------------------------------------
-- The form of a saved sign-up, or an empty one: nothing is answered for a player who signs up for the first time.
-- `lead`: "yes", "res" (reserve) or "no"; `same`: they said that no date differs from the usual week.
function F.Of(mine)
    if type(mine) == "table" and not mine.off then
        local f = {}
        for k, v in pairs(mine) do f[k] = v end
        f.d, f.d2, f.d3 = Org.Dates(mine), nil, nil
        f.lead = mine.l and "yes" or mine.e and "res" or "no"
        return f
    end
    return { r = "", s = 0, w = F.OPEN, at = type(mine) == "table" and mine.at or nil }
end

-- An unfinished first sign-up (admin, 2026-12-28): kept on this PC beside the character's news (org.news[key].draft)
-- when the page is left or the game ends, and filled in again. It is no sign-up: nobody else gets it.
local DRAFT = { "r", "s", "n", "w", "h", "m", "p", "lead", "l", "e", "same" }
local function memory(make)
    local o, key = Org.DB(), Org.MyKey()
    if not (o and key) then return nil end
    if make and type(o.news) ~= "table" then o.news = {} end
    if make and type(o.news[key]) ~= "table" then o.news[key] = {} end
    local m = type(o.news) == "table" and o.news[key]
    return type(m) == "table" and m or nil
end

-- Keeps the form `f`; nil forgets the one kept.
function F.KeepDraft(f)
    local m = memory(f ~= nil)
    if not m then return end
    if not f then m.draft = nil; return end
    local d = { d = {}, others = {} }
    for _, k in ipairs(DRAFT) do d[k] = f[k] end
    for _, k in ipairs(Org.BUDDY_FIELDS) do d[k] = f[k] end
    for k, v in pairs(f.d or {}) do d.d[k] = v end
    for _, c in ipairs(f.others or {}) do d.others[c.key] = { r = c.r, p = c.p } end
    m.draft = d
end

-- Fills the kept answers into the empty form `f`. Whether there were any.
function F.TakeDraft(f)
    local m = memory()
    local d = m and m.draft
    if type(d) ~= "table" or type(d.r) ~= "string" or type(d.s) ~= "number"
        or type(d.w) ~= "string" or not d.w:match("^[WCBN?]+$") or #d.w ~= 7 then return false end
    for _, k in ipairs(DRAFT) do f[k] = d[k] end
    for _, k in ipairs(Org.BUDDY_FIELDS) do f[k] = d[k] end
    f.d = type(d.d) == "table" and Org.DropPast(d.d, Org.Today()) or nil
    if f.d and not next(f.d) then f.d = nil end
    for _, c in ipairs(f.others or {}) do
        local was = type(d.others) == "table" and d.others[c.key]
        if type(was) == "table" then c.r, c.p = was.r, was.p end
    end
    return true
end

-- The player's characters in the form, this one first: { name, class, level, r, p, mine }. `f.others` = the others
-- (OrgAlts.lua); without them there is this one, always raiding.
function F.Several(f) return f.others and #f.others > 0 or false end
function F.Chars(f)
    local key = Org.MyKey()
    local m = key and Org.Roster()[key] or {}
    local out = { { name = key and (key:match("^([^-]+)") or key) or "this character", class = m.class, level = Org.MyLevel(),
        r = f.r or "", p = F.Several(f) and (f.p or 1) or 1, mine = true } }
    for _, c in ipairs(f.others or {}) do out[#out + 1] = c end
    return out
end
-- Character `i` of F.Chars: a role clicked, a priority picked. A role picked for one that is not raiding brings it in.
function F.ClickRole(f, i, role)
    if i == 1 then
        f.r = Org.ToggleRole(f.p == 0 and "" or f.r, role)
        if f.p == 0 then f.p = 1 end
    else
        local c = f.others[i - 1]
        c.r = Org.ToggleRole(c.p == 0 and "" or c.r, role)
        if c.p == 0 then c.p = 2 end
    end
end
function F.SetPriority(f, i, p) if i == 1 then f.p = p else f.others[i - 1].p = p end end

function F.SetLead(f, answer)
    f.lead, f.l, f.e = answer, answer == "yes" or nil, answer == "res" or nil
end

-- What `step` still needs, in a sentence, or nil when it is answered.
function F.Missing(f, step)
    if step == "role" then
        local raiding = 0
        for _, c in ipairs(F.Chars(f)) do
            if c.p > 0 then
                raiding = raiding + 1
                if c.r == "" then return F.Several(f) and "Pick a role for " .. c.name .. "." or "Pick at least one role." end
            end
        end
        if raiding == 0 then return "Pick at least one character to raid with." end
        if not f.lead and not guest() then return "Would you lead a raid? Pick an answer." end
    elseif step == "raids" then
        if (f.s or 0) < 1 then return "Pick at least one raid." end
        if not f.n then return "Pick how many nights a week." end
    elseif step == "week" then
        local _, n = f.w:gsub("%?", "")
        if n == 7 then return "Every day needs an answer." end
        if n > 0 then return n == 1 and "1 day still needs an answer." or n .. " days still need an answer." end
    elseif step == "dates" then
        if not (f.d or f.same) then return "Click a date that differs, or \"Nothing is different\"." end
    elseif step == "group" then
        for _, name in ipairs(Org.Buddies(f)) do
            if name:find("%S") and not Org.FindMember(name) then return "\"" .. name .. "\" is not on the guild's member list." end
        end
    end
end

-- The first step before `upto` (all without it) that needs an answer: its number and the sentence.
function F.FirstOpen(f, upto)
    for i = 1, math.min(#F.STEPS, (upto or #F.STEPS + 1) - 1) do
        local why = F.Missing(f, F.STEPS[i][1])
        if why then return i, why end
    end
end

function F.SetDay(f, i, state) f.w = f.w:sub(1, i - 1) .. state .. f.w:sub(i + 1) end

-- One date set to `state`; nil, or the answer its weekday has anyway, takes the exception away. `i` = 1 to 7 from
-- the reset day. Returns false when there are too many.
function F.SetDate(f, key, i, state)
    local d, n = {}, 0
    for k, v in pairs(f.d or {}) do if k ~= key then d[k] = v; n = n + 1 end end
    if state and state ~= f.w:sub(i, i) then
        if n >= Org.MAX_DATES then return false end
        d[key] = state
    end
    f.d = next(d) and d or nil
    return true
end

function F.HasRaid(f, bit) return floor((f.s or 0) / bit) % 2 == 1 end
function F.ToggleRaid(f, bit) f.s = (f.s or 0) + (F.HasRaid(f, bit) and -bit or bit) end

----------------------------------------------------------------------
-- Parts of the pages
----------------------------------------------------------------------
-- Text laid out by hand: at(x, y, width) places it and returns its height.
function F.Text(parent, str, size, r, g, b)
    local fs = UI:CreateText(parent, str, size or 12, r or 1, g or 1, b or 1)
    fs:SetJustifyH("LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(true) end
    function fs.At(x, y, w)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", x, -y)
        fs:SetWidth(math.max(w, 40))
        return math.ceil(fs:GetStringHeight() or size or 12)
    end
    return fs
end

-- A row of buttons that share the width: { key, label, wish }. row.At(x, y, width) returns its height.
function F.Choices(parent, list, height, onClick)
    local row = { buttons = {} }
    for i, e in ipairs(list) do
        local b = UI:CreateButton(parent, e[2], e[3], height)
        b.wish = e[3]
        b:SetScript("OnClick", function() onClick(e[1]) end)
        row.buttons[i] = b
        row[e[1]] = b
    end
    function row.At(x, y, w)
        local want = -6
        for _, b in ipairs(row.buttons) do want = want + b.wish + 6 end
        local k = math.min(1, (w + 6) / (want + 6))
        for _, b in ipairs(row.buttons) do
            local bw = floor((b.wish + 6) * k) - 6
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", x, -y)
            b:SetWidth(bw)
            x = x + bw + 6
        end
        return height
    end
    return row
end

----------------------------------------------------------------------
-- The sign-up in words
----------------------------------------------------------------------
local function join(list, last)
    if #list < 2 then return list[1] or "" end
    return table.concat(list, ", ", 1, #list - 1) .. (last or " and ") .. list[#list]
end

function F.DayText(days)
    local _, m, d = Org.CivilFromDays(days)
    return string.format("%s %02d.%02d", Org.WeekdayName(days), d, m)
end

function F.Words(f, step)
    if step == "role" then
        local function roles(r)
            local list = {}
            for i = 1, #r do list[i] = Org.ROLE_NAMES[r:sub(i, i)]:lower() end
            local text = join(list, ", then ")
            return text:sub(1, 1):upper() .. text:sub(2)
        end
        if F.Several(f) then   -- a line per character
            local out = {}
            for _, c in ipairs(F.Chars(f)) do
                if c.p > 0 then out[#out + 1] = c.name .. ": " .. roles(c.r) .. " (" .. AmazingHub.OrgAlts.NAMES[c.p]:lower() .. ")" end
            end
            local off = {}
            for _, c in ipairs(F.Chars(f)) do if c.p == 0 then off[#off + 1] = c.name end end
            if #off > 0 then out[#out + 1] = "Not raiding: " .. table.concat(off, ", ") end
            if f.lead == "yes" or f.lead == "res" then out[#out + 1] = f.lead == "yes" and "Leads a raid gladly (an officer approves it)." or "Leads a raid in an emergency." end
            return table.concat(out, "\n")
        end
        return roles(f.r or "") .. (f.lead == "yes" and ". Leads a raid gladly (an officer approves it)." or f.lead == "res" and ". Leads a raid in an emergency." or "")
    elseif step == "raids" then
        local raids = {}
        for _, raid in ipairs(Org.RAIDS) do if F.HasRaid(f, raid.bit) then raids[#raids + 1] = raid.name end end
        return string.format("%s, %s at most", join(raids), f.n == 1 and "1 night a week" or tostring(f.n or "?") .. " nights a week")
    elseif step == "week" then
        local out, first = {}, select(2, Org.WeekKeys(Org.WeekNum(GetServerTime())))
        for _, s in ipairs(F.STATES) do
            local days = {}
            for i = 1, 7 do if f.w:sub(i, i) == s then days[#days + 1] = Org.WeekdayName(first + i - 1) end end
            if #days > 0 then out[#out + 1] = paint(s, table.concat(days, ", ")) .. " " .. F.SHORT[s]:lower() end
        end
        local from, len = Org.HoursOf(f.h)
        return table.concat(out, "    ") .. (from and string.format("    (%02d:00 to %02d:00)", from, (from + len) % 24) or "")
    elseif step == "dates" then
        local keys, out = {}, {}
        for k in pairs(Org.DropPast(f.d, Org.Today()) or {}) do keys[#keys + 1] = k end
        table.sort(keys)
        for i = 1, math.min(#keys, 4) do
            out[i] = F.DayText(Org.DaysOfKey(keys[i])) .. " " .. paint(f.d[keys[i]], F.SHORT[f.d[keys[i]]]:lower())
        end
        if #keys == 0 then return "As in the usual week" end
        return table.concat(out, ", ") .. (#keys > 4 and string.format(" and %d more", #keys - 4) or "")
    elseif step == "group" then
        local style = f.m == "C" and "Competitive" or f.m == "R" and "Relaxed" or "Any group"
        local with = {}
        for _, name in ipairs(Org.Buddies(f)) do if name:find("%S") then with[#with + 1] = name end end
        return style .. (#with > 0 and ", with " .. join(with) or "")
    end
    return ""
end

----------------------------------------------------------------------
-- The menu with a day's four answers
----------------------------------------------------------------------
-- F.Menu(parent): M.Open(button, title, state, usual, onPick, up, left): under the button, or over it with `up`; to
-- the left with `left`. onPick(state), or onPick(nil) for "as in my usual week" (`usual` true shows that line).
function F.Menu(parent)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = UI.Edge and UI:Edge(f) or 1 })
        f:SetBackdropColor(0.05, 0.05, 0.06, 1)
        f:SetBackdropBorderColor(0.6, 0.5, 0.25, 1)
    end
    f:Hide()
    local M = { frame = f, buttons = {} }
    M.title = UI:CreateText(f, "", 12, 1, 0.82, 0)
    M.title:SetPoint("TOPLEFT", 8, -7)
    local function pick(state)
        local fn = M.onPick
        f:Hide()
        if fn then fn(state) end
    end
    for i, s in ipairs(F.STATES) do
        local b = UI:CreateButton(f, F.SHORT[s], 62, 22)
        b:SetPoint("TOPLEFT", 6 + (i - 1) * 66, -26)
        b:SetScript("OnClick", function() pick(s) end)
        M.buttons[s] = b
    end
    M.usual = UI:CreateButton(f, "As in my usual week", 260, 22)
    M.usual:SetPoint("TOPLEFT", 6, -52)
    M.usual:SetScript("OnClick", function() pick(nil) end)
    function M.Open(button, title, state, usual, onPick, up, left)
        if f:IsShown() and M.at == button then f:Hide(); return end
        M.at, M.onPick = button, onPick
        M.title:SetText(title)
        for s, b in pairs(M.buttons) do
            UI:SetSelected(b, s == state)
            UI:SetStateLine(b, s)
        end
        M.usual:SetShown(usual and true or false)
        f:SetSize(272, usual and 82 or 56)
        local side = left and "RIGHT" or "LEFT"
        f:ClearAllPoints()
        if up then f:SetPoint("BOTTOM" .. side, button, "TOP" .. side, 0, 2) else f:SetPoint("TOP" .. side, button, "BOTTOM" .. side, 0, -2) end
        f:Show()
    end
    function M.Close() f:Hide() end
    return M
end

----------------------------------------------------------------------
-- Day buttons: the date and its answer
----------------------------------------------------------------------
-- A button with its own two texts, side by side or, in a narrow window, one over the other.
function F.DayButton(parent)
    local b = UI:CreateButton(parent, "", 100, 26)
    b.when = UI:CreateText(b, "", 12)
    b.answer = UI:CreateText(b, "", 12)
    function b:Place(w)
        local stacked = w < 104
        self:SetSize(w, stacked and 36 or 26)
        self.when:ClearAllPoints()
        self.answer:ClearAllPoints()
        if stacked then
            self.when:SetPoint("TOP", 0, -4)
            self.answer:SetPoint("BOTTOM", 0, 6)
        else
            self.when:SetPoint("LEFT", 9, 0)
            self.answer:SetPoint("RIGHT", -9, 0)
        end
    end
    -- state "?" = none; own = differs from the usual week; past = over
    function b:Show4(when, state, own, past)
        local r, g, bl = soft()
        if past then r, g, bl = r * 0.55, g * 0.55, bl * 0.55 elseif own then r, g, bl = 1, 1, 1 end
        self.when:SetText(when)
        self.when:SetTextColor(r, g, bl)
        self.answer:SetText(past and "" or F.SHORT[state] or "")
        self.answer:SetTextColor(r, g, bl)
        self:SetEnabled(not past)
        UI:SetSelected(self, own and true or false)
        UI:SetStateLine(self, not past and F.SHORT[state] and state or nil)
    end
    return b
end

-- The calendar of the next weeks in `parent`: P.Place(x, y, width) returns its height; P.Refresh() shows get()'s
-- dates; changed(note) runs after a change (note: why it was not taken).
function F.Calendar(parent, menuParent, get, changed)
    local P = { cells = {}, heads = {} }
    local menu = F.Menu(menuParent)
    P.menu = menu
    for i = 1, 7 do P.heads[i] = UI:CreateHeaderText(parent, "") end
    for n = 1, F.WEEKS * 7 do
        local b = F.DayButton(parent)
        b.row, b.col = floor((n - 1) / 7), (n - 1) % 7
        b:SetScript("OnClick", function(self)
            if not self.dateKey then return end
            local f, key, i = get(), self.dateKey, self.col + 1
            menu.Open(self, F.DayText(self.days), Org.StateOn(f, i, key), true, function(state)
                local ok = F.SetDate(f, key, i, state)
                changed(not ok and "At most " .. Org.MAX_DATES .. " dates can differ." or nil)
            end, self.row >= 3, self.col >= 4)
        end)
        P.cells[n] = b
    end
    function P.Place(x, y, width)
        local gap = 6
        local w = math.min(118, floor((width - 6 * gap) / 7))
        for i, h in ipairs(P.heads) do
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", x + 2 + (i - 1) * (w + gap), -y)
        end
        local rowH = (w < 104 and 36 or 26) + 5
        for _, b in ipairs(P.cells) do
            b:Place(w)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", x + b.col * (w + gap), -(y + 17 + b.row * rowH))
        end
        return 17 + F.WEEKS * rowH
    end
    function P.Refresh()
        local f, today = get(), Org.Today()
        local first = select(2, Org.WeekKeys(Org.WeekNum(GetServerTime())))
        for i, h in ipairs(P.heads) do h:SetText(Org.WeekdayName(first + i - 1):upper()) end
        for n, b in ipairs(P.cells) do
            local days = first + n - 1
            local key, past = Org.KeyOfDays(days), days < today
            local _, m, d = Org.CivilFromDays(days)
            b.days, b.dateKey = days, not past and key or nil
            b:Show4(string.format("%02d.%02d", d, m), Org.StateOn(f, b.col + 1, key), f.d and f.d[key] ~= nil, past)
        end
    end
    return P
end

return F
