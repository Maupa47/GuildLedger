-- Key (0.16.0, admin 2026-12-29): the matching key. "/gl link CODE" answers with a key that the player enters in
-- Discord; the bot then links the character at once, without waiting for a collector's /reload.
--   J id secret t   the weekly guild key: made by a collector, passed on by whoever has it
--   I t             "has anybody a guild key newer than t?" (0 = I have none)
-- matching key = the first 8 letters of SHA-256(secret, code, character name). The bot knows the secret from a
-- collector's upload and calculates the same (bot: community/instant.py). The secret is never in the download, so only
-- somebody who has been online in the guild with the addon can make a key. It proves the guild, not the character: the
-- bot therefore never replaces a link with it, never links an officer's character with it, and the request itself
-- still travels through a collector (Link.lua), which proves the character.

local _, ns = ...
local C, S = ns.Compat, ns.Store
local Comms = ns.Comms
local M = ns.Module("Key")
ns.Key = M

local SEP = Comms.SEP
local NEW_AFTER = 7 * 86400 -- s: a collector makes a new guild key when the newest is older
local KEY_LIFE = 28 * 86400 -- s: the bot takes keys made with a guild key up to this age
local KEEP = 4 -- guild keys kept
local ASK_DELAY, ASK_SPREAD = 30, 60 -- s after login
local ASK_EVERY = 900 -- s: again while there is no key at all
local CODE_CHECK, CODE_ASK = 10, 180 -- s: somebody typed a code and has no key yet: look, and ask again
local ASK_QUIET = 30 -- s: not when somebody else just asked (the answer is for everybody)
local MAKE_DELAY = 150 -- s after login: by then the others have answered
local SHARE_DELAY = 100 -- s after login: a key made in the last session goes out
local ANSWER_MIN, ANSWER_SPREAD = 1, 8 -- s random wait before answering
local ANSWER_QUIET = 60 -- s: not when the same key was just sent
local TAKE_MAX = 6 -- new guild keys taken per session (nobody can flood the list)
local CODE_LIFE = 1800 -- s: a link code works this long
local ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789" -- as the link codes (no I, O, 0, 1)

---------------------------------------------------------------------------------------------------
-- SHA-256 in plain arithmetic (no bit library is measured on this client)
---------------------------------------------------------------------------------------------------

local K = {
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}
local START = { 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19 }
local WORD = 4294967296
local floor = math.floor

local XOR, AND = {}, {} -- [a * 16 + b] for two 4-bit numbers
for a = 0, 15 do
    for b = 0, 15 do
        local x, n, p = 0, 0, 1
        for bit = 0, 3 do
            local i, j = floor(a / 2 ^ bit) % 2, floor(b / 2 ^ bit) % 2
            if i ~= j then x = x + p end
            if i + j == 2 then n = n + p end
            p = p * 2
        end
        XOR[a * 16 + b], AND[a * 16 + b] = x, n
    end
end

local function combine(t, a, b)
    local out, p = 0, 1
    for _ = 1, 8 do
        local i, j = a % 16, b % 16
        out = out + t[i * 16 + j] * p
        a, b, p = (a - i) / 16, (b - j) / 16, p * 16
    end
    return out
end

local function xor3(a, b, c) return combine(XOR, combine(XOR, a, b), c) end
local function shift(x, n) return floor(x / 2 ^ n) end
local function rotate(x, n) return shift(x, n) + (x % 2 ^ n) * 2 ^ (32 - n) end

-- The 32 bytes of SHA-256(text), as numbers.
function M.Sha256(text)
    local bits = #text * 8
    text = text .. "\128" .. ("\0"):rep((55 - #text) % 64) .. "\0\0\0\0"
        .. string.char(shift(bits, 24) % 256, shift(bits, 16) % 256, shift(bits, 8) % 256, bits % 256)
    local h = { unpack(START) }
    for block = 1, #text, 64 do
        local w = {}
        for i = 1, 16 do
            local a, b, c, d = text:byte(block + i * 4 - 4, block + i * 4 - 1)
            w[i] = ((a * 256 + b) * 256 + c) * 256 + d
        end
        for i = 17, 64 do
            local x, y = w[i - 15], w[i - 2]
            w[i] = (w[i - 16] + xor3(rotate(x, 7), rotate(x, 18), shift(x, 3)) + w[i - 7]
                + xor3(rotate(y, 17), rotate(y, 19), shift(y, 10))) % WORD
        end
        local a, b, c, d, e, f, g, hh = unpack(h)
        for i = 1, 64 do
            local choose = combine(XOR, g, combine(AND, e, combine(XOR, f, g)))
            local t1 = hh + xor3(rotate(e, 6), rotate(e, 11), rotate(e, 25)) + choose + K[i] + w[i]
            local major = combine(XOR, combine(AND, a, combine(XOR, b, c)), combine(AND, b, c))
            local t2 = xor3(rotate(a, 2), rotate(a, 13), rotate(a, 22)) + major
            hh, g, f, e, d, c, b, a = g, f, e, (d + t1) % WORD, c, b, a, (t1 + t2) % WORD
        end
        for i, v in ipairs({ a, b, c, d, e, f, g, hh }) do h[i] = (h[i] + v) % WORD end
    end
    local out = {}
    for _, v in ipairs(h) do
        for s = 24, 0, -8 do out[#out + 1] = shift(v, s) % 256 end
    end
    return out
end

local function letters(bytes, n)
    local out = {}
    for i = 1, n do
        local k = bytes[i] % 32 + 1
        out[i] = ALPHABET:sub(k, k)
    end
    return table.concat(out)
end

-- The matching key, "ABCD-EFGH". A surname may be written with a space or a hyphen: always a space here.
function M.Calculate(secret, code, name)
    local key = letters(M.Sha256(table.concat({ "gl1", secret, code, (name:gsub("-", " ")) }, "|")), 8)
    return key:sub(1, 4) .. "-" .. key:sub(5)
end

---------------------------------------------------------------------------------------------------
-- The guild keys this client holds: guilds[..].linkKeys = { { id, s, t, fresh? }, ... }
---------------------------------------------------------------------------------------------------

local askedAt = -1e9 -- GetTime() of the last question heard or sent
local sentAt = {} -- [id] = GetTime(): somebody just sent this key
local taken = 0
local toShare -- a key of ours that reached the file in the last session

local function club()
    if ns.Chat and ns.Chat.Club then return ns.Chat.Club() end
end

local function random(n)
    local bytes = {}
    for i = 1, n do bytes[i] = math.random(0, 31) end
    return letters(bytes, n)
end

local function inTime(t)
    local age = C.Now() - t
    return age >= -60 and age <= KEY_LIFE
end

-- The newest key in use; a fresh one (made this session, not on the disk yet: the bot cannot know it) does not count.
local function newest(cid)
    local best, fresh
    for _, k in ipairs(S.LinkKeys(cid)) do
        if k.fresh then fresh = k
        elseif inTime(k.t) and (not best or k.t > best.t) then best = k end
    end
    return best, fresh
end

-- A collector's upload brings the key to the bot, as a row among the link requests.
local function forTheBot(cid, k)
    S.AddLink(cid, { id = "key|" .. k.id, t = k.t, k = "key", code = k.s, tag = k.id, n = C.PlayerName() or "?" })
end

local function share(k)
    Comms.Queue({ msgs = { table.concat({ "J", k.id, k.s, string.format("%.0f", k.t) }, SEP) }, prio = Comms.NORMAL,
        skip = function() return C.Clock() - (sentAt[k.id] or -1e9) < ANSWER_QUIET end })
end

local function ask(prio)
    local cid = club()
    if not cid then return end
    local k = newest(cid)
    askedAt = C.Clock()
    Comms.Send("I" .. SEP .. string.format("%.0f", k and k.t or 0), prio)
end

---------------------------------------------------------------------------------------------------
-- The matching key for "/gl link CODE"
---------------------------------------------------------------------------------------------------

-- For the character that is logged in; nil without a guild key (then everybody online is asked for it).
function M.For(code)
    local cid = club()
    local name = C.PlayerFullName() or C.PlayerName()
    if not cid or not name then return nil end
    local k = newest(cid)
    if not k then
        ask(Comms.HIGH)
        return nil
    end
    return M.Calculate(k.s, code, name)
end

-- Whoever typed a code before the guild key was here gets the matching key when it comes (the answer to their command).
local function lateAnswer()
    if not club() then return end
    local p = S.LinkState().pending
    local name = C.PlayerFullName() or C.PlayerName()
    if not p or p.key or p.acked or C.Now() - p.at > CODE_LIFE or not name or not p.n then return end
    if not Comms.SameName(p.n, name) then return end
    if not newest(club()) and C.Clock() - askedAt < CODE_ASK then return end
    p.key = M.For(p.code)
    if p.key then ns.Print(M.Text(p.key)) end
end

function M.Text(key)
    return "your matching key is |cffffd100" .. key .. "|r. Enter it in Discord: press \"Enter matching key\" under"
        .. " your code, or send it to the bot as a private message. You are linked at once."
end

---------------------------------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------------------------------

Comms.Handle("I", function(_, text, me)
    if me then return end
    askedAt = C.Clock()
    local cid, t = club(), tonumber(text:match("^I\t(%d+)$"))
    if not cid or not t then return end
    local k = newest(cid)
    if not k or k.t <= t then return end
    C.After(ANSWER_MIN + math.random() * ANSWER_SPREAD, function() ns.Safe("Key.answer", share, k) end)
end)

Comms.Handle("J", function(_, text, me)
    local id, secret, t = text:match("^J\t(%w+)\t(%w+)\t(%d+)$")
    t = tonumber(t)
    if not id or #id ~= 6 or #secret ~= 20 or not inTime(t) then return end
    sentAt[id] = C.Clock()
    local cid = club()
    if me or not cid or taken >= TAKE_MAX then return end
    if not S.AddLinkKey(cid, { id = id, s = secret, t = t }, KEEP) then return end
    taken = taken + 1
    if S.IsCollector() then forTheBot(cid, { id = id, s = secret, t = t }) end
    lateAnswer()
end)

---------------------------------------------------------------------------------------------------
-- Startup, status
---------------------------------------------------------------------------------------------------

local function askIfOld()
    local cid = club()
    if not cid or C.Clock() - askedAt < ASK_QUIET then return end
    local k = newest(cid)
    if not k or C.Now() - k.t > NEW_AFTER then ask(Comms.NORMAL) end
end

-- Collector: a new guild key when the newest is a week old. It is handed out after the next /reload or login: only
-- then is it in the file from which the companion takes it to the bot.
local function make()
    local cid = club()
    if not cid or not S.IsCollector() then return end
    local k, fresh = newest(cid)
    if fresh or (k and C.Now() - k.t <= NEW_AFTER) then return end
    local new = { id = random(6), s = random(20), t = C.Now(), fresh = true }
    if S.AddLinkKey(cid, new, KEEP) then forTheBot(cid, new) end
end

function M.OnInit()
    if not C.HasComm then return end
    for cid in pairs(S.DB().guilds) do
        for _, k in ipairs(S.LinkKeys(cid)) do
            if k.fresh then k.fresh, toShare = nil, k end
        end
    end
    C.After(ASK_DELAY + math.random() * ASK_SPREAD, function() ns.Safe("Key.ask", askIfOld) end)
    C.After(MAKE_DELAY, function() ns.Safe("Key.make", make) end)
    C.After(SHARE_DELAY, function()
        ns.Safe("Key.share", function()
            if toShare and club() then share(toShare) end
        end)
    end)
    C.Ticker(CODE_CHECK, function() ns.Safe("Key.late", lateAnswer) end)
    C.Ticker(ASK_EVERY, function()
        ns.Safe("Key.ask", function()
            if club() and not newest(club()) then askIfOld() end
            make()
        end)
    end)
end

function M.StatusLine()
    local k = club() and newest(club())
    return k and "Weekly guild key: here, from " .. ns.When(k.t) .. "."
        or "Weekly guild key: not here yet (it comes from a guild member who has it)."
end
