----------------------------------------------------------------------
-- Amazing Hub - raid reports (Amazing Forever Guild Pack; our own file)
-- Admin, 2027-01-02: "i think veterans can also gather all raid related information and convey them to collectors, maybe even
-- add that to officer settings to set which rank can relay/share which infomration".
--   A raid without an officer: the hub of a Veteran or of the raid's lead keeps who was in the group and when, the bosses,
--   everything that dropped, and the seat answers given while no officer was online. Officers' hubs take it over, now or when
--   one comes online ("report", "reportans"), and say that they have it ("reportgot"). Collectors are officers: from there
--   it is uploaded as what an officer's own hub saw.
--   Which rank may pass on what is an officers' document ("share"): { [kind] = the lowest rank }. The kind "loot" is who may
--   hand out loot and write its points (Features/Loot/LootLead.lua asks here). The lead of a published raid and a
--   named raid loot leader always may, for their raid.
--   Nothing here can take anything away: reports only add, and an officer's own word on a raider (Record.Say) wins.
-- Formats and budgets: shared/schema.md 5b.
----------------------------------------------------------------------
local Org, Plan, Record = AmazingHub.Org, AmazingHub.OrgPlan, AmazingHub.OrgRecord
local Rep = {}
AmazingHub.OrgReport = Rep

-- { key, what the setting is called }
Rep.KINDS = {
    { "loot", "Hand out loot, its points and boss points" },
    { "who", "Who was in the raid, and when" },
    { "boss", "Boss kills and wipes" },
    { "drop", "Everything that dropped" },
    { "ans", "Seat answers given while no officer was online" },
}
Rep.KEEP = 14 * 86400        -- a report waits this long for an officer
Rep.KEPT = 8                 -- raids kept
Rep.MOST = 2                 -- reports of one raid that are enough
Rep.FIRST, Rep.TURN = 20, 45 -- seconds after the raid the first one reports, and each next one
Rep.AGAIN = 600              -- told again at most this often ...
Rep.TRIES = 5                -- ... and this often in a session
Rep.SAME = 7200              -- two starts of one raid lie at most this far apart
Rep.PLAYERS, Rep.BOSSES, Rep.DROPS, Rep.ANSWERS, Rep.ANS_BATCH = 60, 60, 120, 200, 60
Rep.LONGEST, Rep.SLACK = 12 * 3600, 300
local KIND = {}
for _, k in ipairs(Rep.KINDS) do KIND[k[1]] = true end

local function now() return GetServerTime() end
local function officer() return AmazingHub.IsOfficer and AmazingHub:IsOfficer() or false end
local function short(name) return type(name) == "string" and (name:match("^([^-]+)") or name):lower() or "" end
local function guest() local G = AmazingHub.Guest; return G and G.Is and G.Is() or false end
local function int(x, most) return type(x) == "number" and x == math.floor(x) and x >= 0 and x <= most end
-- A text as it may be shown: no control characters, no "|" (colours, links).
local function words(x, most) return type(x) == "string" and #x > 0 and #x <= most and not x:find("[%c|]") end
local function say(act, data, priority)
    local SS = AmazingHub.SyncService
    if SS and SS.Publish then SS:Publish("org", act, data, { priority = priority or "BULK" }) end
end

----------------------------------------------------------------------
-- Who may
----------------------------------------------------------------------
local function doc()
    local db = Org.DB()
    return db and type(db.shareDoc) == "table" and type(db.shareDoc.v) == "table" and db.shareDoc or nil
end
function Rep.Validate(v)
    if type(v) ~= "table" then return nil end
    local out = {}
    for k in pairs(KIND) do if int(v[k], 9) then out[k] = v[k] end end
    return out
end
Org.DocKinds.share, Org.KINDS.share = Rep.Validate, true

local function officerRank() return AmazingHub.db and AmazingHub.db.settings and AmazingHub.db.settings.officerMaxRank or 1 end
-- The lowest rank that may pass on `kind` (0 = the guild master): officers always may, the rank below them unless an
-- officer said otherwise; loot and points never below that rank.
function Rep.Limit(kind)
    local held, top = doc(), officerRank()
    local n = held and held.v[kind] or top + 1
    if kind == "loot" then n = math.min(n, top + 1) end
    return math.max(n, top)
end
-- Officers: set it. Returns the document, or nil and a sentence.
function Rep.SetLimit(kind, rank)
    if not officer() then return nil, "Only officers can change who may pass on what." end
    if not KIND[kind] or not int(rank, 9) then return nil end
    local v = {}
    for k, n in pairs(doc() and doc().v or {}) do v[k] = n end
    v[kind] = rank
    return Org.WriteDoc("share", v)
end
-- What the setting offers for `kind`: { { rank, text }, ... }.
function Rep.Choices(kind)
    local top, out = officerRank(), {}
    local last = kind == "loot" and top + 1 or math.max(top + 1, (GuildControlGetNumRanks and GuildControlGetNumRanks() or 10) - 1)
    for rank = top, math.min(last, 9) do
        local name = GuildControlGetRankName and GuildControlGetRankName(rank + 1)
        name = type(name) == "string" and name ~= "" and name or ("rank " .. rank + 1)
        out[#out + 1] = { rank, rank == top and "Officers only" or rank == last and kind ~= "loot" and "Everybody (" .. name .. ")" or name .. " and above" }
    end
    return out
end

-- May `name` pass on `kind` of a raid at the moment `at`?
function Rep.May(kind, name, at)
    if type(name) ~= "string" or name == "" then return false end
    local LL = AmazingHub.LootLead
    return AmazingHub:HasRankUpToByName(name, Rep.Limit(kind)) or (LL and LL.Appointed(name, at) ~= nil) or false
end
local function mayAny(name, at)
    for _, k in ipairs({ "who", "boss", "drop" }) do if Rep.May(k, name, at) then return true end end
    return false
end
-- Who sees Raids > Raid night: officers, the rank below them, and the lead or loot leader of a raid of now.
function Rep.SeesNight()
    if officer() then return true end
    if guest() then return false end
    local LL, me = AmazingHub.LootLead, Org.MyKey()
    return AmazingHub:HasRankUpToByName(me, officerRank() + 1) or (LL and LL.Appointed(me, now()) ~= nil) or false
end

----------------------------------------------------------------------
-- The reporter's side
----------------------------------------------------------------------
local function pending()
    local db = Org.DB()
    if not db then return {} end
    if type(db.reports) ~= "table" then db.reports = {} end
    return db.reports
end
local function answers()
    local db = Org.DB()
    if not db then return {} end
    if type(db.reportAnswers) ~= "table" then db.reportAnswers = {} end
    return db.reportAnswers
end
local function sameRaid(a, b) return a.i == b.i and math.abs(a.st - b.st) <= Rep.SAME end

-- This session only, never saved: how often a report was told, which answers somebody else passed on, what a message held.
local tries, passed, batches = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" }), {}

-- What others said about raids since login: { i, st, by = { [name] = true }, got = { [name] = true } }.
local heard = {}
local function noted(r, name, field)
    local e
    for _, h in ipairs(heard) do if sameRaid(h, r) then e = h end end
    if not e then
        e = { i = r.i, st = r.st, by = {}, got = {} }
        heard[#heard + 1] = e
        if #heard > 40 then table.remove(heard, 1) end
    end
    if name then e[field][name] = true end
    local n = 0
    for _ in pairs(e[field]) do n = n + 1 end
    return n
end

-- A session of RaidTracker.lua as a report:
--   { id, i = instance ID, n = its name, z = size, st, en, m = { [key] = { first, last } } (seconds after st),
--     b = { { encounter ID, name, start, end, killed } } (seconds after st), d = RaidDrops' rows }
function Rep.Of(s)
    if type(s) ~= "table" or not int(s.startTime, 4e9) or not int(s.endTime, 4e9) then return nil end
    local r = { id = string.format("%d-%d", s.instanceID or 0, s.startTime), i = s.instanceID or 0, n = s.name, z = s.size, st = s.startTime,
        en = s.endTime, m = {}, b = {}, d = {} }
    local n = 0
    for _, snap in ipairs(s.snapshots or {}) do
        for key in pairs(snap.members or {}) do
            local at, row = math.max(0, (snap.time or r.st) - r.st), r.m[key]
            if row then
                row[1], row[2] = math.min(row[1], at), math.max(row[2], at)
            elseif n < Rep.PLAYERS then
                n = n + 1
                r.m[key] = { at, at }
            end
        end
    end
    for _, e in ipairs(s.encounters or {}) do
        if #r.b < Rep.BOSSES and e.endTime and e.startTime then
            r.b[#r.b + 1] = { e.id, e.name, math.max(0, e.startTime - r.st), math.max(0, e.endTime - r.st), e.success and 1 or 0 }
        end
    end
    local Drops = AmazingHub.RaidDrops
    if Drops and Drops.Between then r.d = Drops.Between(r.i, r.st - 600, r.en + 600, Rep.DROPS) end
    return r
end

-- The report without what I may not pass on.
local function allowed(r)
    local me, out = Org.MyKey(), {}
    for k, v in pairs(r) do out[k] = v end
    if not Rep.May("who", me, r.st) then out.m = nil end
    if not Rep.May("boss", me, r.st) then out.b = nil end
    if not Rep.May("drop", me, r.st) then out.d = nil end
    return (out.m or out.b or out.d) and out or nil
end
local function tell(r)
    local out = allowed(r)
    if not out then return false end
    tries[r] = (tries[r] or 0) + 1
    say("report", out)
    return true
end
local function waiting(r)
    for _, p in ipairs(pending()) do if p == r then return true end end
    return false
end

-- RaidTracker.lua: a guild raid was saved on this PC. The raid's leader reports first, then by name; who comes later
-- stays quiet when Rep.MOST did, and keeps theirs for an officer.
function Rep.Ended(session)
    if officer() or guest() then return end
    local me = Org.MyKey()
    if not mayAny(me, session.startTime) then return end
    local r = Rep.Of(session)
    if not r then return end
    local p = pending()
    p[#p + 1] = r
    while #p > Rep.KEPT do table.remove(p, 1) end
    local last, list = session.snapshots and session.snapshots[#session.snapshots], {}
    for key in pairs(last and last.members or {}) do
        if key ~= session.leader and not AmazingHub:IsOfficerByName(key) and mayAny(key, r.st) then list[#list + 1] = key end
    end
    table.sort(list)
    if session.leader then table.insert(list, 1, session.leader) end
    local place = #list
    for i, key in ipairs(list) do if key == me then place = i - 1 end end
    AmazingHub.Compat.After(Rep.FIRST + place * Rep.TURN, function()
        if waiting(r) and noted(r, nil, "by") < Rep.MOST then tell(r) end
    end)
end

-- OrgPlan.lua: a seat answer came in (or I gave one). Kept when no officer is online to hear it.
local function officerOnline()
    for i = 1, GetNumGuildMembers() or 0 do
        local name, _, rank, _, _, _, _, _, online = GetGuildRosterInfo(i)
        if name and online and rank and rank <= officerRank() then return true end
    end
    return false
end
function Rep.Heard(week, id, key, a, t, y)
    if officer() or guest() or officerOnline() or not Rep.May("ans", Org.MyKey(), now()) then return end
    local l = answers()
    for i = #l, 1, -1 do if l[i].i == id and l[i].k == key then table.remove(l, i) end end
    l[#l + 1] = { w = week, i = id, k = key, a = a, t = t, y = y }
    while #l > Rep.ANSWERS do table.remove(l, 1) end
end
local function sameAnswer(a, b) return a.i == b.i and a.k == b.k and a.t == b.t end

-- An officer whose hub takes reports is online: what nobody confirmed goes out again, each raid by its own turn.
local toldAt = -1e9
function Rep.TellAgain()
    local at, p = now(), pending()
    for i = #p, 1, -1 do if at - p[i].en > Rep.KEEP or officer() then table.remove(p, i) end end
    local l = answers()
    for i = #l, 1, -1 do if at - l[i].t > Rep.KEEP or officer() then table.remove(l, i) end end
    if (#p == 0 and #l == 0) or at - toldAt < Rep.AGAIN then return 0 end
    toldAt = at
    local wait = 5 + math.random() * 55
    for i, r in ipairs(p) do
        AmazingHub.Compat.After(wait + 10 * i, function()
            if waiting(r) and (tries[r] or 0) < Rep.TRIES then tell(r) end
        end)
    end
    if #l > 0 and Rep.May("ans", Org.MyKey(), at) then
        AmazingHub.Compat.After(wait, function()
            local out = {}
            for _, a in ipairs(answers()) do if not passed[a] and #out < Rep.ANS_BATCH then out[#out + 1] = a end end
            if #out == 0 then return end
            batches["a" .. out[1].t .. out[1].k] = out
            say("reportans", { l = out })
        end)
    end
    return #p + #l
end

----------------------------------------------------------------------
-- The officers' side
----------------------------------------------------------------------
-- A report as it may be used, with real times, or nil.
function Rep.Check(d)
    local at = now()
    if type(d) ~= "table" or not words(d.id, 40) or not int(d.i, 9999999) or not int(d.st, 4e9) or not int(d.en, 4e9) then return nil end
    if d.en > at + Rep.SLACK or d.en < d.st or d.en - d.st > Rep.LONGEST or at - d.en > Rep.KEEP then return nil end
    if d.z ~= nil and not int(d.z, 40) then return nil end
    local long = d.en - d.st
    local r = { id = d.id, i = d.i, n = words(d.n, 80) and d.n or "Raid", z = d.z, st = d.st, en = d.en }
    if type(d.m) == "table" then
        local n = 0
        r.m = {}
        for key, t in pairs(d.m) do
            n = n + 1
            if n > Rep.PLAYERS or not words(key, 80) or type(t) ~= "table" or not int(t[1], long) or not int(t[2], long) or t[1] > t[2] then
                return nil
            end
            r.m[AmazingHub:LocalMemberKey(key)] = { d.st + t[1], d.st + t[2] }
        end
    end
    if type(d.b) == "table" then
        if #d.b > Rep.BOSSES then return nil end
        r.b = {}
        for _, e in ipairs(d.b) do
            if type(e) ~= "table" or not int(e[1], 9999999) or not int(e[3], long) or not int(e[4], long) or e[4] < e[3] then return nil end
            r.b[#r.b + 1] = { id = e[1], name = words(e[2], 80) and e[2] or nil, startTime = d.st + e[3], endTime = d.st + e[4], success = e[5] == 1 }
        end
    end
    if type(d.d) == "table" then
        if #d.d > Rep.DROPS then return nil end
        r.d = {}
        for _, x in ipairs(d.d) do
            if type(x) ~= "table" or not int(x.t, 4e9) or x.t < d.st - 600 or x.t > d.en + 600 or not int(x.it, 9999999) or x.it == 0 then return nil end
            r.d[#r.d + 1] = { t = x.t, i = d.i, n = r.n, e = int(x.e, 9999999) and x.e or 0, b = words(x.b, 80) and x.b or nil, it = x.it,
                q = int(x.q, 9) and x.q or nil, l = words(x.l, 120) and x.l or nil, w = words(x.w, 80) and x.w or nil,
                c = int(x.c, 1000) and x.c > 1 and x.c or nil }
        end
    end
    return r
end

local function keyOf(r, sender)
    for key in pairs(r.m or {}) do if short(key) == short(sender) then return key end end
    return nil
end

-- Who was there, into the planned raid's record. Only from somebody who had a seat in it or whom it already has as there
-- (a boss paid them): a raid nobody else knows the sender was in says nothing.
local function takeWho(r, sender)
    local all = {}
    for key in pairs(r.m) do all[key] = true end
    Record.FromPoints()
    local rec = Record.Find(r.z, r.st, all) or Record.Find(r.z, r.en, all)
    if not rec or not Record.Knows(rec, keyOf(r, sender)) then return false end
    return Record.Reported(rec, r.m, r.st, r.en, sender:match("^([^-]+)") or sender)
end

-- The raid itself, into the tracker's list: joined to the one this hub has of that raid, else a new one. A raid an officer
-- deleted does not come back.
local function takeSession(r, sender)
    local RT, db = AmazingHub.RaidTracker, AmazingHub.db.raidTracker
    if not RT or type(db) ~= "table" then return end
    db.sessions = db.sessions or {}
    local who, players = r.m or {}, {}
    for key in pairs(who) do players[key] = true end
    local s
    for _, x in pairs(db.sessions) do
        if type(x) == "table" and x.instanceID == r.i and (x.startTime or 0) <= r.en + 1800 and (x.endTime or x.startTime or 0) >= r.st - 1800 then
            s = x
            break
        end
    end
    if not s then
        for id in pairs(db.deletedSessions or {}) do if type(id) == "number" and math.abs(id - r.st) <= 1800 then return end end
        if db.sessions[r.st] then return end
        if not next(players) then players[AmazingHub:GetPlayerKey(sender:match("^([^-]+)") or sender)] = true end
        if not RT:IsGuildRaid({ players = players }) then return end
        s = { instanceID = r.i, name = r.n, size = r.z, startTime = r.st, endTime = r.en, duration = r.en - r.st, isGuildRaid = true,
            groupTag = "", snapshots = {}, encounters = {}, players = {}, by = sender:match("^([^-]+)") }
        db.sessions[r.st] = s
    end
    s.players, s.encounters = s.players or {}, s.encounters or {}
    for key in pairs(players) do s.players[key] = s.players[key] or true end
    for _, e in ipairs(r.b or {}) do
        local known = false
        for _, h in ipairs(s.encounters) do
            if h.id == e.id and math.abs((h.startTime or 0) - e.startTime) <= 300 and (h.success and true or false) == e.success then known = true end
        end
        if not known then s.encounters[#s.encounters + 1] = e end
    end
    table.sort(s.encounters, function(a, b) return (a.startTime or 0) < (b.startTime or 0) end)
    RT:RebuildAttendanceFromSessions()
end

-- "I have it", 1 to 5 s later, by the first officer.
local saying = {}
local function got(name, id, r)
    local k = name .. "|" .. id
    if saying[k] then return end
    saying[k] = "wait"
    AmazingHub.Compat.After(1 + math.random() * 4, function()
        if saying[k] == "wait" then say("reportgot", { n = name, o = id, i = r and r.i, t = r and r.st }) end
        AmazingHub.Compat.After(60, function() saying[k] = nil end)
    end)
end

Org.Handlers.report = function(env, sender)
    local r = Rep.Check(env.data)
    if not r or not mayAny(sender, r.st) then return end
    noted(r, short(sender), "by")
    if not officer() then return end
    if r.m and not keyOf(r, sender) then return end   -- a raid the sender was not in
    if not Rep.May("who", sender, r.st) then r.m = nil end
    if not Rep.May("boss", sender, r.st) then r.b = nil end
    if not Rep.May("drop", sender, r.st) then r.d = nil end
    if r.m then AmazingHub:SafeCall(takeWho, r, sender) end
    if r.m or r.b then AmazingHub:SafeCall(takeSession, r, sender) end
    if r.d and AmazingHub.RaidDrops and AmazingHub.RaidDrops.Merge then
        AmazingHub:SafeCall(AmazingHub.RaidDrops.Merge, r.d, sender:match("^([^-]+)"))
    end
    got(short(sender), r.id, r)
    if Org.OnChanged then pcall(Org.OnChanged) end
end

Org.Handlers.reportans = function(env, sender)
    local l, at = type(env.data) == "table" and env.data.l, now()
    if type(l) ~= "table" or #l > Rep.ANS_BATCH or not Rep.May("ans", sender, at) then return end
    local new, first = false, nil
    for _, a in ipairs(l) do
        if type(a) == "table" and int(a.w, 99999) and words(a.i, 24) and words(a.k, 80) and (a.a == "yes" or a.a == "no")
            and int(a.t, 4e9) and a.t <= at + Rep.SLACK and at - a.t <= Rep.KEEP then
            first = first or a
            if officer() then
                local key = AmazingHub:LocalMemberKey(a.k)
                Record.Answer(a.i, key, a.a, a.t, a.y)   -- also of somebody whose seat went to a backup
                new = Plan.TakeAnswer(a.w, a.i, key, a.a, a.t, a.y) or new
            else
                for _, mine in ipairs(answers()) do if sameAnswer(mine, a) then passed[mine] = true end end
            end
        end
    end
    if officer() and first then got(short(sender), "a" .. first.t .. first.k) end
    if new and Org.OnChanged then pcall(Org.OnChanged) end
end

Org.Handlers.reportgot = function(env, sender)
    local d = env.data
    if type(d) ~= "table" or type(d.n) ~= "string" or type(d.o) ~= "string" or not AmazingHub:IsOfficerByName(sender) then return end
    if saying[d.n .. "|" .. d.o] then saying[d.n .. "|" .. d.o] = "done" end
    local mine = d.n == short(Org.MyKey())
    if int(d.i, 9999999) and int(d.t, 4e9) then
        local n = noted({ i = d.i, st = d.t }, d.n, "got")
        local p = pending()
        for i = #p, 1, -1 do
            if (mine and p[i].id == d.o) or (n >= Rep.MOST and sameRaid(p[i], { i = d.i, st = d.t })) then table.remove(p, i) end
        end
        return
    end
    local l, gone = answers(), {}
    for _, a in ipairs(mine and batches[d.o] or {}) do gone[a] = true end
    for i = #l, 1, -1 do   -- arrived: mine, or the same ones from somebody else
        if gone[l[i]] or (not mine and passed[l[i]]) then table.remove(l, i) end
    end
end

table.insert(Org.DigestParts, function(d)
    local held = doc()
    d.share, d.rp = held and held.rev or 0, 1   -- rp: this hub takes reports
end)
table.insert(Org.DigestChecks, function(d, lack)
    local held = doc()
    if type(d.share) == "number" and d.share > (held and held.rev or 0) then lack.share = true end
    if d.rp then Rep.TellAgain() end
end)

function Rep._Reset() heard, saying, batches, toldAt = {}, {}, {}, -1e9 end   -- tests only

return Rep
