-- Link (docs/dev/archive/PACK_PLAN.md section 10): tie characters to a Discord user. Addons have no network, so a link
-- request travels: member's addon -> guild addon channel -> any online collector -> SavedVariables ->
-- companion -> #gl-ingest -> bot, which asks the Discord user to confirm. Only that confirmation links.
--   L code tag   member: "/gl link CODE" was typed (re-sent every 3 min until acknowledged, 30 min at most)
--   Y code       collector: "recorded" (acknowledged means recorded, not linked)
--   A tag        member: once per session on any character of an account that requested a link (alts)
--   K code tag t name   kept request (0.15.0): name typed the code at t while no collector was online. Everybody who
--                hears an L keeps it (guilds[..].linkKeep) until a collector's Y, KEEP_FOR at most; when a collector
--                says hello, the member who typed it passes it on, or one of those who heard it. The bot checks t,
--                the time it was typed, against the code's lifetime, so a late delivery is still in time.
--                The game vouches for the sender of an L, but not for the name inside a K: a K from somebody else
--                is taken only for a guild member below officer rank. An officer's own client delivers its own.
-- tag: a random identifier generated once per account (not a secret; it groups an account's characters).

local _, ns = ...
local C, S = ns.Compat, ns.Store
local Comms = ns.Comms
local M = ns.Module("Link")
ns.Link = M

local SEP = Comms.SEP
local CODE_TTL = 1800
local RESEND_EVERY = 180
local ALT_DELAY = 45 -- s after login
local KEEP_FOR = 7 * 86400 -- s: how long a request waits for a collector, with its member and with those who heard it
local KEEP_SINCE = "0.15.0" -- collectors from this version on understand K
local PASS_MIN, PASS_SPREAD = 3, 30 -- s after a collector's hello: whoever kept a request waits a random time in this
local PASS_GAP = 600 -- s: a kept request somebody just passed on is not sent again before this
local OWN_GAP = 60 -- s between two K for the member's own request
local OFFICER_RANK = 3 -- ranks 0 to 3 are officers (DECISIONS 2026-12-10)
local ACK_GAP = 60 -- s: a collector acknowledges the same code at most this often
local ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789" -- no I, O, 0, 1 (the bot uses the same)
local CODE_PATTERN = "^[ABCDEFGHJKLMNPQRSTUVWXYZ23456789]+$"

local lastSent = -1e9
local altSent = false
local ackedAt = {} -- collector: [code] = GetTime()
local passedAt = {} -- [code] = GetTime(): somebody passed this kept request on
local passing = {} -- [code] = true: ours is waiting for its turn
local ownPassedAt = -1e9
local stats = { passedOn = 0, alts = 0 }
-- Link requests this collector recorded since its file was last saved (G3, 0.7.0): they reach Discord only after
-- the next /reload or logout, so the collector is told once and the hub's Ledger tab offers "Send now".
local queue = {} -- { n = sender, k = "link"|"alt", t = time }
local told = false

local function queued(sender, kind)
    queue[#queue + 1] = { n = sender, k = kind, t = C.Now() }
    if not told then
        told = true
        ns.Notice("a guild member's Discord link request is waiting in your data file. /gl flush (or the hub's"
            .. " Ledger tab: Send now) passes it on now; otherwise it goes with your next /reload or logout.")
    end
end

local function club()
    if ns.Chat and ns.Chat.Club then return ns.Chat.Club() end
end

local function newTag()
    local t = {}
    for i = 1, 10 do
        local k = math.random(1, #ALPHABET)
        t[i] = ALPHABET:sub(k, k)
    end
    return table.concat(t)
end

local function state()
    local st = S.LinkState()
    if not st.tag then st.tag = newTag() end
    return st
end
M.State = state

local function validCode(code)
    return type(code) == "string" and #code == 8 and code:match(CODE_PATTERN) ~= nil
end

local function guidOf(sender)
    local cid = club()
    if not cid then return nil end
    for guid, m in pairs(S.Guild(cid).roster or {}) do
        if m.n and (sender == m.n or sender:sub(1, #m.n + 1) == m.n .. "-") then return guid end
    end
end

local function recent(t)
    local age = C.Now() - t
    return age <= KEEP_FOR and age >= -60
end

---------------------------------------------------------------------------------------------------
-- Member side
---------------------------------------------------------------------------------------------------

local function sendPending()
    local st = state()
    local p = st.pending
    if not p or p.acked or C.Now() - p.at > CODE_TTL then return end
    if C.Clock() - lastSent < RESEND_EVERY then return end
    lastSent = C.Clock()
    Comms.Send(table.concat({ "L", p.code, st.tag }, SEP), Comms.HIGH)
end

-- Takes a code from Discord's /link; returns ok, message (printed by /gl link, shown by the hub's Ledger tab).
function M.Submit(code)
    code = type(code) == "string" and code:gsub("%s", ""):upper() or ""
    if not validCode(code) then
        return false, "that is not a link code. In Discord, use /link: it shows an 8-character code; then type"
            .. " /gl link CODE here."
    end
    if not C.HasComm then
        return false, "linking is not available in this game version"
    end
    local st = state()
    st.pending = { code = code, at = C.Now(), n = C.PlayerFullName() or C.PlayerName() }
    lastSent, ownPassedAt = -1e9, -1e9
    sendPending()
    st.pending.key = ns.Key.For(code)
    if st.pending.key then
        return true, ns.Key.Text(st.pending.key) .. " (If that does not work: the code is also on its way to an"
            .. " officer's collector, and Discord then asks you to confirm.)"
    end
    if S.IsCollector() then
        return true, "link code sent. This PC is a collector: it goes to Discord with your next /reload or logout,"
            .. " then Discord asks you to confirm."
    end
    return true, "link code sent. You are done here: if no officer is online now, your game and the guild members"
        .. " online keep it and pass it on later. Then Discord asks you to confirm (check your Discord messages)."
end

function M.Request(code)
    local _, msg = M.Submit(code)
    ns.Print(msg)
end

Comms.Handle("Y", function(_, text, me)
    if me then return end
    local code = text:match("^Y\t(%S+)$")
    if code and club() then S.DropKeptLink(club(), code) end
    local p = state().pending
    if not p or code ~= p.code or p.acked then return end
    p.acked = true
    state().requested = true
    ns.Notice("a collector received your link code. Confirm it in Discord to finish linking.")
end)

---------------------------------------------------------------------------------------------------
-- Keeping requests while no collector is online (0.15.0)
---------------------------------------------------------------------------------------------------

local function keptMessage(code, tag, t, name)
    return table.concat({ "K", code, tag, string.format("%.0f", t), name }, SEP)
end

local function passOwn()
    local st = state()
    local p = st.pending
    if not p or p.acked or not p.n or not recent(p.at) or C.Clock() - ownPassedAt < OWN_GAP then return end
    ownPassedAt = C.Clock()
    Comms.Queue({ msgs = { keptMessage(p.code, st.tag, p.at, p.n) }, prio = Comms.HIGH,
        skip = function() return p.acked end })
end

local function passKept(row)
    if passing[row.code] then return end
    passing[row.code] = true
    local function done() passing[row.code] = nil end
    local function skip()
        local cid = club()
        return not cid or not S.HasKeptLink(cid, row.code)
            or C.Clock() - (passedAt[row.code] or -1e9) < PASS_GAP
    end
    C.After(PASS_MIN + math.random() * PASS_SPREAD, function()
        ns.Safe("Link.pass", function()
            if skip() then done() return end
            Comms.Queue({ msgs = { keptMessage(row.code, row.tag, row.t, row.n) }, prio = Comms.NORMAL, skip = skip,
                onSent = function()
                    passedAt[row.code] = C.Clock()
                    done()
                end, onDrop = done })
        end)
    end)
end

-- Relay.lua: a collector said hello.
function M.CollectorHeard(version)
    local cid = club()
    if not cid or ns.Relay.older(version, KEEP_SINCE) then return end
    passOwn()
    if S.IsCollector() then return end
    for _, row in ipairs(S.KeptLinks(cid, C.Now() - KEEP_FOR)) do passKept(row) end
end

---------------------------------------------------------------------------------------------------
-- Collector side
---------------------------------------------------------------------------------------------------

-- by: who passed it on, when that was not the member who typed the code. Such a row has its own id ("kept|"): the bot
-- lets only the character's own game replace an instant link (Key.lua).
local function record(cid, code, tag, t, name, guid, by)
    local own = "link|" .. code .. "|" .. name
    local id = by and "kept|" .. code .. "|" .. name or own
    if not (by and S.HasLink(cid, own)) and S.AddLink(cid, { id = id, t = t, k = "link", code = code, tag = tag,
        n = name, g = guid, by = by }) then
        stats.passedOn = stats.passedOn + 1
        queued(name, "link")
    end
    if C.Clock() - (ackedAt[code] or -1e9) >= ACK_GAP then
        ackedAt[code] = C.Clock()
        Comms.Send("Y" .. SEP .. code, Comms.HIGH)
    end
end

Comms.Handle("L", function(sender, text, me)
    local cid = club()
    local code, tag = text:match("^L\t(%S+)\t(%S+)$")
    if not cid or not validCode(code) or not tag or #tag > 20 then return end
    if me then
        local p = state().pending
        if not p or p.code ~= code then return end
        p.n = sender -- the name as every other client sees it
        if not S.IsCollector() then return end
        p.acked = true -- a collector records its own request too
        state().requested = true
    end
    if S.IsCollector() then
        record(cid, code, tag, C.Now(), sender, guidOf(sender))
    else
        S.KeepLink(cid, { code = code, tag = tag, t = C.Now(), n = sender })
    end
end)

Comms.Handle("K", function(sender, text, me)
    if me then return end
    local cid = club()
    local code, tag, t, name = text:match("^K\t(%S+)\t(%S+)\t(%d+)\t([^\t]+)$")
    t = tonumber(t)
    if not cid or not validCode(code) or #tag > 20 or #name > 100 or not t or not recent(t) then return end
    if not S.IsCollector() then
        passedAt[code] = C.Clock()
        return
    end
    if Comms.SameName(sender, name) then
        record(cid, code, tag, t, sender, guidOf(sender))
        return
    end
    local guid = guidOf(name)
    local member = guid and S.Guild(cid).roster[guid]
    if not member or type(member.r) ~= "number" or member.r <= OFFICER_RANK then
        ns.Debug("link: a request kept for " .. name .. " was not taken from " .. sender)
        return
    end
    record(cid, code, tag, t, name, guid, sender)
end)

Comms.Handle("A", function(sender, text, me)
    if me or not S.IsCollector() then return end
    local cid = club()
    local tag = text:match("^A\t(%S+)$")
    if not cid or not tag or #tag > 20 then return end
    local now = C.Now()
    if S.AddLink(cid, { id = "alt|" .. tag .. "|" .. sender .. "|" .. math.floor(now / 86400), t = now, k = "alt",
        tag = tag, n = sender, g = guidOf(sender) }) then
        stats.alts = stats.alts + 1
        queued(sender, "alt")
    end
end)

---------------------------------------------------------------------------------------------------
-- Startup, status
---------------------------------------------------------------------------------------------------

function M.OnInit()
    if not C.HasComm then return end
    state()
    C.Ticker(10, function() ns.Safe("Link.resend", sendPending) end)
    C.After(ALT_DELAY, function()
        ns.Safe("Link.alt", function()
            local st = state()
            if st.requested and not altSent and club() then
                altSent = true
                Comms.Send("A" .. SEP .. st.tag, Comms.HIGH)
            end
        end)
    end)
end

-- Link requests waiting for the next save (GuildLedgerAPI.GetLinkQueue): a plain copy.
function M.Queue()
    local out = {}
    for i, q in ipairs(queue) do out[i] = { name = q.n, kind = q.k, t = q.t } end
    return out
end

-- Plain copy of the link state (GuildLedgerAPI): no table of ours leaves.
function M.Info()
    local st = state()
    local p = st.pending
    local info = { requested = st.requested and true or false }
    if p then
        info.key = p.key
        info.code, info.sentAt, info.acked = p.code, p.at, p.acked and true or false
        info.expired = (not p.acked) and C.Now() - p.at > KEEP_FOR
    end
    return info
end

function M.Status()
    ns.Head("Discord link")
    if not C.HasComm then
        ns.Line("Not available in this game version.")
        return
    end
    local st = state()
    local p = st.pending
    if p and not p.acked and recent(p.at) then
        ns.Line("Your code " .. p.code .. " was sent " .. ns.When(p.at) .. " and is kept until an officer's collector"
            .. " is online. Nothing more to do.")
    elseif p and p.acked then
        ns.Line("Your code " .. p.code .. " reached a collector. Confirm it in Discord if you have not yet.")
    elseif p then
        ns.Line("Your code " .. p.code .. " expired without reaching a collector. Get a new one with /link in"
            .. " Discord.")
    else
        ns.Line("Not requested. In Discord use /link, then type /gl link CODE here.")
    end
    if p and p.key and not p.acked and C.Now() - p.at <= CODE_TTL then
        ns.Line("Your matching key: " .. p.key .. ". Enter it in Discord, under your code.")
    end
    ns.Line(ns.Key.StatusLine())
    if st.requested then
        ns.Line("Your other characters are offered to your Discord account automatically when you log in.")
    end
    if S.IsCollector() then
        ns.Line(string.format("Link requests passed on since login: %d (alts: %d).", stats.passedOn, stats.alts))
    elseif club() then
        local n = #S.KeptLinks(club(), C.Now() - KEEP_FOR)
        if n > 0 then ns.Line(string.format("Kept for other members until a collector is online: %d.", n)) end
    end
end
