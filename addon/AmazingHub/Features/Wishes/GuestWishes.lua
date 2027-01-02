----------------------------------------------------------------------
-- Amazing Hub - wishlists of guests (Amazing Forever Guild Pack; our own file)
-- Admin, 2026-12-31: "also make the wishlist available for guests". A guest (Features/Roster/Guest.lua) who has the pack
-- keeps a list like everybody; it lies with the guest's data and goes to the group they are in, by the guests' own prefix
-- (`a = "w"`, budget: shared/schema.md 5b). Every member's hub in that group keeps it beside the guild's lists
-- (`wishBook.guests`): it is not passed on, not counted in the guild's sync and not uploaded. The two reserves a raid
-- count like a member's (Reserves.lua). A guest is shown nobody else's list.
----------------------------------------------------------------------
local W = AmazingHub.Wishes
if not (W and W.Book) then return end

W.GUEST_GAP = 300          -- seconds between two messages with the same list
W.GUEST_KEEP = 14 * 86400  -- a guest not heard for so long is dropped
W.GUEST_MAX = 100          -- guests' lists kept
W.GUEST_SHEET = 43200      -- reserves in the addon outrank the softres.it sheet for so long after the last one was used up

local CLASSES = { WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true, PRIEST = true, SHAMAN = true,
    MAGE = true, WARLOCK = true, DRUID = true }
local function now() return GetServerTime() end
local function guest() return AmazingHub.Guest ~= nil and AmazingHub.Guest.Is() end

----------------------------------------------------------------------
-- The guest's side
----------------------------------------------------------------------
local told = { t = -1e9, size = 0 }   -- the last list sent into this group: its time, when, and to how many
local function groupSize() return IsInGroup and IsInGroup() and GetNumGroupMembers() or 0 end

-- My list into the group. False when there is none, or no group.
function W.TellGroup()
    local book, key = W.Book(), W.MyKey()
    local rec = guest() and book and key and book.lists[key]
    if not rec or groupSize() == 0 or W.Quiet() then return false end
    local _, class = UnitClass("player")
    if not AmazingHub.Guest.ToGroup({ a = "w", c = class, at = rec.at, w = rec.w, r = rec.r or {} }) then return false end
    told = { at = rec.at, t = now(), size = groupSize() }
    return true
end

-- Every 15 seconds (Guest.lua): a new group hears the list, and so do players who joined since, every GUEST_GAP at most.
function W.GuestTick()
    if not guest() then return false end
    local size, book, key = groupSize(), W.Book(), W.MyKey()
    if size == 0 then told = { t = -1e9, size = 0 } return false end
    told.size = math.min(told.size, size)
    local rec = book and key and book.lists[key]
    if not rec or now() - rec.at < W.SAVE_WAIT then return false end   -- still clicking: W.QueueSend tells it
    if rec.at ~= told.at or size > told.size and now() - told.t >= W.GUEST_GAP then return W.TellGroup() end
    return false
end

----------------------------------------------------------------------
-- The guild's side
----------------------------------------------------------------------
local function kept()
    local book = not guest() and W.Book()
    if not book then return nil end
    if type(book.guests) ~= "table" then book.guests = {} end
    return book.guests
end

-- The guests' lists that count: { [key] = { at, w, r, c = class, t = heard, h = last heard with a reserve } }.
function W.GuestLists()
    local out, roster = {}, AmazingHub.Org.Roster()
    for key, rec in pairs(kept() or {}) do
        if not roster[key] and now() - rec.t < W.GUEST_KEEP then out[key] = rec end
    end
    return out
end

-- A list from the group, always the sender's own. True when it was kept.
function W.TakeGuest(d, sender, channel)
    local lists = channel ~= "WHISPER" and kept()
    local key = AmazingHub:LocalMemberKey(sender)
    if not lists or not AmazingHub.Guest.Stranger(key) or not CLASSES[d.c] then return false end
    local rec, held = W.Clean(d), lists[key]
    if not rec or held and held.at > rec.at then return false end
    if not held then
        local n, oldest = 0, nil
        for k, r in pairs(lists) do
            n = n + 1
            if not oldest or r.t < lists[oldest].t then oldest = k end
        end
        if n >= W.GUEST_MAX then lists[oldest] = nil end
    end
    lists[key] = { at = rec.at, w = rec.w, r = rec.r or {}, c = d.c, t = now(),
        h = rec.r and #rec.r > 0 and now() or held and held.h or nil }
    if not held or held.at ~= rec.at then W.Changed() end
    return true
end

-- Do this guest's reserves come from the addon? Also when the last one was won a moment ago.
function W.GuestReserved(key)
    local rec = W.GuestLists()[key]
    return rec ~= nil and (#rec.r > 0 or rec.h ~= nil and now() - rec.h < W.GUEST_SHEET)
end

-- After a member's login (W.Start): who is no guest any more, or was not heard for long, leaves; and my own list from the
-- time when I was a guest comes along.
function W.GuestStart()
    local lists, live, key = kept(), W.GuestLists(), W.MyKey()
    if not lists or next(AmazingHub.Org.Roster()) == nil then return end
    for k in pairs(lists) do if not live[k] then lists[k] = nil end end
    local old = type(AmazingHubDB) == "table" and type(AmazingHubDB.packGuest) == "table" and AmazingHubDB.packGuest.wishBook
    old = type(old) == "table" and type(old.lists) == "table" and old.lists
    if old and old[key] and AmazingHub:IsGuildmate(key) then
        W.Store(key, old[key], "own")
        old[key] = nil
    end
end
