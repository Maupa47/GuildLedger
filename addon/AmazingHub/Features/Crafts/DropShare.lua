----------------------------------------------------------------------
-- Amazing Hub - members share which boss drops what (Amazing Forever Guild Pack 0.9.4; our own file, not upstream)
-- Admin, 2026-12-08 (question 7). Budget: shared/schema.md 5b, domain `drop`. Over the guild's hidden addon channel: a
-- boss's items nobody has told yet, after a random wait (whoever is first; the others then have nothing to add), and
-- about once an hour one client's list of what is not in the pack, for who was offline. No player is named. What is heard
-- is kept in packSeen.heard, apart from what this client saw itself, and is never uploaded.
----------------------------------------------------------------------
local S = {}
AmazingHub.DropShare = S
local Compat = AmazingHub.Compat
local SS, D, I = AmazingHub.SyncService, AmazingHub.DropSeen, AmazingHub.ItemDB
if not (AmazingHub.Client and AmazingHub.Client.game == "FOREVER" and SS and D and I) then return S end

S.MAX = 2000           -- facts kept
S.LIST = 40            -- items in one message
S.WAIT = { 5, 45 }     -- seconds before a new drop is told
S.HOUR = 3600          -- seconds between two lists
S.PER_HOUR = 20        -- messages a client sends in an hour
S.TAKE = 200           -- facts taken from one sender in an hour
S.version = 0          -- ItemDB reads the facts again when it changes

local KINDS = { raid = true, dungeon = true }
local function guest() return AmazingHub.Guest and AmazingHub.Guest.Is and AmazingHub.Guest.Is() end
local function whole(v, least, most) return type(v) == "number" and v == math.floor(v) and v >= least and v <= most end
local function clean(s)
    if type(s) ~= "string" then return nil end
    s = s:gsub("[|%c]", "")
    return s ~= "" and #s <= 80 and s or nil
end

-- { ["inst:enc:item"] = { i, n, k, e, b, x, item, t } }
function S.Heard(make)
    local db = AmazingHub.db
    if not db then return {} end
    if make then
        if type(db.packSeen) ~= "table" then db.packSeen = {} end
        if type(db.packSeen.heard) ~= "table" then db.packSeen.heard = {} end
    end
    return type(db.packSeen) == "table" and type(db.packSeen.heard) == "table" and db.packSeen.heard or {}
end

local function inPack(inst, enc, item)   -- seen by the guild; a public list alone (0 times) does not count
    for _, s in ipairs(I.items[item] or {}) do if s[1] == inst and s[2] == enc and s[3] > 0 then return true end end
    return false
end
local function keyOf(g, item) return g.i .. ":" .. g.e .. ":" .. item end
local function new(g, item) return not inPack(g.i, g.e, item) and not S.Heard()[keyOf(g, item)] end

function S.Keep(g, item)
    if not new(g, item) then return false end
    local heard = S.Heard(true)
    heard[keyOf(g, item)] = { i = g.i, n = g.n, k = g.k, e = g.e, b = g.b, x = g.x, item = item, t = g.t }
    S.version = S.version + 1
    local keys = {}
    for k in pairs(heard) do keys[#keys + 1] = k end
    if #keys > S.MAX then
        table.sort(keys, function(a, b) return heard[a].t < heard[b].t end)
        for n = 1, #keys - S.MAX do heard[keys[n]] = nil end
    end
    return true
end

----------------------------------------------------------------------
-- Sending
----------------------------------------------------------------------
local sentAt = {}
-- act "seen" (a new drop) or "list". false: not now.
local function send(act, groups)
    local now = GetServerTime()
    while sentAt[1] and now - sentAt[1] >= 3600 do table.remove(sentAt, 1) end
    if #sentAt >= S.PER_HOUR then return false end
    sentAt[#sentAt + 1] = now
    return SS:Publish("drop", act, { d = groups }, { priority = "BULK" }) ~= nil
end

local function quiet()
    return guest() or (Compat.InChatLockdown and Compat.InChatLockdown())
        or (Compat.IsEncounterInProgress and Compat.IsEncounterInProgress())
end

local function copy(d) return { i = d.i, n = clean(d.n), k = d.k, e = d.e, b = clean(d.b), x = d.x, t = d.t, it = {} } end

-- A drop this client saw: told after a while, if nobody else did.
local function tell(d, tries)
    if quiet() then
        if not guest() and tries < 20 then Compat.After(30, function() tell(d, tries + 1) end) end
        return
    end
    local g = copy(d)
    if not (g.n and g.b) then return end   -- the game hid a name
    for _, it in ipairs(d.items) do
        if #g.it < S.LIST and new(g, it[1]) then g.it[#g.it + 1] = it[1] end
    end
    if #g.it == 0 or not send("seen", { g }) then return end
    for _, item in ipairs(g.it) do S.Keep(g, item) end
end

function D.onDrop(d)
    if d.e == 0 or guest() then return end
    Compat.After(math.random(S.WAIT[1], S.WAIT[2]), function() tell(d, 0) end)
end

-- What this client saw before it could tell anybody joins the list.
local seeded
local function seed()
    if seeded or not AmazingHub.db then return end
    seeded = true
    local ps = AmazingHub.db.packSeen
    for _, d in ipairs(type(ps) == "table" and type(ps.drops) == "table" and ps.drops or {}) do
        local g = copy(d)
        if d.e ~= 0 and g.n and g.b then for _, it in ipairs(d.items or {}) do S.Keep(g, it[1]) end end
    end
end

-- Up to LIST facts that are not in the pack, from a random place on, by boss.
function S.List()
    seed()
    local all, heard = {}, S.Heard()
    for k, h in pairs(heard) do if not inPack(h.i, h.e, h.item) then all[#all + 1] = k end end
    table.sort(all)
    local groups, at = {}, {}
    local from = #all > S.LIST and math.random(0, #all - 1) or 0
    for n = 1, math.min(#all, S.LIST) do
        local h = heard[all[(from + n - 1) % #all + 1]]
        local id = h.i .. ":" .. h.e
        local g = at[id]
        if not g then g = copy(h); at[id] = g; groups[#groups + 1] = g end
        g.it[#g.it + 1] = h.item
    end
    return groups
end

local function later() S.due = GetServerTime() + S.HOUR + math.random(0, 900) end
function S.Tick()
    if not S.due then S.due = GetServerTime() + math.random(900, 1800) end
    if GetServerTime() < S.due or quiet() then return end
    later()
    local groups = S.List()
    if #groups > 0 then send("list", groups) end
end

----------------------------------------------------------------------
-- Receiving (guild only; everything checked)
----------------------------------------------------------------------
local taken = {}   -- [sender] = { hour, count }
function S.OnSync(env, sender)
    if guest() or type(env.data) ~= "table" or type(env.data.d) ~= "table" then return end
    if env.act == "list" then later() elseif env.act ~= "seen" then return end
    local now = GetServerTime()
    local hour = math.floor(now / 3600)
    local from = taken[sender]
    if not from or from[1] ~= hour then from = { hour, 0 }; taken[sender] = from end
    local looked = 0
    for _, g in ipairs(env.data.d) do
        if type(g) ~= "table" or type(g.it) ~= "table" then return end
        local c = { i = g.i, n = clean(g.n), k = g.k, e = g.e, b = clean(g.b), x = g.x == 1 and 1 or 0, t = g.t }
        if whole(c.i, 1, 99999) and whole(c.e, 1, 99999) and whole(c.t, 1700000000, now + 300) and KINDS[c.k] and c.n and c.b then
            for _, item in ipairs(g.it) do
                looked = looked + 1
                if looked > S.LIST or from[2] >= S.TAKE then return end
                if whole(item, 1, 9999999) and S.Keep(c, item) then from[2] = from[2] + 1 end
            end
        end
    end
end

if type(SS.GUILD_ONLY_DOMAINS) == "table" then SS.GUILD_ONLY_DOMAINS.drop = true end
SS:On("drop", S.OnSync)
Compat.NewTicker(60, function() AmazingHub:SafeCall(S.Tick) end)

return S
