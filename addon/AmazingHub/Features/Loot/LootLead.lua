----------------------------------------------------------------------
-- Amazing Hub - raid loot leaders (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-28: "an option for an officer to make someone a raid loot leader so if a raid without an officer is
-- happening we can appoint someone to be able to access the loot system". An officer names a member for a while (Raids >
-- Raid night). During that time the member's hub opens the loot table, charges points and pays the bosses as an officer's
-- does; everybody's hub takes those entries, within limits. Nothing else opens: no settings, no lists, no points by hand.
--   Without being named (admin, 2026-12-31: "every veteran (so one rank below officer) also can do loot master and also
-- automatically enable lootmaster ui for the raidlead"): whoever has the rank just below the officers, at any time, and the
-- lead of a published raid, from LL.BEFORE before its start to LL.AFTER after it. Every hub reads both by itself: the rank
-- from the guild roster, the lead from the published plan. (The game's raid leader alone is not enough: only the group
-- could check that, the officers who are not in it could not.)
--   The names are an officers' document as the approved leads are (Org.lua): { [key] = { f = from, t = until } }.
--   The entries are the points' own "delta". With no officer online nobody could pass them on later, so the loot leader's
--   hub keeps them until an officer's hub says it has them ("lootgot"), and tells them again when an officer comes online.
--   What was handed out goes the same way ("lootaward"): the raid hears an award at once, an officer elsewhere does not.
-- Points.lua, LootMaster.lua, LootPack.lua and SyncService.lua ask this file by name. Formats: shared/schema.md 5b.
----------------------------------------------------------------------
local Org, Plan = AmazingHub.Org, AmazingHub.OrgPlan
local LL = {}
AmazingHub.LootLead = LL

LL.MAX = 20              -- names in the document
LL.KEEP = 14 * 86400     -- how long an ended time is kept: entries made in it may arrive late
LL.SLACK = 300           -- seconds two clocks may differ
LL.AFTER = 12 * 3600     -- a raid's loot leader stays one until this long after the raid's start
LL.BEFORE = 2 * 3600     -- and the lead of a published raid from this long before it
LL.TURN = 30             -- seconds the next one waits for the points of a boss or a raid's end before paying them
LL.AWARDS_WAIT = 60      -- seconds awards are gathered before the officers hear them
LL.AWARDS_BATCH = 20     -- awards in one message
LL.AWARDS_MAX = 200      -- awards kept for the officers
LL.SAME_AWARD = 600      -- an award heard in the raid and the same one told later
LL.TAKES = 2             -- the digest's `lv`: this hub takes entries of the rank below the officers and of the raid's lead
LL.BATCH = 60            -- entries in one message
LL.PENDING_MAX = 1000    -- entries kept for the officers
LL.AWARD_MAX, LL.CHARGE_MAX = 100, 200   -- the largest entry taken from a loot leader

local function now() return GetServerTime() end
local function short(name) return type(name) == "string" and (name:match("^([^-]+)") or name):lower() or "" end
local function officer() return AmazingHub.IsOfficer and AmazingHub:IsOfficer() or false end

local function list()
    local db = Org.DB()
    local doc = db and db.lootDoc
    return type(doc) == "table" and type(doc.v) == "table" and doc.v or {}
end

-- The document as it may travel.
function LL.Validate(v)
    if type(v) ~= "table" then return nil end
    local out, n = {}, 0
    for k, w in pairs(v) do
        n = n + 1
        if n > LL.MAX or type(k) ~= "string" or #k > 80 or k:find("%c") or type(w) ~= "table" then return nil end
        local f, t = w.f, w.t
        if type(f) ~= "number" or type(t) ~= "number" or not (f >= 1.5e9 and t <= 4e9 and f <= t) then return nil end
        out[AmazingHub:LocalMemberKey(k)] = { f = f, t = t }
    end
    return out
end
Org.DocKinds.loot = LL.Validate
Org.KINDS.loot = true

local function rev()
    local db = Org.DB()
    return db and type(db.lootDoc) == "table" and db.lootDoc.rev or 0
end

local function within(w, at) return at >= w.f - LL.SLACK and at <= w.t + LL.SLACK end

-- The time an officer gave `name` ("Name" or "Name-Realm") that holds `at`: { f, t }, or nil.
local function named(name, at)
    for key, w in pairs(list()) do
        if short(key) == name and within(w, at) then return w end
    end
    return nil
end

-- The published raid `name` leads that holds `at`: { f, t, lead = true }, or nil.
local function leads(name, at)
    local db = Org.DB()
    for week, doc in pairs(db and type(db.plans) == "table" and db.plans or {}) do
        local plan = type(doc) == "table" and doc.v
        for _, raid in ipairs(type(plan) == "table" and type(plan.raids) == "table" and plan.raids or {}) do
            if type(raid.lead) == "string" and raid.night and short(raid.lead) == name then
                local start = Plan.When(week, raid.night, Org.Cfg(), raid)
                local w = { f = start - LL.BEFORE, t = start + LL.AFTER, lead = true }
                if within(w, at) then return w end
            end
        end
    end
    return nil
end

-- The rank just below the officers' (0 = the guild master).
function LL.Rank()
    return ((AmazingHub.db and AmazingHub.db.settings and AmazingHub.db.settings.officerMaxRank) or 1) + 1
end
function LL.RankName()
    local ask = _G.GuildControlGetRankName
    local name = type(ask) == "function" and ask(LL.Rank() + 1)
    return type(name) == "string" and name ~= "" and name or "the rank below the officers"
end

-- The lowest rank that may: the one below the officers, unless an officer closed it (Settings > Officers; OrgReport.lua).
function LL.Limit() return AmazingHub.OrgReport and AmazingHub.OrgReport.Limit("loot") or LL.Rank() end
-- The time an officer named `name` for, or the published raid they lead, that holds `at`; nil without either.
function LL.Appointed(name, at)
    local want = short(name)
    if want == "" then return nil end
    return named(want, at) or leads(want, at)
end

-- Why `name` may hand out loot at the moment `at`, or nil: an officer's appointment or the lead of a raid, { f, t }, or the
-- rank, { rank = true }. The rank is the one of today: what was made longer ago than LL.KEEP is not taken any more.
function LL.Window(name, at)
    local w = LL.Appointed(name, at)
    if w then return w end
    if at >= now() - LL.KEEP and AmazingHub:HasRankUpToByName(name, LL.Limit()) then return { rank = true } end
    return nil
end
-- Is this player a raid loot leader now?
function LL.Is(name) return LL.Window(name, now()) ~= nil end
-- Am I one (and no officer, who needs no appointment)?
function LL.Mine() return not officer() and LL.Is(Org.MyKey()) end
-- Whose hub may hand out loot and write its points: an officer's, or a loot leader's.
function LL.Keeper() return officer() or LL.Is(Org.MyKey()) end
function LL.KeeperByName(name)
    return AmazingHub.IsOfficerByName and AmazingHub:IsOfficerByName(name) or LL.Is(name)
end

-- Every loot leader of now: { { key, name, t }, ... } by name.
function LL.Now()
    local out, at = {}, now()
    for key, w in pairs(list()) do
        if at <= w.t then out[#out + 1] = { key = key, name = key:match("^([^-]+)") or key, f = w.f, t = w.t } end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- My place among the loot leaders in `names`, from 0, or nil: the master looter first (their hub is surely running), then
-- the appointed and the raid's lead, then by name. A rank says nothing about who has the addon, so the points of a boss or a
-- raid's end are paid by the first, and by the next LL.TURN seconds later when nobody paid them.
function LL.Place(names)
    if not LL.Mine() then return nil end
    local LM, at, seen, all = AmazingHub.LootMaster, now(), {}, {}
    local master = LM and LM.MasterLooterName and short(LM:MasterLooterName()) or ""
    for _, name in ipairs(names) do
        local s = short(name)
        if s ~= "" and not seen[s] and LL.Is(name) and not AmazingHub:IsOfficerByName(name) then
            seen[s] = true
            all[#all + 1] = { s = s, n = s == master and 0 or LL.Window(name, at).t and 1 or 2 }
        end
    end
    table.sort(all, function(a, b) if a.n ~= b.n then return a.n < b.n end return a.s < b.s end)
    local me = short(Org.MyKey())
    for i, e in ipairs(all) do if e.s == me then return i - 1 end end
    return nil
end

-- The bosses are paid by the raid leader's hub. Otherwise: the seconds my hub waits before it pays, 0 at once, nil never.
function LL.BossWait()
    if not LL.Mine() or not IsInRaid() then return nil end
    local names, wait = {}, 0
    for i = 1, GetNumGroupMembers() do
        local unit = "raid" .. i
        local name = UnitExists(unit) and AmazingHub.Compat.UnitIdentity(unit)
        if type(name) == "string" and not (issecretvalue and issecretvalue(name)) then
            if not UnitIsGroupLeader(unit) then
                names[#names + 1] = name
            elseif AmazingHub:IsOfficerByName(name) then
                return nil
            elseif LL.Is(name) then
                wait = LL.TURN
            end
        end
    end
    local place = LL.Place(names)
    return place and wait + place * LL.TURN
end
function LL.PaysBosses() return LL.BossWait() == 0 end

-- Whether somebody paid this boss since `at`.
function LL.BossPaid(reason, at)
    local pool = AmazingHub.Points:Pool()
    for _, e in ipairs(pool and pool.log or {}) do
        if e.kind == "raid" and e.reason == reason and (e.ts or 0) >= at - 60 then return true end
    end
    return false
end

-- A raid's end that `payer` should pay (Points:RaidEndPayer): `pay` runs here too, later, when the payer is a loot leader.
-- It gives only what nobody gave by then (every award has the raid night's own name).
function LL.RaidEndLater(payer, everyone, pay)
    if type(payer) ~= "string" or AmazingHub:IsOfficerByName(payer) then return end
    local place = LL.Place(everyone)
    if place then AmazingHub.Compat.After((place + 1) * LL.TURN, pay) end
end

-- Officers: name `key` until `untilAt`, or end it (nil). Returns the document, or nil and a sentence.
function LL.Set(key, untilAt)
    if not officer() then return nil, "Only officers can name a raid loot leader." end
    if type(key) ~= "string" then return nil end
    local v, n, at = {}, 0, now()
    for k, w in pairs(list()) do
        if w.t > at - LL.KEEP then v[k] = { f = w.f, t = w.t }; n = n + 1 end
    end
    if untilAt then
        if not v[key] and n >= LL.MAX then return nil, "There are " .. LL.MAX .. " raid loot leaders already: take one back first." end
        local held = v[key]
        v[key] = { f = held and held.f or at, t = math.max(untilAt, held and held.t or 0) }
    elseif v[key] then
        v[key].t = math.max(v[key].f, math.min(v[key].t, at))
    end
    return Org.WriteDoc("loot", v)
end

-- An end in the player's own time.
function LL.UntilText(at) return AmazingHub:LocalDate("%a %d.%m %H:%M", at) .. " (your time)" end

-- Until when a raid of the plan has its loot leader.
function LL.RaidUntil(week, raid) return Plan.When(week, raid.night, Org.Cfg(), raid) + LL.AFTER end

-- What the lists on the Raid night page offer: { { value = key, text } }. For a raid its players, else
-- who of the guild is online. Who needs no appointment is left out: officers, the rank below them, the raid's lead.
function LL.Choices(raid)
    local out, roster = {}, Org.Roster()
    local function add(key)
        local m = roster[key]
        if m and not AmazingHub:HasRankUpToByName(key, LL.Limit()) and not (raid and raid.lead == key) then
            out[#out + 1] = { value = key, text = (key:match("^([^-]+)") or key) .. (raid and not m.online and " (offline)" or "") }
        end
    end
    if raid then
        for _, s in ipairs(raid.seats) do add(s.k) end
    else
        for key, m in pairs(roster) do if m.online and (m.level or 0) >= Org.Cfg().minLevel then add(key) end end
    end
    table.sort(out, function(a, b) return a.text < b.text end)
    return out
end

----------------------------------------------------------------------
-- The entries of a loot leader, on the other clients
----------------------------------------------------------------------
local function sound(e, sender)
    if type(e) ~= "table" or type(e.op) ~= "string" or #e.op > 160 or type(e.key) ~= "string" or #e.key > 80 then return false end
    if type(e.ts) ~= "number" or e.ts > now() + LL.SLACK or not LL.Window(sender, e.ts) then return false end
    if type(e.delta) ~= "number" or e.delta ~= math.floor(e.delta) or (e.acct ~= nil) then return false end
    if type(e.reason) ~= "string" or #e.reason > 300 then return false end
    if e.kind == "raid" then return e.delta >= 0 and e.delta <= LL.AWARD_MAX end
    if e.kind == "spend" then return e.delta < 0 and e.delta >= -LL.CHARGE_MAX end
    if e.kind == "undo" then return e.delta > 0 and e.delta <= LL.CHARGE_MAX end
    return false
end

-- SyncService asks for a "points" message whose sender is no officer: true when it is a loot leader's and what is in it
-- may be written. Anything that may not is taken out. An officer's hub answers that it has the entries.
function LL.Admit(env, sender)
    local d = env.data
    if env.act ~= "delta" or type(d) ~= "table" or type(d.entries) ~= "table" or #d.entries > LL.BATCH then return false end
    local good = {}
    for _, e in ipairs(d.entries) do if sound(e, sender) then good[#good + 1] = e end end
    if #good == 0 then return false end
    if officer() then LL.Got(short(sender), good[1].op) end
    d.entries = good
    return true
end

local function say(action, data)
    local SS = AmazingHub.SyncService
    if SS and SS.Publish then SS:Publish("org", action, data, { priority = "BULK" }) end
end

-- Officers: "I have what begins with this entry", 1 to 5 s later, by the first of them.
local saying = {}
function LL.Got(name, op)
    local id = name .. "|" .. op
    if saying[id] then return end
    saying[id] = "wait"
    AmazingHub.Compat.After(1 + math.random() * 4, function()
        if saying[id] == "wait" then saying[id] = "done"; say("lootgot", { n = name, o = op }) end
        AmazingHub.Compat.After(60, function() saying[id] = nil end)
    end)
end

----------------------------------------------------------------------
-- The loot leader's own side: what no officer has confirmed yet
----------------------------------------------------------------------
local function pending()
    local db = Org.DB()
    if not db then return {} end
    if type(db.lootPending) ~= "table" then db.lootPending = {} end
    return db.lootPending
end

local function publish(entries)
    AmazingHub.SyncService:Publish("points", "delta", { entries = entries })
end

-- Points.lua: entries this client just made and is about to tell. True: they were told here, in messages of BATCH.
function LL.Tell(entries)
    if officer() or not LL.Mine() then return false end
    local p, n = pending(), 0
    for _, b in ipairs(p) do n = n + #b end
    for i = 1, #entries, LL.BATCH do
        local batch = {}
        for j = i, math.min(i + LL.BATCH - 1, #entries) do batch[#batch + 1] = entries[j] end
        if n + #batch <= LL.PENDING_MAX then p[#p + 1] = batch; n = n + #batch end
        publish(batch)
    end
    return true
end

-- What this client handed out, for the officers who are not in the raid: { op, i = item ID, l = link, n = its name, q = quality,
-- p = player, t = time, r = raid, g = instance ID }; taken back: { op, t, u = true }.
local function awards()
    local db = Org.DB()
    if not db then return {} end
    if type(db.lootAwards) ~= "table" then db.lootAwards = {} end
    return db.lootAwards
end
local told = {}   -- [name of a message's first award] = the rows that were in it
local function tellAwards()
    local l = awards()
    for i = 1, #l, LL.AWARDS_BATCH do
        local part = {}
        for j = i, math.min(i + LL.AWARDS_BATCH - 1, #l) do part[#part + 1] = l[j] end
        told[part[1].op] = part
        say("lootaward", { l = part })
    end
end
local telling = false
local function queueAward(row)
    local l = awards()
    l[#l + 1] = row
    while #l > LL.AWARDS_MAX do table.remove(l, 1) end
    if telling then return end
    telling = true
    AmazingHub.Compat.After(LL.AWARDS_WAIT, function() telling = false; tellAwards() end)
end
-- LootMaster: this client gave an item away (`e` = the loot history's entry). Returns the award's name, for an undo.
function LL.Awarded(e, itemId)
    if not LL.Mine() or not itemId or itemId <= 0 then return nil end
    local op = string.format("A%X-%d-%s", e.timestamp, itemId, short(Org.MyKey()))
    e.aw = op
    queueAward({ op = op, i = itemId, l = e.itemLink, n = e.itemName, q = e.quality, p = e.player, t = e.timestamp, r = e.raid,
        g = e.instanceID })
    return op
end
function LL.TakenBack(op)
    if not op then return end
    local l = awards()
    for i = #l, 1, -1 do if l[i].op == op then table.remove(l, i) end end
    queueAward({ op = op, t = now(), u = true })   -- also when nobody has heard of the award: it may be under way
end

local function text(x, most) return type(x) == "string" and #x <= most and not x:find("%c") end
local function whole(x, most) return type(x) == "number" and x >= 0 and x <= most and x == math.floor(x) end

-- An award told later, into this officer's loot history. True when it is there now, or was before.
local function takeAward(a, sender)
    if type(a) ~= "table" or not text(a.op, 80) or not whole(a.t, 4e9) or a.t > now() + LL.SLACK then return false end
    if a.op:match("%-([^%-]+)$") ~= short(sender) or not LL.Window(sender, a.t) then return false end
    local db = AmazingHub.db
    db.lootHistory = db.lootHistory or {}
    local h = db.lootHistory
    if a.u then
        for i, e in ipairs(h) do if e.aw == a.op then table.remove(h, i); break end end
        return true
    end
    if not (whole(a.i, 9999999) and a.i > 0 and text(a.l, 300) and text(a.n, 120) and whole(a.q, 9) and text(a.p, 80)
        and text(a.r, 80) and whole(a.g or 0, 9999999)) or tonumber(a.l:match("item:(%d+)")) ~= a.i then return false end
    for _, e in ipairs(h) do if e.aw == a.op then return true end end
    for _, e in ipairs(h) do   -- heard in the raid, by this client's own clock
        if e.fromML and not e.aw and short(e.player) == short(a.p) and tonumber((e.itemLink or ""):match("item:(%d+)")) == a.i
            and math.abs((tonumber(e.timestamp) or 0) - a.t) <= LL.SAME_AWARD then
            e.aw = a.op
            return true
        end
    end
    if AmazingHub.LootTracker then
        AmazingHub.LootTracker:RecordMLAward({ itemLink = a.l, itemName = a.n, quality = a.q, player = a.p,
            playerKey = AmazingHub:GetPlayerKey(a.p:match("^([^-]+)") or a.p), count = 1, timestamp = a.t, raid = a.r,
            instanceID = a.g or 0, fromML = true, aw = a.op })
        table.sort(h, function(x, y) return (tonumber(x.timestamp) or 0) > (tonumber(y.timestamp) or 0) end)
    end
    return true
end
Org.Handlers.lootaward = function(env, sender)
    local l = type(env.data) == "table" and env.data.l
    if not officer() or type(l) ~= "table" or #l > LL.AWARDS_BATCH or AmazingHub:IsOfficerByName(sender) then return end
    local any = false
    for _, a in ipairs(l) do any = takeAward(a, sender) or any end
    if any then LL.Got(short(sender), l[1].op) end
end

Org.Handlers.lootgot = function(env, sender)
    local d = env.data
    if type(d) ~= "table" or type(d.n) ~= "string" or type(d.o) ~= "string" then return end
    if not AmazingHub:IsOfficerByName(sender) then return end
    if saying[d.n .. "|" .. d.o] then saying[d.n .. "|" .. d.o] = "done" end   -- another officer said it
    if d.n ~= short(Org.MyKey()) then return end
    local p = pending()
    for i = #p, 1, -1 do if p[i][1] and p[i][1].op == d.o then table.remove(p, i) end end
    local l, gone = awards(), {}
    for _, a in ipairs(told[d.o] or {}) do gone[a] = true end
    for i = #l, 1, -1 do if gone[l[i]] then table.remove(l, i) end end
end

-- An officer who knows of loot leaders is online: what nobody confirmed is told again, joined to fewer messages, 5 s
-- apart. At most every 10 minutes.
LL.AGAIN = 600
local toldAt = -1e9
function LL.TellAgain()
    local p, at = pending(), now()
    if (#p == 0 and #awards() == 0) or at - toldAt < LL.AGAIN then return 0 end
    toldAt = at
    if officer() then Org.DB().lootAwards = nil else tellAwards() end
    local joined = {}
    for _, b in ipairs(p) do
        for _, e in ipairs(b) do
            if type(e) == "table" and type(e.ts) == "number" and at - e.ts < LL.KEEP then
                local last = joined[#joined]
                if not last or #last >= LL.BATCH then last = {}; joined[#joined + 1] = last end
                last[#last + 1] = e
            end
        end
    end
    Org.DB().lootPending = not officer() and joined or nil   -- made an officer since: everybody takes them, nobody confirms
    for i, b in ipairs(joined) do
        AmazingHub.Compat.After(5 * i, function() publish(b) end)
    end
    return #joined
end

table.insert(Org.DigestParts, function(d) d.loot, d.lv = rev(), LL.TAKES end)
table.insert(Org.DigestChecks, function(d, lack)
    if type(d.loot) ~= "number" then return end   -- an officer's older hub takes nothing from a loot leader
    if d.loot > rev() then lack.loot = true end
    -- A hub of 0.16.0 takes only what the ones named by an officer send: anybody else keeps theirs for a newer one.
    local takes = (tonumber(d.lv) or 1) >= LL.TAKES
    for key in pairs(list()) do takes = takes or short(key) == short(Org.MyKey()) end
    if takes then LL.TellAgain() end
end)

return LL
