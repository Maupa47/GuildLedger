----------------------------------------------------------------------
-- Amazing Hub - raid organisation, officers correct sign-ups (Amazing Forever Guild Pack 0.13.0; our own file)
--   Admin, 2026-12-16: an officer may change a member's sign-up (when they got it wrong) and take a member out of
--   the sign-up. It is an ordinary sign-up with a newer time and the officer's name in `x`, passed on as officers pass
--   sign-ups on already (domain "org", action "relay", shared/schema.md 5b), so older officers take it too. The
--   member's own hub adopts it, says on "My sign-up" who changed it, and from then on sends the changed one. The newest
--   wins: what the member saves afterwards counts (admin, 2026-12-16), and their Save takes `x` away.
--   A member who was offline comes back with the old one: an officer who holds the change sends it again.
--   A sign-up saved on the guild website (`web`; admin, 2026-12-25) reaches the member's hub the same way (OrgInbox.lua).
--   Guests of other guilds are not changed here: their own client keeps their sign-up (Guest.lua).
--   Screens: Planning's "Edit" and "Remove" (OrgPlanning.lua), the form (OrgPanel.lua). Data: Org.lua.
----------------------------------------------------------------------
local Org = AmazingHub.Org
local Fix = {}
AmazingHub.OrgFix = Fix

Fix.AHEAD = 600          -- a change dated further ahead than this is not adopted
Fix.AGAIN_GAP = 900      -- the same player's change is sent again at most this often (seconds)
Fix.AGAIN_MAX = 3        -- and this many times a session
local resent, waiting = {}, {}

local function now() return type(GetServerTime) == "function" and GetServerTime() or time() end
local function short(key) return type(key) == "string" and (key:match("^([^-]+)") or key) or "?" end
local function officer() return AmazingHub.IsOfficer and AmazingHub:IsOfficer() or false end
local function guest() return AmazingHub.Guest and AmazingHub.Guest.Is and AmazingHub.Guest.Is() or false end

local function send(key, rec, priority)
    local SS = AmazingHub.SyncService
    if not (SS and SS.Publish) then return false end
    local ok = pcall(SS.Publish, SS, "org", "relay", { l = { { k = key, r = rec } } }, { priority = priority })
    return ok
end

-- A changed sign-up of a character of this account: kept as my own and, for the character logged in, sent on.
local function adopt(key, rec)
    local db = Org.DB()
    db.mine[key] = rec
    pcall(Org.Mirror, key, rec)
    local A = AmazingHub.OrgAlts
    if A and A.Even() then Org.Spread(Org.Mine()) elseif key == Org.MyKey() then Org.Spread(rec) end
end
Fix.Adopt = adopt   -- OrgInbox.lua: a sign-up saved on the website

-- The sign-up held for a member whom an officer may change, or nil and why not.
function Fix.Held(key)
    if not officer() or guest() then return nil, "Only officers can do this." end
    local db = Org.DB()
    local e = db and db.signups[key]
    local rec = type(e) == "table" and e.rec
    -- with several characters: what the player's newest record says, also of one never heard itself (OrgAlts.lua)
    if AmazingHub.OrgAlts and db then rec = AmazingHub.OrgAlts.RecOf(db.signups, key) or rec end
    if type(rec) ~= "table" then return nil, "There is no sign-up of this player here." end
    if rec.gc then return nil, "A guest's sign-up is their own: accept or remove the guest instead." end
    return rec
end

local function put(key, rec)
    local me = AmazingHub.Compat and AmazingHub.Compat.PlayerName and AmazingHub.Compat.PlayerName()
    rec.x = short(me)
    local clean, why = Org.Validate(rec)
    if not clean then return nil, "This sign-up cannot be saved (" .. tostring(why) .. ")." end
    Org.Store(key, clean, "relay", clean.x)
    if Org.DB().mine[key] then adopt(key, clean) end   -- the officer's own other character
    send(key, clean, "NORMAL")
    return clean
end

-- Officers: the sign-up of `key` as the form has it. Returns it, or nil and a sentence.
function Fix.Save(key, fields)
    local old, why = Fix.Held(key)
    if not old then return nil, why end
    local rec
    rec, why = Org.Build(fields, key, old, Org.After(old))
    if not rec then return nil, why end
    return put(key, rec)
end

-- Officers: `key` out of the sign-up, and out of this officer's drafts. Returns the record (or nil and a sentence) and
-- the raids already published that still hold the player ({ "Barrow Deeps group 1 (Thu)" }).
function Fix.Remove(key)
    local old, why = Fix.Held(key)
    if not old then return nil, why end
    local rec
    rec, why = put(key, { v = Org.VERSION, at = Org.After(old), off = true })
    if not rec then return nil, why end
    local Plan = AmazingHub.OrgPlan
    return rec, Plan and Plan.TakeFromDrafts and Plan.TakeFromDrafts(key) or {}
end

-- Every client, from Org's onRelay: an officer's change to one of this account's characters. SyncService and the check
-- here make sure the sender is an officer.
function Fix.Take(env, sender)
    local list = type(env.data) == "table" and env.data.l
    local db = Org.DB()
    if type(list) ~= "table" or not db or guest() then return 0 end
    local n = 0
    for i = 1, math.min(#list, Org.RELAY_MAX) do
        local e = list[i]
        if type(e) == "table" and type(e.k) == "string" then
            local key = AmazingHub:LocalMemberKey(e.k)
            waiting[key] = nil   -- another officer sent it: ours stands down
            local rec = Org.Validate(e.r)
            local mine = db.mine[key]
            if rec and Org.FromElsewhere(rec) and rec.at <= now() + Fix.AHEAD and (mine and (mine.at or 0) < rec.at
                or not mine and key == Org.MyKey())
                and AmazingHub.IsOfficerByName and AmazingHub:IsOfficerByName(sender) then
                Org.Store(key, rec, "own", short(key))
                adopt(key, rec)
                n = n + 1
            end
        end
    end
    if n > 0 and Org.OnChanged then pcall(Org.OnChanged) end
    return n
end

-- Officers, from Org.ReceiveOwn: the member still sends the sign-up from before an officer's change, so they missed it.
function Fix.Heard(key, rec)
    local C, db = AmazingHub.Compat or {}, Org.DB()
    local held = db and db.signups[key]
    if not (officer() and C.After and held and Org.FromElsewhere(held.rec) and type(rec.at) == "number" and rec.at < held.rec.at) then
        return false
    end
    local r = resent[key] or { n = 0, at = -1e9 }
    if waiting[key] or r.n >= Fix.AGAIN_MAX or now() - r.at < Fix.AGAIN_GAP then return false end
    waiting[key] = true
    C.After(2 + math.random() * 8, function()
        if not waiting[key] then return end
        waiting[key] = nil
        local e = Org.DB() and Org.DB().signups[key]
        if not (e and Org.FromElsewhere(e.rec)) then return end
        resent[key] = { n = r.n + 1, at = now() }
        send(key, e.rec, "BULK")
    end)
    return true
end

function Fix._Reset() resent, waiting = {}, {} end   -- tests only

return Fix
