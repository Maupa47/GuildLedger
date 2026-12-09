----------------------------------------------------------------------
-- Amazing Hub - one name for one player (Amazing Forever Guild Pack 0.9.4; our own file, not upstream)
--   In a group the client calls a player by the first name, the guild list and chat by the whole name. Points given
--   to the raid went to "Ann", an item was charged to "Ann Brook". Here a group unit gets its whole name, every
--   balance is the whole name's, and rows under another spelling are added to it (admin, 2026-12-09: the same name
--   is the same player).
--   Boxes that want a name list the group, the guild and the guests, and keep the proper spelling.
-- Copied in by tools/rebrand-hub.py from addon/hub-extra/; edit it there. Loads after Guest.lua.
----------------------------------------------------------------------
local Compat = AmazingHub.Compat
local Org, LP, P, LM = AmazingHub.Org, AmazingHub.LootPack, AmazingHub.Points, AmazingHub.LootMaster
local LA = AmazingHub.LootAlts
local Names = {}
AmazingHub.Names = Names

Names.FRESH = 10        -- seconds an index is used
local function short(s) return s:match("^([^-]+)") or s end
local function now() return type(GetTime) == "function" and GetTime() or 0 end
local function surnames() return AmazingHub.Client.has.surnames and true or false end
local function isGuest() return AmazingHub.Guest and AmazingHub.Guest.Is() or false end
local function trim(s) return type(s) == "string" and s:match("^%s*(.-)%s*$") or "" end

----------------------------------------------------------------------
-- Who is known: the guild list, guests who signed up, whole names that hold points
----------------------------------------------------------------------
local index, indexAt
function Names.Forget() index = nil end

local function add(ix, name, class, member)
    if type(name) ~= "string" or name == "" then return end
    local low = name:lower()
    if ix.exact[low] then return end
    local e = { name = name, class = class, member = member }
    ix.exact[low] = e
    ix.list[#ix.list + 1] = e
    local f = low:match("^%S+")
    ix.first[f] = ix.first[f] or {}
    table.insert(ix.first[f], e)
end

function Names.Index()
    local t = now()
    if index and t - indexAt < Names.FRESH and t >= indexAt then return index end
    local ix = { exact = {}, first = {}, list = {}, ready = false }
    if not isGuest() then
        for _, m in pairs(Org.Roster()) do
            add(ix, short(m.name), m.class, true)
            ix.ready = true
        end
        local db = Org.DB()
        for key, e in pairs(db and db.signups or {}) do
            if type(e) == "table" and e.rec and e.rec.gc then add(ix, short(key), e.rec.gc) end
        end
        local p = AmazingHub.db and AmazingHub.db.points
        for key, s in pairs(type(p) == "table" and type(p.standings) == "table" and p.standings or {}) do
            local n = short(key)
            -- a lower-case spelling is what somebody typed, not a name
            if n:find(" ", 1, true) and n ~= n:lower() then add(ix, n, type(s) == "table" and s.class or nil) end
        end
    end
    index, indexAt = ix, t
    return ix
end

-- The one known player `text` names: the whole name in any spelling, or a first name only one has.
-- `outside`: only players who are not on the guild list.
function Names.Known(text, outside)
    text = trim(text):lower()
    if text == "" then return nil end
    local ix = Names.Index()
    local e = ix.exact[text]
    if e and not (outside and e.member) then return e.name end
    if text:find(" ", 1, true) then return nil end
    local one
    for _, c in ipairs(ix.first[text] or {}) do
        if not (outside and c.member) then
            if one then return nil, "many" end
            one = c.name
        end
    end
    return one
end

----------------------------------------------------------------------
-- A group unit's whole name
----------------------------------------------------------------------
local guids, guidsAt
local function rosterName(guid)
    local t = now()
    if not guids or t - guidsAt > 30 or t < guidsAt then
        if not (AmazingHub.WholeRoster and AmazingHub:WholeRoster()) then return nil, false end
        guids, guidsAt = {}, t
        for i = 1, GetNumGuildMembers() or 0 do
            local name = GetGuildRosterInfo(i)
            local g = select(17, GetGuildRosterInfo(i))
            if not Compat.IsSecret(name, g) and type(name) == "string" and type(g) == "string" then guids[g] = short(name) end
        end
    end
    return guids[guid], next(guids) ~= nil
end

local identity = Compat.UnitIdentity
function Compat.UnitIdentity(unit)
    local name, second, class = identity(unit)
    if type(name) ~= "string" or name == "" or not surnames() then return name, second, class end
    if name:find(" ", 1, true) then return name, nil, class end
    if not (unit:find("^raid%d") or unit:find("^party%d")) and type(UnitIsPlayer) == "function" then
        local player = UnitIsPlayer(unit)
        if Compat.IsSecret(player) or not player then return name, second, class end
    end
    if Compat.IsPlayer(unit) then return Compat.PlayerName() or name, nil, class end
    local inGuild, listed
    local guid = type(UnitGUID) == "function" and UnitGUID(unit) or nil
    if not Compat.IsSecret(guid) and type(guid) == "string" then inGuild, listed = rosterName(guid) end
    if inGuild then return inGuild, nil, class end
    -- the second answer is the surname here (Compat.GroupRoster reads it so), never a realm
    if type(second) == "string" and second ~= "" then return name .. " " .. second, nil, class end
    return Names.Known(name, listed) or name, nil, class
end

-- Everybody in the group, me first: { { name, class } }.
function Names.Group()
    local me, out, seen = Compat.PlayerName(), {}, {}
    local function take(name, class)
        if type(name) == "string" and name ~= "" and not seen[name] then
            seen[name] = true
            out[#out + 1] = { name = name, class = class }
        end
    end
    local n = type(GetNumGroupMembers) == "function" and GetNumGroupMembers() or 0
    if n > 0 then take(me, type(UnitClass) == "function" and select(2, UnitClass("player")) or nil) end
    local raid = type(IsInRaid) == "function" and IsInRaid()
    for i = 1, raid and n or n - 1 do
        local name, _, class = Compat.UnitIdentity((raid and "raid" or "party") .. i)
        take(name, class)
    end
    return out
end

-- The group member `text` names (whole name, or a first name only one has).
function Names.InGroup(text)
    text = trim(text):lower()
    if text == "" then return nil end
    local one, many
    for _, m in ipairs(Names.Group()) do
        local low = m.name:lower()
        if low == text then return m.name end
        if low:match("^%S+") == text then many, one = one ~= nil or many, m.name end
    end
    return not many and one or nil
end

-- What a typed name means: the group first, then everybody known.
function Names.Resolve(text) return Names.InGroup(text) or Names.Known(text) end

----------------------------------------------------------------------
-- Points: one balance per name
----------------------------------------------------------------------
-- The key of the whole name `key` means.
function Names.Key(key)
    if type(key) ~= "string" or key == "" or not surnames() then return key end
    local name = short(key)
    local known = Names.Known(name)
    if not known or known == name then return key end
    return AmazingHub:GetPlayerKey(known) or key
end

if LP and P and LA and LA.Fold and LP.Owner then
    local owner = LP.Owner
    function LP.Owner(key) return owner(Names.Key(key)) end

    -- Rows under another spelling, added to the whole name's. Only with the guild list loaded: without it a first
    -- name may look like one player's and be two.
    local tidyAt
    function Names.Tidy(force)
        local t = now()
        if not force and tidyAt and t - tidyAt < 5 and t >= tidyAt then return 0 end
        tidyAt = t
        local p = AmazingHub.db and AmazingHub.db.points
        if not surnames() or isGuest() or type(p) ~= "table" or type(p.standings) ~= "table" or type(p.config) ~= "table" then return 0 end
        if force then Names.Forget() end
        if not Names.Index().ready then return 0 end
        local stray = {}
        for key in pairs(p.standings) do if Names.Key(key) ~= key then stray[#stray + 1] = key end end
        table.sort(stray)   -- the same on every client
        for _, key in ipairs(stray) do LA.Fold(p, key, LP.Owner(key)) end
        return #stray
    end

    for _, fn in ipairs({ "Get", "GetStandings" }) do
        local base = P[fn]
        P[fn] = function(self, ...) Names.Tidy(); return base(self, ...) end
    end
    local sync = P.OnSync
    function P:OnSync(env, ...)
        local out = sync(self, env, ...)
        if type(env) == "table" and env.act == "snapshot" then Names.Tidy(true) end
        return out
    end

    -- The award row: the player the name means; a name nobody has is refused.
    local row = P.AwardRow
    function P:AwardRow(spec, ...)
        local typed = type(spec) == "table" and trim(tostring(spec.name or "")) or ""
        if typed ~= "" and surnames() then
            local name = Names.Resolve(typed)
            if name then spec.name = name
            elseif Names.Index().ready then return nil, "unknown" end
        end
        return row(self, spec, ...)
    end
end

-- "Answer for someone": a first name is enough.
if LM and LM.EnterAnswer then
    local enter = LM.EnterAnswer
    function LM:EnterAnswer(typed, ...) return enter(self, Names.InGroup(typed) or typed, ...) end
end

-- A guest's own points in the roll window: what an officer last told them.
if LM and LM.Standing then
    local standing = LM.Standing
    function LM:Standing(...)
        local out = standing(self, ...)
        if type(out) == "table" and isGuest() then
            local info = AmazingHub.Guest.DB().info[Org.MyKey()]
            out.points = info and info.pts or (LP and LP.DEFAULTS.startingPoints) or 0
            out.entry = nil
        end
        return out
    end
end

-- My balance, for the loot table.
function Names.MyPoints()
    local key = Org.MyKey()
    if isGuest() then
        local info = AmazingHub.Guest.DB().info[key]
        return info and info.pts or (LP and LP.DEFAULTS.startingPoints) or 0
    end
    return P and tonumber(P:Get(key)) or 0
end

----------------------------------------------------------------------
-- The list under a name box
----------------------------------------------------------------------
-- Whom `q` finds: the group, then the guild and the guests. Nothing typed: the group.
function Names.Find(q)
    q = trim(q):lower()
    local out, seen = {}, {}
    local roster = isGuest() and {} or Org.Roster()
    local function take(name, class)
        if seen[name] or #out >= 6 then return end
        local low, ok = name:lower(), true
        for word in q:gmatch("%S+") do if not low:find(word, 1, true) then ok = false end end
        if not ok then return end
        seen[name] = true
        local m = roster[AmazingHub:GetPlayerKey(name) or ""]
        out[#out + 1] = { name = name, class = m and m.class or class, level = m and m.level or 0,
            online = not m or (m.online and true or false) }
    end
    for _, m in ipairs(Names.Group()) do take(m.name, m.class) end
    if #q < 2 then return out end
    local rest = {}
    for _, e in ipairs(Names.Index().list) do rest[#rest + 1] = e end
    table.sort(rest, function(a, b) return a.name < b.name end)
    for pass = 1, 2 do   -- names that begin with it first
        for _, e in ipairs(rest) do
            if (e.name:lower():sub(1, #q) == q) == (pass == 1) then take(e.name, e.class) end
        end
    end
    return out
end

-- Gives `box` the list; onPick(name) after a name was chosen.
function Names.Attach(box, onPick)
    local Pick = AmazingHub.OrgPick
    if not (Pick and box and box.HookScript) or box.packNames then return end
    local list = Pick.Make(UIParent, box, function(name)
        box:SetText(name)
        box:ClearFocus()
        if onPick then onPick(name) end
    end, Names.Find)
    box.packNames = list
    list.frame:SetFrameStrata("FULLSCREEN_DIALOG")
    box:HookScript("OnTextChanged", function(self, user) if user then list.Fill(self:GetText()) end end)
    box:HookScript("OnEditFocusGained", function(self) list.Fill(self:GetText()) end)
    box:HookScript("OnEditFocusLost", function()
        if Compat.After then Compat.After(0.2, list.Close) else list.Close() end   -- after a click on a name has landed
    end)
    box:HookScript("OnHide", list.Close)
end

-- Loot > Points, officers: the Who box (a patch of tools/rebrand-hub.py).
function AmazingHub.PackNameBox(box) AmazingHub:SafeCall(Names.Attach, box) end

if LM and LM.BuildLootTable then
    local build = LM.BuildLootTable
    function LM:BuildLootTable(...)
        local f = build(self, ...)
        if f and f.forBox then AmazingHub:SafeCall(Names.Attach, f.forBox) end
        return f
    end
end

return Names
