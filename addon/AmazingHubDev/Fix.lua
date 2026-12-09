-- Amazing Hub developer features: the data editor's logic (admin, 2026-12-09: "manually adjust everything that
-- writes into logs"). The window is FixUI.lua (/amzfix). Never in the CurseForge pack; only the admin's install.
--
-- Each view lists rows; a row has actions. Where the hub has a way to tell the other players, the action uses it
-- (points: a delta every officer applies; raid sessions: the delete marker; craft orders: the cancel message,
-- which officers may send for any order since 2026-12-09; raid stats: the officers' stats document). Everything
-- else changes this PC's copy only, and says so: loot history and drops seen are each player's own record.
-- "Fields" opens any row, and "Everything" any table of the hub's saved data, in the field browser.
-- AmazingHub loads after this addon, so every hub table is looked up when used, never at load.

local F = {}
AmazingHubDevFix = F

local function H() return AmazingHub end
local function db() return H() and H().db end
local function now() return type(GetServerTime) == "function" and GetServerTime() or time() end
local function short(key) return type(key) == "string" and (key:match("^([^-]+)") or key) or "?" end
local function itemName(id)
    local C = H().Compat
    local name = C and C.GetItemInfo and C.GetItemInfo(id)
    return name or ("item " .. tostring(id))
end
local function day(t) return type(t) == "number" and date("%d.%m. %H:%M", t) or "?" end
local function officer() return H().IsOfficer and H():IsOfficer() or false end

-- The key of a guild member from a typed name ("Ann" or "Ann Brook" or a key); nil when unknown.
function F.KeyOf(text)
    if type(text) ~= "string" or text == "" then return nil end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    local N, P = H().Names, H().Points
    if N and N.Resolve and P and P.KeyOf then
        local name = N.Resolve(text)
        if name then return P:KeyOf(name) end
    end
    local low = text:lower()
    for key, m in pairs(db().members or {}) do
        if key:lower() == low or (type(m) == "table" and type(m.name) == "string" and m.name:lower() == low)
            or short(key):lower() == low then
            return key
        end
    end
    return nil
end

----------------------------------------------------------------------
-- The field browser: a path of tables from the hub's saved data
----------------------------------------------------------------------
F.path = {}   -- { { t = table, name = "..." }, ... }; empty = the guild's saved data

function F.Here()
    local top = F.path[#F.path]
    return top and top.t or db(), top and top.name or "saved data"
end

function F.Open(t, name)
    if type(t) == "table" then F.path[#F.path + 1] = { t = t, name = tostring(name) } end
end

function F.Up() F.path[#F.path] = nil end

function F.PathText()
    local parts = { "saved data" }
    for _, p in ipairs(F.path) do parts[#parts + 1] = p.name end
    return table.concat(parts, " > ")
end

local function show(v)
    local t = type(v)
    if t == "string" then return '"' .. (#v > 60 and v:sub(1, 57) .. "..." or v) .. '"' end
    if t == "table" then
        local n = 0
        for _ in pairs(v) do n = n + 1 end
        return "{ " .. n .. " }"
    end
    return tostring(v)
end
F.Show = show

-- A typed value for field `key` of `t`: the old value's type decides (a number stays a number). "nil" deletes.
function F.SetField(t, key, text)
    if type(t) ~= "table" or key == nil then return false, "no field" end
    text = tostring(text or "")
    if text == "nil" then t[key] = nil; return true end
    local old = t[key]
    if type(old) == "table" then return false, "a table: open it and change its fields" end
    if type(old) == "number" then
        local n = tonumber(text)
        if not n then return false, "not a number" end
        t[key] = n
    elseif type(old) == "boolean" then
        if text ~= "true" and text ~= "false" then return false, "true or false" end
        t[key] = text == "true"
    elseif old == nil and tonumber(text) then
        t[key] = tonumber(text)
    elseif old == nil and (text == "true" or text == "false") then
        t[key] = text == "true"
    else
        t[key] = text
    end
    return true
end

-- Deletes field `key`; an array's entry is removed so the rest move up.
function F.Delete(t, key)
    if type(t) ~= "table" then return false end
    if type(key) == "number" and key >= 1 and key <= #t and t[key] ~= nil then
        table.remove(t, key)
    else
        t[key] = nil
    end
    return true
end

local function sortedKeys(t)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
        local ta, tb = type(a), type(b)
        if ta ~= tb then return ta < tb end
        if ta == "number" or ta == "string" then return a < b end
        return tostring(a) < tostring(b)
    end)
    return keys
end
F.SortedKeys = sortedKeys

local function fields(row, t, name)
    row.actions[#row.actions + 1] = { label = "Fields", run = function() F.path = {}; F.Open(t, name); return nil, "browse" end }
end

----------------------------------------------------------------------
-- Views. rows() returns { { text, actions = { { label, run(inputs) -> message, switchTo } } } }
----------------------------------------------------------------------
F.Views = {}
local function view(v) F.Views[#F.Views + 1] = v; F.Views[v.id] = v; return v end

-- Craft orders
view({
    id = "orders", title = "Craft orders",
    note = "Cancel: every player with the current pack hears it (officers may cancel any order). Delete here: this PC only; an active order comes back when its author logs in.",
    top = { { label = "Cancel every open order", run = function()
        local n = 0
        for id, o in pairs(H().CraftOrders and db().craftOrders or {}) do
            if F.CancelOrder(id) then n = n + 1 end
        end
        return n .. " orders cancelled for everyone."
    end } },
    rows = function()
        local CO, out = H().CraftOrders, {}
        if not CO then return out end
        local list = {}
        for id, o in pairs(db().craftOrders or {}) do list[#list + 1] = o end
        table.sort(list, function(a, b) return (a.ts or 0) > (b.ts or 0) end)
        for _, o in ipairs(list) do
            local st = CO.StateOf and CO.StateOf(o, now()) or o.st
            local row = { text = string.format("%s  %s x%d  by %s%s  [%s]", day(o.ts), itemName(o.item), o.n or 1, short(o.who),
                o.cr and (", crafter " .. short(o.cr)) or "", tostring(st)), actions = {} }
            local id = o.id
            if st == "open" or st == "accepted" or st == "mats" then
                row.actions[#row.actions + 1] = { label = "Cancel", run = function()
                    return F.CancelOrder(id) and "Cancelled for everyone." or "Not cancelled (officers only)."
                end }
            end
            row.actions[#row.actions + 1] = { label = "Delete here", run = function()
                db().craftOrders[id] = nil
                if CO.Refresh then CO:Refresh() end
                return "Deleted on this PC."
            end }
            fields(row, o, "order " .. tostring(id))
            out[#out + 1] = row
        end
        return out
    end,
})

-- Cancels order `id` for everyone: the same rule and message as the author's cancel.
function F.CancelOrder(id)
    local CO = H().CraftOrders
    local SS = H().SyncService
    if not (CO and officer()) then return false end
    local data = { id = id, at = now() }
    if not CO:Apply("can", data, CO:MyKey()) then return false end
    if SS then SS:Publish("craftorder", "can", data) end
    if CO.Refresh then CO:Refresh() end
    return true
end

-- Points
view({
    id = "points", title = "Points",
    note = "Every change is a points entry all officers apply (as an award or a charge). Reverse books the opposite amount; Remove here only hides a line of this PC's log.",
    inputs = { { key = "who", label = "Name", w = 120 }, { key = "amount", label = "Points", w = 60 }, { key = "reason", label = "Reason", w = 180 } },
    top = {
        { label = "Add/take (Name, Points)", run = function(i)
            local key, n = F.KeyOf(i.who), tonumber(i.amount)
            if not key then return "Name not found." end
            if not n or n == 0 then return "Points: a number other than 0." end
            return F.Adjust(key, n, i.reason ~= "" and i.reason or "by hand") and "Booked." or "Not booked (officers only)."
        end },
        { label = "Set to (Name, Points)", run = function(i)
            local key, n = F.KeyOf(i.who), tonumber(i.amount)
            if not key or not n then return "Name and points needed." end
            local P = H().Points
            local diff = n - (P:Get(key) or 0)
            if diff == 0 then return "Already " .. n .. "." end
            return F.Adjust(key, diff, i.reason ~= "" and i.reason or ("set to " .. n)) and "Booked." or "Not booked (officers only)."
        end },
    },
    rows = function()
        local P, out = H().Points, {}
        if not P then return out end
        for _, s in ipairs(P:GetStandings()) do
            local key = s.key
            out[#out + 1] = { text = string.format("%s: %d (earned %d, spent %d)", s.name, s.current, s.earned, s.spent),
                actions = { { label = "Pick", run = function(_, set) set("who", s.name); return nil end } } }
            fields(out[#out], P:Pool().standings[key], "standing " .. s.name)
        end
        out[#out + 1] = { text = "|cffffd100Log, newest first|r", actions = {} }
        local log = P:Pool().log or {}
        for idx, e in ipairs(log) do
            local row = { text = string.format("%s  %s %+d  %s%s", day(e.ts), e.name or short(e.key), e.delta or 0,
                e.reason or "", e.author and (" (" .. short(e.author) .. ")") or ""), actions = {} }
            row.actions[1] = { label = "Reverse", run = function()
                if not e.delta or e.delta == 0 then return "Nothing to reverse." end
                return F.Adjust(e.key, -e.delta, "reversed: " .. (e.reason or "")) and "Reversed." or "Not booked (officers only)."
            end }
            row.actions[2] = { label = "Remove here", run = function()
                for j, x in ipairs(log) do if x == e then table.remove(log, j); break end end
                if P.Refresh then P:Refresh() end
                return "Removed from this PC's log (the points stay)."
            end }
            out[#out + 1] = row
        end
        return out
    end,
})

function F.Adjust(key, amount, reason)
    local P = H().Points
    if not (P and officer()) then return false end
    return P:Adjust(key, amount, reason) ~= nil   -- kind "adjust": not held back by the earning caps
end

-- Loot history (each player's own record; the companion uploads it)
view({
    id = "loot", title = "Loot history",
    note = "This PC only: every player keeps their own loot history. A row already uploaded stays in the archive.",
    inputs = { { key = "who", label = "Name", w = 120 }, { key = "item", label = "Item ID", w = 70 } },
    top = { { label = "Add (Name, Item ID)", run = function(i)
        local key, id = F.KeyOf(i.who), tonumber(i.item)
        if not key or not id then return "Name and item ID needed." end
        return F.AddLoot(key, id) and "Added on this PC." or "Not added."
    end } },
    rows = function()
        local out, h = {}, db().lootHistory or {}
        for idx, e in ipairs(h) do
            local row = { text = string.format("%s  %s: %s  %s", day(e.timestamp), short(e.playerKey or e.player),
                e.itemName or itemName(e.itemId), e.raid or ""), actions = {} }
            row.actions[1] = { label = "Delete", run = function()
                for j, x in ipairs(h) do if x == e then table.remove(h, j); break end end
                return "Deleted on this PC."
            end }
            fields(row, e, "loot " .. idx)
            out[#out + 1] = row
        end
        return out
    end,
})

function F.AddLoot(key, itemId)
    local h = db().lootHistory
    if type(h) ~= "table" then return false end
    local C = H().Compat
    local name, link, quality
    if C and C.GetItemInfo then name, link, quality = C.GetItemInfo(itemId) end
    table.insert(h, 1, { itemLink = link, itemId = itemId, itemName = name or ("item " .. itemId), quality = quality or 4,
        player = short(key), playerKey = key, count = 1, timestamp = now(), raid = "added by hand", fromML = true })
    return true
end

-- Drops seen
view({
    id = "drops", title = "Drops seen",
    note = "This PC only. A deleted drop is also forgotten here, so another player's list does not bring it back.",
    rows = function()
        local out = {}
        local seen = db().packSeen or {}
        for idx, d in ipairs(seen.drops or {}) do
            local items = {}
            for _, it in ipairs(d.items or {}) do items[#items + 1] = it[3] or itemName(it[1]) end
            local row = { text = string.format("%s  %s, %s: %s", day(d.t), d.n or "?", d.b or "?", table.concat(items, ", ")),
                actions = {} }
            row.actions[1] = { label = "Delete", run = function() F.DeleteDrop(d); return "Deleted and forgotten on this PC." end }
            fields(row, d, "drop " .. idx)
            out[#out + 1] = row
        end
        out[#out + 1] = { text = "|cffffd100Heard from other players|r", actions = {} }
        local heard = seen.heard or {}
        for _, k in ipairs(sortedKeys(heard)) do
            local g = heard[k]
            out[#out + 1] = { text = string.format("%s, %s: %s", g.n or "?", g.b or "?", itemName(g.item)), actions = {
                { label = "Delete", run = function() heard[k] = nil; F.Forget(k); return "Deleted and forgotten on this PC." end } } }
        end
        return out
    end,
})

-- Keys of drop facts this PC never takes again ("inst:enc:item").
function F.Forgotten()
    local d = db()
    d.packSeen = d.packSeen or {}
    d.packSeen.forget = type(d.packSeen.forget) == "table" and d.packSeen.forget or {}
    return d.packSeen.forget
end
function F.Forget(k) F.Forgotten()[k] = true end

function F.DeleteDrop(d)
    local seen = db().packSeen or {}
    for j, x in ipairs(seen.drops or {}) do if x == d then table.remove(seen.drops, j); break end end
    for _, it in ipairs(d.items or {}) do
        local k = tostring(d.i) .. ":" .. tostring(d.e or 0) .. ":" .. tostring(it[1])
        if seen.heard then seen.heard[k] = nil end
        F.Forget(k)
    end
end

-- Wraps DropShare's keeper once the hub is loaded: a forgotten fact is not taken again.
function F.HookDrops()
    local S = H() and H().DropShare
    if not S or S.fixHooked then return end
    S.fixHooked = true
    local keep = S.Keep
    S.Keep = function(g, item)
        if type(g) == "table" and F.Forgotten()[tostring(g.i) .. ":" .. tostring(g.e) .. ":" .. tostring(item)] then return false end
        return keep(g, item)
    end
end

-- Raid sessions
view({
    id = "sessions", title = "Raid sessions",
    note = "Delete: officers everywhere drop the session for good (the hub's own delete). Field changes stay on this PC; Rebuild counts attendance again from the sessions.",
    top = { { label = "Rebuild attendance", run = function()
        local RT = H().RaidTracker
        if RT and RT.RebuildAttendanceFromSessions then RT:RebuildAttendanceFromSessions(); return "Rebuilt." end
        return "Raid tracking is not loaded."
    end } },
    rows = function()
        local out, rt = {}, db().raidTracker or {}
        local ids = sortedKeys(rt.sessions or {})
        for n = #ids, 1, -1 do
            local id = ids[n]
            local s = rt.sessions[id]
            local count = 0
            for _ in pairs(type(s.players) == "table" and s.players or {}) do count = count + 1 end
            local row = { text = string.format("%s  %s  %d players", day(s.startTime), s.name or "?", count), actions = {} }
            row.actions[1] = { label = "Delete", run = function()
                local RT = H().RaidTracker
                if not (RT and officer()) then return "Officers only." end
                RT:DeleteSession(id)
                return "Deleted for every officer."
            end }
            fields(row, s, "session " .. day(s.startTime))
            out[#out + 1] = row
        end
        return out
    end,
})

-- Raid stats (the organisation's per-member counts, Raids > Planning)
view({
    id = "stats", title = "Raid stats",
    note = "Change a member's numbers in Fields, then press Send: all officers take the new stats.",
    top = { { label = "Send the stats", run = function()
        local Org = H().Org
        local doc = Org and Org.DB() and Org.DB().statsDoc
        if not (doc and doc.v and officer()) then return "No stats yet, or not an officer." end
        local ok = Org.WriteDoc("stats", doc.v)
        return ok and "Sent to all officers." or "Not sent."
    end } },
    rows = function()
        local Org, out = H().Org, {}
        local doc = Org and Org.DB() and Org.DB().statsDoc
        local by = doc and doc.v and doc.v.by or {}
        for _, key in ipairs(sortedKeys(by)) do
            local s = by[key]
            out[#out + 1] = { text = string.format("%s: seated %d, came %d, no-show %d, late no %d", short(key), s.seated or 0,
                s.came or 0, s.noShow or 0, s.noLate or 0), actions = {} }
            fields(out[#out], s, "stats " .. short(key))
        end
        return out
    end,
})

-- Guild bank requests and the bank log
view({
    id = "bank", title = "Guild bank",
    note = "Requests: Done and Declined reach everyone (officers). Delete and the bank log: this PC only.",
    rows = function()
        local GB, out = H().GuildBank, {}
        if not GB then return out end
        local store = GB:Store()
        for _, rid in ipairs(sortedKeys(store.requests or {})) do
            local r = store.requests[rid]
            local row = { text = string.format("%s  %s asks %s x%d  [%s]", day(r.ts), short(r.who), itemName(r.item), r.n or 1, r.st or "?"),
                actions = {} }
            if r.st == "open" then
                for _, st in ipairs({ "done", "declined" }) do
                    row.actions[#row.actions + 1] = { label = st == "done" and "Done" or "Decline", run = function()
                        return GB:SetRequestState(rid, st) and "Sent." or "Not sent (officers only)."
                    end }
                end
            end
            row.actions[#row.actions + 1] = { label = "Delete here", run = function() store.requests[rid] = nil; return "Deleted on this PC." end }
            out[#out + 1] = row
        end
        out[#out + 1] = { text = "|cffffd100Bank log, newest first|r", actions = {} }
        local ledger = store.ledger or {}
        for n = #ledger, math.max(1, #ledger - 199), -1 do
            local l = ledger[n]
            local row = { text = string.format("%s  %s %s %s%s", day(l.t), l.n or "?", tostring(l.ty),
                l.id and itemName(l.id) or "", l.g and (" " .. math.floor(l.g / 10000) .. "g") or ""), actions = {} }
            row.actions[1] = { label = "Delete here", run = function()
                for j, x in ipairs(ledger) do if x == l then table.remove(ledger, j); break end end
                return "Deleted on this PC (a guildmate's copy can bring it back)."
            end }
            out[#out + 1] = row
        end
        return out
    end,
})

-- Everything: the field browser over the guild's saved data
view({
    id = "browse", title = "Everything (fields)",
    note = "Changes here are this PC's copy only. Type a value and press Set; \"nil\" deletes a field. Numbers stay numbers, true/false stay true/false.",
    inputs = { { key = "value", label = "Value", w = 220 } },
    top = { { label = "Up", run = function() F.Up(); return nil end } },
    rows = function()
        local out = {}
        local t = F.Here()
        if type(t) ~= "table" then return out end
        local keys = sortedKeys(t)
        for n = 1, math.min(#keys, 400) do
            local k = keys[n]
            local v = t[k]
            local row = { text = tostring(k) .. " = " .. show(v), actions = {} }
            if type(v) == "table" then
                row.actions[1] = { label = "Open", run = function() F.Open(v, k); return nil end }
            else
                row.actions[1] = { label = "Set", run = function(i)
                    local ok, why = F.SetField(t, k, i.value)
                    return ok and "Set." or why
                end }
                row.actions[2] = { label = "Copy", run = function(_, set) set("value", tostring(v)); return nil end }
            end
            row.actions[#row.actions + 1] = { label = "Delete", run = function() F.Delete(t, k); return "Deleted." end }
            out[#out + 1] = row
        end
        if #keys > 400 then out[#out + 1] = { text = (#keys - 400) .. " more not shown", actions = {} } end
        return out
    end,
})
F.Views.browse.title2 = F.PathText

return F
