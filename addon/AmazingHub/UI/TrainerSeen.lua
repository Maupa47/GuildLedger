----------------------------------------------------------------------
-- Amazing Hub - what a profession trainer's window says (Amazing Forever Guild Pack 0.9.4; our own file, not upstream)
-- docs/dev/database-instructions.md B1 item 5, decision G. The game files do not hold the skill at which a trainer
-- teaches a recipe, so while the player has a profession trainer open, the list is read once and kept in
-- packSeen.trainer[<recipe spell>] = skill. Silent; nothing is sent in game. The companion uploads it
-- (shared/schema.md 8). The trainer's own filters are not touched: hidden lines are simply not read.
-- The functions are those of Blizzard's own trainer window on Forever (Blizzard_TrainerUI).
-- Copied in by tools/rebrand-hub.py from addon/hub-extra/; edit it there.
----------------------------------------------------------------------
local T = {}
AmazingHub.TrainerSeen = T
if not (AmazingHub.Client and AmazingHub.Client.game == "FOREVER") then return T end

local Compat = AmazingHub.Compat
local secret = Compat.IsSecret

local function catalog() return AmazingHub.ProfCatalog end

-- The recipe named `name`, when only one recipe the hub shows has that name.
local byName
local function named(name)
    local cat, D = catalog(), AmazingHub.ProfDirectory
    if not byName then
        byName = {}
        for id in pairs(cat.recipes) do
            local n = Compat.GetSpellInfo(id)
            if type(n) == "string" and (not D or D.Shown(id)) then byName[n] = byName[n] and 0 or id end
        end
    end
    local id = byName[name]
    return id and id > 0 and id or nil
end

-- The recipe behind line `i` of the window: the tooltip's spell, else the one recipe that makes the linked item, else
-- the name.
function T.Spell(i, name)
    local recipes = catalog().recipes
    if C_TooltipInfo and C_TooltipInfo.GetTrainerService then
        local ok, info = pcall(C_TooltipInfo.GetTrainerService, i)
        local id = ok and type(info) == "table" and not secret(info.id) and info.id
        if id and recipes[id] then return id end
    end
    local D = AmazingHub.ProfDirectory
    if D and type(GetTrainerServiceItemLink) == "function" then
        local ok, link = pcall(GetTrainerServiceItemLink, i)
        local item = ok and not secret(link) and type(link) == "string" and tonumber(link:match("item:(%d+)"))
        local ids = item and D.ItemRecipes(item)
        if ids and #ids == 1 then return ids[1] end
    end
    return named(name)
end

function T.Read()
    local db = AmazingHub.db
    if not (db and catalog() and type(GetNumTrainerServices) == "function" and type(GetTrainerServiceInfo) == "function"
        and type(GetTrainerServiceSkillReq) == "function") then return 0 end
    if type(IsTradeskillTrainer) == "function" and not IsTradeskillTrainer() then return 0 end
    byName = nil
    local n, count = 0, GetNumTrainerServices()
    if secret(count) or type(count) ~= "number" then return 0 end
    for i = 1, count do
        local name = GetTrainerServiceInfo(i)
        local _, rank = GetTrainerServiceSkillReq(i)
        if not secret(name, rank) and type(name) == "string" and type(rank) == "number" and rank > 0 then
            local spell = T.Spell(i, name)
            if spell then
                if type(db.packSeen) ~= "table" then db.packSeen = {} end
                local seen = db.packSeen
                if type(seen.trainer) ~= "table" then seen.trainer = {} end
                seen.trainer[spell] = rank
                seen.trainerAt = GetServerTime()
                n = n + 1
            end
        end
    end
    return n
end

-- The window fills over a few updates: a read half a second after one of them, so each is covered.
local waiting
local function soon()
    if waiting then return end
    waiting = true
    Compat.After(0.5, function()
        waiting = nil
        AmazingHub:SafeCall(T.Read)
    end)
end

local frame = CreateFrame("Frame")
Compat.RegisterEvent(frame, "TRAINER_SHOW")
Compat.RegisterEvent(frame, "TRAINER_UPDATE")
frame:SetScript("OnEvent", soon)

return T
