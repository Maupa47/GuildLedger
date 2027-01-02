----------------------------------------------------------------------
-- Amazing Hub - the loot screens (Amazing Forever Guild Pack 0.9.3; our own file, not upstream)
-- docs/dev/archive/loot-instructions.md phase L3. Loot > Rules: one card in plain words from the numbers in force, the
-- player's own points, and for officers the settings and the special items. Loot > Points > settings: the pack's
-- own numbers. The loot table: what the winner will pay, and what to do with an item nobody asked for.
-- Numbers and rule: LootPack.lua.
----------------------------------------------------------------------
local LP = AmazingHub.LootPack
local UI, C = AmazingHub.UI, AmazingHub.Colors
local LS = {}
AmazingHub.LootScreens = LS
if not LP then return LS end

local function officer() return AmazingHub.IsOfficer and AmazingHub:IsOfficer() or false end
local function config() local p = AmazingHub.db and AmazingHub.db.points; return type(p) == "table" and p.config or {} end
local function num(v) return tonumber(v) or 0 end
local function isGuest() return AmazingHub.Guest and AmazingHub.Guest.Is() or false end

----------------------------------------------------------------------
-- The texts (pure)
----------------------------------------------------------------------
LS.NO_FLOOR = -1000   -- this low or lower reads "no limit"

-- The numbers in force.
function LS.Numbers()
    local c = config()
    return {
        boss = num(LP.Get("bossAward")), auto = LP.Get("autoAward") == true,
        raid = num(LP.Get("raidAward")), onTime = num(c.onTimeAward), late = num(c.lateAward),
        stayed = num(c.stayedAward), leftEarly = num(c.leftEarlyAward), raidEnd = c.raidEndAwards ~= false,
        start = num(LP.Get("startingPoints")), cap = num(LP.Get("cap")),
        ms = LP.Price(), os = LP.OsPrice(), bids = LP.Bids(), startOutside = num(LP.GuestStart()),
        soon = LP.BidsOn() and not LP.Bids() and LP.Get("bidMin") or nil, soonOs = LP.OsOf(LP.Get(LP.BidsOn() and "bidMin" or "itemCost")),
        reserves = LP.Get("reserves") == 1 and (LP.Started() and "now" or "soon") or nil,
        floor = LP.Get("floor"), floorOutside = LP.Get("floorOutside"), attendance = num(LP.Get("minAttendancePct")),
        reasons = type(c.reasons) == "table" and c.reasons or {}, special = #LP.Items(),
    }
end

-- The rules card: a list of { title, line, line, ... }.
function LS.Card(n)
    local earn = { "How you get points" }
    if n.boss > 0 then
        earn[#earn + 1] = string.format(n.auto and "Every boss: %d points." or "Every boss: %d points, given by an officer.", n.boss)
    end
    if n.raidEnd then
        if n.raid > 0 then earn[#earn + 1] = string.format("Every raid night: %d points, also when no boss dies.", n.raid) end
        for _, e in ipairs({ { n.onTime, "In the raid on time" }, { n.late, "In the raid late" },
            { n.stayed, "Stayed until the end" }, { n.leftEarly, "Left early" } }) do
            if e[1] > 0 then earn[#earn + 1] = string.format("%s: %d points.", e[2], e[1]) end
        end
    end
    for _, r in ipairs(n.reasons) do
        if type(r) == "table" and r.name and num(r.value) > 0 then
            earn[#earn + 1] = string.format("%s: %d points, given by an officer.", r.name, r.value)
        end
    end
    earn[#earn + 1] = string.format("%s %s", n.startOutside and n.startOutside ~= n.start
        and string.format("Members start with %d points, guests with %d.", n.start, n.startOutside)
        or string.format("Everybody starts with %d points.", n.start),
        n.cap > 0 and string.format("You can hold up to %d.", n.cap) or "There is no limit to how many you can hold.")
    earn[#earn + 1] = "Points belong to the player: all your characters share them (link yours with /amazing myalts; an officer confirms)."

    local cost = { "What an item costs",
        string.format(n.bids and "Lowest bid for main spec: %d points, for off spec: %d. Only the winner pays, exactly what they bid."
            or "Main spec: %d points. Off spec: %d points. Only the winner pays.", n.ms, n.os),
        "Main spec means the role you fill in that raid." }
    if type(n.floor) ~= "number" or n.floor <= LS.NO_FLOOR then
        cost[#cost + 1] = "Your points may go below zero."
    else
        cost[#cost + 1] = string.format("Nobody goes below %d points: you need %d for main spec, %d for off spec.", n.floor, n.floor + n.ms, n.floor + n.os)
    end
    if type(n.floorOutside) == "number" and n.floorOutside > LS.NO_FLOOR and n.floorOutside ~= n.floor then
        cost[#cost + 1] = string.format("Players outside the guild: not below %d, so %d for main spec, %d for off spec.",
            n.floorOutside, n.floorOutside + n.ms, n.floorOutside + n.os)
    end
    if n.attendance > 0 then
        cost[#cost + 1] = string.format("Below %d%% attendance, main spec counts as off spec.", n.attendance)
    end

    local special = { "Special items", "Recipes go to the bank character. Officers hand them out." }
    if n.special > 0 then
        special[#special + 1] = string.format("%d %s on the officers' list to the bank or the disenchanter without a roll.",
            n.special, n.special == 1 and "item goes" or "items go")
    end
    special[#special + 1] = "An item nobody asks for goes to the guild bank if it can be sold, else it is disenchanted."

    local who = { "Who gets an item", "1. Main spec goes before off spec.", "2. Then the higher roll.",
        "3. On the same roll, whoever has more points." }
    if n.bids then
        who = { "Who gets an item", "1. Main spec goes before off spec.", "2. Then the highest bid. The same bid: a roll decides.",
            "Everybody sees the bids. You can bid higher until the time is up. After a new bid at least 10 seconds are left.",
            "A bid stands: you cannot take it back." }
    end
    if n.soon then
        who[#who + 1] = string.format("From %s bids decide: main spec from %d points, off spec from %d. The highest bid wins and is what the winner pays.",
            LP.START_TEXT, n.soon, n.soonOs)
    end
    if n.reserves then
        local soon = n.reserves == "soon"
        who[#who + 1] = string.format("%s reserve two items a raid on your wishlist (Raids > Wishlists). As soon as somebody who reserved an item bids for it, only those who reserved it can get it: they roll, the highest roll wins and pays %d points.",
            soon and "From " .. LP.START_TEXT .. " you can" or "You can", soon and n.soonOs or n.os)
    end
    return { who, cost, earn, special }
end

-- "You have 50 points (earned 60, spent 40). Place 3 of 25."
function LS.MyLine(points, row, place, of)
    local text = string.format("You have %d points", points)
    if row then text = text .. string.format(" (earned %d, spent %d). Place %d of %d", num(row.earned), num(row.spent), place, of) end
    return text .. "."
end

-- What the award will do: "Anna pays 30 points: 80 now, 50 after."
function LS.Preview(name, cost, balance)
    if cost <= 0 then return string.format("%s pays nothing.", name) end
    return string.format("%s pays %d points: %d now, %d after.", name, cost, balance, balance - cost)
end

-- Nobody asked: where the item goes (the loot master clicks).
function LS.Unclaimed(boe, bank, disenchanter)
    if boe then
        return "Nobody asked. It can be sold: press To the guild bank." .. (bank == "" and " (First name a bank character in Loot > Rules.)" or "")
    end
    return "Nobody asked. Press Disenchant." .. (disenchanter == "" and " (First name a disenchanter in Loot > Rules.)" or "")
end

----------------------------------------------------------------------
-- My points
----------------------------------------------------------------------
function LS.Mine()
    local P, Org = AmazingHub.Points, AmazingHub.Org
    local key = Org and Org.MyKey and Org.MyKey() or AmazingHub:GetPlayerKey(AmazingHub.Compat.PlayerName())
    if isGuest() then   -- a guest's points are what an officer last told them
        local info = AmazingHub.Guest.DB().info[key]
        return LS.MyLine(info and info.pts or LP.GuestStart())
    end
    if not P then return "" end
    local owner = LP.Owner and LP.Owner(key) or key   -- points per player (LootAlts.lua)
    local more = AmazingHub.LootAlts and AmazingHub.LootAlts.MineText and AmazingHub.LootAlts.MineText(key) or ""
    if more ~= "" then more = " " .. more end
    local list = P:GetStandings()
    for i, row in ipairs(list) do
        if row.key == owner then return LS.MyLine(num(row.current), row, i, #list) .. more end
    end
    return LS.MyLine(num(P:Get(key))) .. more
end

----------------------------------------------------------------------
-- The raid-night points (answer C: 20 for attending) are paid unless an officer switched them off. Upstream pays
-- them only once somebody switched them on, so nothing was ever paid.
----------------------------------------------------------------------
function LS.RaidEndOn()
    local db = AmazingHub.db
    local c = db and type(db.points) == "table" and db.points.config
    if type(c) == "table" and c.raidEndAwards == nil then c.raidEndAwards = true end
end
-- Points:OnRaidEnd and AmazingHub:BuildLootAccounts call it first (cleanup C4b, Loot; this file wrapped them before).
local P, LM = AmazingHub.Points, AmazingHub.LootMaster
-- The points screen starts on the guild's pool: on a raid team's it would change numbers nobody plays by
-- (AmazingHub:DefaultLootScope answers "" when this file is there).

----------------------------------------------------------------------
-- Drawing helpers
----------------------------------------------------------------------
local FIELD = 28
local function text(content, str, y, x, size, col)
    col = col or C.text
    local t = UI:CreateText(content, str, size or 12, col.r, col.g, col.b)
    t:SetPoint("TOPLEFT", x or 0, -y)
    t:SetWidth(math.max(120, (content:GetWidth() or 0) - (x or 0)))
    t:SetJustifyH("LEFT")
    if t.SetWordWrap then t:SetWordWrap(true) end
    return y + math.max(14, math.ceil(t:GetStringHeight() or 14)) + 4
end
local function title(content, str, y, first)
    if not first then y = y + 20 end
    UI:CreateSectionTitle(content, str, first):SetPoint("TOPLEFT", 0, -y)
    return y + 26
end
local function hint(content, str, after)
    local t = UI:CreateText(content, str, 11, C.textSoft.r, C.textSoft.g, C.textSoft.b)
    t:SetPoint("LEFT", after, "RIGHT", 8, 0)
    t:SetPoint("RIGHT", content, "RIGHT", -4, 0)
    t:SetJustifyH("LEFT")
    if t.SetWordWrap then t:SetWordWrap(false) end
end
local function field(content, label, y, x, value, width, numeric, onSave, note)
    local t = UI:CreateText(content, label, 12, C.text.r, C.text.g, C.text.b)
    t:SetPoint("TOPLEFT", 0, -(y + 4))
    local box = UI:CreateInput(content, width, 22, { numeric = numeric and true or nil, max = numeric and 4 or 64 })
    box:SetPoint("TOPLEFT", x, -y)
    box:SetText(tostring(value))
    UI:AttachSaveButton(box, function(b)
        local kept = onSave(b:GetText())
        if kept ~= nil then b:SetText(tostring(kept)) end
    end, { state = true })
    if note then hint(content, note, box.saveButton) end
    return box
end

-- A pack number; `sign` -1 shows a floor as how far below zero. What is refused leaves the old value.
local function packField(content, label, name, y, x, sign, note)
    local function shown() return sign * num(LP.Get(name)) + 0 end   -- + 0: never "-0"
    local box = field(content, label, y, x, shown(), 60, true, function(v)
        local n = tonumber(v)
        local ok, why
        if n then ok, why = LP.Set(name, sign * n) else why = "out of range" end
        if not ok then AmazingHub:Print(why == "out of range" and "That number is not possible here." or why) end
        return shown()
    end, note)
    box.packKey = name
    return y + FIELD
end

-- Loot > Points > settings (a patch calls it under the hub's own fields).
function AmazingHub.LootPackFields(content, y, x)
    y = packField(content, "Off spec pays (%):", "osPercent", y, x, 1, "Share of the main spec price or bid")
    y = packField(content, "Lowest main spec bid:", "bidMin", y, x, 1, "While bidding is on. Off: the cost per item")
    y = packField(content, "Members, below zero:", "floor", y, x, -1, "30 = nobody falls below -30; 1000 = no limit")
    y = packField(content, "Guests start with:", "startOutside", y, x, 1, "While bidding is on. Off: as members")
    y = packField(content, "Outsiders, below zero:", "floorOutside", y, x, -1, "The same for players outside the guild")
    return y
end

-- A shift-clicked item lands in the box that has the keyboard.
local linkBox, hooked
local function acceptLinks(box)
    linkBox = box
    if hooked or type(hooksecurefunc) ~= "function" then return end
    hooked = true
    local function insert(link)
        if type(link) == "string" and linkBox and linkBox:IsVisible() and linkBox:HasFocus() then linkBox:SetText(link) end
    end
    if type(HandleModifiedItemClick) == "function" then
        local f = function(link) if IsShiftKeyDown() then insert(link) end end
        if AmazingHub.OnShiftClick then AmazingHub.OnShiftClick(AmazingHub, f) else hooksecurefunc("HandleModifiedItemClick", f) end
    end
    if type(ChatEdit_InsertLink) == "function" then hooksecurefunc("ChatEdit_InsertLink", insert) end
end

function LS.ItemId(s)
    s = tostring(s or "")
    return tonumber(s:match("item:(%d+)") or s:match("^%s*(%d+)%s*$"))
end

-- A loot rule officers switch on and off for the whole guild; on, it works from LP.START.
local function switch(content, label, name, y, x, redraw, note)
    UI:CreateText(content, label, 12, C.text.r, C.text.g, C.text.b):SetPoint("TOPLEFT", 0, -(y + 4))
    local dd = UI:CreateDropdown(content, 160, 22)
    dd:SetPoint("TOPLEFT", x, -y)
    dd:SetOptions({ { value = 1, text = LP.Started() and "On" or "On from " .. LP.START_TEXT }, { value = 0, text = "Off" } })
    dd:SetValue(LP.Get(name))
    dd.packKey = name
    dd.onSelect = function(_, v)
        local ok, why = LP.Set(name, v)
        if ok then redraw() else AmazingHub:Print(why) end
    end
    hint(content, note, dd)
    return y + FIELD
end

-- The officers' settings in parts, each drawn at `y` and answering where it ends: Loot > Rules shows them one under the
-- other, Settings > Officers each in a section of its own (Features/Pack/OfficerSettings.lua).
function LS.DrawRules(content, y, redraw)
    local x = 200
    local cfg = LM:LootSettings("")
    y = packField(content, "Attendance for main spec (%):", "minAttendancePct", y, x, 1, "0 = off. Shared with all officers")
    y = switch(content, "Bidding:", "bids", y, x, redraw, "Off: the highest roll. For all officers")
    y = switch(content, "Soft reserves:", "reserves", y, x, redraw, "Two a raid, on the wishlist. For all officers")
    y = text(content, "The next two are saved on this PC only: every raid lead sets the same.", y + 4, 0, 11, C.textSoft) + 2

    local function saved(key)
        return function(v)
            local kept, why = LM:SetLootSetting(key, v, "")
            if kept == nil and why == "range" then AmazingHub:Print("The time must be 5 to 120 seconds.") end
            return LM:LootSettings("")[key]
        end
    end
    field(content, "Time to answer (seconds):", y, x, cfg.rollDuration or 30, 60, true, saved("rollDuration")).lootKey = "rollDuration"
    y = y + FIELD
    local t = UI:CreateText(content, "List items from:", 12, C.text.r, C.text.g, C.text.b)
    t:SetPoint("TOPLEFT", 0, -(y + 4))
    local dd = UI:CreateDropdown(content, 160, 22)
    dd:SetPoint("TOPLEFT", x, -y)
    local opts = {}
    for q = 2, 5 do
        opts[#opts + 1] = { value = q, text = LM.THRESHOLD_NAMES[q] or tostring(q), color = AmazingHub.QualityColors[q] }
    end
    dd:SetOptions(opts)
    dd:SetValue(cfg.lootThreshold or 3)
    dd.lootKey = "lootThreshold"
    dd.onSelect = function(_, q) LM:SetLootSetting("lootThreshold", q, "") end
    return y + FIELD
end

-- 2026-12-15 (admin): disenchanters and bank characters are lists for the whole guild; an item goes to the first
-- one who is in the raid. A name is picked from the guild or typed, and kept in its proper spelling.
function LS.DrawNames(content, y, redraw, first)
    local cfg = LM:LootSettings("")
    for _, e in ipairs({ { "DISENCHANTERS", "de", "Bound items nobody wants go to the first of them who is in the raid." },
        { "BANK CHARACTERS", "bank", "Recipes and items to sell go to the first of them who is in the raid (else the first)." } }) do
        y = title(content, e[1], y, first and e[2] == "de")
        y = text(content, e[3] .. " Shared with all officers.", y, 0, 11, C.textSoft) + 4
        for _, n in ipairs(LP.Names(e[2])) do
            text(content, n, y + 4)
            local del = UI:CreateButton(content, "Remove", 70, 22)
            del:SetPoint("TOPRIGHT", 0, -y)
            del.packName = e[2] .. ":" .. n
            del:SetScript("OnClick", function() LP.SetName(e[2], n, false); redraw() end)
            y = y + FIELD
        end
        local names = AmazingHub.Names
        local box = UI:CreateInput(content, 220, 22, { max = 48, placeholder = "a character's name" })
        box:SetPoint("TOPLEFT", 0, -y)
        box.packNameBox = e[2]
        local function add()
            local v = strtrim(tostring(box:GetText() or ""))
            local ok, why = LP.SetName(e[2], v ~= "" and names and names.Resolve(v) or v, true)
            if ok then redraw() else AmazingHub:Print(why) end
        end
        if names then names.Attach(box) end
        local addBtn = UI:CreateButton(content, "Add", 70, 22)
        addBtn:SetPoint("LEFT", box, "RIGHT", 6, 0)
        addBtn.packNameAdd = e[2]
        addBtn:SetScript("OnClick", add)
        y = y + FIELD
        local old = cfg[e[2] == "de" and "disenchanter" or "bank"]
        if #LP.Names(e[2]) == 0 and type(old) == "string" and old ~= "" then
            y = text(content, string.format("Until the list has a name, this PC's old setting counts: %s.", old), y, 0, 11, C.textSoft) + 4
        end
    end
    return y
end

function LS.DrawItems(content, y, redraw)
    y = text(content, "These items are not rolled for: when you open a roll for one, it goes to the bank character or the "
        .. "disenchanter at once. Shared with all officers.", y, 0, 11, C.textSoft) + 4
    for _, e in ipairs(LP.Items()) do
        local name, link = AmazingHub.Compat.GetItemInfo(e.id)
        text(content, string.format("%s: %s", link or name or ("Item " .. e.id),
            e.to == "bank" and "to the bank character" or "to the disenchanter"), y + 4)
        local del = UI:CreateButton(content, "Remove", 70, 22)
        del:SetPoint("TOPRIGHT", 0, -y)
        del.packItem = e.id
        del:SetScript("OnClick", function() LP.SetItem(e.id, nil); redraw() end)
        y = y + FIELD
    end
    local box = UI:CreateInput(content, 220, 22, { max = 200 })
    box:SetPoint("TOPLEFT", 0, -y)
    box.packItemBox = true
    acceptLinks(box)
    local prev = box
    for _, to in ipairs({ { "bank", "Add: bank" }, { "de", "Add: disenchant" } }) do
        local b = UI:CreateButton(content, to[2], 110, 22)
        b:SetPoint("LEFT", prev, "RIGHT", 6, 0)
        b:SetScript("OnClick", function()
            local ok, why = LP.SetItem(LS.ItemId(box:GetText()), to[1])
            if ok then redraw() else AmazingHub:Print(why) end
        end)
        prev = b
    end
    y = y + FIELD
    return text(content, "Click into the field, then shift-click an item, or type the item's number.", y, 0, 11, C.textSoft)
end

local function drawSettings(content, y, redraw)
    y = LS.DrawRules(content, title(content, "SETTINGS FOR OFFICERS", y), redraw)
    y = LS.DrawNames(content, y, redraw)
    return LS.DrawItems(content, title(content, "SPECIAL ITEMS", y), redraw)
end

-- Loot > Rules, in place of upstream's model picker and rule editor (AmazingHub:RefreshLootRuleTab hands over to it).
function LS.RuleTab(content)
    for _, child in pairs({ content:GetChildren() }) do child:Hide() end
    for _, region in pairs({ content:GetRegions() }) do region:Hide() end
    content.__lootScope = ""
    local function redraw()
        AmazingHub:RefreshLootRuleTab(content)
        if content.onRedraw then content.onRedraw() end
    end
    local y = title(content, "YOUR POINTS", 0, true)
    y = text(content, LS.Mine(), y, 0, 13)
    y = title(content, "THE LOOT RULES", y)
    for i, block in ipairs(LS.Card(LS.Numbers())) do
        y = text(content, block[1], i > 1 and y + 8 or y, 0, 13, C.gold or C.text)
        for j = 2, #block do y = text(content, block[j], y, 10) end
    end
    if officer() and LM then y = drawSettings(content, y, redraw) end
    content:SetHeight(math.max(1, y + 12))
    return y
end

----------------------------------------------------------------------
-- The loot table
----------------------------------------------------------------------
-- The open roll for the item shown, once it ended and nobody asked.
function LS.NobodyAsked(f)
    local loot = LM.activeLoot
    if not (loot and loot.ended and not loot.delivered and f.selected and f.selected.link == loot.link) then return nil end
    for _, r in pairs(LM.rolls or {}) do if r.rollType ~= "PASS" then return nil end end
    return loot
end

-- LootMaster:BuildLootTable ends with LS.LootTable(self, f): in the Award button's place, which has nobody to award to
-- then, "To the guild bank".
function LS.LootTable(lm, f)
    if not (f and f.awardBtn) then return end
    local b = UI:CreateButton(f.awardBtn:GetParent(), "To the guild bank", 150, 26)
    b:SetPoint("BOTTOMLEFT", 0, 0)
    b:Hide()
    b:SetScript("OnClick", function()
        local loot = LS.NobodyAsked(f)
        if loot and LM:IsMasterLooter() then
            if LM:SendToDestination({ to = "bank", name = "nobody asked" }, loot.link, loot.slot, loot.itemId, "norolls") then
                f.status:SetText("Sent to the guild bank.")
            end
            LM:RefreshRollFrame()
        end
    end)
    f.packBankBtn = b
    if AmazingHub.LootDesk then AmazingHub.LootDesk.TableButton(f) end
end

-- LootMaster:RefreshRollFrame ends with LS.RollFrame(self): one's own points, the bank button, a refusal, the price.
function LS.RollFrame(lm)
    local self = lm
    local f = self.lootTable
    if not (f and f:IsShown() and f.packBankBtn) then return end
    if AmazingHub.LootDesk then AmazingHub.LootDesk.Count(f) end
    if AmazingHub.Names and f.ruleText and not (f.ruleText:GetText() or ""):find("You have", 1, true) then   -- one's own points, always in sight
        f.ruleText:SetText(string.format("%s \194\183 You have %d points", f.ruleText:GetText() or "", AmazingHub.Names.MyPoints()))
    end
    local loot = LS.NobodyAsked(f)
    f.packBankBtn:SetShown(loot ~= nil and self:IsMasterLooter() and true or false)
    f.awardBtn:SetShown(not f.packBankBtn:IsShown())
    if loot then
        local facts = self:ItemFacts(loot.link, loot.slot)
        f.decision:SetText(LS.Unclaimed(facts and facts.bindType == 2, self:GetBank() or "", self:GetDisenchanter() or ""))
        return
    end
    if self.packRefused then
        f.status:SetText(self.packRefused)
        self.packRefused = nil
    end
    loot = self.activeLoot
    if f.chosen and loot and f.selected and f.selected.link == loot.link and P then
        local line = "You may not hand out loot for the guild: no points are charged."
        if LP.Officer() then
            local key = AmazingHub:GetPlayerKey(f.chosen)
            local row, others = self.rolls[key], {}
            for _, r in pairs(self.rolls) do others[#others + 1] = r end
            local has = num(P:Get(key))
            line = LS.Preview(f.chosen, (AmazingHub.LootRule:PriceFor(row, others, LP.Price(), self:Rule(), has)), has)
            local no = not loot.delivered and LP.Refusal(f.chosen)
            if no then
                line = no
                f.awardBtn:Hide()
            end
        end
        f.decision:SetText((f.decision:GetText() or "") .. " " .. line)
    end
end

----------------------------------------------------------------------
-- An item's answers and rolls (admin, 2026-12-15): clicking an item in Loot > History shows who answered main or
-- off spec and what they rolled, for everybody. The entry's `rolls` come from LootMaster (HeardRollsFor,
-- OwnRollsFor).
----------------------------------------------------------------------
LS.ANSWER_NAMES = { MS = "main spec", OS = "off spec", PASS = "pass" }

-- A roll popup's button in words: "MS · 30" as "Main spec · 30". Any other label stays as the loot master wrote it.
function LS.ButtonText(key, label)
    local name = (key == "MS" and "Main spec") or (key == "OS" and "Off spec") or nil
    if not name or type(label) ~= "string" or label:sub(1, #key) ~= key then return label end
    return name .. label:sub(#key + 1)
end

-- The lines of an entry's rolls (pure), or nil when it has none: "Ann, main spec, 87 (won)". Not numbered: a raider's
-- hub knows the answers and rolls, not the points the winner was also picked by.
function LS.RollLines(entry)
    local rolls = type(entry) == "table" and entry.rolls
    if type(rolls) ~= "table" or #rolls == 0 then return nil end
    local lines = {}
    for _, r in ipairs(rolls) do
        if type(r) == "table" and type(r.n) == "string" then
            local answer = LS.ANSWER_NAMES[r.k] or tostring(r.k or "?")
            local won = entry.player and (r.n == entry.player or r.n:match("^[^-]+") == entry.player) and " (won)" or ""
            lines[#lines + 1] = string.format("%s, %s%s%s", r.n, answer,
                type(r.b) == "number" and (", bid " .. r.b .. (type(r.r) == "number" and ", roll " .. r.r or "")) or type(r.r) == "number" and (", " .. r.r) or "", won)
        end
    end
    return #lines > 0 and lines or nil
end

local rollsFrame
function LS.ShowRolls(entry)
    local lines = LS.RollLines(entry)
    if not lines then return false end
    if not rollsFrame then
        local WHITE, W, PAD = "Interface\\Buttons\\WHITE8x8", 360, 12
        local f = CreateFrame("Frame", "AmazingHubLootRolls", UIParent, "BackdropTemplate")
        f:SetSize(W, 200)
        f:SetPoint("CENTER")
        f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = UI:Edge(f) })
        f:SetBackdropColor(C.popup.r, C.popup.g, C.popup.b, 1)
        UI:StylePopup(f)
        f:SetFrameStrata("DIALOG")
        f:SetClampedToScreen(true)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        table.insert(UISpecialFrames, "AmazingHubLootRolls")
        local close = UI:CreateCloseButton(f)
        close:SetPoint("TOPRIGHT", -6, -6)
        close:SetScript("OnClick", function() f:Hide() end)
        f.title = UI:CreateText(f, "", 14, C.text.r, C.text.g, C.text.b)
        f.title:SetPoint("TOPLEFT", PAD, -PAD)
        f.title:SetWidth(W - 2 * PAD - 20)
        f.title:SetJustifyH("LEFT")
        f.sub = UI:CreateText(f, "", 11, C.textSoft.r, C.textSoft.g, C.textSoft.b)
        f.sub:SetPoint("TOPLEFT", PAD, -(PAD + 20))
        f.sub:SetWidth(W - 2 * PAD)
        f.sub:SetJustifyH("LEFT")
        f.sub:SetWordWrap(true)
        f.body = UI:CreateText(f, "", 12, C.text.r, C.text.g, C.text.b)
        f.body:SetPoint("TOPLEFT", f.sub, "BOTTOMLEFT", 0, -8)
        f.body:SetWidth(W - 2 * PAD)
        f.body:SetJustifyH("LEFT")
        f.body:SetWordWrap(true)
        f.card = UI:CreateButton(f, "Item card", 110, 22)
        f.card:SetPoint("BOTTOMLEFT", PAD, PAD)
        f.pad = PAD
        rollsFrame = f
    end
    local f = rollsFrame
    f.title:SetText(entry.itemName or entry.itemLink or "?")
    local bids = false
    for _, r in ipairs(entry.rolls) do bids = bids or type(r) == "table" and type(r.b) == "number" end
    f.sub:SetText(string.format("%d answered. Given to %s. The winner: main spec first, then the higher %s.",
        #lines, tostring(entry.player or "?"), bids and "bid" or "roll"))
    f.body:SetText(table.concat(lines, "\n"))
    local id = type(entry.itemLink) == "string" and tonumber(entry.itemLink:match("item:(%d+)"))
    f.card:SetShown(id ~= nil and AmazingHub.ItemCard ~= nil)
    f.card:SetScript("OnClick", function() f:Hide(); if id and AmazingHub.ItemCard then AmazingHub.ItemCard.Show(id) end end)
    f:SetHeight(f.pad * 2 + 28 + math.ceil(f.sub:GetStringHeight() or 28) + math.ceil(f.body:GetStringHeight() or (#lines * 14)) + 12 + 22)
    f:Show()
    return true
end

----------------------------------------------------------------------
-- Everybody's answers while the roll is open (admin, 2026-12-20): the raider's roll popup lists what the loot master's
-- addon echoed to the raid (LootMaster:OnAnswerEcho keeps every row), in the order the winner is picked by: the
-- answer, then the roll. The popup stays open after the player's own answer. No new message: the echoes were there.
----------------------------------------------------------------------
LS.LIVE_LINES, LS.LIVE_LINE_H = 20, 13   -- lines a column; more answers take a second one (a raid has 40)

-- The list's lines (pure): `list` = { { n = name, k = answer key, r = roll or nil, b = bid or nil, s = reserved or nil } } in order, `labels` = the
-- answers' button names by key, `isMe(name)` = the player's own row, shown in green. "1. Ann, main spec, 87". Every
-- answer is listed (admin, 2026-12-28): above LIVE_LINES in two columns, short, the name last ("1. MS 87, Ann").
-- Returns the first column's lines and the second's (nil with one column).
function LS.LiveLines(list, labels, isMe)
    if type(list) ~= "table" or #list == 0 then return { "No answers yet." } end
    local two = #list > LS.LIVE_LINES
    local half = two and math.ceil(#list / 2) or #list
    local left, right = {}, two and {} or nil
    for i, r in ipairs(list) do
        local answer = (type(labels) == "table" and labels[r.k]) or tostring(r.k or "?")
        local roll = type(r.b) == "number" and ("bid " .. r.b .. (type(r.r) == "number" and ", roll " .. r.r or "")) or type(r.r) == "number" and r.r or nil
        local line
        if two then
            line = string.format("%d. %s%s, %s", i, r.s and "reserved" or LS.ANSWER_NAMES[r.k] and r.k or answer, roll and (" " .. roll) or "", tostring(r.n))
        else
            line = string.format("%d. %s, %s%s", i, tostring(r.n), r.s and "reserved" or LS.ANSWER_NAMES[r.k] or answer, roll and (", " .. roll) or "")
        end
        if isMe and isMe(r.n) then line = string.format("|cff%02x%02x%02x%s|r", C.ok.r * 255, C.ok.g * 255, C.ok.b * 255, line) end
        local column = i <= half and left or right
        column[#column + 1] = line
    end
    return left, right
end

-- The list's place in the popup `f`, at `y` from its top: a heading and one text a column. Returns the heading's height.
function LS.AddLiveRolls(f, y, width, pad)
    local head = UI:CreateHeaderText(f, "EVERYBODY'S ANSWERS", 9)
    head:SetPoint("TOPLEFT", pad, -y)
    local function column(x)
        local t = UI:CreateText(f, "", 11, C.text.r, C.text.g, C.text.b)
        t:SetPoint("TOPLEFT", x, -(y + 16))
        t:SetJustifyH("LEFT")
        t:SetJustifyV("TOP")
        t:SetWordWrap(false)
        return t
    end
    f.liveHead, f.liveRolls, f.liveRolls2 = head, column(pad), column(width / 2 + 4)
    f.liveWidth = width - 2 * pad
    f.liveRolls:SetWidth(f.liveWidth)
    f.liveRolls2:SetWidth(f.liveWidth / 2 - 4)
    return 16
end

-- Fill the list and size the popup: `f.liveBase` is its height without the lines.
function LS.FillLiveRolls(f, list, labels, isMe)
    if not (f and f.liveRolls) then return end
    local lines, more = LS.LiveLines(list, labels, isMe)
    f.liveRolls:SetWidth(more and f.liveWidth / 2 - 4 or f.liveWidth)
    f.liveRolls:SetText(table.concat(lines, "\n"))
    f.liveRolls2:SetText(more and table.concat(more, "\n") or "")
    f.liveCount = type(list) == "table" and #list or 0
    f.liveRolls:SetHeight(#lines * LS.LIVE_LINE_H)
    f.liveRolls2:SetHeight(#lines * LS.LIVE_LINE_H)
    if f.liveBase then f:SetHeight(f.liveBase + #lines * LS.LIVE_LINE_H) end
end

----------------------------------------------------------------------
-- An item's past drops (admin, 2026-12-20): its card (Crafts/ItemCard.lua, opened from Loot > Items and elsewhere)
-- lists the times it was given out in this PC's loot history, each opening its answers and rolls (LS.ShowRolls).
-- Only raids this player was in, since the rolls were kept (2026-12-15).
----------------------------------------------------------------------
LS.DROPS_SHOWN = 5

local function idOf(e)
    if type(e) ~= "table" then return nil end
    return tonumber(e.itemId) or tonumber(e.itemID) or (type(e.itemLink) == "string" and tonumber(e.itemLink:match("item:(%d+)")))
end

-- The newest DROPS_SHOWN entries for item `id`, newest first, and how many there are in all.
function LS.DropsOf(id)
    id = tonumber(id)
    local all = {}
    if not id then return all, 0 end
    for _, e in ipairs(AmazingHub.db and AmazingHub.db.lootHistory or {}) do
        if idOf(e) == id then all[#all + 1] = e end
    end
    table.sort(all, function(a, b) return (tonumber(a.timestamp) or 0) > (tonumber(b.timestamp) or 0) end)
    local n = #all
    for i = n, LS.DROPS_SHOWN + 1, -1 do all[i] = nil end
    return all, n
end

-- One drop in words (pure but for the date): "Ann, 12/18 (5 answered)", or without rolls kept "Ann, 12/18".
function LS.DropLine(e)
    local when = tonumber(e.timestamp) and AmazingHub.DateText and AmazingHub:DateText(tonumber(e.timestamp)) or "?"
    local rolls = type(e.rolls) == "table" and #e.rolls or 0
    return string.format("%s, %s%s", tostring(e.player or "?"), when, rolls > 0 and string.format(" (%d answered)", rolls) or "")
end

-- The raid's line for somebody who has too few points, in words (LootMaster:BlockedLine asks this first), or nil.
function LS.Blocked(name, f, c)
    if type(f) == "table" and f.k == "points" and type(f.min) == "number" then
        return string.format("[Loot] %s: not in this roll (%d points; needs %d)", name, num(c and c.dkp), f.min)
    end
    return nil
end

return LS
