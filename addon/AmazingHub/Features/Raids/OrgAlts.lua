----------------------------------------------------------------------
-- Amazing Hub - raid organisation, one sign-up for all characters of a player (Amazing Forever Guild Pack; our own
-- file; admin, 2026-12-26)
--   Days, dates, hours, nights, raids, group wishes and the offer to lead are the player's; roles and priority are each
--   character's. A player = the characters the alt links join (db.altLinks). Every record still belongs to one character
--   and is stored and sent as before; it says more: `p`, this character's priority (1 first choice, 2 also good, 3 only if
--   needed, 0 not raiding), and `a1` to `a5`, the player's other characters as "<p><roles> <name>".
--   Alts.Merge reads the records of a player as one sign-up: the newest gives what is shared, and for each character the
--   newest word on it counts. So an officer knows about an alt that was not online since. Older clients keep the new
--   fields and pass them on, and go on planning each character by its own record.
-- Loads after Org.lua.
----------------------------------------------------------------------
local Org = AmazingHub.Org
local Alts = {}
AmazingHub.OrgAlts = Alts

Alts.FIELDS = { "a1", "a2", "a3", "a4", "a5" }
Alts.SHARED = { "v", "at", "ok", "s", "n", "w", "d", "d2", "d3", "h", "b", "b2", "b3", "m", "l", "e", "x", "web" }
Alts.NAMES = { [0] = "Not raiding", "First choice", "Also good", "Only if needed" }
Alts.ORDER = { 1, 2, 3, 0 }

----------------------------------------------------------------------
-- Pure
----------------------------------------------------------------------
function Alts.Priority(p) return (p == 0 or p == 1 or p == 2 or p == 3) and p or nil end

-- "2HD Ann Tester" and back: name, roles, priority; nil when it is odd.
function Alts.Text(name, r, p) return p .. (r or "") .. " " .. name end
function Alts.Read(text)
    if type(text) ~= "string" or #text > Org.FUTURE_TEXT or text:find("[%c|]") then return nil end
    local p, r, name = text:match("^([0-3])([THD]*) (%S.*)$")
    if not p or #name < 2 or #name > Org.NAME_MAX then return nil end
    for i = 1, #r do if r:find(r:sub(i, i), i + 1, true) then return nil end end
    p = tonumber(p)
    if p > 0 and r == "" then return nil end
    return name, r, p
end

-- The sign-ups `recs` ({ [key] = rec }) with every player's read as one. links = { [alt] = main }; keyOf(name) = the
-- key of a member's name. Returns { [key] = rec } (new tables where something was joined) and { [key] = the player's id }.
-- A character that is not raiding keeps `p` = 0; one taken off has `off`.
function Alts.Merge(recs, links, keyOf)
    links = links or {}
    local out, who, groups = {}, {}, {}
    for key, rec in pairs(recs) do
        local id = not rec.gc and links[key] or key   -- a guest is no character of a member
        who[key] = id
        groups[id] = groups[id] or {}
        table.insert(groups[id], { key = key, rec = rec })
    end
    for id, list in pairs(groups) do
        local named = false
        for _, e in ipairs(list) do if e.rec.a1 or e.rec.a2 or e.rec.a3 or e.rec.a4 or e.rec.a5 then named = true end end
        if #list == 1 and not named or list[1].rec.gc then
            for _, e in ipairs(list) do out[e.key] = e.rec end
        else
            table.sort(list, function(a, b)
                if a.rec.at ~= b.rec.at then return a.rec.at > b.rec.at end
                return a.key < b.key
            end)
            local word, prio, shared, first = {}, {}, nil, nil
            -- newest first: the first word on a character stands; at the same moment its own record comes before another's
            local function say(key, at, own, r, p, off)
                local held = word[key]
                if not held or held.at == at and own and not held.own then
                    word[key] = { at = at, own = own, r = r, off = off }
                    if p then prio[key] = p end
                elseif not prio[key] and p then
                    prio[key] = p   -- the newest word named none (an older client's, an officer's): the one before
                end
            end
            for _, e in ipairs(list) do
                local rec = e.rec
                if not rec.off then
                    shared = shared or rec
                    local f = Org.SignedAt(rec)
                    first = first and math.min(first, f) or f
                end
                say(e.key, rec.at, true, rec.r, Alts.Priority(rec.p), rec.off)
                for _, field in ipairs(Alts.FIELDS) do
                    local name, r, p = Alts.Read(rec[field])
                    local key = name and keyOf(name)
                    if key and key ~= e.key and (links[key] or key) == id then
                        say(key, rec.at, false, r, p, rec.off or nil)
                    end
                end
            end
            for key, w in pairs(word) do
                who[key] = id
                if w.off or not shared then
                    out[key] = { v = Org.VERSION, at = w.at, off = true, x = recs[key] and recs[key].x or nil,
                        web = recs[key] and recs[key].web or nil }
                else
                    local rec = {}
                    for _, f in ipairs(Alts.SHARED) do rec[f] = shared[f] end
                    rec.f, rec.p = first, prio[key]
                    rec.r = w.r ~= "" and w.r or recs[key] and recs[key].r or shared.r
                    out[key] = rec
                end
            end
        end
    end
    return out, who
end

-- Leads: approving one character approves the player.
function Alts.Spread(set, links)
    local mains, out = {}, {}
    for key in pairs(set) do out[key] = true; mains[links[key] or key] = true end
    for main in pairs(mains) do out[main] = true end
    for alt, main in pairs(links) do if mains[main] then out[alt] = true end end
    return out
end

----------------------------------------------------------------------
-- Game side
----------------------------------------------------------------------
function Alts.Links() return AmazingHub.db and type(AmazingHub.db.altLinks) == "table" and AmazingHub.db.altLinks or {} end
local function guest() return AmazingHub.Guest and AmazingHub.Guest.Is and AmazingHub.Guest.Is() or false end
local function short(key) return key:match("^([^-]+)") or key end

function Alts.KeyOf(name)
    local want = name:lower()
    for key, m in pairs(Org.Roster()) do
        if m.name and short(m.name):lower() == want then return key end
    end
end

-- The characters of the same player, `key` first.
function Alts.Group(key)
    local links, out = Alts.Links(), { key }
    local main = links[key] or key
    if main ~= key then out[2] = main end
    local more = {}
    for alt, m in pairs(links) do if m == main and alt ~= key then more[#more + 1] = alt end end
    table.sort(more)
    for _, k in ipairs(more) do out[#out + 1] = k end
    return out
end

-- The sign-up of `key` as the player's records read together ({ [key] = rec } or, as in db.signups, { rec = }).
function Alts.RecOf(all, key)
    local recs = {}
    for _, k in ipairs(Alts.Group(key)) do
        local e = all[k]
        local rec = type(e) == "table" and (e.rec or e.at and e)
        if type(rec) == "table" then recs[k] = rec end
    end
    if not next(recs) then return nil end
    return (Alts.Merge(recs, Alts.Links(), Alts.KeyOf))[key]
end

-- This player's other characters that may sign up: { key, name, class, level, r, p }, the guild's highest first. A character
-- nobody said anything about is not raiding.
function Alts.Others()
    local db, me = Org.DB(), Org.MyKey()
    if not db or not me or guest() then return {} end
    local out, roster, min = {}, Org.Roster(), Org.Cfg().minLevel
    for i, key in ipairs(Alts.Group(me)) do
        local m = roster[key]
        if i > 1 and m and type(m.level) == "number" and m.level >= min then
            local rec = Alts.RecOf(db.mine, key)
            local live = rec and not rec.off
            out[#out + 1] = { key = key, name = short(m.name or key), class = m.class, level = m.level,
                r = rec and rec.r or "", p = live and (rec.p or 1) or 0 }
        end
    end
    table.sort(out, function(a, b)
        if a.level ~= b.level then return a.level > b.level end
        return a.name < b.name
    end)
    for i = #out, #Alts.FIELDS + 1, -1 do out[i] = nil end
    return out
end

local function keep(key, rec)
    Org.DB().mine[key] = rec
    pcall(Org.Mirror, key, rec)
    Org.Store(key, rec, "own", short(key))
end

-- From Org.Save: names the other characters in `rec` (checked, not kept yet), and keeps each one's own record of the same
-- moment, which it sends itself once it is played. `others` = the form's, else as they stand. Returns `rec` checked again.
function Alts.Put(rec, key, others)
    others = others or Alts.Others()
    if #others == 0 then rec.p = nil; return rec end
    rec.p = Alts.Priority(rec.p) or 1
    local all = { { key = key, name = short(key), r = rec.r, p = rec.p } }
    for _, c in ipairs(others) do all[#all + 1] = c end
    local mine
    for _, c in ipairs(all) do
        local one = {}
        for k, v in pairs(rec) do one[k] = v end
        one.r, one.p = c.r ~= "" and c.r or rec.r, c.p
        local n = 0
        for _, o in ipairs(all) do
            if o ~= c and n < #Alts.FIELDS then
                n = n + 1
                one[Alts.FIELDS[n]] = Alts.Text(o.name, o.r, o.p)
            end
        end
        one = Org.Validate(one)
        if c.key == key then mine = one elseif one then keep(c.key, one) end
    end
    return mine
end

-- From Org.Withdraw: `rec` takes every character of the player off.
function Alts.Off(rec)
    for i, c in ipairs(Alts.Others()) do
        rec[Alts.FIELDS[i]] = Alts.Text(c.name, "", 0)
        keep(c.key, { v = rec.v, at = rec.at, off = true })
    end
    return rec
end

-- Characters seen on this account that may sign up and are not linked to one another yet: { main, group, names }, else nil.
function Alts.Unlinked()
    local D, me = AmazingHub.AltAutoDetect, Org.MyKey()
    if guest() or not me or not (D and D.DetectOwnAlts and D._GuildSet) or type(AmazingHubDB) ~= "table" then return nil end
    local ok, found = pcall(D.DetectOwnAlts, D, AmazingHubDB.accountChars, D:_GuildSet(), Alts.Links())
    if not ok or type(found) ~= "table" then return nil end
    local linked, roster, min, names, mine = {}, Org.Roster(), Org.Cfg().minLevel, {}, false
    for _, k in ipairs(Alts.Group(me)) do linked[k] = true end
    for _, k in ipairs(found.group) do
        local m = roster[k]
        if k == me then mine = true
        elseif not linked[k] and m and type(m.level) == "number" and m.level >= min then names[#names + 1] = short(k) end
    end
    if not mine or #names == 0 then return nil end
    return { main = found.main, group = found.group, names = names }
end

-- Whether this player is signed up, with whichever character.
function Alts.Signed()
    local db, me = Org.DB(), Org.MyKey()
    for _, key in ipairs(db and me and not guest() and Alts.Group(me) or {}) do
        local rec = db.mine[key]
        if type(rec) == "table" and not rec.off then return true end
    end
    return false
end

-- An officer or the website changed one of this account's sign-ups, or this character was linked since: what is shared
-- reaches the others' records. Returns whether this character's own changed.
function Alts.Even()
    local db, me = Org.DB(), Org.MyKey()
    if not db or not me or guest() then return false end
    local changed, level = false, (Org.Roster()[me] or {}).level or Org.MyLevel()
    local group = Alts.Group(me)
    if #group < 2 then return false end
    for _, key in ipairs(group) do
        local held = db.mine[key]
        if held or key == me and level >= Org.Cfg().minLevel then
            local rec = Alts.RecOf(db.mine, key)
            if not rec then   -- nobody named this one yet, but the player is signed up: not raiding on it
                for _, k in ipairs(group) do
                    local other = Alts.RecOf(db.mine, k)
                    if other and not other.off and (not rec or other.at > rec.at) then rec = other end
                end
                if rec then rec.p = 0 end
            end
            if rec and not rec.off and (not held or rec.at > held.at) then
                rec = Org.Validate(rec)
                if rec then keep(key, rec); changed = changed or key == me end
            end
        end
    end
    return changed
end

return Alts
