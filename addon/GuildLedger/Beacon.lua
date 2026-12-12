-- Beacon: members tell the guild's collectors that an addon error happened (admin's wish, 2026-11-30; decision D5;
-- docs/dev/archive/compat-instructions.md 12; message kind E, budget in shared/schema.md 5, storage in section 9).
--
-- What goes out, and only this: the error's signature (8 hex, the same on every client for the same error), the
-- feature (a short word such as "Minimap" or "GL.timer"), the pack version, a hash of the loaded addon list, and up
-- to three other addons' folder names found in the error's stack. No message text, no names, no chat.
--
-- Budget: at most MAX_SESSION reports per session; each a random DELAY_MIN..DELAY_MAX seconds after the error
-- (so a guild-wide error does not send 600 messages at once); never during a boss-fight chat lock (Comms holds
-- them); not at all when SUPPRESS_AT other members already reported the same signature today (every client hears
-- every report). BULK priority: chat relay and map traffic go first.
--
-- Collectors keep each report (signature, feature, version, addon-set hash, other addons, a hash of the sender:
-- counts members without naming them) in guilds[clubId].beacons; the companion uploads them, the bot counts them
-- in #gl-ops ("signature X: 14 members, 13 of them with addon Y").

local _, ns = ...
local C = ns.Compat
local S = ns.Store
local Comms = ns.Comms
local M = ns.Module("Beacon")
ns.Beacon = M

M.MAX_SESSION = 3
M.DELAY_MIN, M.DELAY_MAX = 60, 300
M.SUPPRESS_AT = 5
local SEP = "\t"

local sent, queued = {}, 0        -- signatures reported this session
local heard = {}                  -- [sig] = { [senderHash] = true }, today
local heardDay
local stats = { reported = 0, suppressed = 0, heard = 0, kept = 0 }
M.stats = stats

local function day() return math.floor(C.Now() / 86400) end

local function clean(word, max, pattern)
    if type(word) ~= "string" or C.IsSecret(word) or word == "" or #word > max then return nil end
    if not word:match(pattern) then return nil end
    return word
end

local function cleanSig(sig) return clean(sig, 8, "^%x%x%x%x%x%x%x%x$") end
local function cleanFeature(f) return clean(f, 24, "^[%w_%.%-]+$") end
local function cleanAddon(a) return clean(a, 32, "^[%w_%.%-!]+$") end

local function setHash()
    return ns.Hash(table.concat(C.LoadedAddons(), ","))
end

local function senderHash(sender)
    return ns.Hash(string.lower(tostring(sender or "")))
end

local function resetDay()
    if heardDay ~= day() then heard, heardDay = {}, day() end
end

-- How many members reported `sig` today (as this client heard it).
function M.Heard(sig)
    resetDay()
    local n = 0
    for _ in pairs(heard[sig] or {}) do n = n + 1 end
    return n
end

-- An error this client caught (its own, or the hub's through GuildLedgerAPI.ReportError). True when it is queued.
function M.Report(sig, feature, foreign)
    sig, feature = cleanSig(sig), cleanFeature(feature) or "unknown"
    if not sig or sent[sig] or queued >= M.MAX_SESSION then return false end
    local others = {}
    for _, a in ipairs(type(foreign) == "table" and foreign or {}) do
        local ok = cleanAddon(a)
        if ok and #others < 3 then others[#others + 1] = ok end
    end
    sent[sig] = true
    queued = queued + 1
    local delay = M.DELAY_MIN + math.random() * (M.DELAY_MAX - M.DELAY_MIN)
    C.After(delay, function()
        if M.Heard(sig) >= M.SUPPRESS_AT then
            stats.suppressed = stats.suppressed + 1
            return
        end
        stats.reported = stats.reported + 1
        Comms.Send(table.concat({ "E", sig, feature, tostring(S.VERSION), setHash(), table.concat(others, ",") }, SEP),
            Comms.BULK)
    end)
    return true
end

-- A report heard on the guild channel (also our own: a collector keeps its own errors the same way).
function M.Receive(sender, text)
    local sig, feature, ver, set, others = text:match("^E\t(%x+)\t([^\t]+)\t([^\t]+)\t(%x+)\t?(.*)$")
    sig, feature = cleanSig(sig), cleanFeature(feature)
    ver = clean(ver, 16, "^[%w%.%-]+$")
    set = clean(set, 8, "^%x%x%x%x%x%x%x%x$")
    if not (sig and feature and ver and set) then return end
    local list = {}
    for a in (others or ""):gmatch("[^,]+") do
        local ok = cleanAddon(a)
        if ok and #list < 3 then list[#list + 1] = ok end
    end
    local who = senderHash(sender)
    resetDay()
    heard[sig] = heard[sig] or {}
    if not heard[sig][who] then
        heard[sig][who] = true
        stats.heard = stats.heard + 1
    end
    if not S.IsCollector() then return end
    local cid = ns.Chat and ns.Chat.Club and ns.Chat.Club()
    if not cid then return end
    local now = C.Now()
    if S.AddBeacon(cid, { id = sig .. "|" .. who .. "|" .. day(), t = now, sig = sig, f = feature, v = ver, s = set,
        x = table.concat(list, ","), w = who }) then
        stats.kept = stats.kept + 1
    end
end

function M.HeardCount()
    local n = 0
    for _ in pairs(heard) do n = n + 1 end
    return n
end

Comms.Handle("E", function(sender, text) M.Receive(sender, text) end)

function M.StatusLines()
    if stats.reported + stats.heard + stats.suppressed == 0 then return {} end
    return { string.format("Addon error reports: sent %d, heard %d from members%s.", stats.reported, stats.heard,
        S.IsCollector() and string.format(", kept %d for the Discord report", stats.kept) or "") }
end
