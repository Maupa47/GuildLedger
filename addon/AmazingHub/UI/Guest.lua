----------------------------------------------------------------------
-- Amazing Hub - guests (Amazing Forever Guild Pack 0.9.3; our own file, not upstream)
-- docs/dev/guest-instructions.md, docs/addon/GUEST_AUDIT.md. A player with the pack who is not in our guild (no
-- guild, or another one) is a guest: the hub shows the raid sign-up, their raids and the loot rules, nothing else;
-- J stays the game's; nothing goes to the guild they may be in.
--
--   Guest -> group (PARTY/RAID) -> any member's hub -> "org/guest" over GUILD -> officers.
--   Officer -> guest: one hidden whisper: received, accepted or not, the guest's own raids, their points.
--   Guest -> officer: the officers who answered are remembered; later changes go to them by hidden whisper.
--
-- Own prefix, never the hub's: what strangers send can reach nothing but the handlers below. A guest's message
-- is only ever about its sender; a key on the guild's roster is refused. A guest's sign-up carries class and
-- level (gc, gl) in the record, which every older client and the archive keep, so it is also the guest's mark.
-- Copied in by tools/rebrand-hub.py from addon/hub-extra/; edit it there. Loads last of the raid files.
----------------------------------------------------------------------
local Org, Plan, UI = AmazingHub.Org, AmazingHub.OrgPlan, AmazingHub.UI
local Compat = AmazingHub.Compat
local Guest = {}
AmazingHub.Guest = Guest

Guest.GUILD = "Amazing"       -- our guild; everybody else is a guest
Guest.PREFIX = "AmzHubGuest"
Guest.CHUNK, Guest.MAX_PARTS = 220, 10
Guest.TICK = 15
Guest.GROUP_GAP = 300         -- the same state into the group at most every 5 min
Guest.WHISPER_GAP = 60        -- one officer asked a minute; after all of them in vain, ROUND_GAP
Guest.ROUND_GAP = 900
Guest.FRESH = 1800            -- an answer this old is asked for again
Guest.OFFICERS_MAX = 5
Guest.FORWARD_GAP = 60        -- a member passes the same guest on at most once a minute
Guest.FORWARD_MAX = 10        -- and at most 10 messages per 5 min
Guest.REPLY_GAP = 60          -- an officer answers the same guest at most once a minute
Guest.POINTS_MAX = 40         -- guests' points in one message
Guest.STORE_MAX = 100         -- guests' sign-ups an officer keeps

local CLASSES = { WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true, PRIEST = true, SHAMAN = true,
    MAGE = true, WARLOCK = true, DRUID = true }

local function now() return type(GetServerTime) == "function" and GetServerTime() or time() end
local function secret(...) return Compat.IsSecret and Compat.IsSecret(...) or false end
local function short(s) return type(s) == "string" and (s:match("^([^-]+)") or s) or "?" end
local function whole(x, lo, hi) return type(x) == "number" and x == math.floor(x) and x >= lo and x <= hi end
local function officer() return AmazingHub:IsOfficer() and true or false end
local function changed() if Org.OnChanged then pcall(Org.OnChanged) end end
local function rand(lo, hi) return lo + math.random() * (hi - lo) end

-- Is this player a guest? Asked anew every time: the guild's name can arrive late (unknown counts as a member).
function Guest.Is()
    if type(IsInGuild) ~= "function" then return false end
    if not IsInGuild() then return true end
    local name = type(GetGuildInfo) == "function" and GetGuildInfo("player") or nil
    if secret(name) or type(name) ~= "string" or name == "" then return false end
    return name:lower() ~= Guest.GUILD:lower()
end
local is = Guest.Is

----------------------------------------------------------------------
-- A guest's data: account-wide, apart from any guild's
----------------------------------------------------------------------
local orgDB = Org.DB
function Guest.DB()
    if type(AmazingHubDB) ~= "table" then return nil end
    local g = AmazingHubDB.packGuest
    if type(g) ~= "table" then g = {}; AmazingHubDB.packGuest = g end
    for _, f in ipairs({ "mine", "signups", "receipts", "plans", "answers", "events", "drafts", "officers", "info" }) do
        if type(g[f]) ~= "table" then g[f] = {} end
    end
    return g
end
function Org.DB()
    if is() then return Guest.DB() end
    local o = orgDB()
    -- a guest who joined the guild: their sign-up comes along
    local g = type(AmazingHubDB) == "table" and AmazingHubDB.packGuest
    if o and type(g) == "table" and type(g.mine) == "table" then
        for key, rec in pairs(g.mine) do
            if key == Org.MyKey() then
                if not o.mine[key] and type(rec) == "table" and not rec.off then
                    local c = {}
                    for k, v in pairs(rec) do if k ~= "gc" and k ~= "gl" then c[k] = v end end
                    o.mine[key] = c
                end
                g.mine[key] = nil
                break
            end
        end
    end
    return o
end

local outgoing = Org.Outgoing
function Org.Outgoing() if is() then return nil end return outgoing() end

local find = Org.FindMember
function Org.FindMember(text)
    if not is() then return find(text) end
    text = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
    return #text >= 2 and text or nil   -- a guest cannot read our roster: taken as typed
end

local function stamp(rec)
    local _, class = UnitClass("player")
    rec.gc, rec.gl, rec.l, rec.e = class, Org.MyLevel(), nil, nil   -- guests never lead
end
local save, withdraw = Org.Save, Org.Withdraw
function Org.Save(fields)
    local rec, why = save(fields)
    if rec and is() then stamp(rec); Guest.Soon() end
    return rec, why
end
function Org.Withdraw()
    local rec = withdraw()
    if rec and is() then stamp(rec); Guest.Soon() end
    return rec
end

local status = Org.StatusLine
function Org.StatusLine()
    if not is() then return status() end
    local mine, key = Org.Mine()
    if not mine then return "You are a guest: fill this in and press Save to raid with <" .. Guest.GUILD .. ">. Their officers keep your sign-up." end
    if mine.off then return "Withdrawn. You will not be planned until you save again." end
    local db = Guest.DB()
    local r, i = db.receipts[key], db.info[key]
    if not (r and r.at == mine.at) then
        return "Saved. It reaches the guild while you are in a group with a member who has this addon."
    end
    local line = string.format("Received by %s. %s", r.by,
        i and i.acc and "Accepted: you can be given free seats." or "Waiting for an officer to accept you as a guest.")
    if i and i.pts then line = line .. string.format(" Your loot points: %s.", tostring(i.pts)) end
    return line
end

local answer = Plan.Answer
function Plan.Answer(...)
    local a, why = answer(...)
    if a and is() then Guest.Soon() end
    return a, why
end

----------------------------------------------------------------------
-- The wire: own prefix, serialized and compressed, in numbered parts
----------------------------------------------------------------------
function Guest.Encode(t)
    local S, D = LibStub("AmazingHub-LibSerialize"), LibStub("LibDeflate")
    return D:EncodeForWoWAddonChannel(D:CompressDeflate(S:Serialize(t)))
end
function Guest.Decode(s)
    local S, D = LibStub("AmazingHub-LibSerialize"), LibStub("LibDeflate")
    local raw = D:DecodeForWoWAddonChannel(s)
    raw = raw and D:DecompressDeflate(raw)
    if not raw then return nil end
    local ok, t = S:Deserialize(raw)
    return ok and type(t) == "table" and t or nil
end

local serial = 0
local function parts(t)
    local s = Guest.Encode(t)
    local n = math.ceil(#s / Guest.CHUNK)
    if n < 1 or n > Guest.MAX_PARTS then return nil end
    serial = (serial + 1) % 1000
    local out = {}
    for i = 1, n do
        out[i] = string.format("%d:%d:%d:%s", serial, i, n, s:sub((i - 1) * Guest.CHUNK + 1, i * Guest.CHUNK))
    end
    return out
end

-- The outbound guard lets whispers reach guild members only. The one exception: a message of this file, for the
-- moment it is handed over. And a guest's hub says nothing in a guild that is not ours.
local opened
local allowedOut = Compat.AllowedOutbound
function Compat.AllowedOutbound(channel, target)
    if opened and channel == "WHISPER" and target == opened then return true end
    if is() and (channel == "GUILD" or channel == "OFFICER" or channel == "WHISPER") then return false end
    return allowedOut(channel, target)
end

function Guest.ToGroup(t)
    local channel = (IsInRaid and IsInRaid() and "RAID") or (IsInGroup and IsInGroup() and "PARTY") or nil
    local msgs = channel and parts(t)
    if not msgs then return false end
    for _, m in ipairs(msgs) do Compat.SendAddonMessage(Guest.PREFIX, m, channel, nil, "BULK") end
    return true
end

function Guest.ToPlayer(t, target)
    local msgs = type(target) == "string" and target ~= "" and parts(t)
    if not msgs then return false end
    local function send(m)
        if AmazingHub.NoteWhisper then AmazingHub:NoteWhisper(target) end   -- no "No player named" line
        opened = target
        local ok, err = pcall(Compat.SendAddonMessage, Guest.PREFIX, m, "WHISPER", target, "NORMAL")
        opened = nil
        if not ok and AmazingHub.RecordError then AmazingHub:RecordError("Guest: " .. tostring(err)) end
    end
    local Q = AmazingHub.WhisperQueue
    if Q and Q.PushAddonGroup then return Q:PushAddonGroup(Guest.PREFIX, msgs, target, "normal", send) and true or false end
    for _, m in ipairs(msgs) do send(m) end
    return true
end

-- Parts back together: one open message per sender, at most 40 senders.
local open, openN = {}, 0
function Guest.Receive(msg, sender)
    local id, i, n, body = msg:match("^(%d+):(%d+):(%d+):(.+)$")
    i, n = tonumber(i), tonumber(n)
    if not (i and n) or n < 1 or n > Guest.MAX_PARTS or i < 1 or i > n then return nil end
    local e = open[sender]
    if not e or e.id ~= id or e.n ~= n then
        if not e then
            if openN >= 40 then open, openN = {}, 0 end
            openN = openN + 1
        end
        e = { id = id, n = n, got = 0, p = {} }
        open[sender] = e
    end
    if not e.p[i] then e.p[i] = body; e.got = e.got + 1 end
    if e.got < n then return nil end
    open[sender] = nil
    openN = openN - 1
    local ok, t = pcall(Guest.Decode, table.concat(e.p))
    return ok and t or nil
end

----------------------------------------------------------------------
-- The guest's side
----------------------------------------------------------------------
-- What a guest tells: their sign-up and their answers for this and next week. q names this very state.
function Guest.State()
    local mine = Org.Mine()
    if type(mine) ~= "table" or not mine.gc then return nil end
    local rec = {}
    for k, v in pairs(mine) do rec[k] = v end
    if rec.d then rec.d = Org.DropPast(rec.d, Org.Today()) end
    local list, last = {}, 0
    for _, w in ipairs(Plan.WeeksNow()) do
        for id, byKey in pairs(Plan.Answers(w)) do
            local a = byKey[Org.MyKey()]
            if a and #list < 6 then
                list[#list + 1] = { w = w, id = id, a = a.a, t = a.t }
                last = math.max(last, a.t)
            end
        end
    end
    return { a = "s", r = rec, n = list, q = rec.at .. ":" .. last }
end

local lastGroup, groupQ, lastWhisper, turn, pausedTill = -1e9, nil, -1e9, 0, 0
local okQ, okAt = nil, -1e9   -- this session's newest answer

function Guest.Tick()
    if not is() then return nil end
    local t = now()
    local s = Guest.State()
    if not s or (okQ == s.q and t - okAt < Guest.FRESH) then return nil end
    if groupQ ~= s.q or t - lastGroup >= Guest.GROUP_GAP then
        if Guest.ToGroup(s) then
            lastGroup, groupQ, lastWhisper = t, s.q, t   -- the group may answer first
            return "group"
        end
    end
    local known = Guest.DB().officers
    if #known == 0 or t < pausedTill or t - lastWhisper < Guest.WHISPER_GAP then return nil end
    turn = turn + 1
    if turn > #known then turn, pausedTill = 0, t + Guest.ROUND_GAP; return nil end
    lastWhisper = t
    Guest.ToPlayer(s, known[turn])
    return "whisper"
end

-- Something changed: tell it soon (the player may still be clicking).
local soon = false
function Guest.Soon()
    turn, pausedTill = 0, 0
    if soon or not Compat.After then return end
    soon = true
    Compat.After(5, function() soon = false; AmazingHub:SafeCall(Guest.Tick) end)
end

-- An officer's answer. Believed only when it names the sign-up this character has.
function Guest.OnReply(d, sender)
    local db, key = Guest.DB(), Org.MyKey()
    local mine = db and key and db.mine[key]
    if not mine or d.at ~= mine.at then return false end
    db.receipts[key] = { at = mine.at, by = short(sender), t = now() }
    db.info[key] = { acc = d.acc == true, pts = type(d.pts) == "number" and d.pts or nil, t = now() }
    okQ, okAt, turn, pausedTill = type(d.q) == "string" and d.q or nil, now(), 0, 0
    for i = #db.officers, 1, -1 do if db.officers[i] == sender then table.remove(db.officers, i) end end
    table.insert(db.officers, 1, sender)
    db.officers[Guest.OFFICERS_MAX + 1] = nil
    local cfg = type(d.cfg) == "table" and Org.ValidateCfg(d.cfg)
    if cfg then db.cfgDoc = { rev = 1, at = now(), by = short(sender), v = cfg } end
    if type(d.wk) == "table" then
        local weeks = {}
        for _, w in ipairs(Plan.WeeksNow()) do weeks[w] = true end
        for i = 1, math.min(#d.wk, 2) do
            local e = d.wk[i]
            local v = type(e) == "table" and weeks[e.w] and Plan.Validate({ week = e.w, raids = e.raids })
            if v and whole(e.rev, 1, 1e9) then
                local held = db.plans[e.w]
                if type(held) ~= "table" or (held.rev or 0) <= e.rev then
                    db.plans[e.w] = { rev = e.rev, at = now(), by = short(e.by), v = v }
                end
            end
        end
    end
    changed()
    return true
end

----------------------------------------------------------------------
-- The guild's side: members pass guests on, officers keep and answer them
----------------------------------------------------------------------
local function publish(action, data)
    local SS = AmazingHub.SyncService
    if SS and SS.Publish then pcall(SS.Publish, SS, "org", action, data, { priority = "BULK" }) end
end

-- A guest's state as it may be kept: a valid sign-up with a class and a level, checked answers. Nil otherwise.
function Guest.Clean(d)
    if type(d) ~= "table" or type(d.q) ~= "string" or #d.q > 32 then return nil end
    local rec = Org.Validate(d.r)
    if not rec or not CLASSES[rec.gc] or not whole(rec.gl, 1, 99) then return nil end
    if rec.at > now() + 600 then return nil end   -- a time in the future would never be replaced
    rec.l, rec.e = nil, nil
    local list = {}
    if type(d.n) == "table" then
        for i = 1, math.min(#d.n, 6) do
            local a = d.n[i]
            if type(a) == "table" and type(a.w) == "number" and type(a.id) == "string" and #a.id <= 40
                and (a.a == "yes" or a.a == "no") and whole(a.t, 1500000000, now() + 600) then
                list[#list + 1] = { w = a.w, id = a.id, a = a.a, t = a.t }
            end
        end
    end
    return { r = rec, n = list, q = d.q }
end

-- Only for names that are really not on our roster (which must be loaded to tell).
local function stranger(key)
    local roster = Org.Roster()
    return next(roster) ~= nil and roster[key] == nil
end
Guest.Stranger = stranger

-- Officers: what a guest is told: their own raids with the lead, nobody else's name.
function Guest.ReplyFor(key, q)
    local db = Org.DB()
    local e = db and db.signups[key]
    if not (e and e.rec and e.rec.gc) then return nil end
    local cfg = Org.Cfg()
    local d = { a = "o", at = e.rec.at, q = q, acc = Org.Guests()[key] == true, wk = {},
        cfg = { minLevel = cfg.minLevel, seatLevel = cfg.seatLevel, slotHour = cfg.slotHour,
            slotMinute = cfg.slotMinute, hours = cfg.hours } }
    if AmazingHub.Points and AmazingHub.Points.Get then
        local ok, p = pcall(AmazingHub.Points.Get, AmazingHub.Points, key)
        if ok and type(p) == "number" then d.pts = p end
    end
    for _, w in ipairs(Plan.WeeksNow()) do
        local plan, doc = Plan.Published(w)
        if plan then
            local raids = {}
            for _, r in ipairs(plan.raids) do
                for _, s in ipairs(r.seats) do
                    if s.k == key then
                        raids[#raids + 1] = { id = r.id, size = r.size, gid = r.gid, night = r.night, lead = r.lead,
                            second = r.second, seats = { { k = key, r = s.r } } }
                    end
                end
            end
            d.wk[#d.wk + 1] = { w = w, rev = doc.rev, by = doc.by, raids = raids }
        end
    end
    return d
end

local lastQ, peer = {}, {}              -- [key] = the state last heard; how to whisper them
local replied = {}                      -- [key] = { q, t }
local pendingReply, pendingForward, forwarded, forwards = {}, {}, {}, {}

function Guest.Reply(key, q, force)
    local t, last = now(), replied[key]
    if not force and last and last.q == q and t - last.t < Guest.REPLY_GAP then return false end
    local d = Guest.ReplyFor(key, q)
    if not d then return false end
    replied[key] = { q = q, t = t }
    local to = peer[key]
    if not to then to = AmazingHub.WhisperTarget and AmazingHub:WhisperTarget(short(key)) or short(key) end
    return Guest.ToPlayer(d, to)
end

-- Officers: tell an accepted guest the news (accepted, a new plan).
function Guest.Push(key)
    local db = Org.DB()
    local e = db and db.signups[key]
    if e and e.rec and e.rec.gc then return Guest.Reply(key, lastQ[key] or (e.rec.at .. ":0"), true) end
    return false
end

-- Officers: keep a guest's state. Returns whether it is one to answer.
function Guest.Take(key, c, by)
    local db = Org.DB()
    if not (db and officer() and stranger(key)) then return false end
    if not db.signups[key] then
        local n = 0
        for _, e in pairs(db.signups) do if type(e) == "table" and e.rec and e.rec.gc then n = n + 1 end end
        if n >= Guest.STORE_MAX then return false end
    end
    Org.Store(key, c.r, "guest", by)
    for _, a in ipairs(c.n) do Plan.TakeAnswer(a.w, a.id, key, a.a, a.t) end
    lastQ[key] = c.q
    changed()
    return true
end

local function pass(key, c, done)
    publish("guest", { k = key, r = c.r, n = c.n, q = c.q, done = done or nil })
end

-- From the guest itself: over the group, or whispered to an officer.
function Guest.OnState(d, sender, channel)
    local key = AmazingHub:LocalMemberKey(sender)
    local c = Guest.Clean(d)
    if not c or not stranger(key) then return false end
    if channel == "WHISPER" and not officer() then return false end
    local t, f = now(), forwarded[key]
    if f and t - f.t < Guest.FORWARD_GAP and f.q == c.q then return false end
    for i = #forwards, 1, -1 do if t - forwards[i] > 300 then table.remove(forwards, i) end end
    if #forwards >= Guest.FORWARD_MAX then return false end
    peer[key] = sender
    local function go()
        pendingForward[key] = nil
        local g = forwarded[key]
        if g and g.q == c.q and now() - g.t < Guest.FORWARD_GAP then return end   -- somebody else was faster
        forwarded[key] = { q = c.q, t = now() }
        forwards[#forwards + 1] = now()
        if Guest.Take(key, c, short(sender)) then
            pass(key, c, true)          -- this officer answers
            Guest.Reply(key, c.q)
        else
            pass(key, c)
        end
    end
    if channel == "WHISPER" or not Compat.After then go(); return true end
    if pendingForward[key] then return true end
    pendingForward[key] = true
    -- officers in the group first, so that the answer takes no detour
    Compat.After(officer() and rand(0, 1) or rand(2, 6), function() AmazingHub:SafeCall(go) end)
    return true
end

-- org/guest over GUILD: passed on by a member.
Org.Handlers.guest = function(env, sender)
    local d = env.data
    if is() or type(d) ~= "table" or type(d.k) ~= "string" or #d.k > 80 then return end
    local key = AmazingHub:LocalMemberKey(d.k)
    local c = Guest.Clean(d)
    if not c or not stranger(key) then return end
    forwarded[key] = { q = c.q, t = now() }
    if not Guest.Take(key, c, short(sender)) or d.done or pendingReply[key] or not Compat.After then return end
    pendingReply[key] = c.q
    Compat.After(rand(2, 10), function()
        local q = pendingReply[key]
        pendingReply[key] = nil
        if q then
            publish("guestok", { k = key, q = q })   -- officers: the others stand down
            AmazingHub:SafeCall(Guest.Reply, key, q)
        end
    end)
end
Org.Handlers.guestok = function(env)
    local d = env.data
    if type(d) == "table" and type(d.k) == "string" then pendingReply[AmazingHub:LocalMemberKey(d.k)] = nil end
end
do
    local SS = AmazingHub.SyncService
    local m = SS and type(SS.MEMBER_ACTIONS) == "table" and SS.MEMBER_ACTIONS.org
    if m then m.guest = true end
end

-- Accepting a guest and publishing a week tell the guests concerned at once.
local setGuest = Org.SetGuest
function Org.SetGuest(key, on)
    local doc, why = setGuest(key, on)
    if doc then Guest.Push(key) end
    return doc, why
end
local publishPlan = Plan.Publish
function Plan.Publish(plan)
    local doc, why = publishPlan(plan)
    if doc then
        local n = 0
        for key in pairs(Org.Guests()) do
            if n >= 20 then break end
            if stranger(key) and Guest.Push(key) then n = n + 1 end
        end
    end
    return doc, why
end

-- Officers: the points of the guests in the group, into the group, when they changed. One officer speaks: the group's
-- leader or the loot master. Again for all of them every 5 min, for somebody who reloaded.
local toldPts, toldAll = {}, -1e9
function Guest.TellPoints()
    local P, LM = AmazingHub.Points, AmazingHub.LootMaster
    if is() or not officer() or not (P and P.Get and Compat.GroupRoster) then return 0 end
    if not (IsInGroup and IsInGroup()) then toldPts = {}; return 0 end
    local lead = type(UnitIsGroupLeader) == "function" and UnitIsGroupLeader("player")
    if not lead and not (LM and LM.IsMasterLooter and LM:IsMasterLooter()) then return 0 end
    local all = now() - toldAll >= Guest.GROUP_GAP
    local out, n = {}, 0
    for key in pairs((Compat.GroupRoster())) do
        if key:sub(1, 1) ~= "~" and stranger(key) and n < Guest.POINTS_MAX then
            local pts = P:Get(key)
            if type(pts) == "number" and (all or toldPts[key] ~= pts) then
                out[short(key)], toldPts[key], n = pts, pts, n + 1
            end
        end
    end
    if n == 0 then return 0 end
    if all then toldAll = now() end
    Guest.ToGroup({ a = "p", p = out })
    return n
end
if AmazingHub.Points and AmazingHub.Points.ApplyEntry then
    local apply, soonPts = AmazingHub.Points.ApplyEntry, false
    function AmazingHub.Points:ApplyEntry(...)
        local a = apply(self, ...)
        if not soonPts and Compat.After and officer() then
            soonPts = true
            Compat.After(2, function() soonPts = false; AmazingHub:SafeCall(Guest.TellPoints) end)
        end
        return a
    end
end

-- A guest hears its own points. Only shown, never spent: the officers' clients decide.
function Guest.OnPoints(d)
    local db, key, me = Guest.DB(), Org.MyKey(), Compat.PlayerName()
    if not (db and key and me and type(d.p) == "table") then return false end
    local pts = d.p[me] or d.p[me:match("^%S+")]   -- an officer's client may know the first name only
    if not (type(pts) == "number" and pts == pts and math.abs(pts) < 100000) then return false end
    local i = db.info[key]
    if type(i) ~= "table" then i = { acc = false }; db.info[key] = i end
    i.pts, i.t = pts, now()
    changed()
    return true
end

-- Tests only.
function Guest._Reset()
    toldPts, toldAll = {}, -1e9
    lastGroup, groupQ, lastWhisper, turn, pausedTill, okQ, okAt, soon = -1e9, nil, -1e9, 0, 0, nil, -1e9, false
    lastQ, peer, replied, pendingReply, pendingForward, forwarded, forwards, open, openN = {}, {}, {}, {}, {}, {}, {}, {}, 0
end

function Guest.OnAddonMessage(prefix, msg, channel, sender)
    if secret(prefix, msg, channel, sender) or prefix ~= Guest.PREFIX then return end
    if type(msg) ~= "string" or type(sender) ~= "string" then return end
    if channel ~= "PARTY" and channel ~= "RAID" and channel ~= "WHISPER" then return end
    local guest = is()
    local d = Guest.Receive(msg, sender)
    if not d then return end
    if guest then
        -- from the group only its own points; everything else from officers' whispers
        if channel ~= "WHISPER" then
            if d.a == "p" then Guest.OnPoints(d) end
        elseif d.a == "o" then
            Guest.OnReply(d, sender)
        end
    elseif d.a == "s" then
        Guest.OnState(d, sender, channel)
    end
end

-- Member data and the sign-ups in it only from the guild: upstream takes a whispered one from anybody.
local CS = AmazingHub.CommSystem
if CS and CS.HandleBroadcast then
    local base = CS.HandleBroadcast
    function CS:HandleBroadcast(sender, data, channel)
        if channel ~= "GUILD" and not Compat.InOurGuild(sender) then return end
        return base(self, sender, data, channel)
    end
end

----------------------------------------------------------------------
-- The guest's hub: the raid sign-up, their raids, the loot rules
----------------------------------------------------------------------
Guest.TABS = { raids = true, loot = true }

-- object[name] becomes, for a guest, fn; for everybody else it stays what it was.
local function forGuest(object, name, fn)
    local base = type(object) == "table" and object[name]
    if type(base) ~= "function" then return end
    object[name] = function(...)
        if is() then return fn(base, ...) end
        return base(...)
    end
end
local function no() return false end
local function nothing() end

forGuest(UI, "IsFeatureAllowed", function(base, self, def)
    return type(def) == "table" and Guest.TABS[def.id] == true and base(self, def)
end)
forGuest(UI, "AllFeatures", function(base, self, scope)
    local out = {}
    for _, def in ipairs(base(self, scope)) do if Guest.TABS[def.id] then out[#out + 1] = def end end
    return out
end)
forGuest(AmazingHub, "ToggleRoster", function()
    if UI.ToggleMain then UI:ToggleMain() end   -- upstream opens its guild finder for a guildless player
end)
forGuest(AmazingHub, "OpenGuildFinder", function() if UI.OpenWindow then UI:OpenWindow("raids", "organisation") end end)
forGuest(AmazingHub, "IsOfficer", no)
forGuest(AmazingHub, "IsGuildButtonHijacked", no)   -- J is the game's
forGuest(AmazingHub, "MaybeShowOnboarding", nothing)
forGuest(AmazingHub, "ShowOnboarding", nothing)
if AmazingHub.PackTour then   -- its steps wait for tabs a guest does not have
    forGuest(AmazingHub.PackTour, "Start", no)
    forGuest(AmazingHub.PackTour, "MaybeStart", nothing)
end
forGuest(AmazingHub, "RaidSubsHidden", function()
    return { cores = true, raiders = true, signup = true, sessions = true, audit = true, raidtools = true }
end)
forGuest(AmazingHub, "LootHidden", function(base, key)
    if key == "sub:accounts" or key == "sub:history" or key == "sub:items" or key == "sub:lists" then return true end
    return base(key)   -- Rules stay: the Loot tab falls back to them
end)

-- The window always falls back to Now, which a guest does not have: to Raids instead. No search field.
if UI and UI.GetMainWindow then
    local get, done = UI.GetMainWindow, false
    function UI:GetMainWindow(...)
        local w = get(self, ...)
        if w and not done then
            done = true
            forGuest(w, "SetActiveTab", function(base, self2, key, byUser)
                if not Guest.TABS[key] then key = "raids" end
                return base(self2, key, byUser)
            end)
            if is() then
                if w.packSearchBox and w.packSearchBox.Hide then w.packSearchBox:Hide() end
                if w.UpdateTabVisibility then AmazingHub:SafeCall(w.UpdateTabVisibility, w) end
            end
        end
        return w
    end
end

----------------------------------------------------------------------
-- Events
----------------------------------------------------------------------
if type(CreateFrame) == "function" then
    if Compat.RegisterAddonPrefix then Compat.RegisterAddonPrefix(Guest.PREFIX) end
    local f = CreateFrame("Frame")
    Guest.frame = f
    for _, e in ipairs({ "CHAT_MSG_ADDON", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE" }) do
        if Compat.RegisterEvent then Compat.RegisterEvent(f, e) else f:RegisterEvent(e) end
    end
    local ticking = false
    f:SetScript("OnEvent", function(_, event, ...)
        if event == "CHAT_MSG_ADDON" then
            AmazingHub:SafeCall(Guest.OnAddonMessage, ...)
        elseif event == "PLAYER_ENTERING_WORLD" then
            if not ticking and C_Timer and C_Timer.NewTicker then
                ticking = true
                C_Timer.NewTicker(Guest.TICK, function()
                    AmazingHub:SafeCall(Guest.Tick)
                    AmazingHub:SafeCall(Guest.TellPoints)
                end)
            end
        elseif event == "PLAYER_GUILD_UPDATE" then
            local w = AmazingHub.RosterFrame
            if w and w.packSearchBox and w.packSearchBox.SetShown then w.packSearchBox:SetShown(not is()) end
            if w and w.UpdateTabVisibility then AmazingHub:SafeCall(w.UpdateTabVisibility, w) end
        elseif is() then
            Guest.Soon()   -- a new group
        end
    end)
end

return Guest
