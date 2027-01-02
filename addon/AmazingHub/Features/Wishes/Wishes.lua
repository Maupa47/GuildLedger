----------------------------------------------------------------------
-- Amazing Hub - wishlists: the data and the sync (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-26: raiders wish for items of the raids that are in the game, and see each other's wishlists. One list
-- per character. A wish alone gives nothing; two items a raid may be reserved (admin, 2026-12-29), and those do count
-- in the loot: Reserves.lua, Features/Loot/LootReserves.lua. Here they are only kept and sent with the list (`r`).
-- LootPack.lua keeps the old hub's wishlists switched off; WishlistSystem.lua stays the item catalogue only.
-- Budget and formats: shared/schema.md 5b, domain `wish`; the website's lists come through Inbox.lua (section 10).
-- The newest list of a character counts, wherever it was changed. Since 2026-12-31 every client asks again and again
-- whether it misses a list, and every member passes lists on ("maybe do a more regular ask"). No frames here: WishPanel.lua.
----------------------------------------------------------------------
local W = {}
AmazingHub.Wishes = W
local Compat = AmazingHub.Compat
local SS, I = AmazingHub.SyncService, AmazingHub.ItemDB
if not (AmazingHub.Client and AmazingHub.Client.game == "FOREVER" and SS and I) then return W end

-- Who sees the other raiders' lists: "guild" = every member, "officers" = officers only (everybody still sees their
-- own). The one place to change it; the website has a switch for the same (web/amazing_web/core.py, `wishlist_all`).
W.VISIBLE = "guild"

W.MAX = 60                 -- wishes on a list (30 until 0.16.0: such a client keeps the first 30 it hears)
W.PART = 40                -- lists in one message that passes them on
W.GAP = 30                 -- seconds between two of those messages
W.SAVE_WAIT = 5            -- seconds after the last click before a changed list goes out
W.LOGIN = { 60, 240 }      -- seconds after login: my own list once more, for who was offline
W.AGAIN = 1800             -- not again within so many seconds (a /reload is no login)
W.ASK = { 20, 60 }         -- seconds after login: "is mine the same book as yours?"
W.ASK_AGAIN = { 600, 1200 }     -- and again after so many seconds, as long as the player is online
W.ANSWER = { 2, 10 }       -- an officer answers after so many seconds, unless another one did
W.ANSWER_GAP = 300         -- at most one answer in so many seconds, per officer
W.MEMBER_ANSWER = { 25, 60 }    -- the same for a member: only what no officer said until then
W.MEMBER_GAP = 900
W.HEARD = 120              -- seconds a list passed on by somebody counts as said
W.AHEAD = 600              -- a list dated further ahead than this is not taken

local function now() return GetServerTime() end
local function guest() return AmazingHub.Guest and AmazingHub.Guest.Is and AmazingHub.Guest.Is() end
local function officer() return AmazingHub.IsOfficer and AmazingHub:IsOfficer() and true or false end
local function whole(v, least, most) return type(v) == "number" and v == math.floor(v) and v >= least and v <= most end
local function wait(span) return span[1] + math.random() * (span[2] - span[1]) end
-- The panels to draw again: Raids > Wishlists and Loot > Wishlists (WishPanel.lua).
local listeners = {}
function W.Listen(fn) listeners[#listeners + 1] = fn end
function W.Changed() for _, fn in ipairs(listeners) do AmazingHub:SafeCall(fn) end end
local changed = W.Changed

----------------------------------------------------------------------
-- The book: db.wishBook = { lists = { [member key] = { at, w, r, o, m } }, sent = { [my character] = time } }
-- w: item IDs, the reserved ones first (a negative one was for the off spec until 0.16.0; it is a wish like any other now).
-- An empty list stays, so that an older one does not come back. r: { item, time, item, time, ... }, the reserved ones of w and since when; nil when nobody said
-- (an older client, the website). o: r was worked out here from the list before, not said by the player.
-- m: a member passed it on. The player's own word and an officer's count more.
-- Beside them `guests`: the lists of guests who were in my group (GuestWishes.lua), never part of the guild's sync. A guest's
-- own hub keeps its book with the guest's data (Guest.DB), with nothing but their own lists.
----------------------------------------------------------------------
function W.Book()
    local db = AmazingHub.db
    if guest() then db = AmazingHub.Guest.DB and AmazingHub.Guest.DB() end
    if type(db) ~= "table" then return nil end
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
    return { at = rec.at, w = out, r = r, o = r and rec.o and 1 or nil, m = rec.m and 1 or nil }
end

-- Of two lists of the same time: does `new` say more? The longer one does (a client until 0.16.0 cuts after 30). Then the
-- reserves: what the player said beats what was worked out; of two worked out ones every client keeps the same.
local function saysMore(new, held)
    if #new.w ~= #held.w then return #new.w > #held.w end
    if not new.r then return false end
    if not held.r or (held.o and not new.o) then return true end
    return held.o ~= nil and table.concat(new.r, ",") > table.concat(held.r, ",")
end

local function newer(new, held, own)
    if own and held.m then return true end   -- the player speaks: what a member passed on, however new, gives way
    if new.at ~= held.at then return new.at > held.at end
    if (new.m == nil) ~= (held.m == nil) then return new.m == nil end
    return saysMore(new, held)
end

-- Would the list `new` of a member take away what I reserved myself?
local function losesMine(new, held)
    local set = itemsOf(new.r or {})
    for i = 1, #(held.r or {}) - 1, 2 do if not set[held.r[i]] then return true end end
    return false
end

-- Keeps a list when it says more than the one held. `from`: "own" (the player's client sent it), "member" (somebody passed
-- it on), nil (an officer, the website). True when it was kept; "mine" when a member's word about my own list was refused.
function W.Store(key, rec, from)
    local book, clean = W.Book(), W.Clean(rec)
    if not book or not clean or type(key) ~= "string" then return false end
    if from == "own" then clean.m = nil elseif from == "member" then clean.m = 1 end
    local held = book.lists[key]
    if type(held) ~= "table" then held = nil end
    if held and not newer(clean, held, from == "own") then return false end
    if not clean.r and held and type(held.r) == "table" then clean.r, clean.o = reservesIn(held.r, itemsOf(clean.w)), 1 end
    if key == W.MyKey() then
        if clean.m and held and losesMine(clean, held) then return false, "mine" end
        clean.o, clean.m = nil, nil   -- my own client speaks for me
    end
    book.lists[key] = clean
    changed()
    return true
end

----------------------------------------------------------------------
-- My own list
----------------------------------------------------------------------
-- The list of a member or of a guest, or nil.
local function recOf(key)
    local book = W.Book()
    if not book or not key then return nil end
    return book.lists[key] or type(book.guests) == "table" and book.guests[key] or nil
end
-- The items a key wishes for, as they are kept.
function W.Of(key)
    local rec, out = recOf(key), {}
    for _, v in ipairs(type(rec) == "table" and rec.w or {}) do out[#out + 1] = math.abs(v) end
    return out
end
function W.Mine() return W.Of(W.MyKey()) end

-- Is the item on my list?
function W.On(item)
    for _, id in ipairs(W.Mine()) do if id == item then return true end end
    return false
end

-- `reserves`: the new pairs, nil keeps those whose item is still on the list.
local function save(list, reserves)
    local book, key = W.Book(), W.MyKey()
    if not book or not key then return false end
    local held = book.lists[key] or {}
    local rec = { at = math.max(now(), (held.at or 0) + 1), w = {} }
    rec.r = reservesIn(reserves or type(held.r) == "table" and held.r or {}, itemsOf(list))
    local first = {}
    for i = 1, #rec.r - 1, 2 do first[rec.r[i]] = true end
    for _, reserved in ipairs({ true, false }) do   -- the reserved ones first: a client until 0.16.0 keeps only 30
        for _, id in ipairs(list) do if (first[id] or false) == reserved then rec.w[#rec.w + 1] = id end end
    end
    book.lists[key] = rec
    W.QueueSend(W.SAVE_WAIT)
    changed()
    return true
end

-- The reserves of a member key as they are kept, { item, time, ... }; and my own ones changed (Reserves.lua).
function W.ReservesOf(key)
    local rec = recOf(key)
    return type(rec) == "table" and type(rec.r) == "table" and rec.r or {}
end
function W.SaveReserves(r) return save(W.Mine(), r) end

-- Adds an item of an open raid. False and the reason when it cannot.
function W.Add(item)
    if not whole(item, 1, 9999999) then return false end
    if W.On(item) then return true end
    local list = W.Mine()
    if not W.InRaids(item) then return false, "Only items of the raids that are open." end
    if #list >= W.MAX then return false, "A wishlist holds " .. W.MAX .. " items at most." end
    list[#list + 1] = item
    return save(list)
end

function W.Remove(item)
    local list = W.Mine()
    for i = #list, 1, -1 do
        if list[i] == item then
            table.remove(list, i)
            return save(list)
        end
    end
    return false
end

----------------------------------------------------------------------
-- The raids that are open: those the item database knows drops of
----------------------------------------------------------------------
-- { { id, name, bosses = { { id, name, items = { item, ... } }, ... } }, ... }; made again when a drop was added.
local raids, inRaids, rank, raidsFor
function W.Raids()
    local version = I.Version()
    if raids and raidsFor == version then return raids end
    raids, inRaids, rank, raidsFor = {}, {}, {}, version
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
    local place = 0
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
            for _, id in ipairs(boss.items) do
                place = place + 1
                rank[id] = rank[id] or place
            end
        end
    end
    return raids
end
function W.InRaids(item) W.Raids(); return inRaids[item] ~= nil end
function W.RaidsOf(item) W.Raids(); return inRaids[item] or {} end   -- { [instance] = its name }

-- Items as the lists show them: those of the set `first` (the reserved ones), then by raid, boss and name.
function W.Sort(items, first)
    W.Raids()
    table.sort(items, function(a, b)
        if (first[a] ~= nil) ~= (first[b] ~= nil) then return first[a] ~= nil end
        local ra, rb = rank[a] or 1e9, rank[b] or 1e9
        if ra ~= rb then return ra < rb end
        return a < b
    end)
    return items
end

----------------------------------------------------------------------
-- The others' lists
----------------------------------------------------------------------
function W.MaySee(key) return W.VISIBLE == "guild" or key == W.MyKey() or officer() end

-- Everybody whose list counts: { [key] = { rec, class, guest } }, the members and the guests heard lately.
function W.People()
    local book, roster, out = W.Book(), AmazingHub.Org.Roster(), {}
    local me = W.MyKey()
    for key, rec in pairs(book and book.lists or {}) do
        local m = roster[key]
        if type(rec) == "table" and (m or key == me) then out[key] = { rec = rec, class = m and m.class or nil } end
    end
    for key, rec in pairs(W.GuestLists and W.GuestLists() or {}) do
        if not out[key] then out[key] = { rec = rec, class = rec.c, guest = true } end
    end
    return out
end

-- Raiders with a wish, by name: { key, name, class, n, at, mine, guest }
function W.Raiders()
    local me, out = W.MyKey(), {}
    for key, p in pairs(W.People()) do
        if #p.rec.w > 0 and W.MaySee(key) then
            out[#out + 1] = { key = key, name = key:match("^([^-]+)") or key, class = p.class, n = #p.rec.w,
                at = p.rec.at, mine = key == me, guest = p.guest }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Who wishes for what: { [item] = { { key, name, class, guest }, ... } }, by name.
function W.Wanted()
    local out = {}
    for _, r in ipairs(W.Raiders()) do
        for _, id in ipairs(W.Of(r.key)) do
            out[id] = out[id] or {}
            table.insert(out[id], { key = r.key, name = r.name, class = r.class, guest = r.guest })
        end
    end
    return out
end

----------------------------------------------------------------------
-- Sending (guild only; never in a lockdown or a boss fight)
----------------------------------------------------------------------
local function quiet()
    return (Compat.InChatLockdown and Compat.InChatLockdown()) or (Compat.IsEncounterInProgress and Compat.IsEncounterInProgress())
end
W.Quiet = quiet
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
    if guest() then return W.TellGroup ~= nil and W.TellGroup() end   -- to the group, never to a guild
    if not send("mine", { at = rec.at, w = rec.w, r = rec.r or {} }) then return false end
    book.sent[key] = now()
    return true
end

-- How many lists this client holds, a number that differs when one of them does, one for the reserves (0: none), and how
-- many wishes there are (a list that was cut has the same time as the whole one).
local function sumOf(keys)
    local h = 0
    table.sort(keys)
    for _, s in ipairs(keys) do for i = 1, #s do h = (h * 31 + s:byte(i)) % 1000000007 end end
    return h
end
function W.Sum()
    local book, keys, reserves, count = W.Book(), {}, {}, 0
    for key, rec in pairs(book and book.lists or {}) do
        local name = AmazingHub:LocalMemberKey(key):match("^([^-]+)") .. ":"
        keys[#keys + 1] = name .. rec.at
        count = count + #rec.w
        if type(rec.r) == "table" and #rec.r > 0 then reserves[#reserves + 1] = name .. table.concat(rec.r, ",") end
    end
    return #keys, sumOf(keys), sumOf(reserves), count
end

function W.Ask()
    if guest() or not W.Book() then return false end
    if quiet() then later(30, W.Ask) return false end
    later(wait(W.ASK_AGAIN), W.Ask)
    local n, h, hr, c = W.Sum()
    return send("ask", { n = n, h = h, hr = hr, c = c })
end

-- Passes lists on: { { k, at, w, r, o, m }, ... }, in parts.
function W.Relay(rows)
    if #rows == 0 then return end
    if quiet() then later(30, function() W.Relay(rows) end) return end
    local part, rest = {}, {}
    for i, r in ipairs(rows) do local t = i <= W.PART and part or rest; t[#t + 1] = r end
    send("lists", { l = part })
    if #rest > 0 then later(W.GAP, function() W.Relay(rest) end) end
end
local function row(key, rec) return { k = key, at = rec.at, w = rec.w, r = rec.r, o = rec.o, m = rec.m } end

local answered, answering, heardSum, heardReserves = -1e9, false, nil, nil
local heard = {}   -- [key] = { rec, till }: lists somebody passed on a moment ago
local function said(key, rec)
    local h = heard[key]
    if not h or h.till < now() then return false end
    return h.rec.at > rec.at or h.rec.at == rec.at and not saysMore(rec, h.rec)
end
function W.Answer()
    answering = false
    local book, rows, all = W.Book(), {}, true
    local n, h, hr = W.Sum()
    -- somebody else just sent the same (a client on an older version sends no reserves)
    if not book or n == 0 or heardSum == n .. ":" .. h and (heardReserves or 0) == hr then return end
    for key, rec in pairs(book.lists) do
        if said(key, rec) then all = false else rows[#rows + 1] = row(key, rec) end
    end
    if #rows == 0 then return end
    answered = now()
    table.sort(rows, function(a, b) return a.k < b.k end)
    if all then
        rows[1].s = n .. ":" .. h   -- what the whole answer adds up to, for the others who would answer
        rows[1].sr = hr
    end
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
        W.Store(key, d, "own")
    elseif env.act == "lists" and type(d.l) == "table" then
        local isOfficer = AmazingHub:IsOfficerByName(sender)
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
                local clean = W.Clean(r)
                if clean then heard[k] = { rec = clean, till = now() + W.HEARD } end
                if AmazingHub:IsGuildmate(k) then
                    local _, why = W.Store(k, r, k == key and "own" or not isOfficer and "member" or nil)
                    behind = behind or why == "mine"
                end
            end
        end
        if behind and now() - (W.Book().sent[me] or 0) >= W.ANSWER_GAP then W.QueueSend(wait(W.ANSWER)) end
    elseif env.act == "ask" and not answering then
        local n, h, hr, c = W.Sum()
        if n == 0 or (d.n == n and d.h == h and (d.hr == nil or d.hr == hr) and (d.c == nil or d.c == c)) then return end
        answering = true
        local gap, span = W.MEMBER_GAP, W.MEMBER_ANSWER
        if officer() then gap, span = W.ANSWER_GAP, W.ANSWER end
        later(math.max(0, answered + gap - now()) + wait(span), W.Answer)
    end
end

-- The website's lists (Features/Raids/OrgInbox.lua): the newest counts. A member takes only the lists of this
-- account's own characters; an officer takes all and passes on what was new.
function W.FromWebsite(list, isOfficer)
    if guest() then return 0 end
    local rows, own = {}, AmazingHub.Org.DB() and AmazingHub.Org.DB().mine or {}
    for i = 1, math.min(type(list) == "table" and #list or 0, 400) do
        local r = list[i]
        if type(r) == "table" and type(r.k) == "string" then
            local key = AmazingHub:LocalMemberKey(r.k)
            if (isOfficer or key == W.MyKey() or own[key]) and AmazingHub.Org.Roster()[key] and W.Store(key, r) and isOfficer then
                rows[#rows + 1] = row(key, W.Book().lists[key])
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
    if not book or not key or guest() then return end
    if W.GuestStart then W.GuestStart() end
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
