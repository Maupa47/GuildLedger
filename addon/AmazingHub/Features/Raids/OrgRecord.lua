----------------------------------------------------------------------
-- Amazing Hub - raid organisation, the record of every raid night (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-26: who declines after a raid is published and who does not show up is recorded without a click.
--   db.org.nights[raid id] = what this officer's client knows of one raid: since when somebody held a seat, every answer
--   with its time, who was in the group and when, who was online. Only facts are stored; Record.Result says what they
--   mean. Two officers' records of a raid are joined field by field (Record.Merge), in any order, with one outcome.
--   Officers only: a member's client keeps nothing. Format and messages: shared/schema.md 5b and 8.
----------------------------------------------------------------------
local Org, Plan = AmazingHub.Org, AmazingHub.OrgPlan
local Record = {}
AmazingHub.OrgRecord = Record

Record.KEEP_WEEKS = 12         -- older nights leave this PC (the archive keeps them); who came and who did not stays (OrgOld.lua)
Record.SYNC_WEEKS = 8          -- weeks officers compare with each other
Record.ROWS_MAX, Record.ANSWERS_MAX = 120, 12
Record.EARLY = 3600            -- a group counts from an hour before the start ...
Record.AFTER = 3 * 3600        -- ... to three hours after the planned end
Record.LATE, Record.LEFT = 900, 900   -- seen first / last this long after the start / before the end of the raid
Record.ONLINE = 1800           -- "was online" is asked in the first half hour
Record.REPORTERS = 10          -- names of who reported a raid (OrgReport.lua)
Record.ASKS = 4                -- a week is asked for this often in a session, at most

local function serverNow() return type(GetServerTime) == "function" and GetServerTime() or time() end
local function isOfficer() return AmazingHub.IsOfficer and AmazingHub:IsOfficer() or false end
local function num(x) return type(x) == "number" and x == x and x == math.floor(x) and x >= 0 and x <= 4000000000 end
local function low(a, b) if a and b then return math.min(a, b) end return a or b end
local function high(a, b) if a and b then return math.max(a, b) end return a or b end

----------------------------------------------------------------------
-- Pure
----------------------------------------------------------------------
-- One row: p = first published with a seat, q / o = the newest plan that had / no longer had them, h = { [time] = "y"|"n" },
-- c = in the group, f / l = seen first / last, on = online when the raid began, x = { s, at, by } an officer's word,
-- y = { s, at } the reason given for a "no" (Record.WHY).
-- Of the record: at = the plan its night comes from, st / en = planned start and end, b / e = the group was seen from / to,
-- gone = the plan that dropped the raid, rp = { [name] = time } who reported it from the raid (OrgReport.lua).
local ROW_LOW, ROW_HIGH = { "p", "f" }, { "q", "o", "l" }

local function mergeRow(a, b)
    local out = {}
    for _, k in ipairs(ROW_LOW) do out[k] = low(a[k], b[k]) end
    for _, k in ipairs(ROW_HIGH) do out[k] = high(a[k], b[k]) end
    out.c, out.on = (a.c or b.c) or nil, (a.on or b.on) or nil
    if a.h or b.h then
        out.h = {}
        for _, h in ipairs({ a.h or {}, b.h or {} }) do
            for t, v in pairs(h) do if out.h[t] ~= "n" then out.h[t] = v end end
        end
        local times = {}
        for t in pairs(out.h) do times[#times + 1] = t end
        table.sort(times)
        for i = 1, #times - Record.ANSWERS_MAX do out.h[times[i]] = nil end   -- the newest stay
    end
    local x, y = a.x, b.x
    if x and y then
        out.x = (y.at > x.at or (y.at == x.at and tostring(y.by) .. y.s > tostring(x.by) .. x.s)) and y or x
    else
        out.x = x or y
    end
    local v, w = a.y, b.y
    if v and w then out.y = (w.at > v.at or (w.at == v.at and w.s > v.s)) and w or v else out.y = v or w end
    return out
end

-- Two records of one raid as one: the newer plan's night and size (`at`), everything seen by either.
function Record.Merge(a, b)
    if not a then return b end
    if not b then return a end
    local new = (b.at > a.at or (b.at == a.at and b.st > a.st)) and b or a
    local out = { id = a.id, w = a.w, size = new.size, st = new.st, en = new.en, at = new.at,
        old = (a.old and b.old) or nil, gone = high(a.gone, b.gone), b = low(a.b, b.b), e = high(a.e, b.e), r = {} }
    for _, rp in ipairs({ a.rp or {}, b.rp or {} }) do
        for name, t in pairs(rp) do out.rp = out.rp or {}; out.rp[name] = high(out.rp[name], t) end
    end
    for k, row in pairs(a.r) do out.r[k] = mergeRow(row, b.r[k] or {}) end
    for k, row in pairs(b.r) do if not a.r[k] then out.r[k] = mergeRow(row, {}) end end
    return out
end

Record.WORDS = { excused = true, came = true, noshow = true, declined = true, auto = true }   -- auto: as recorded, again
-- Why somebody cannot make it, their own choice after "Can't make it" (optional).
Record.WHY = { u = "something came up", s = "the sign-up was wrong", o = "another reason" }

-- A record as it may travel, or nil.
function Record.Validate(v)
    if type(v) ~= "table" or type(v.id) ~= "string" or not v.id:match("^%d+%-%d+%-%d+[%-%d]*$") or #v.id > 24
        or not num(v.w) or not num(v.st) or not num(v.en) or not num(v.at) or type(v.r) ~= "table"
        or (v.size ~= 10 and v.size ~= 20 and v.size ~= 40) or tonumber(v.id:match("^%d+")) ~= v.w then return nil end
    local out = { id = v.id, w = v.w, size = v.size, st = v.st, en = v.en, at = v.at, gone = num(v.gone) and v.gone or nil,
        old = v.old == true or nil, b = num(v.b) and v.b or nil, e = num(v.e) and v.e or nil, r = {} }
    local n = 0
    for name, t in pairs(type(v.rp) == "table" and v.rp or {}) do
        n = n + 1
        if n <= Record.REPORTERS and type(name) == "string" and #name <= 48 and not name:find("[%c|]") and num(t) then
            out.rp = out.rp or {}
            out.rp[name] = t
        end
    end
    n = 0
    for k, row in pairs(v.r) do
        n = n + 1
        if n > Record.ROWS_MAX or type(k) ~= "string" or #k > 80 or type(row) ~= "table" then return nil end
        local r = { c = row.c == true or nil, on = row.on == true or nil }
        for _, f in ipairs({ "p", "q", "o", "f", "l" }) do r[f] = num(row[f]) and row[f] or nil end
        if type(row.h) == "table" then
            local m = 0
            for t, a in pairs(row.h) do
                m = m + 1
                if m > Record.ANSWERS_MAX then break end
                if num(t) and (a == "y" or a == "n") then r.h = r.h or {}; r.h[t] = a end
            end
        end
        local x = row.x
        if type(x) == "table" and Record.WORDS[x.s] and num(x.at) and type(x.by) == "string" then
            r.x = { s = x.s, at = x.at, by = x.by:sub(1, 48) }
        end
        local y = row.y
        if type(y) == "table" and Record.WHY[y.s] and num(y.at) then r.y = { s = y.s, at = y.at } end
        out.r[AmazingHub:LocalMemberKey(k)] = r
    end
    return out
end

-- What a row means: "came" (with "late" / "left" as notes), "declined" (with its time and how long after the raid was
-- published), "noshow", "excused", "moved" (an officer took the seat), "extra" (came without a seat), "pending" (not over yet),
-- "unknown" (nobody recorded the raid). nil: nothing to say.
function Record.Result(rec, row, now)
    if row.x and row.x.s ~= "auto" then return row.x.s, { by = row.x.by } end
    if row.c then
        if not row.p then return "extra", {} end
        local b, e = math.max(rec.st, rec.b or 0), rec.e
        return "came", { late = row.f and row.f > b + Record.LATE or nil, left = row.l and e and row.l < e - Record.LEFT or nil }
    end
    if not row.p or row.p > rec.st then return nil end   -- a backup put in after the start owes nothing
    local t, a
    for at, v in pairs(row.h or {}) do if at <= rec.st and (not t or at > t) then t, a = at, v end end
    if a == "n" then
        -- the first "no" of the last run of them: saying it twice does not make it later
        local since = t
        for at, v in pairs(row.h) do
            if v == "n" and at < since then
                local yes = false
                for y, w in pairs(row.h) do if w == "y" and y > at and y < t then yes = true end end
                if not yes then since = at end
            end
        end
        return "declined", { at = since, after = not rec.old and math.max(0, since - row.p) or nil }
    end
    if row.o and row.o > (row.q or 0) and row.o <= rec.st then return "moved", {} end
    if rec.gone and rec.gone > rec.at and rec.gone <= rec.st then return "moved", {} end   -- the raid was called off
    if now <= rec.en then return "pending", {} end
    if not rec.b then return "unknown", {} end
    return "noshow", { online = row.on }
end

local function hash(h, s)
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 2147483647 end
    return h
end
-- An order-free checksum of a week's records: what changes a result, not the minutes somebody was seen.
function Record.Sum(nights, week)
    local n, sum = 0, 0
    for id, rec in pairs(nights or {}) do
        if rec.w == week then
            n = n + 1
            sum = (sum + hash(5381, id .. rec.at .. ":" .. tostring(rec.gone) .. (rec.b and "b" or ""))) % 2147483647
            for k, r in pairs(rec.r) do
                local s = table.concat({ id, k, tostring(r.p), tostring(r.q), tostring(r.o), r.c and "c" or "", r.on and "o" or "",
                    r.x and (r.x.s .. r.x.at) or "", r.y and (r.y.s .. r.y.at) or "" }, "|")
                sum = (sum + hash(5381, s)) % 2147483647
                for t, a in pairs(r.h or {}) do sum = (sum + hash(5381, id .. k .. t .. a)) % 2147483647 end
            end
        end
    end
    return n > 0 and sum or 0
end

----------------------------------------------------------------------
-- What this client learns
----------------------------------------------------------------------
local seed
function Record.Nights()
    local o = Org.DB()
    if not o then return {} end
    if type(o.nights) ~= "table" then
        if not isOfficer() then return {} end
        o.nights = {}
        AmazingHub:SafeCall(seed, o)
    end
    return o.nights
end

local function rowOf(rec, key)
    if not rec.r[key] then
        local n = 0
        for _ in pairs(rec.r) do n = n + 1 end
        if n >= Record.ROWS_MAX then return nil end
        rec.r[key] = {}
    end
    return rec.r[key]
end

-- A published week, as this client now holds it (`doc` = { at, v }): who has a seat, who has none any more.
function Record.Plan(week, doc)
    if not isOfficer() or type(doc) ~= "table" or type(doc.v) ~= "table" then return end
    local nights, cfg, now = Record.Nights(), Org.Cfg(), Org.WeekNum(serverNow())
    for id, rec in pairs(nights) do
        if rec.w < now - Record.KEEP_WEEKS then
            if AmazingHub.OrgOld then AmazingHub.OrgOld.Keep(rec, serverNow()) end
            nights[id] = nil
        end
    end
    local live = {}
    for _, raid in ipairs(doc.v.raids) do
        live[raid.id] = true
        local st = Plan.When(week, raid.night, cfg, raid)
        local rec = nights[raid.id]
        if not rec then
            rec = { id = raid.id, w = week, size = raid.size, st = st, en = st + cfg.hours * 3600, at = doc.at, r = {} }
            nights[raid.id] = rec
        elseif doc.at >= rec.at and not rec.b then   -- a raid that was already seen keeps its time
            rec.size, rec.st, rec.en, rec.at = raid.size, st, st + cfg.hours * 3600, doc.at
        end
        local seated = {}
        for _, s in ipairs(raid.seats) do
            seated[s.k] = true
            local row = rowOf(rec, s.k)
            if row then row.p, row.q = low(row.p, doc.at), high(row.q, doc.at) end
        end
        for key, row in pairs(rec.r) do
            if row.p and not seated[key] and doc.at > (row.q or 0) and not (row.o and row.o > (row.q or 0)) then row.o = doc.at end
        end
    end
    for id, rec in pairs(nights) do
        if rec.w == week and not live[id] and doc.at > rec.at and not (rec.gone and rec.gone > rec.at) then rec.gone = doc.at end
    end
end

-- One answer to a seat. Kept only for somebody who has or had one: the others hold no seat to give back.
function Record.Answer(raidId, key, a, t, why)
    if not isOfficer() or not num(t) or (a ~= "yes" and a ~= "no") then return end
    local rec = Record.Nights()[raidId]
    local row = rec and rec.r[key]
    if not (row and row.p) then return end
    rec.r[key] = mergeRow(row, { h = { [t] = a == "yes" and "y" or "n" },
        y = a == "no" and Record.WHY[why] and { s = why, at = t } or nil })
end

-- The calendar keeps its own answers: one that no answer to the seat stands for is taken too.
function Record.FromCalendar(rec)
    local o, Cal = Org.DB(), AmazingHub.Calendar
    local id = o and o.events and o.events[rec.id]
    local e = id and Cal and Cal.GetEvents and Cal:GetEvents()[id]
    for key, v in pairs(type(e) == "table" and e.rsvps or {}) do
        local a = type(v) == "table" and (v.status == "yes" and "y" or v.status == "no" and "n")
        local row = rec.r[key]
        if a and row and row.p and num(v.ts) then
            local known = false
            for t, had in pairs(row.h or {}) do if had == a and math.abs(t - v.ts) <= 600 then known = true end end
            if not known then Record.Answer(rec.id, key, v.status, v.ts) end
        end
    end
end

local function owner(key)
    local LP = AmazingHub.LootPack
    return LP and LP.Owner and LP.Owner(key) or key
end

-- The planned raid a group is on: same size, about now, and the one most of the group has a seat in (at least a quarter of
-- its seats, so another group's evening is never taken for it).
function Record.Find(size, now, members)
    local here, best, most = {}, nil, 0
    for k in pairs(members) do here[owner(k)] = true end
    for _, rec in pairs(Record.Nights()) do
        if (size == nil or rec.size == size) and now >= rec.st - Record.EARLY and now <= rec.en + Record.AFTER
            and not (rec.gone and rec.gone > rec.at) then
            local n, of = 0, 0
            for k, row in pairs(rec.r) do
                if row.p and not (row.o and row.o > (row.q or 0)) then
                    of = of + 1
                    if here[owner(k)] then n = n + 1 end
                end
            end
            if n * 4 >= of and (n > most or (n == most and best and rec.id < best.id)) and n > 0 then best, most = rec, n end
        end
    end
    return best
end

-- RaidTracker took a look at the group (every five minutes, at every boss, when it changes): who is here. Somebody on
-- another character of theirs came.
function Record.Seen(session, members, now)
    if not isOfficer() or type(members) ~= "table" then return end
    now = now or serverNow()
    local rec = Record.Find(session.size, now, members)
    if not rec then return end
    rec.b, rec.e = low(rec.b, now), high(rec.e, now)
    local seat = {}
    for k, row in pairs(rec.r) do if row.p then seat[owner(k)] = seat[owner(k)] or k end end
    for k in pairs(members) do
        local key = rec.r[k] and rec.r[k].p and k or seat[owner(k)] or k
        local row = rowOf(rec, key)
        if row then row.c, row.f, row.l = true, low(row.f, now), high(row.l, now) end
    end
    if now >= rec.st and now <= rec.st + Record.ONLINE and serverNow() - now < 60 then   -- not for a raid of the past
        local online = {}
        for k, m in pairs(Org.Roster()) do if m.online then online[owner(k)] = true end end
        for k, row in pairs(rec.r) do if row.p and not row.c and online[owner(k)] then row.on = true end end
    end
    return rec
end

-- Whether this raid's record has `key`'s player with a seat, or already as there.
function Record.Knows(rec, key)
    if not key then return false end
    for k, row in pairs(rec.r) do
        if (row.p or row.c) and owner(k) == owner(key) then return true end
    end
    return false
end

-- A member who was there reports it (OrgReport.lua): `seen` = { [key] = { first, last } }, the group was seen from `b` to
-- `e`. It only adds: nobody is taken out, and an officer's word (x) stays above it.
function Record.Reported(rec, seen, b, e, by)
    if not isOfficer() then return false end
    local from, to = rec.st - Record.EARLY, rec.en + Record.AFTER
    local function within(t) return math.max(from, math.min(to, t)) end
    rec.b, rec.e = low(rec.b, within(b)), high(rec.e, within(e))
    local seat = {}
    for k, row in pairs(rec.r) do if row.p then seat[owner(k)] = seat[owner(k)] or k end end
    for k, t in pairs(seen) do
        local row = rowOf(rec, rec.r[k] and rec.r[k].p and k or seat[owner(k)] or k)
        if row then row.c, row.f, row.l = true, low(row.f, within(t[1])), high(row.l, within(t[2])) end
    end
    rec.rp = rec.rp or {}
    rec.rp[by] = serverNow()
    return true
end

-- The points as a second witness: a boss paid everybody in the raid at that moment, so who was paid was there, also when no
-- officer's tracker ran. One award = the entries of one officer within a few seconds. What the raid's end pays is left
-- out: it goes to everybody the raid saw, also to who had left.
local END_PAY = { "On time", "Late", "Stayed until the end", "Left early", "Raid attended" }
function Record.FromPoints()
    local P, L = AmazingHub.Points, AmazingHub.L or {}
    if not isOfficer() or not (P and P.GetLog) then return 0 end
    local ok, log = pcall(P.GetLog, P)
    local awards, list = {}, {}
    for _, e in ipairs(ok and type(log) == "table" and log or {}) do
        local pay = e.kind == "raid" and num(e.ts) and (tonumber(e.delta) or 0) > 0 and type(e.key) == "string"
        for _, label in ipairs(END_PAY) do
            local t = L[label] or label
            if pay and type(e.reason) == "string" and e.reason:sub(1, #t) == t then pay = false end
        end
        if pay then
            local by, a = tostring(e.author), nil
            for _, x in ipairs(awards[by] or {}) do if math.abs(x.ts - e.ts) <= 5 then a = x end end
            if not a then
                a = { ts = e.ts, who = {} }
                awards[by] = awards[by] or {}
                table.insert(awards[by], a)
                list[#list + 1] = a
            end
            a.who[e.key] = true
        end
    end
    for _, a in ipairs(list) do Record.Seen({}, a.who, a.ts) end
    return #list
end

-- The first time: the raids before this record existed, from what is still here (the last revision of each week, the last
-- answer of each raider, the tracker's sessions). `old`: when they first had the seat is not known.
function seed(o)
    for week, doc in pairs(o.plans or {}) do
        if type(doc) == "table" and type(doc.v) == "table" then
            Record.Plan(week, doc)
            for _, raid in ipairs(doc.v.raids) do
                local rec, answers = o.nights[raid.id], o.answers and o.answers[week] and o.answers[week][raid.id] or {}
                if rec then
                    rec.old = (doc.rev or 1) > 1 or nil
                    for key, a in pairs(answers) do   -- a "no" without a seat: a backup was put in
                        local why = doc.v.reasons and doc.v.reasons[key]
                        local row = a.a == "no" and why and why[raid.size] == Plan.CANNOT and rowOf(rec, key)
                        if row and not row.p then row.p, row.o = math.min(a.t, doc.at), doc.at end
                        Record.Answer(raid.id, key, a.a, a.t)
                    end
                    Record.FromCalendar(rec)
                end
            end
        end
    end
    local RT = AmazingHub.db and AmazingHub.db.raidTracker
    for _, s in pairs(RT and RT.sessions or {}) do
        if type(s) == "table" and s.isGuildRaid ~= false and num(s.startTime) and type(s.players) == "table" then
            local rec = Record.Seen(s, s.players, s.startTime)
            if rec and num(s.endTime) then Record.Seen(s, s.players, s.endTime) end
        end
    end
    Record.FromPoints()
end

-- An officer's word on one raider: "excused", "came", "noshow", "declined"; "auto" takes the word back.
function Record.Say(raidId, key, word)
    if not isOfficer() then return nil, "Only officers can change a raid's record." end
    local rec = Record.Nights()[raidId]
    if not rec or not rec.r[key] or not Record.WORDS[word] then return nil end
    rec.r[key] = mergeRow(rec.r[key], { x = { s = word, at = serverNow(), by = Plan.short(Org.MyKey()) } })
    Record.Send(rec.w, raidId)
    return true
end

----------------------------------------------------------------------
-- Between officers: `night` after a raid and after Say; "n<week>" in the digest, asked for like a published plan
----------------------------------------------------------------------
local asked = {}

function Record.Send(week, raidId, priority)
    local SS = AmazingHub.SyncService
    if not isOfficer() or not (SS and SS.Publish) then return 0 end
    local n = 0
    for id, rec in pairs(Record.Nights()) do
        if rec.w == week and (raidId == nil or id == raidId) then
            Record.FromCalendar(rec)
            pcall(SS.Publish, SS, "org", "night", { v = rec }, { priority = priority or "NORMAL" })
            n = n + 1
        end
    end
    return n
end

-- RaidTracker saved a session: one officer sends the record, the same who pays the raid's end (Points:RaidEndPayer);
-- what the others know besides reaches them with the digest.
function Record.Ended(session)
    if not isOfficer() then return end
    local keys = {}
    for k in pairs(session.players or {}) do keys[#keys + 1] = k end
    table.sort(keys)
    local rec = Record.Find(session.size, session.endTime or serverNow(), session.players or {})
    if not rec then return end
    Record.FromCalendar(rec)
    Record.FromPoints()
    local P = AmazingHub.Points
    if not (P and P.RaidEndPayer) or P:RaidEndPayer(session, keys) == Org.MyKey() then return Record.Send(rec.w, rec.id) end
end

Org.Handlers.night = function(env, sender)
    if not isOfficer() or not (AmazingHub.IsOfficerByName and AmazingHub:IsOfficerByName(sender)) then return end
    local v = Record.Validate(type(env.data) == "table" and env.data.v)
    local now = Org.WeekNum(serverNow())
    if not v or v.w < now - Record.KEEP_WEEKS or v.w > now + 4 then return end
    Org.NoteHeard("n" .. v.w)
    local nights = Record.Nights()
    local ok = Record.Merge(nights[v.id], v)
    nights[v.id] = ok
    if Org.OnChanged then pcall(Org.OnChanged) end
end

local function weeks()
    local out, now = {}, Org.WeekNum(serverNow())
    for w = now - Record.SYNC_WEEKS + 1, now + 1 do out[#out + 1] = w end
    return out
end

table.insert(Org.DigestParts, function(d)
    d.n = {}
    for _, w in ipairs(weeks()) do
        local s = Record.Sum(Record.Nights(), w)
        if s ~= 0 then d.n[tostring(w)] = s end
    end
end)

table.insert(Org.DigestChecks, function(d, lack)
    if not isOfficer() or type(d.n) ~= "table" then return end
    for _, w in ipairs(weeks()) do
        local s = d.n[tostring(w)]
        if type(s) == "number" and s ~= Record.Sum(Record.Nights(), w) and (asked[w] or 0) < Record.ASKS then
            asked[w] = (asked[w] or 0) + 1
            lack["n" .. w] = true
        end
    end
end)

Org.Answerers.n = function(kind)
    local w = tonumber(kind:match("^n(%d+)$"))
    return w and Record.Send(w, nil, "BULK") > 0 or false
end

function Record._Reset() asked = {} end   -- tests only

return Record
