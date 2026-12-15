----------------------------------------------------------------------
-- Amazing Hub - points that were missed (Amazing Forever Guild Pack 0.13.0; our own file, not upstream)
--   An award is sent once, so a player who was offline never got it, and the window's Sync did not help (admin,
--   2026-12-16). Officers now say in their digest (Features/Raids/Org.lua) how the points stand: the settings'
--   revision, the number of rows, the sum of everything earned and spent, and a checksum. Whoever has less asks ("want pts"); an
--   officer who has more sends without being asked. What arrives is merged row by row (Points:MergeStandings), so
--   nobody's points can be taken away by somebody who has heard less.
--   The list of movements beside the points stays what this PC heard itself.
-- Messages: domain "points", the snapshot without standings at its stored revision, then "rows" (shared/schema.md 5b).
-- Loads after Org.lua and LootAlts.lua.
----------------------------------------------------------------------
local Org, P = AmazingHub.Org, AmazingHub.Points
local PS = {}
AmazingHub.PointsSync = PS

PS.ROWS_MAX = 60        -- players in one message
PS.POINTS_MAX = 1000000

local function officer() return AmazingHub.IsOfficer and AmazingHub:IsOfficer() or false end
local function guest() return AmazingHub.Guest and AmazingHub.Guest.Is and AmazingHub.Guest.Is() or false end
local function pool()
    local p = AmazingHub.db and AmazingHub.db.points
    if type(p) ~= "table" or type(p.standings) ~= "table" or type(p.config) ~= "table" or guest() then return nil end
    return p.mode ~= "epgp" and p or nil   -- EPGP's sides also go down: nobody can tell who has heard more
end
local function num(x) return type(x) == "number" and x or 0 end
local function revision() return P:GuildRevision() end

-- How the points stand here: rows, everything earned and spent, and an order-free checksum of both per player.
function PS.Sum()
    local p, n, s, h = pool(), 0, 0, 0
    for key, row in pairs(p and p.standings or {}) do
        local heard = num(row.earned) + num(row.spent)
        -- the name alone: the realm part is each client's own way of writing it
        local x, text = 5381, (key:match("^([^-]+)") or key) .. ":" .. string.format("%d", heard)
        for i = 1, #text do x = (x * 33 + text:byte(i)) % 2147483647 end
        n, s, h = n + 1, s + heard, (h + x) % 2147483647
    end
    return n, s, h
end

table.insert(Org.DigestParts, function(d)
    if not pool() then return end
    local n, s, h = PS.Sum()
    d.pts = { r = revision(), n = n, s = s, h = h }
end)

-- The same difference is settled at most PAIR_MAX times a session, PAIR_GAP seconds apart: what one answer could not
-- even out (two officers who each missed something for the same player) would go round for ever.
PS.PAIR_GAP, PS.PAIR_MAX = 300, 4
local tries = {}
local function again(mine, theirs)
    local k, now = mine .. ":" .. theirs, GetServerTime()
    local t = tries[k] or { n = 0, at = 0 }
    if now - t.at < PS.PAIR_GAP or t.n >= PS.PAIR_MAX then return false end
    t.n, t.at = t.n + 1, now
    tries[k] = t
    return true
end
function PS.AskAgain() tries = {} end   -- the Sync button (Org.SyncNow)

table.insert(Org.DigestChecks, function(d, lack)
    local t = d.pts
    if type(t) ~= "table" or not pool() then return end
    if type(t.r) ~= "number" or type(t.n) ~= "number" or type(t.s) ~= "number" or type(t.h) ~= "number" then return end
    local n, s, h = PS.Sum()
    local rev = revision()
    local differ = t.h ~= h and again(h, t.h)
    if t.r > rev or (differ and t.s >= s) then lack.pts = true end
    if officer() and (t.r < rev or (differ and t.s < s)) then Org.QueueAnswer("pts") end   -- the sender has heard less
end)

-- Officers: rows ({ [key] = standings row }) to the guild, at most ROWS_MAX a message: key = { current, earned, spent,
-- class }, with the settings' revision they belong to. `total`: these are all rows, with this sum earned and spent.
function PS.SendRows(rows, total)
    local SS = AmazingHub.SyncService
    if not (officer() and pool() and SS and SS.Publish) then return 0 end
    local keys = {}
    for key in pairs(rows) do keys[#keys + 1] = key end
    table.sort(keys)
    for i = 1, #keys, PS.ROWS_MAX do
        local part = {}
        for j = i, math.min(i + PS.ROWS_MAX - 1, #keys) do
            local s = rows[keys[j]]
            part[keys[j]] = { num(s.current), num(s.earned), num(s.spent), type(s.class) == "string" and s.class or "" }
        end
        SS:Publish("points", "rows", { r = revision(), s = part, t = total }, { priority = "BULK" })
    end
    return #keys
end

Org.KINDS.pts = true
Org.Answerers.pts = function()
    local p = pool()
    if not p then return false end
    -- the settings first: they name the alts that share a main's points, which the rows depend on
    if revision() > 0 then P:SendSnapshot("", p, revision(), false, "BULK") end
    PS.SendRows(p.standings, (select(2, PS.Sum())))
    return true
end

local function points(x, lowest)
    return type(x) == "number" and x >= lowest and x <= PS.POINTS_MAX   -- NaN fails both
end

-- Rows from an officer (SyncService checked the sender). Rows that belong to newer settings than this client has wait
-- for the next digest. Returns how many changed something.
function PS.OnRows(env)
    local p, d = pool(), env.data
    if not p or type(d) ~= "table" or type(d.s) ~= "table" or type(d.r) ~= "number" then return 0 end
    -- another officer answered, as well as this one could: its own answer stands down
    if type(d.t) == "number" and d.t >= (select(2, PS.Sum())) then Org.NoteHeard("pts") end
    if d.r > revision() then return 0 end
    local rows, n = {}, 0
    for key, r in pairs(d.s) do
        n = n + 1
        if n > PS.ROWS_MAX then break end
        if type(key) == "string" and #key <= 80 and type(r) == "table" and points(r[1], -PS.POINTS_MAX)
            and points(r[2], 0) and points(r[3], 0) then
            key = AmazingHub:LocalMemberKey(key)
            rows[key] = { current = r[1], earned = r[2], spent = r[3], name = key:match("^([^-]+)") or key,
                class = type(r[4]) == "string" and #r[4] <= 20 and r[4] or "" }
        end
    end
    local changed = P:MergeStandings(p, rows)
    if changed > 0 then
        P:Refresh()
        if AmazingHub.Guest and AmazingHub.Guest.PointsChanged then AmazingHub.Guest.PointsChanged() end
    end
    return changed
end

return PS
