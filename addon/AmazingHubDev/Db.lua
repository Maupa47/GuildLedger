-- /amzdb: what the game tells the item database (docs/dev/archive/database-instructions.md B0, checks B0-1 to B0-6 in
-- docs/dev/checks/crafts.md). Prints to the player's own chat window only.
local function secret(v) return type(issecretvalue) == "function" and issecretvalue(v) or false end
local function show(v) return secret(v) and "SECRET" or tostring(v) end
local function say(text) DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99amzdb|r: " .. text) end

local kill, loot = "none seen yet", "none seen yet"
local frame = CreateFrame("Frame")
for _, e in ipairs({ "ENCOUNTER_END", "LOOT_OPENED" }) do pcall(frame.RegisterEvent, frame, e) end
frame:SetScript("OnEvent", function(_, event, id, name, _, _, success, units)
    if event == "ENCOUNTER_END" then
        local who = {}
        if not secret(units) and type(units) == "table" then
            for _, u in pairs(units) do who[#who + 1] = secret(u) and "SECRET" or show(u.creatureID) end
        end
        kill = string.format("%s %s success %s creatures %s", show(id), show(name), show(success), table.concat(who, ","))
    elseif type(GetLootSourceInfo) ~= "function" then
        loot = "GetLootSourceInfo is missing"
    else
        loot = string.format("slot 1: %s from %s", show(GetLootSlotLink(1)), show((GetLootSourceInfo(1))))
    end
end)

local function trainer()
    if type(GetNumTrainerServices) ~= "function" then return say("trainer: GetNumTrainerServices is missing") end
    local n = GetNumTrainerServices()
    say("trainer lines: " .. show(n))
    if secret(n) or type(n) ~= "number" then return end
    for i = 1, math.min(n, 3) do
        local skill, rank = GetTrainerServiceSkillReq(i)
        local ok, tip = pcall(function() return C_TooltipInfo.GetTrainerService(i).id end)
        say(string.format("  %s: %s %s, spell %s", show((GetTrainerServiceInfo(i))), show(skill), show(rank),
            ok and show(tip) or "none"))
    end
end

SLASH_AMAZINGHUBDB1 = "/amzdb"
SlashCmdList.AMAZINGHUBDB = function()
    local name, kind, _, _, _, _, _, id = GetInstanceInfo()
    say("place: " .. show(name) .. ", " .. show(kind) .. ", " .. show(id))
    say("last boss fight: " .. kill)
    say("last loot: " .. loot)
    trainer()
    local seen = AmazingHub and AmazingHub.db and AmazingHub.db.packSeen or {}
    local t = 0
    for _ in pairs(seen.trainer or {}) do t = t + 1 end
    say("kept so far: " .. t .. " trainer levels, " .. #(seen.drops or {}) .. " drops")
end
