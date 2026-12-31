----------------------------------------------------------------------
-- Amazing Hub - the raid lead window (Amazing Forever Guild Pack; our own file, not upstream)
-- Admin, 2026-12-31: "a smaller second window that can stick to somewhere with raidleading features". Opened by the
-- button on Raids > Raid night or by /amazing lead; stays where it is dragged, folds to its title, comes back after a
-- /reload in a raid. Marks, ready check, countdown, invites, who lacks which buff (Check.lua), assistants, loot table.
--
-- The mark buttons are the game's secure ones (an addon may not set a mark itself on Forever), and a window that holds
-- secure buttons may not be shown, hidden, moved or resized in a fight. So Open, Close, Fold and the layout all go
-- through `quiet`, which waits for the end of the fight; the window is not closed by Escape for the same reason.
----------------------------------------------------------------------
local Lead = AmazingHub.RaidLead
local Compat, UI, C = AmazingHub.Compat, AmazingHub.UI, AmazingHub.Colors
local W = {}
Lead.Window = W

local WIDTH, PAD, FOLDED, ROW = 330, 10, 32, 25
local MAX_ROWS = 7
W.EVERY = 10        -- seconds between two reads while the window is open
W.PULL = 10         -- seconds of the countdown
local MARKS = { "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }
local OK, BAD = { r = 0.45, g = 0.85, b = 0.45 }, { r = 1, g = 0.42, b = 0.36 }

local win, people, rows, readAt, waiting

----------------------------------------------------------------------
-- Fights
----------------------------------------------------------------------
local function quiet(fn)
    if Compat.InCombat() then
        waiting = fn
        if win then W.Note("Not in a fight: this happens when it is over.") end
        return false
    end
    fn()
    return true
end

----------------------------------------------------------------------
-- Building it
----------------------------------------------------------------------
local function text(parent, str, size, c)
    local t = UI:CreateText(parent, str, size, c.r, c.g, c.b)
    t:SetJustifyH("LEFT")
    if t.SetWordWrap then t:SetWordWrap(false) end
    return t
end

local function button(label, w, h, tip, onClick)
    local b = UI:CreateButton(win.body, label, w, h or 22)
    b:SetScript("OnClick", onClick)
    if tip then
        b:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(type(tip) == "function" and tip() or tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
    return b
end

-- One of the game's secure buttons: `slash` marks the target, straight from the click.
local function markButton(i, x)
    local b = UI:CreateButton(win.body, i == 0 and "Off" or "", i == 0 and 30 or 32, 28, "AmazingHubLeadMark" .. i,
        "SecureActionButtonTemplate")
    Compat.SecureClicks(b)
    Compat.SetSecureMacro(b, (SLASH_TARGET_MARKER1 or "/tm") .. (i == 0 and " 0" or " !" .. i))
    b:SetPoint("TOPLEFT", x, -68)
    if i > 0 then
        local icon = b:CreateTexture(nil, "OVERLAY")
        icon:SetSize(20, 20)
        icon:SetPoint("CENTER")
        icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. i)
        b.icon = icon
    end
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(i == 0 and "Take the mark off your target" or MARKS[i] .. " on your target", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function names(list)
    local out = {}
    for i, m in ipairs(list) do out[i] = m.name .. (m.has and " (" .. m.has .. ")" or "") end
    return table.concat(out, ", ")
end

local function tell(list)
    -- read again first: somebody may have drunk theirs since
    if Compat.InCombat() then return W.Note("Not in a fight: the game shows nobody's buffs then.") end
    W.Refresh()
    local now = {}
    for _, r in ipairs(rows or {}) do
        for _, key in ipairs(list) do if r.key == key then now[#now + 1] = r end end
    end
    local n, why = Lead.Tell(now)
    W.Note(why or (n == 0 and "Nobody lacks it any more, nothing posted." or "Posted in the group's chat."))
end

local function build()
    local WHITE = "Interface\\Buttons\\WHITE8x8"
    local f = CreateFrame("Frame", "AmazingHubLeadFrame", UIParent, "BackdropTemplate")
    win = f
    f:SetSize(WIDTH, 440)
    local pos = Lead.Store().pos
    if type(pos) == "table" and pos.point then
        f:SetPoint(pos.point, UIParent, pos.rel, pos.x, pos.y)
    else
        f:SetPoint("LEFT", UIParent, "LEFT", 40, 60)
    end
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = UI:Edge(f) })
    f:SetBackdropColor(C.popup.r, C.popup.g, C.popup.b, 0.97)
    UI:StylePopup(f)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not Compat.InCombat() then self:StartMoving(); self.moving = true end end)
    local function drop(self)
        if not self.moving then return end
        self.moving = nil
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint()
        Lead.Store().pos = { point = point, rel = rel, x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
    end
    f:SetScript("OnDragStop", drop)
    f.Drop = drop

    f.title = text(f, "Raid lead", 14, C.gold)
    f.title:SetPoint("TOPLEFT", PAD, -9)
    f.sub = text(f, "", 11, C.textSoft)
    f.sub:SetPoint("TOPLEFT", 84, -11)
    f.sub:SetPoint("RIGHT", f, "RIGHT", -56, 0)
    f.fold = UI:CreateButton(f, "-", 20, 20)
    f.fold:SetPoint("TOPRIGHT", -30, -6)
    f.fold:SetScript("OnClick", function() W.Fold(not Lead.Store().folded) end)
    f.close = UI:CreateCloseButton(f)
    f.close:SetPoint("TOPRIGHT", -6, -6)
    f.close:SetScript("OnClick", W.Close)

    f.body = CreateFrame("Frame", nil, f)
    f.body:SetPoint("TOPLEFT", 0, -FOLDED)
    f.body:SetPoint("BOTTOMRIGHT", 0, 0)
    local b = f.body

    f.ready = button("Ready check", 96, 22, "Asks everybody if they are ready.", function()
        W.Note(Compat.DoReadyCheck() and "" or "The game refused the ready check.")
    end)
    f.ready:SetPoint("TOPLEFT", PAD, -4)
    f.pull = button("Pull in " .. W.PULL, 80, 22, "The game's own countdown, on everybody's screen.", function()
        W.Note(Compat.Countdown(W.PULL) and "" or "The game refused the countdown.")
    end)
    f.pull:SetPoint("TOPLEFT", 110, -4)
    if UI.CreateRaidStepper then
        f.invite = UI:CreateRaidStepper(b, { width = 126, height = 22, roster = function()
            local t = Lead.Tonight()
            return t and AmazingHub.OrgNight and AmazingHub.OrgNight.Roster(t.raid, t.answers) or nil
        end, note = function(roster) return not roster and "Invites need a published raid of today." or nil end })
        f.invite:SetPoint("TOPLEFT", 194, -4)
        f.invite.why:SetPoint("TOPLEFT", PAD, -30)
        f.invite.why:SetWidth(WIDTH - 2 * PAD)
        f.invite.why:SetWordWrap(false)
    end

    text(b, "Marks for your target", 12, C.gold):SetPoint("TOPLEFT", PAD, -49)
    f.marks = {}
    for i = 8, 1, -1 do f.marks[i] = markButton(i, PAD + (8 - i) * 35) end
    f.marks[0] = markButton(0, 290)

    text(b, "Buffs and consumables", 12, C.gold):SetPoint("TOPLEFT", PAD, -108)
    f.age = text(b, "", 11, C.textSoft)
    f.age:SetPoint("TOPRIGHT", -PAD, -109)
    f.age:SetJustifyH("RIGHT")
    f.rows = {}
    for i = 1, MAX_ROWS do
        local y = 127 + (i - 1) * ROW
        local r = CreateFrame("Frame", nil, b)
        r:SetPoint("TOPLEFT", 0, -y)
        r:SetSize(WIDTH, ROW)
        r.label = text(r, "", 12, C.text)
        r.label:SetPoint("TOPLEFT", PAD, -5)
        r.label:SetWidth(124)
        r.what = text(r, "", 12, C.text)
        r.what:SetPoint("TOPLEFT", 138, -5)
        r.what:SetWidth(134)
        r.tell = UI:CreateButton(r, "Tell", 44, 21)
        r.tell:SetPoint("TOPRIGHT", -PAD, -1)
        r.tell:SetScript("OnClick", function() if r.key then tell({ r.key }) end end)
        r:EnableMouse(true)
        r:RegisterForDrag("LeftButton")   -- the rows cover the window: dragging one drags it
        r:SetScript("OnDragStart", function() f:GetScript("OnDragStart")(f) end)
        r:SetScript("OnDragStop", function() drop(f) end)
        r:SetScript("OnEnter", function(self)
            if not self.tip then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.label:GetText(), 1, 0.82, 0)
            GameTooltip:AddLine(self.tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.rows[i] = r
    end

    f.foot = CreateFrame("Frame", nil, b)
    f.foot:SetSize(WIDTH, 150)
    local foot = f.foot
    f.tellAll = button("Tell the raid everything missing", 206, 24, "One line per buff in the raid's chat, with the names.", function()
        local all = {}
        for _, r in ipairs(rows or {}) do all[#all + 1] = r.key end
        tell(all)
    end)
    f.again = button("Check again", 100, 24, "The window reads by itself every " .. W.EVERY .. " seconds, out of a fight.", function()
        W.Note(Compat.InCombat() and "Not in a fight: the game shows nobody's buffs then." or "")
        W.Refresh()
    end)
    f.tellAll:SetPoint("TOPLEFT", foot, "TOPLEFT", PAD, -4)
    f.again:SetPoint("TOPLEFT", foot, "TOPLEFT", 220, -4)
    f.needText = text(foot, "Ask for", 12, C.textSoft)
    f.needText:SetPoint("TOPLEFT", PAD, -38)
    f.need = UI:CreateDropdown(foot, 206, 22)
    f.need:SetPoint("TOPLEFT", 114, -34)
    f.need:SetOptions(Lead.NEEDS)
    f.need:SetValue(Lead.Need().value)
    f.need.onSelect = function(_, v) Lead.Store().need = v; W.Refresh() end
    f.asst = text(foot, "", 11, C.textSoft)
    f.asst:SetPoint("TOPLEFT", PAD, -66)
    f.asst:SetWidth(WIDTH - 2 * PAD)
    f.promote = button("Make them assistants", 150, 22, function()
        return "The planned lead and tanks of this raid: " .. (f.toPromote and f.toPromote[1] and names(f.toPromote) or "nobody left")
    end, function() W.Promote() end)
    f.promote:SetPoint("TOPLEFT", foot, "TOPLEFT", PAD, -84)
    f.loot = button("Loot table", 100, 22, "Opens the loot window.", function()
        if AmazingHub.LootMaster and AmazingHub.LootMaster.ShowRollFrame then AmazingHub.LootMaster:ShowRollFrame() end
    end)
    f.loot:SetPoint("TOPLEFT", foot, "TOPLEFT", 220, -84)
    f.note = text(foot, "", 11, C.textSoft)
    f.note:SetPoint("TOPLEFT", PAD, -112)
    f.note:SetWidth(WIDTH - 2 * PAD)
    if AmazingHub.PackWindows then AmazingHub.PackWindows.Front(f) end
    f:Hide()
    return f
end

----------------------------------------------------------------------
-- Showing it
----------------------------------------------------------------------
function W.Note(str) if win then win.note:SetText(str or "") end end

local function enable(b, on) if on then b:Enable() else b:Disable() end end

local function paintAge()
    if not win then return end
    if Compat.InCombat() then return win.age:SetText("not read in a fight") end
    local s = readAt and math.floor(GetTime() - readAt) or nil
    win.age:SetText(not s and "" or s < 2 and "read just now" or "read " .. s .. " seconds ago")
end

-- Everything the window shows, from the last read. Out of a fight only: it can change the window's height.
local function paint()
    local store, lead = Lead.Store(), Compat.IsLeaderOrAssist()
    local group = ((GetNumGroupMembers and GetNumGroupMembers()) or 0) > 1
    local tonight = Lead.Tonight()
    if tonight then
        local plan = AmazingHub.OrgPlan
        win.sub:SetText(plan.RaidTitle(tonight.raid) .. "   " .. #people .. " of " .. #tonight.raid.seats)
    else
        win.sub:SetText(group and #people .. " in the group" or "you are not in a group")
    end
    enable(win.ready, group and lead)
    enable(win.pull, group and lead)

    local n, any = 0, false
    for _, r in ipairs(rows) do
        n = n + 1
        local line, missing = win.rows[n], #r.missing > 0
        any = any or missing
        line.key, line.tip = r.key, missing and names(r.missing) or nil
        line.label:SetText(r.label)
        line.what:SetText(Lead.Short(r))
        local c = missing and BAD or (r.asked == 0 and C.textSoft or OK)
        line.what:SetTextColor(c.r, c.g, c.b)
        line.tell:SetShown(missing)
        enable(line.tell, group and lead)
        line:Show()
    end
    local unread = Lead.Unread(people)
    if unread then
        n = n + 1
        local line, who = win.rows[n], {}
        for _, p in ipairs(people) do if p.why or p.partial then who[#who + 1] = p end end
        line.key, line.tip = nil, names(who)
        line.label:SetText("Not readable")
        line.what:SetText(unread)
        line.what:SetTextColor(C.textSoft.r, C.textSoft.g, C.textSoft.b)
        line.tell:Hide()
        line:Show()
    end
    for i = n + 1, MAX_ROWS do win.rows[i].key = nil; win.rows[i]:Hide() end
    enable(win.tellAll, any and group and lead)

    win.toPromote = Lead.ToPromote(people, tonight and tonight.raid)
    local p = win.toPromote
    local boss = Compat.IsGroupLeader()
    if not tonight then
        win.asst:SetText("No published raid of ours now, so no planned assistants.")
    elseif p[1] then
        local who = {}
        for i, x in ipairs(p) do who[i] = x.name .. " (" .. x.role .. ")" end
        win.asst:SetText("No assistant yet: " .. table.concat(who, ", "))
    else
        win.asst:SetText("The planned lead and tanks here are assistants.")
    end
    enable(win.promote, p[1] ~= nil and boss)

    win.foot:ClearAllPoints()
    win.foot:SetPoint("TOPLEFT", win.body, "TOPLEFT", 0, -(127 + n * ROW))
    win.body:SetShown(not store.folded)
    win.fold.label:SetText(store.folded and "+" or "-")
    win:SetHeight(store.folded and FOLDED or FOLDED + 127 + n * ROW + 134)
    paintAge()
end

-- Reads everybody again and shows it; in a fight what was read last stays.
function W.Refresh()
    if not (win and win:IsShown()) or Compat.InCombat() then return paintAge() end
    people = Lead.Read() or people or {}
    rows, readAt = Lead.Rows(people, Lead.Need()), GetTime()
    paint()
end

function W.Fold(on)
    quiet(function() Lead.Store().folded = on and true or nil; W.Refresh() end)
end

local ticker
local function tick()
    if not (win and win:IsShown()) then
        if ticker then ticker:Cancel(); ticker = nil end
        return
    end
    if readAt and GetTime() - readAt < W.EVERY or Lead.Store().folded or win.moving then return paintAge() end
    W.Refresh()
end

function W.Open()
    return quiet(function()
        local f = win or build()
        Lead.Store().open = true
        f:Show()
        W.Note("Drag the window by its title. It stays where you leave it.")
        W.Refresh()
        if not ticker then ticker = Compat.NewTicker(2, tick) end
    end)
end

function W.Close()
    quiet(function()
        Lead.Store().open = nil
        if win then win:Hide() end
    end)
end

function W.Toggle()
    if win and win:IsShown() then return W.Close() end
    if not W.Open() then AmazingHub:Print("Raid lead: the window opens when the fight is over.") end
end

function W.Promote()
    if not Compat.IsGroupLeader() then return W.Note("Only the raid's leader can make assistants.") end
    local n = 0
    for _, p in ipairs(win.toPromote or {}) do if Compat.PromoteToAssistant(p.whole) then n = n + 1 end end
    W.Note(n > 0 and "Asked the game for " .. n .. "." or "The game refused.")
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD" }) do
    Compat.RegisterEvent(events, e)
end
function W.OnEvent(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        if win then win:Drop() end   -- still allowed at this moment: the fight locks the window right after it
    elseif event == "PLAYER_REGEN_ENABLED" then
        local fn = waiting
        waiting = nil
        if fn then fn(); W.Note("") end
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- left open before a /reload, and still in a raid
        if not win and Lead.Store().open and IsInRaid and IsInRaid() then W.Open() end
        return
    end
    if win and win:IsShown() then AmazingHub:Coalesce("raidlead", 1, W.Refresh) end
end
events:SetScript("OnEvent", function(...) W.OnEvent(...) end)

return W
