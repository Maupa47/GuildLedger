----------------------------------------------------------------------
-- Amazing Hub - wishlists: the data and the sync (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-26: raiders wish for items of the raids that are in the game, and see each other's wishlists. One list
-- per character. A wish alone gives nothing; two items a raid may be reserved (admin, 2026-12-29), and those do count
-- in the loot: Reserves.lua, Features/Loot/LootReserves.lua. Here they are only kept and sent with the list (`r`).
-- LootPack.lua keeps the old hub's wishlists switched off; WishlistSystem.lua stays the item catalogue only.
-- Budget and formats: shared/schema.md 5b, domain `wish`; the website's lists come through Inbox.lua (section 10).
-- The newest list of a character counts, wherever it was changed. No frames here: WishPanel.lua.
----------------------------------------------------------------------
local W = {}
AmazingHub.Wishes = W
local Compat = AmazingHub.Compat
local SS, I = AmazingHub.SyncService, AmazingHub.ItemDB
if not (AmazingHub.Client and AmazingHub.Client.game == "FOREVER" and SS and I) then return W end

-- Who sees the other raiders' lists: "guild" = every member, "officers" = officers only (everybody still sees their
-- own). The one place to change it; the website has a switch for the same (web/amazing_web/core.py, `wishlist_all`).
W.VISIBLE = "guild"

W.MAX = 30                 -- wishes on a list
W.PART = 40                -- lists in one message of an officer
W.GAP = 30                 -- seconds between two of those messages
W.SAVE_WAIT = 5            -- seconds after the last click before a changed list goes out
W.LOGIN = { 60, 240 }      -- seconds after login: my own list once more, for who was offline
W.AGAIN = 1800             -- not again within so many seconds (a /reload is no login)
W.ASK = { 20, 60 }         -- seconds after login: "is mine the same book as yours?"
W.ANSWER = { 2, 10 }       -- an officer answers after so many seconds, unless another one did
W.ANSWER_GAP = 300         -- at most one answer in so many seconds, per officer
W.AHEAD = 600              -- a list dated further ahead than this is not taken

local function now() return GetServerTime() end
local function guest() return AmazingHub.Guest and AmazingHub.Guest.Is and AmazingHub.Guest.Is() end
local function officer() return AmazingHub.IsOfficer and AmazingHub:IsOfficer() and true or false end
local function whole(v, least, most) return type(v) == "number" and v == math.floor(v) and v >= least and v <= most end
local function wait(span) return span[1] + math.random() * (span[2] - span[1]) end
local function changed() if W.OnChanged then AmazingHub:SafeCall(W.OnChanged) end end

----------------------------------------------------------------------
-- The book: db.wishBook = { lists = { [member key] = { at, w, r, o } }, sent = { [my character] = time } }
-- w: item IDs in the order of the wish, a negative one is for the off spec. An empty list stays, so that an older one
-- does not come back. r: { item, time, item, time, ... }, the reserved ones of w and since when; nil when nobody said
-- (an older client, the website). o: r was worked out here from the list before, not said by the player.
----------------------------------------------------------------------
function W.Book()
    local db = AmazingHub.db
    if type(db) ~= "table" or guest() then return nil end
    if type(db.wishBook) ~= "table" then db.wishBook = {} end
    local b = db.wishBook
    if type(b.lists) ~= "table" then b.lists = {} end
    if type(b.sent) ~= "table" then b.sent = {} end
    return b
end

function W.MyKey()
    local name = Compat.PlayerName()
    return name and AmazingHub:GetPlayerKey(name) or nil
end

-- The pairs of `r` whose item is among `items` (a set), each item once.
local function reservesIn(r, items)
    local out, seen = {}, {}
    for i = 1, math.min(#r, 2 * W.MAX) - 1, 2 do
        local item, at = r[i], r[i + 1]
        if items[item] and not seen[item] and whole(at, 1700000000, now() + W.AHEAD) then
            seen[item] = true
            out[#out + 1], out[#out + 2] = item, at
        end
    end
    return out
end
local function itemsOf(w)
    local set = {}
    for _, v in ipairs(w) do set[math.abs(v)] = true end
    return set
end

-- A list as it may be kept, or nil.
function W.Clean(rec)
    if type(rec) ~= "table" or type(rec.w) ~= "table" or not whole(rec.at, 1700000000, now() + W.AHEAD) then return nil end
    local out, seen = {}, {}
    for i = 1, math.min(#rec.w, W.MAX) do
        local v = rec.w[i]
        if not whole(v, -9999999, 9999999) or v == 0 then return nil end
        if not seen[math.abs(v)] then
            seen[math.abs(v)] = true
            out[#out + 1] = v
        end
    end
    local r = type(rec.r) == "table" and reservesIn(rec.r, seen) or nil
    return { at = rec.at, w = out, r = r, o = r and rec.o and 1 or nil }
end

-- Of two lists of the same time: does `new` say more about the reserves? What the player said beats what was worked out;
-- of two worked out ones every client keeps the same.
local function saysMore(new, held)
    if not new.r then return false end
    if not held.r or (held.o and not new.o) then return true end
    return held.o ~= nil and table.concat(new.r, ",") > table.concat(held.r, ",")
end

-- Keeps a list when it is newer than the one held, or as old and says more. True when it was.
function W.Store(key, rec)
    local book, clean = W.Book(), W.Clean(rec)
    if not book or not clean or type(key) ~= "string" then return false end
    local held = book.lists[key]
    if type(held) ~= "table" then held = nil end
    if held and ((held.at or 0) > clean.at or held.at == clean.at and not saysMore(clean, held)) then return false end
    if not clean.r and held and type(held.r) == "table" then clean.r, clean.o = reservesIn(held.r, itemsOf(clean.w)), 1 end
    if key == W.MyKey() then clean.o = nil end   -- my own client speaks for me
    book.lists[key] = clean
    changed()
    return true
end

----------------------------------------------------------------------
-- My own list
----------------------------------------------------------------------
-- { { item, off }, ... } of a member key, in the order of the wish
function W.Of(key)
    local book = W.Book()
    local rec, out = book and key and book.lists[key], {}
    for _, v in ipairs(type(rec) == "table" and rec.w or {}) do out[#out + 1] = { item = math.abs(v), off = v < 0 } end
    return out
end
function W.Mine() return W.Of(W.MyKey()) end

-- "main", "off" or nil: how the item stands on my list
function W.On(item)
    for _, e in ipairs(W.Mine()) do if e.item == item then return e.off and "off" or "main" end end
end

-- `reserves`: the new pairs, nil keeps those whose item is still on the list.
local function save(list, reserves)
    local book, key = W.Book(), W.MyKey()
    if not book or not key then return false end
    local held = book.lists[key] or {}
    local rec = { at = math.max(now(), (held.at or 0) + 1), w = {} }
    for i, e in ipairs(list) do rec.w[i] = e.off and -e.item or e.item end
    rec.r = reservesIn(reserves or type(held.r) == "table" and held.r or {}, itemsOf(rec.w))
    book.lists[key] = rec
    W.QueueSend(W.SAVE_WAIT)
    changed()
    return true
end

-- The reserves of a member key as they are kept, { item, time, ... }; and my own ones changed (Reserves.lua).
function W.ReservesOf(key)
    local book = W.Book()
    local rec = book and key and book.lists[key]
    return type(rec) == "table" and type(rec.r) == "table" and rec.r or {}
end
function W.SaveReserves(r) return save(W.Mine(), r) end

-- Adds an item of an open raid, or changes main / off spec. False and the reason when it cannot.
function W.Add(item, off)
    if not whole(item, 1, 9999999) then return false end
    local list = W.Mine()
    for _, e in ipairs(list) do
        if e.item == item then
            if e.off == (off and true or false) then return true end
            e.off = off and true or false
            return save(list)
        end
    end
    if not W.InRaids(item) then return false, "Only items of the raids that are open." end
    if #list >= W.MAX then return false, "A wishlist holds " .. W.MAX .. " items at most." end
    list[#list + 1] = { item = item, off = off and true or false }
    return save(list)
end

function W.Remove(item)
    local list = W.Mine()
    for i = #list, 1, -1 do
        if list[i].item == item then
            table.remove(list, i)
            return save(list)
        end
    end
    return false
end

-- One place up on the list.
function W.Up(item)
    local list = W.Mine()
    for i = 2, #list do
        if list[i].item == item then
            list[i], list[i - 1] = list[i - 1], list[i]
            return save(list)
        end
    end
    return false
end

----------------------------------------------------------------------
-- The raids that are open: those the item database knows drops of
----------------------------------------------------------------------
-- { { id, name, bosses = { { id, name, items = { item, ... } }, ... } }, ... }; made again when a drop was added.
local raids, inRaids, raidsFor
function W.Raids()
    local version = I.Version()
    if raids and raidsFor == version then return raids end
    raids, inRaids, raidsFor = {}, {}, version
    local at = {}
    for _, id in ipairs(I.Known()) do
        -- green gear and materials fall everywhere: nobody wishes for them. A boss's own green book or bag stays.
        for _, s in ipairs((I.greens[id] or I.Facts(id).quality ~= 2) and I.Sources(id) or {}) do
            if (I.instances[s.inst] and I.instances[s.inst][2] or s.kind) == "raid" then
                inRaids[id] = inRaids[id] or {}
                inRaids[id][s.inst] = s.instName
                local raid = at[s.inst]
                if not raid then
                    raid = { id = s.inst, name = s.instName, bosses = {}, at = {} }
                    at[s.inst] = raid
                    raids[#raids + 1] = raid
                end
                local boss = raid.at[s.enc]
                if not boss then
                    boss = { id = s.enc, name = s.enc == 0 and "Trash and other drops" or s.bossName, items = {},
                        order = s.enc == 0 and 999 or I.bosses[s.enc] and I.bosses[s.enc][3] or 99 }
                    raid.at[s.enc] = boss
                    raid.bosses[#raid.bosses + 1] = boss
                end
                boss.items[#boss.items + 1] = id
            end
        end
    end
    table.sort(raids, function(a, b) return a.name < b.name end)
    local name = {}
    for id in pairs(inRaids) do name[id] = tostring(I.Facts(id).name) end
    for _, raid in ipairs(raids) do
        raid.at = nil
        table.sort(raid.bosses, function(a, b)
            if a.order ~= b.order then return a.order < b.order end
            return a.name < b.name
        end)
        for _, boss in ipairs(raid.bosses) do
            table.sort(boss.items, function(a, b)
                if name[a] ~= name[b] then return name[a] < name[b] end
                return a < b
            end)
        end
    end
    return raids
end
function W.InRaids(item) W.Raids(); return inRaids[item] ~= nil end
function W.RaidsOf(item) W.Raids(); return inRaids[item] or {} end   -- { [instance] = its name }

----------------------------------------------------------------------
-- The others' lists
----------------------------------------------------------------------
function W.MaySee(key) return W.VISIBLE == "guild" or key == W.MyKey() or officer() end

-- Raiders with a wish, by name: { key, name, class, n, at, mine }
function W.Raiders()
    local book, roster, out = W.Book(), AmazingHub.Org.Roster(), {}
    local me = W.MyKey()
    for key, rec in pairs(book and book.lists or {}) do
        local m = roster[key]
        if type(rec) == "table" and #rec.w > 0 and (m or key == me) and W.MaySee(key) then
            out[#out + 1] = { key = key, name = key:match("^([^-]+)") or key, class = m and m.class or nil, n = #rec.w,
                at = rec.at, mine = key == me }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Who wishes for what: { [item] = { { key, name, class, off, place }, ... } }, main spec first, then by place on the list.
function W.Wanted()
    local out = {}
    for _, r in ipairs(W.Raiders()) do
        for place, e in ipairs(W.Of(r.key)) do
            out[e.item] = out[e.item] or {}
            table.insert(out[e.item], { key = r.key, name = r.name, class = r.class, off = e.off, place = place })
        end
    end
    for _, list in pairs(out) do
        table.sort(list, function(a, b)
            if a.off ~= b.off then return not a.off end
            if a.place ~= b.place then return a.place < b.place end
            return a.name < b.name
        end)
    end
    return out
end

----------------------------------------------------------------------
-- Sending (guild only; never in a lockdown or a boss fight)
----------------------------------------------------------------------
local function quiet()
    return (Compat.InChatLockdown and Compat.InChatLockdown()) or (Compat.IsEncounterInProgress and Compat.IsEncounterInProgress())
end
local function send(act, data) return SS:Publish("wish", act, data, { priority = "BULK" }) ~= nil end
local function later(seconds, fn) Compat.After(seconds, function() AmazingHub:SafeCall(fn) end) end

local turn = 0
-- My list, `seconds` after the last call: many clicks are one message.
function W.QueueSend(seconds)
    turn = turn + 1
    local mine = turn
    later(seconds, function() if mine == turn then W.SendMine() end end)
end
function W.SendMine()
    local book, key = W.Book(), W.MyKey()
    local rec = book and key and book.lists[key]
    if not rec then return false end
    if quiet() then W.QueueSend(30) return false end
    if not send("mine", { at = rec.at, w = rec.w, r = rec.r or {} }) then return false end
    book.sent[key] = now()
    return true
end

-- How many lists this client holds, a number that differs when one of them does, and one for the reserves (0: none).
local function sumOf(keys)
    local h = 0
    table.sort(keys)
    for _, s in ipairs(keys) do for i = 1, #s do h = (h * 31 + s:byte(i)) % 1000000007 end end
    return h
end
function W.Sum()
    local book, keys, reserves = W.Book(), {}, {}
    for key, rec in pairs(book and book.lists or {}) do
        local name = AmazingHub:LocalMemberKey(key):match("^([^-]+)") .. ":"
        keys[#keys + 1] = name .. rec.at
        if type(rec.r) == "table" and #rec.r > 0 then reserves[#reserves + 1] = name .. table.concat(rec.r, ",") end
    end
    return #keys, sumOf(keys), sumOf(reserves)
end

function W.Ask()
    if not W.Book() then return false end
    if quiet() then later(30, W.Ask) return false end
    local n, h, hr = W.Sum()
    return send("ask", { n = n, h = h, hr = hr })
end

-- An officer passes lists on: { { k, at, w }, ... }, in parts.
function W.Relay(rows)
    if #rows == 0 or not officer() then return end
    if quiet() then later(30, function() W.Relay(rows) end) return end
    local part, rest = {}, {}
    for i, r in ipairs(rows) do local t = i <= W.PART and part or rest; t[#t + 1] = r end
    send("lists", { l = part })
    if #rest > 0 then later(W.GAP, function() W.Relay(rest) end) end
end

local answered, answering, heardSum, heardReserves = -1e9, false, nil, nil
function W.Answer()
    answering = false
    if not officer() then return end
    local book, rows = W.Book(), {}
    local n, h, hr = W.Sum()
    -- another officer just sent the same (one on an older version sends no reserves)
    if not book or n == 0 or heardSum == n .. ":" .. h and (heardReserves or 0) == hr then return end
    answered = now()
    for key, rec in pairs(book.lists) do rows[#rows + 1] = { k = key, at = rec.at, w = rec.w, r = rec.r, o = rec.o } end
    table.sort(rows, function(a, b) return a.k < b.k end)
    rows[1].s = n .. ":" .. h   -- what the whole answer adds up to, for the other officers
    rows[1].sr = hr
    W.Relay(rows)
end

----------------------------------------------------------------------
-- Receiving
----------------------------------------------------------------------
function W.OnSync(env, sender)
    local d = env.data
    if guest() or type(d) ~= "table" or type(sender) ~= "string" or not W.Book() then return end
    local key = AmazingHub:KeyOfRosterName(sender)
    if not AmazingHub:IsGuildmate(key) or key == W.MyKey() then return end
    if env.act == "mine" then
        W.Store(key, d)
    elseif env.act == "lists" and AmazingHub:IsOfficerByName(sender) and type(d.l) == "table" then
        local me, behind = W.MyKey(), false
        if d.l[1] and type(d.l[1].s) == "string" then
            heardSum, heardReserves = d.l[1].s, tonumber(d.l[1].sr)
            later(60, function() heardSum, heardReserves = nil, nil end)
        end
        for i = 1, math.min(#d.l, W.PART) do
            local r = d.l[i]
            if type(r) == "table" and type(r.k) == "string" then
                local k = AmazingHub:LocalMemberKey(r.k)
                if k == me and type(r.at) == "number" and ((W.Book().lists[me] or {}).at or 0) > r.at then behind = true end
                if AmazingHub:IsGuildmate(k) then W.Store(k, r) end
            end
        end
        if behind and now() - (W.Book().sent[me] or 0) >= W.ANSWER_GAP then W.QueueSend(wait(W.ANSWER)) end
    elseif env.act == "ask" and officer() and not answering then
        local n, h, hr = W.Sum()
        if n == 0 or (d.n == n and d.h == h and (d.hr == nil or d.hr == hr)) then return end
        answering = true
        later(math.max(0, answered + W.ANSWER_GAP - now()) + wait(W.ANSWER), W.Answer)
    end
end

-- The website's lists (Features/Raids/OrgInbox.lua): the newest counts. A member takes only the lists of this
-- account's own characters; an officer takes all and passes on what was new.
function W.FromWebsite(list, isOfficer)
    local rows, own = {}, AmazingHub.Org.DB() and AmazingHub.Org.DB().mine or {}
    for i = 1, math.min(type(list) == "table" and #list or 0, 400) do
        local r = list[i]
        if type(r) == "table" and type(r.k) == "string" then
            local key = AmazingHub:LocalMemberKey(r.k)
            if (isOfficer or key == W.MyKey() or own[key]) and AmazingHub.Org.Roster()[key] and W.Store(key, r) and isOfficer then
                local kept = W.Book().lists[key]
                rows[#rows + 1] = { k = key, at = kept.at, w = kept.w, r = kept.r, o = kept.o }
            end
        end
    end
    W.Relay(rows)
    return #rows
end

-- Whoever leaves the guild leaves the book (AmazingHub:DropDeparted, Core/Utils.lua).
function W.Departed(present)
    local book = W.Book()
    for key in pairs(book and book.lists or {}) do if not present[key] then book.lists[key] = nil end end
end

----------------------------------------------------------------------
-- Start
----------------------------------------------------------------------
if type(SS.GUILD_ONLY_DOMAINS) == "table" then SS.GUILD_ONLY_DOMAINS.wish = true end
SS:On("wish", W.OnSync)

function W.Start()
    local book, key = W.Book(), W.MyKey()
    if not book or not key then return end
    later(wait(W.ASK), W.Ask)
    local rec = book.lists[key]
    if rec and #rec.w > 0 and now() - (book.sent[key] or 0) >= W.AGAIN then W.QueueSend(wait(W.LOGIN)) end
end
if type(CreateFrame) == "function" then
    local f, started = CreateFrame("Frame"), false
    Compat.RegisterEvent(f, "PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function()
        if started then return end
        started = true
        later(10, W.Start)   -- the guild's saved data is chosen by then
    end)
end

return W
