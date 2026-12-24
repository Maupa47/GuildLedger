----------------------------------------------------------------------
-- Amazing Hub - where an item dropped (Amazing Forever Guild Pack 0.9.4; our own file, not upstream)
-- docs/dev/archive/database-instructions.md B4. When the player opens loot in a dungeon or raid, the items of uncommon quality or
-- better are kept with the instance and the boss in packSeen.drops (a ring of MAX; shared/schema.md 8). Silent; no player
-- is named. DropShare.lua tells the guild a boss's drops. A collector's companion uploads it.
-- The boss: ENCOUNTER_END names the boss's creatures, so a corpse of one of them is that boss's (exact). A chest, or a
-- corpse the game does not name, goes to the last boss killed at most WINDOW seconds ago (an estimate).
----------------------------------------------------------------------
local D = {}
AmazingHub.DropSeen = D
if not (AmazingHub.Client and AmazingHub.Client.game == "FOREVER") then return D end

local Compat = AmazingHub.Compat
local secret = Compat.IsSecret

D.MAX, D.WINDOW, D.MIN_QUALITY = 300, 600, 2
local bosses = {}   -- [creature] = { id, name }, every boss killed this session
local last          -- the newest kill { id, name, t, known = its creatures are }
local opened = {}   -- corpses already counted

local KINDS = { raid = "raid", party = "dungeon" }
-- The instance, or nil outside one.
function D.Where()
    local name, kind, _, _, _, _, _, id = GetInstanceInfo()
    if secret(name, kind, id) or not KINDS[kind] or type(id) ~= "number" then return nil end
    return id, type(name) == "string" and name or "", KINDS[kind]
end

function D.OnKill(id, name, _, _, success, units)
    if secret(id, success) or success ~= 1 or type(id) ~= "number" then return end
    if secret(name) or type(name) ~= "string" then name = "" end
    last = { id = id, name = name, t = GetServerTime(), inst = (D.Where()) }
    if secret(units) or type(units) ~= "table" then return end
    for _, u in pairs(units) do
        local npc = not secret(u) and type(u) == "table" and u.creatureID
        if npc and not secret(npc) and type(npc) == "number" then
            bosses[npc] = { id = id, name = name }
            last.known = true
        end
    end
end

-- Boss ID, boss name, exact, for a corpse of `npc` (0: a chest, or unknown).
function D.Boss(npc, inst, now)
    local b = bosses[npc]
    if b then return b.id, b.name, 1 end
    if npc > 0 and last and last.known then return 0, "", 1 end   -- a creature that is no boss
    if last and last.inst == inst and now - last.t <= D.WINDOW then return last.id, last.name, 0 end
    return 0, "", 0   -- after a /reload a boss killed before it is not known here: the bot works it out
end

-- The loot window's items by source: { [guid or ""] = { npc, items } }.
local function read()
    local out, count = {}, GetNumLootItems()
    if secret(count) or type(count) ~= "number" then return out end
    for i = 1, count do
        local link = GetLootSlotLink(i)
        local _, name, _, _, quality = GetLootSlotInfo(i)
        if not secret(link, name, quality) and type(link) == "string" and (tonumber(quality) or 0) >= D.MIN_QUALITY then
            local item = tonumber(link:match("item:(%d+)"))
            local guid = type(GetLootSourceInfo) == "function" and GetLootSourceInfo(i) or nil
            if secret(guid) or type(guid) ~= "string" then guid = "" end
            if item then
                local kind, npc = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
                local s = out[guid] or { npc = (kind == "Creature" or kind == "Vehicle") and tonumber(npc) or 0, items = {} }
                out[guid] = s
                s.items[#s.items + 1] = { item, quality, type(name) == "string" and name or "" }
            end
        end
    end
    return out
end

function D.OnLoot()
    local db = AmazingHub.db
    if not db then return end
    local inst, name, kind = D.Where()
    if not inst then return end
    local now = GetServerTime()
    for guid, s in pairs(read()) do
        local key = guid
        if key == "" then   -- no name for the corpse: the same items within five minutes are the same one
            local ids = {}
            for _, it in ipairs(s.items) do ids[#ids + 1] = it[1] end
            table.sort(ids)
            key = table.concat(ids, ",")
        end
        if not (opened[key] and (guid ~= "" or now - opened[key] < 300)) then
            opened[key] = now
            local enc, boss, exact = D.Boss(s.npc, inst, now)
            if type(db.packSeen) ~= "table" then db.packSeen = {} end
            if type(db.packSeen.drops) ~= "table" then db.packSeen.drops = {} end
            local list = db.packSeen.drops
            list[#list + 1] = { t = now, i = inst, n = name, k = kind, e = enc, b = boss, c = s.npc, x = exact, items = s.items }
            while #list > D.MAX do table.remove(list, 1) end
            if D.onDrop then D.onDrop(list[#list]) end
            -- everything that drops in a raid, with who got it (Features/Loot/RaidDrops.lua; admin, 2026-12-15)
            if AmazingHub.RaidDrops then AmazingHub.RaidDrops.FromWindow(list[#list]) end
        end
    end
end

local frame = CreateFrame("Frame")
Compat.RegisterEvent(frame, "ENCOUNTER_END")
Compat.RegisterEvent(frame, "LOOT_READY")
Compat.RegisterEvent(frame, "LOOT_OPENED")
frame:SetScript("OnEvent", function(_, event, ...)
    AmazingHub:SafeCall(event == "ENCOUNTER_END" and D.OnKill or D.OnLoot, ...)
end)

return D
