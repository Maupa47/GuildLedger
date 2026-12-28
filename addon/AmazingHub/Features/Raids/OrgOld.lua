----------------------------------------------------------------------
-- Amazing Hub - raid organisation, raids older than the record (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-28: "the points for not showing up are stored forever, not just 8 weeks". A raid's full record
--   (OrgRecord.lua) stays 12 weeks on an officer's PC; then only who did not show up and who came is kept, for good:
--   `org.oldNights[<raid id>] = { st = start, n = "key,key", c = "key,key" }`, about 300 bytes a raid. OrgStrikes.lua
--   counts them. Officers who missed raids get them from another officer (digest `old`, message `old`; shared/schema.md 5b).
----------------------------------------------------------------------
local Org, Record = AmazingHub.Org, AmazingHub.OrgRecord
local Old = {}
AmazingHub.OrgOld = Old

Old.PART = 20         -- raids in one message
Old.TEXT_MAX = 6000   -- bytes of one list of names: 40 raiders and backups fit many times
Old.ASKS = 2          -- times a session one difference is asked for

local function officer() return AmazingHub.IsOfficer and AmazingHub:IsOfficer() or false end

function Old.Nights()
    local db = Org.DB and Org.DB()
    if not db then return {} end
    if type(db.oldNights) ~= "table" then
        if not officer() then return {} end
        db.oldNights = {}
    end
    return db.oldNights
end

-- A record that leaves (Record.Plan): what stays of it.
function Old.Keep(rec, now)
    local n, c = {}, {}
    for key, row in pairs(rec.r) do
        local what = Record.Result(rec, row, now)
        if what == "noshow" then n[#n + 1] = key elseif what == "came" or what == "extra" then c[#c + 1] = key end
    end
    if #n + #c == 0 then return end
    table.sort(n); table.sort(c)
    Old.Nights()[rec.id] = { st = rec.st, n = table.concat(n, ","), c = table.concat(c, ",") }
end

-- The names of one list, in order.
function Old.Keys(text)
    local out = {}
    for key in tostring(text or ""):gmatch("[^,]+") do out[#out + 1] = key end
    return out
end

-- How many are held, and an order-free checksum of them.
function Old.Sum()
    local count, h = 0, 0
    for id, o in pairs(Old.Nights()) do
        local x = 5381
        for ch in (id .. ":" .. o.n .. ":" .. o.c):gmatch(".") do x = (x * 33 + ch:byte()) % 2147483647 end
        count, h = count + 1, (h + x) % 2147483647
    end
    return count, h
end

local function valid(o)
    return type(o) == "table" and type(o.id) == "string" and #o.id <= 40 and o.id:find("^%d+%-%d+%-[%d%-]+$") ~= nil
        and type(o.st) == "number" and o.st > 1.7e9 and o.st < 4e9
        and type(o.n) == "string" and type(o.c) == "string" and #o.n <= Old.TEXT_MAX and #o.c <= Old.TEXT_MAX
        and not (o.n .. o.c):find("%c")
end

-- Another officer's. Where two disagree, the longer list of who came stays, then the one that sorts last: the same on
-- every client.
Org.Handlers.old = function(env, sender)
    local l = type(env.data) == "table" and env.data.l
    if type(l) ~= "table" or not officer() or not AmazingHub:IsOfficerByName(sender) then return end
    Org.NoteHeard("old")
    local mine = Old.Nights()
    for i = 1, math.min(#l, Old.PART) do
        local o = l[i]
        if valid(o) then
            local held = mine[o.id]
            if not held or #o.c > #held.c or (#o.c == #held.c and o.c .. o.n > held.c .. held.n) then
                mine[o.id] = { st = o.st, n = o.n, c = o.c }
            end
        end
    end
end

Org.KINDS.old = true
Org.Answerers.old = function()
    local ids, SS = {}, AmazingHub.SyncService
    for id in pairs(Old.Nights()) do ids[#ids + 1] = id end
    if #ids == 0 or not (SS and SS.Publish) then return false end
    table.sort(ids)
    for i = 1, #ids, Old.PART do
        local part = {}
        for j = i, math.min(i + Old.PART - 1, #ids) do
            local o = Old.Nights()[ids[j]]
            part[#part + 1] = { id = ids[j], st = o.st, n = o.n, c = o.c }
        end
        SS:Publish("org", "old", { l = part }, { priority = "BULK" })
    end
    return true
end

table.insert(Org.DigestParts, function(d)
    local n, h = Old.Sum()
    if n > 0 then d.old = { n = n, h = h } end
end)
local asked = {}
table.insert(Org.DigestChecks, function(d, lack)
    if not officer() or type(d.old) ~= "table" or type(d.old.h) ~= "number" then return end
    local _, h = Old.Sum()
    local id = h .. ":" .. d.old.h
    if d.old.h ~= h and (asked[id] or 0) < Old.ASKS then
        asked[id] = (asked[id] or 0) + 1
        lack.old = true
    end
end)

return Old
