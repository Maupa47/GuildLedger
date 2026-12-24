----------------------------------------------------------------------
-- Amazing Hub - points per player (Amazing Forever Guild Pack 0.9.4; our own file, not upstream)
-- docs/dev/archive/loot-instructions.md phase L5. A player's characters share one balance, kept on one of them (the owner).
--   Who shares with whom is the officers' list in the guild pool's config (packAlts: { [alt's name] = owner's name }),
--   so it travels in the same snapshot as the balances and every client reads the same. It does not follow the hub's
--   alt links by itself: a member may claim any character as an alt, and would then spend that player's points. The
--   links are only what an officer is offered to confirm (Loot > Points > Alts).
--   Names, not keys: on Forever a key holds the client's own realm.
----------------------------------------------------------------------
local LP, P = AmazingHub.LootPack, AmazingHub.Points
local LA = {}
AmazingHub.LootAlts = LA
if not (LP and P) then return LA end

local UI, C, L = AmazingHub.UI, AmazingHub.Colors, AmazingHub.L
LA.MAX = 400            -- alts on the list
LA.NAME_MAX = 64

local function officer() return AmazingHub.IsOfficer and AmazingHub:IsOfficer() or false end
local function short(key) return key:match("^([^-]+)") or key end
local function keyOf(name) return AmazingHub:GetPlayerKey(name) end
local function num(v) return tonumber(v) or 0 end

-- The guild's pool (the only one in use: LootPack 6), or nil before the hub's data is there.
local function pool()
    local p = AmazingHub.db and AmazingHub.db.points
    return type(p) == "table" and type(p.config) == "table" and type(p.standings) == "table" and p or nil
end

----------------------------------------------------------------------
-- Who owns a character's points
----------------------------------------------------------------------
local function list()
    local p = AmazingHub.db and AmazingHub.db.points
    local c = type(p) == "table" and p.config
    local map = type(c) == "table" and c.packAlts
    return type(map) == "table" and map or {}
end

-- The key whose balance `key` uses: its own, or the owner's. Read checked: the list came over the network. A name
-- spelled another way is the whole name's first (Features/Roster/Names.lua; it wrapped this function before C4b).
function LP.Owner(key)
    if AmazingHub.Names and AmazingHub.Names.Key then key = AmazingHub.Names.Key(key) end
    if type(key) ~= "string" or key == "" then return key end
    local map, name = list(), short(key)
    local to = map[name]
    if type(to) ~= "string" or to == "" or #to > LA.NAME_MAX or to == name then return key end
    if map[to] ~= nil then return key end   -- the list is flat; an entry that is not counts for nothing
    return keyOf(to) or key
end

-- The names that share the owner's balance, without the owner's, sorted.
function LP.SharedWith(owner)
    local out, name = {}, short(owner)
    local map = list()
    if map[name] ~= nil then return out end
    for alt, to in pairs(map) do
        if type(alt) == "string" and to == name and alt ~= name then out[#out + 1] = alt end
    end
    table.sort(out)
    return out
end

----------------------------------------------------------------------
-- Every balance is the owner's. The functions of Features/Loot/Points.lua call these steps by name (cleanup C4b,
-- Loot; this file wrapped them before): Get, Room and WeeklyEarned read LA.OwnerKey(key).
----------------------------------------------------------------------
function LA.OwnerKey(key) return LP.Owner(key) end

-- Points:MakeEntry: written on the owner's key, so a client without this file applies it to the same balance. The
-- history names the character. Counter entries are per character (the guild's rule has none). Returns key, reason.
function LA.Entry(key, reason, kind)
    local owner = kind == "counter" and key or LP.Owner(key)
    if owner ~= key then
        reason = (reason and reason ~= "" and reason .. " " or "") .. "(" .. short(key) .. ")"
    end
    return owner, reason
end

-- Points:ApplyEntry: an entry from a client that does not know the list yet, or one that names an alt: the owner's
-- balance.
function LA.Applying(e)
    if type(e) == "table" and type(e.key) == "string" then
        local owner = LP.Owner(e.key)
        if owner ~= e.key then e.key, e.name = owner, short(owner) end
        -- the row keeps the owner's class, whichever character was in the raid
        local m = #LP.SharedWith(owner) > 0 and AmazingHub.db.members and AmazingHub.db.members[owner]
        if m and m.class and m.class ~= "" then e.class = m.class end
    end
end

-- One award pays a player once: two of their characters in the raid at the same time, or one after the other in the
-- same raid night.
local paid                -- AwardRaidGroup: owners paid by the award under way
local night               -- OnRaidEnd: the raid night being paid
local TAG = {}
for tag, texts in pairs({ ["in"] = { "On time", "Late" }, out = { "Stayed until the end", "Left early" }, rd = { "Raid attended" } }) do
    for _, t in ipairs(texts) do TAG[L[t]] = tag end
end

local function paidAlready(self, key)
    local owner = LP.Owner(key)
    if paid then
        if paid[owner] then return true end
        paid[owner] = true
    end
    return false
end

local function paidTonight(self, key, reason)
    local tag, owner = TAG[reason], LP.Owner(key)
    if not (night and tag) then return false end
    local ops = self:Pool().appliedOps or {}
    local names = LP.SharedWith(owner)
    names[#names + 1] = short(owner)
    for _, n in ipairs(names) do
        if n ~= short(key) and ops[string.format("S%s-%s-%s", night, tag, keyOf(n))] then return true end
    end
    return false
end

-- Points:EarnEntry: returns amount, reason.
function LA.Earning(pts, key, amount, reason)
    if paidAlready(pts, key) or paidTonight(pts, key, reason) then
        amount, reason = 0, (reason or "") .. " (already paid)"
    end
    return amount, reason
end

-- Points:AwardRaidGroup runs its body through this: the owners paid by the award under way.
function LA.PayingOnce(body, pts, ...)
    paid = {}
    local ok, n = pcall(body, pts, ...)
    paid = nil
    if not ok then error(n, 0) end
    return n
end

-- Points:OnRaidEnd runs its body through this: the raid night being paid.
function LA.PayingTonight(body, pts, session, ...)
    local known, id = pcall(pts.RaidNight, pts, session)
    night = known and id or nil
    local ok, n = pcall(body, pts, session, ...)
    night = nil
    if not ok then error(n, 0) end
    return n
end

-- Points:GetStandings: one row per player; row.packAlts = the other names.
function LA.Rows(rows)
    for _, row in ipairs(rows) do
        local names = LP.SharedWith(row.key)
        if #names > 0 then row.packAlts = names end
    end
    return rows
end

----------------------------------------------------------------------
-- The officers' list
----------------------------------------------------------------------
-- The hub's alt links an officer has not confirmed for the points: { { alt, main (keys), points } }, those with points
-- of their own first.
function LA.Pending()
    local p, out = pool(), {}
    if not p then return out end
    for alt, main in pairs(AmazingHub.db.altLinks or {}) do
        if type(alt) == "string" and type(main) == "string" and LP.Owner(alt) == alt and LP.Owner(main) ~= alt and alt ~= main then
            out[#out + 1] = { alt = alt, main = LP.Owner(main), points = p.standings[alt] and num(p.standings[alt].current) or nil }
        end
    end
    table.sort(out, function(a, b)
        if (a.points ~= nil) ~= (b.points ~= nil) then return a.points ~= nil end
        if a.main ~= b.main then return a.main < b.main end
        return a.alt < b.alt
    end)
    return out
end

-- Those confirmed: { { alt, main (keys) } }.
function LA.Shared()
    local out = {}
    for alt in pairs(list()) do
        local key = type(alt) == "string" and keyOf(alt)
        local owner = key and LP.Owner(key)
        if owner and owner ~= key then out[#out + 1] = { alt = key, main = owner } end
    end
    table.sort(out, function(a, b)
        if a.main ~= b.main then return a.main < b.main end
        return a.alt < b.alt
    end)
    return out
end

local function send()
    if P.BroadcastSnapshot then pcall(P.BroadcastSnapshot, P, "") end
    P:Refresh()
end

-- `a`'s points added to `b`'s: both began at the starting points, which count once; the guild's cap holds.
function LA.Sum(a, b, start, cap)
    local sum = num(b.current) + num(a.current) - start
    if cap > 0 and sum > cap then sum = math.max(cap, num(b.current)) end
    return sum
end

-- The alt's row into the owner's. Returns by how much the owner's balance moved, or nil when there was no row.
local function fold(p, alt, owner)
    local start = num(p.config.startingPoints)
    local member = AmazingHub.db.members and AmazingHub.db.members[owner]
    local to = p.standings[owner]
        or { current = start, earned = 0, spent = 0, name = short(owner), class = member and member.class or "" }
    p.standings[owner] = to
    local from = p.standings[alt]
    if not from then return nil end
    local sum = LA.Sum(from, to, start, num(p.config.cap))
    local delta = sum - num(to.current)
    to.current = sum
    to.earned, to.spent = num(to.earned) + num(from.earned), num(to.spent) + num(from.spent)
    p.standings[alt] = nil
    return delta
end
LA.Fold = fold   -- Names.lua: rows under another spelling

-- Points:OnSync, after it: a snapshot from an officer's client that does not know the list may hold a row of an alt
-- again: folded, on every client alike.
function LA.Synced(env)
    local p = type(env) == "table" and env.act == "snapshot" and pool()
    if p then
        for _, e in ipairs(LA.Shared()) do if p.standings[e.alt] then fold(p, e.alt, e.main) end end
    end
end

local function share(p, alt, main)
    if LP.Owner(alt) ~= alt then return nil, short(alt) .. " already shares its points: press Separate first." end
    local owner = LP.Owner(main)
    if owner == alt then return nil, "These two already share their points." end
    local a, o = short(alt), short(owner)
    if #a > LA.NAME_MAX or #o > LA.NAME_MAX then return nil, "That name is too long." end
    local map, n = {}, 0
    for k, v in pairs(list()) do
        map[k] = v == a and o or v   -- whoever shared with the alt follows it
        n = n + 1
    end
    if n >= LA.MAX then return nil, "The list is full." end
    map[a] = o
    p.config.packAlts = map
    local delta = fold(p, alt, owner)
    if delta then
        table.insert(p.log, 1, { ts = GetServerTime(), key = owner, name = o, delta = delta, reason = "Points of " .. a,
            author = AmazingHub.Compat.PlayerName(), kind = "merge" })
    end
    return true
end

-- Officers: these alts use their main's points from now on ({ { alt, main }, ... } keys). Returns how many, and why one
-- was refused. Pressing it twice, or two officers pressing it, changes nothing more.
function LA.Share(pairsList)
    if not officer() then return 0, "Only officers can do this." end
    local p = pool()
    if not p then return 0, "The points are not loaded yet." end
    p.log = p.log or {}
    local n, refused = 0, nil
    for _, e in ipairs(pairsList) do
        local ok, why = share(p, e.alt, e.main)
        if ok then n = n + 1 else refused = why end
    end
    if n > 0 then send() end
    return n, refused
end

-- Officers: the alt has points of its own again, from 0 (not the starting points: they would be a gift).
function LA.Separate(alt)
    if not officer() then return nil, "Only officers can do this." end
    local p, owner = pool(), LP.Owner(alt)
    if not p then return nil, "The points are not loaded yet." end
    if owner == alt then return nil, "That character has its own points." end
    local map = {}
    for k, v in pairs(list()) do if k ~= short(alt) then map[k] = v end end
    p.config.packAlts = map
    local member = AmazingHub.db.members and AmazingHub.db.members[alt]
    p.standings[alt] = { current = 0, earned = 0, spent = 0, name = short(alt), class = member and member.class or "" }
    send()
    if AmazingHub.PointsSync then AmazingHub.PointsSync.SendRows({ [alt] = p.standings[alt] }) end   -- its 0, not the starting points
    return true
end

-- Under "You have N points": what the player's other characters have to do with it.
function LA.MineText(key)
    local owner = LP.Owner(key)
    local names = LP.SharedWith(owner)
    local out = {}
    if #names > 0 then
        local others = {}
        if owner ~= key then others[1] = short(owner) end
        for _, n in ipairs(names) do if n ~= short(key) then others[#others + 1] = n end end
        out[1] = "Shared with " .. table.concat(others, ", ") .. "."
    end
    local links = AmazingHub.db and AmazingHub.db.altLinks or {}
    local group, waiting = links[key] or key, {}
    local function check(k) if LP.Owner(k) ~= owner then waiting[#waiting + 1] = short(k) end end
    check(group)
    for alt, main in pairs(links) do if main == group then check(alt) end end
    if #waiting > 0 then
        table.sort(waiting)
        out[#out + 1] = "An officer still has to confirm: " .. table.concat(waiting, ", ") .. "."
    end
    return table.concat(out, " ")
end

----------------------------------------------------------------------
-- Screens
----------------------------------------------------------------------
-- The standings row of a player with several characters (a patch, docs/dev/archive/HUB_PATCHES.md): "Anna +2", names on hover.
function AmazingHub.LootPointsRow(row, s)
    row.packNames = s.packAlts
    if s.packAlts then row.cells.name:SetText(s.name .. " |cff9d9d9d+" .. #s.packAlts .. "|r") end
    if not row.packHover then
        row.packHover = true
        row:EnableMouse(true)
        row:SetScript("OnEnter", function(self)
            if not (self.packNames and GameTooltip) then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine("The same points also count for:")
            for _, n in ipairs(self.packNames) do GameTooltip:AddLine(n, 1, 1, 1) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
end

local WHITE = "Interface\\Buttons\\WHITE8x8"
local W, H, PAD, ROW = 500, 420, 12, 24
local frame
local draw

local function build()
    local f = CreateFrame("Frame", "AmazingHubLootAlts", UIParent, "BackdropTemplate")
    f:SetSize(W, H)
    f:SetPoint("CENTER")
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = UI:Edge(f) })
    f:SetBackdropColor(C.popup.r, C.popup.g, C.popup.b, 1)
    UI:StylePopup(f)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    table.insert(UISpecialFrames, "AmazingHubLootAlts")
    local close = UI:CreateCloseButton(f)
    close:SetPoint("TOPRIGHT", -6, -6)
    close:SetScript("OnClick", function() f:Hide() end)
    local t = UI:CreateText(f, "Characters that share points", 14, C.text.r, C.text.g, C.text.b)
    t:SetPoint("TOPLEFT", PAD, -PAD)
    local h = UI:CreateText(f, "Confirm only characters that really belong to that player: whoever plays one can spend the points.",
        11, C.textSoft.r, C.textSoft.g, C.textSoft.b)
    h:SetPoint("TOPLEFT", PAD, -(PAD + 22))
    h:SetWidth(W - 2 * PAD)
    h:SetJustifyH("LEFT")
    h:SetWordWrap(true)
    local scroll, child = UI:CreateScrollFrame(f, nil)
    scroll:SetPoint("TOPLEFT", PAD, -(PAD + 58))
    scroll:SetPoint("BOTTOMRIGHT", -(PAD + 18), PAD + 34)
    child:SetWidth(W - 2 * PAD - 18)
    f.child, f.rows = child, {}
    f.all = UI:CreateButton(f, "Confirm all", 120, 22)
    f.all:SetPoint("BOTTOMLEFT", PAD, PAD)
    f.all:SetScript("OnClick", function()
        local n, why = LA.Share(LA.Pending())
        f.note:SetText(why or string.format("%d confirmed.", n))
        draw()
    end)
    f.note = UI:CreateText(f, "", 11, C.textSoft.r, C.textSoft.g, C.textSoft.b)
    f.note:SetPoint("LEFT", f.all, "RIGHT", 8, 0)
    f.note:SetPoint("RIGHT", -PAD, 0)
    f.note:SetJustifyH("LEFT")
    return f
end

local function line(i)
    local r = frame.rows[i]
    if not r then
        r = CreateFrame("Frame", nil, frame.child)
        r:SetHeight(ROW)
        r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
        r:SetPoint("TOPRIGHT", 0, -(i - 1) * ROW)
        r.text = UI:CreateText(r, "", 12)
        r.text:SetPoint("LEFT", 2, 0)
        r.text:SetPoint("RIGHT", -90, 0)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        r.button = UI:CreateButton(r, "Confirm", 80, 20)
        r.button:SetPoint("RIGHT", -2, 0)
        frame.rows[i] = r
    end
    r:Show()
    return r
end

-- What confirming would do: "Alt: 40 points. Main: 60, 70 together."
function LA.Text(e)
    local p = pool()
    local text = short(e.alt) .. " belongs to " .. short(e.main)
    local from, to = p and p.standings[e.alt], p and p.standings[e.main]
    if from then
        local start = num(p.config.startingPoints)
        local b = to or { current = start }
        text = text .. string.format(": %d and %d become %d", num(from.current), num(b.current), LA.Sum(from, b, start, num(p.config.cap)))
    end
    return text
end

draw = function()
    local i = 0
    local pending, shared = LA.Pending(), LA.Shared()
    local function add(text, label, click)
        i = i + 1
        local r = line(i)
        r.text:SetText(text)
        r.button:SetShown(label ~= nil)
        if label then
            r.button.label:SetText(label)
            r.button:SetScript("OnClick", click)
        end
    end
    local gold = function(t) return "|cffffd100" .. t .. "|r" end
    add(gold(#pending > 0 and "To confirm" or "Nothing to confirm"))
    for _, e in ipairs(pending) do
        add(LA.Text(e), "Confirm", function()
            local n, why = LA.Share({ e })
            frame.note:SetText(why or string.format("%d confirmed.", n))
            draw()
        end)
    end
    if #shared > 0 then add(gold("Sharing points")) end
    for _, e in ipairs(shared) do
        add(short(e.alt) .. " uses the points of " .. short(e.main), "Separate", function()
            local ok, why = LA.Separate(e.alt)
            frame.note:SetText(ok and short(e.alt) .. " starts again at 0 points." or why)
            draw()
        end)
    end
    for j = i + 1, #frame.rows do frame.rows[j]:Hide() end
    frame.child:SetHeight(math.max(1, i * ROW))
    frame.all:SetShown(#pending > 1)
end

function LA.Open()
    if not officer() then return end
    frame = frame or build()
    LA.frame = frame
    frame.note:SetText("")
    draw()
    frame:Show()
end

-- Loot > Points, officers: the button, with how many wait (a patch, docs/dev/archive/HUB_PATCHES.md).
function AmazingHub.LootAltsButton(parent)
    local b = UI:CreateButton(parent, "Alts", 110, 20)
    b:SetScript("OnClick", LA.Open)
    function b.packUpdate()
        local n = #LA.Pending()
        b.label:SetText(n > 0 and string.format("Alts (%d new)", n) or "Alts")
    end
    b.packUpdate()
    return b
end

return LA
