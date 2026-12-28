----------------------------------------------------------------------
-- Amazing Hub - raid loot leaders (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-28: "an option for an officer to make someone a raid loot leader so if a raid without an officer is
-- happening we can appoint someone to be able to access the loot system". An officer names a member for a while (Raids >
-- Raid night). During that time the member's hub opens the loot table, charges points and pays the bosses as an officer's
-- does; everybody's hub takes those entries, within limits. Nothing else opens: no settings, no lists, no points by hand.
--   The names are an officers' document as the approved leads are (Org.lua): { [key] = { f = from, t = until } }.
--   The entries are the points' own "delta". With no officer online nobody could pass them on later, so the loot leader's
--   hub keeps them until an officer's hub says it has them ("lootgot"), and tells them again when an officer comes online.
-- Points.lua, LootMaster.lua, LootPack.lua and SyncService.lua ask this file by name. Formats: shared/schema.md 5b.
----------------------------------------------------------------------
local Org, Plan = AmazingHub.Org, AmazingHub.OrgPlan
local LL = {}
AmazingHub.LootLead = LL

LL.MAX = 20              -- names in the document
LL.KEEP = 14 * 86400     -- how long an ended time is kept: entries made in it may arrive late
LL.SLACK = 300           -- seconds two clocks may differ
LL.AFTER = 12 * 3600     -- a raid's loot leader stays one until this long after the raid's start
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

-- The time of `name` ("Name" or "Name-Realm") that holds `at`: { f, t }, or nil.
function LL.Window(name, at)
    local want = short(name)
    if want == "" then return nil end
    for key, w in pairs(list()) do
        if short(key) == want and at >= w.f - LL.SLACK and at <= w.t + LL.SLACK then return w end
    end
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

-- The bosses are paid by the raid leader's hub. When the raid leader may not, by mine if I am the loot leader (of several in
-- the raid, the first by name).
function LL.PaysBosses()
    if not LL.Mine() or not IsInRaid() then return false end
    local first
    for i = 1, GetNumGroupMembers() do
        local unit = "raid" .. i
        local name = UnitExists(unit) and AmazingHub.Compat.UnitIdentity(unit)
        if type(name) == "string" and not (issecretvalue and issecretvalue(name)) then
            if UnitIsGroupLeader(unit) and LL.KeeperByName(name) then return false end
            if LL.Is(name) and (not first or name < first) then first = name end
        end
    end
    return first ~= nil and short(first) == short(Org.MyKey())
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

-- What the lists on the Raid night page offer: { { value = key, text } }. For a raid its players, the lead first; else
-- who of the guild is online. Officers need no appointment and are left out.
function LL.Choices(raid)
    local out, roster = {}, Org.Roster()
    local function add(key)
        local m = roster[key]
        if m and not AmazingHub:IsOfficerByName(key) then
            out[#out + 1] = { value = key, text = (key:match("^([^-]+)") or key) .. (raid and not m.online and " (offline)" or "") }
        end
    end
    if raid then
        for _, s in ipairs(raid.seats) do add(s.k) end
    else
        for key, m in pairs(roster) do if m.online and (m.level or 0) >= Org.Cfg().minLevel then add(key) end end
    end
    local lead = raid and raid.lead
    table.sort(out, function(a, b)
        if (a.value == lead) ~= (b.value == lead) then return a.value == lead end
        return a.text < b.text
    end)
    if out[1] and out[1].value == lead then out[1].text = out[1].text .. ", raid lead" end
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

Org.Handlers.lootgot = function(env, sender)
    local d = env.data
    if type(d) ~= "table" or type(d.n) ~= "string" or type(d.o) ~= "string" then return end
    if not AmazingHub:IsOfficerByName(sender) then return end
    if saying[d.n .. "|" .. d.o] then saying[d.n .. "|" .. d.o] = "done" end   -- another officer said it
    if d.n ~= short(Org.MyKey()) then return end
    local p = pending()
    for i = #p, 1, -1 do if p[i][1] and p[i][1].op == d.o then table.remove(p, i) end end
end

-- An officer who knows of loot leaders is online: what nobody confirmed is told again, joined to fewer messages, 5 s
-- apart. At most every 10 minutes.
LL.AGAIN = 600
local toldAt = -1e9
function LL.TellAgain()
    local p, at = pending(), now()
    if #p == 0 or at - toldAt < LL.AGAIN then return 0 end
    toldAt = at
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

table.insert(Org.DigestParts, function(d) d.loot = rev() end)
table.insert(Org.DigestChecks, function(d, lack)
    if type(d.loot) ~= "number" then return end   -- an officer's older hub takes nothing from a loot leader
    if d.loot > rev() then lack.loot = true end
    LL.TellAgain()
end)

return LL
