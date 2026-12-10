----------------------------------------------------------------------
-- Amazing Hub - pack settings (Amazing Forever Guild Pack; our own file, not upstream)
-- Hides tabs the pack does not use, from the window, the minimap menu and the Settings list:
--   achievements  - comes only from the upstream project's website
--   alliance      - cross-guild federation (talks beyond our guild)
--   recruitment   - realm-wide recruiting network
--   web           - the upstream project's web companion
-- Tabs that are off until a player ticks them in Settings -> MODULES (Core.lua's IsFeatureEnabled reads
-- OFF_BY_DEFAULT; a player's own choice is saved and wins):
--   trials (raids and loot until 0.8.0)
-- Keeps the hub quiet in chat unless the player switches messages on (see "Chat messages" below).
-- Copied in by tools/rebrand-hub.py from addon/hub-extra/; edit it there.
----------------------------------------------------------------------
local UI = AmazingHub.UI

AmazingHub.HIDDEN_FEATURES = { "achievements", "alliance", "recruitment", "web" }
-- raids is on since 0.9.0 (organisation decision 21: everyone sees the Raids tab and signs up there)
-- loot is on since 0.9.0 (the guild adopted one loot system: hub-extra/LootPack.lua)
AmazingHub.OFF_BY_DEFAULT = { trials = true }

local function never() return false end
for _, id in ipairs(AmazingHub.HIDDEN_FEATURES) do
    local def = UI:GetFeature(id)
    if def then def.condition = never end
end

-- A line beside the checkbox in Settings, so players know what the tab is.
local DESC = {
    raids = "Tab: raid sign-up and the week's raids (Organisation).",
    loot = "Tab: the Loot window (the guild's loot rules, points, history).",
    trials = "Tab (officers): trial members and their progress. Off by default.",
}
for id, text in pairs(DESC) do
    local def = UI:GetFeature(id)
    if def and not def.desc then def.desc = text end
end

----------------------------------------------------------------------
-- Chat messages (0.5.3): the pack stays quiet in chat unless the player switched messages on
-- (Settings -> General -> CHAT MESSAGES, setting "chatMessages"). The answer to something the player just
-- did is always shown: a /amazing command, or a click on a hub button or checkbox (within ACT_WINDOW seconds),
-- and everything while /amazing debug is on.
----------------------------------------------------------------------
local ACT_WINDOW = 1.5
local actedUntil = 0
local function now() return type(GetTime) == "function" and GetTime() or 0 end
function AmazingHub.UserActed() actedUntil = now() + ACT_WINDOW end

function AmazingHub:ChatMessagesOn()
    return self.GetSetting and self:GetSetting("chatMessages") == true or false
end

local shown = AmazingHub.Print
if shown then
    function AmazingHub:Print(msg)
        if now() <= actedUntil or self:ChatMessagesOn() or (self.Logger and self.Logger.debug) then
            return shown(self, msg)
        end
    end
end

if type(SlashCmdList) == "table" and type(SlashCmdList.AMAZINGHUB) == "function" then
    local command = SlashCmdList.AMAZINGHUB
    SlashCmdList.AMAZINGHUB = function(...)
        AmazingHub.UserActed()
        return command(...)
    end
end

-- Any mouse click counts too (GLOBAL_MOUSE_DOWN, SystemDocumentation): buttons the hub makes itself, such as
-- the secure "Next" of Leadership > Bulk actions, answer in chat too (U3, 2026-11-24: on Forever that answer
-- is the line to type, and it was hidden).
if type(CreateFrame) == "function" and AmazingHub.Compat and AmazingHub.Compat.RegisterEvent then
    local clicks = CreateFrame("Frame")
    AmazingHub.Compat.RegisterEvent(clicks, "GLOBAL_MOUSE_DOWN")
    clicks:SetScript("OnEvent", AmazingHub.UserActed)
end

-- Clicks on the hub's own buttons and checkboxes count as "the player just did something".
for _, name in ipairs({ "CreateButton", "CreateCheckbox" }) do
    local make = UI[name]
    if make then
        UI[name] = function(ui, ...)
            local w = make(ui, ...)
            local target = type(w) == "table" and (rawget(w, "checkbox") or w)
            if target and target.HookScript then target:HookScript("OnMouseDown", AmazingHub.UserActed) end
            return w
        end
    end
end

----------------------------------------------------------------------
-- Guild chat annotation defaults (0.7.0, H6 / PLAN_COMMUNITY W16): once per guild's saved data, marked with
-- settings.packChatDefaults = 1 (2: the short tag too, admin 2026-12-09): annotation on, class icon off, level on, alt tag on. What the player changes
-- afterwards is kept. Applied just before ChatTweaks starts, which reads `enabled` once at login.
----------------------------------------------------------------------
local CT = AmazingHub.ChatTweaks
if CT and CT.Initialize then
    local init = CT.Initialize
    function CT:Initialize(...)
        local db = AmazingHub.db
        -- 3 (admin, 2026-12-10): the short tag was found off; switched on once more, with the alt tag it needs
        local done = db and db.settings and db.settings.packChatDefaults
        if db and db.settings and done ~= 3 then
            db.chatTweaks = db.chatTweaks or {}
            local c = db.chatTweaks
            if done ~= 1 and done ~= 2 then
                c.enabled, c.classIcon, c.level = true, false, true
            end
            c.altTag, c.altShort = true, true   -- [M] on a main, [main's name] on an alt, the own tag in brackets
            db.settings.packChatDefaults = 3
        end
        return init(self, ...)
    end
end

-- The short tag knows a player's characters from the hub's alt links (what members link themselves). Where those
-- say nothing, the officers' list of who shares points (Loot > Points > Alts, LootAlts.lua: { [alt] = owner })
-- tells it too: [M] on the owner, [owner's name] on an alt (admin, 2026-12-10).
local AR = AmazingHub.AltRoster
if AR and type(AR.ShortTag) == "function" and not AR.packShort then
    AR.packShort = true
    local short = AR.ShortTag
    function AR:ShortTag(key, links, ...)
        local tag = short(self, key, links, ...)
        if tag or links or type(key) ~= "string" then return tag end
        local db = AmazingHub.db
        local p = db and type(db.points) == "table" and type(db.points.config) == "table" and db.points.config.packAlts
        if type(p) ~= "table" then return nil end
        local m = db.members and db.members[key]
        local name = type(m) == "table" and type(m.name) == "string" and m.name or (key:match("^([^-]+)") or key)
        name = name:match("^([^-]+)") or name
        local owner = p[name]
        if type(owner) == "string" and owner ~= name then return "[" .. owner .. "]" end
        for _, o in pairs(p) do
            if o == name then return (AmazingHub.L and AmazingHub.L["[M]"]) or "[M]" end
        end
        return nil
    end
end

----------------------------------------------------------------------
-- Officers are ranks 0 to 3 (admin, 2026-12-10; the hub's default was 0 and 1). The default is patched in
-- Core.lua (tools/rebrand-hub.py). A client whose threshold nobody has set yet takes 3 at once; the guild
-- master's client then sends 3 to the guild, stamped like a change in Settings, once, so clients that had another
-- value follow. An officer may still change it in Settings afterwards: this runs once per guild's data.
----------------------------------------------------------------------
local function officersToThree()
    local db = AmazingHub.db
    local s = db and db.settings
    if not s then return end
    if not s.packOfficers3 then
        if s.officerMaxRankAt == nil and (s.officerMaxRank or 1) < 3 then s.officerMaxRank = 3 end
        s.packOfficers3 = true
    end
    if s.packOfficers3Sent or not (C_Timer and C_Timer.After) then return end
    C_Timer.After(15, function()
        if s.packOfficers3Sent or not (IsInGuild and IsInGuild()) then return end
        local _, _, rank = GetGuildInfo("player")
        if type(issecretvalue) == "function" and issecretvalue(rank) then return end
        if rank ~= 0 then return end
        s.packOfficers3Sent = true
        if (s.officerMaxRank or 1) ~= 3 and AmazingHub.SetOfficerMaxRank then AmazingHub:SetOfficerMaxRank(3) end
    end)
end
AmazingHub.PackOfficersToThree = officersToThree
if type(AmazingHub.InitModules) == "function" then
    local initModules = AmazingHub.InitModules
    function AmazingHub:InitModules(...)
        local r = { initModules(self, ...) }
        pcall(officersToThree)
        return unpack(r)
    end
end
