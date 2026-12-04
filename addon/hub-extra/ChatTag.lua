----------------------------------------------------------------------
-- Amazing Hub - your own tag in guild chat (Amazing Forever Guild Pack 0.5.4; our own file, not upstream)
-- With "Annotate guild chat" on, the hub writes a tag in front of each guild line, e.g. "[11] (alt of Floyd
-- Mainchar)". Here a player picks what the others see in the brackets for their own lines: their own short text
-- ("Floy"), nothing at all, or the usual alt tag (the default).
-- The choice travels with the player's data that the hub already sends to the guild (DataCollector
-- GetBroadcastData: fields chatTag and chatTagOff; tools/rebrand-hub.py adds them), and each reader's
-- ChatTweaks uses it in place of the alt tag. A reader with an older hub keeps seeing the alt tag.
-- Text off the network is cleaned again before it reaches a chat line: no "|" codes, no brackets, at most
-- 16 characters.
--
-- Copied in by tools/rebrand-hub.py from addon/hub-extra/; edit it there.
----------------------------------------------------------------------
local T = {}
AmazingHub.ChatTag = T

T.MAX = 16 -- characters

-- Safe tag text, or "" when nothing usable is left.
function T.Clean(s)
    if type(s) ~= "string" then return "" end
    s = s:gsub("[%c|%(%)%[%]]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    -- cut after MAX characters, never inside a UTF-8 sequence
    local n, cut = 0, #s
    for pos in s:gmatch("()[^\128-\191]") do
        n = n + 1
        if n > T.MAX then cut = pos - 1 break end
    end
    return (s:sub(1, cut):gsub(" $", ""))
end

-- true when this player wants no tag at all (sent as a boolean, so switching it off reaches the guild too)
function T.Off() return AmazingHub:GetSetting("chatTagOff") == true end

-- What this player chose: text ("" = the usual alt tag), off (true = no tag at all).
function T.Mine()
    local off = AmazingHub:GetSetting("chatTagOff") == true
    return T.Clean(AmazingHub:GetSetting("chatTag")), off
end

local function myKey()
    local name = AmazingHub.Compat and AmazingHub.Compat.PlayerName and AmazingHub.Compat.PlayerName()
    return type(name) == "string" and AmazingHub:GetPlayerKey(name:match("^([^-]+)") or name) or nil
end

-- The tag the member `key` chose for their lines: text, false (no tag), or nil (the usual alt tag).
function T.For(key)
    if type(key) ~= "string" then return nil end
    local tag, off
    if key == myKey() then
        tag, off = T.Mine()
    else
        local m = AmazingHub.db and AmazingHub.db.members and AmazingHub.db.members[key]
        if type(m) ~= "table" then return nil end
        tag, off = T.Clean(m.chatTag), m.chatTagOff == true
    end
    if off then return false end
    if tag ~= "" then return tag end
    return nil
end

-- Save a new choice and tell the guild at once (the normal broadcast would follow only later).
function T.Set(tag, off)
    local oldTag, oldOff = T.Mine()
    tag, off = T.Clean(tag), off == true
    if tag == oldTag and off == oldOff then return false end
    AmazingHub:SetSetting("chatTag", tag)
    AmazingHub:SetSetting("chatTagOff", off)
    local cs = AmazingHub.CommSystem
    if cs and cs.BroadcastMyData then pcall(cs.BroadcastMyData, cs, true) end
    return true
end

----------------------------------------------------------------------
-- Role icons in front of guild chat lines (0.9.0, admin 2026-12-04): the roles from the member's raid sign-up
-- in their order (Org.lua), else the roles the member set in the hub (prefRoles). The game's own LFG role
-- icons (an atlas where the client lists it, the LFG sheet otherwise, as UI/GroupsPanel.lua finds them),
-- letters where it has neither. Switch: Settings > Chat > "Role icons" (setting chatRoleIcons, off by default: admin, 2026-12-04).
----------------------------------------------------------------------
T.ROLE_ATLAS = { T = "UI-LFG-RoleIcon-Tank", H = "UI-LFG-RoleIcon-Healer", D = "UI-LFG-RoleIcon-DPS" }
T.ROLE_FILE = "Interface\\LFGFrame\\UI-LFG-ICON-ROLES"
T.ROLE_CELL = { T = { 0, 67, 67, 134 }, H = { 67, 134, 0, 67 }, D = { 67, 134, 67, 134 } }   -- px of the 256 sheet
local roleArt   -- "atlas", "file" or false, asked once a session

local function artKind()
    if roleArt ~= nil then return roleArt end
    roleArt = false
    local get = C_Texture and C_Texture.GetAtlasInfo
    if get then
        local ok, info = pcall(get, T.ROLE_ATLAS.T)
        if ok and info then roleArt = "atlas"; return roleArt end
    end
    local C = AmazingHub.Compat
    if C and C.TextureExists and C.TextureExists(T.ROLE_FILE) then roleArt = "file" end
    return roleArt
end

function T.RoleIcon(letter, kind)
    kind = kind or artKind()
    if kind == "atlas" then return "|A:" .. T.ROLE_ATLAS[letter] .. ":13:13|a" end
    if kind == "file" then
        local c = T.ROLE_CELL[letter]
        return string.format("|T%s:13:13:0:0:256:256:%d:%d:%d:%d|t", T.ROLE_FILE, c[1], c[2], c[3], c[4])
    end
    return "|cff8c8c8c" .. letter .. "|r"
end

local PREF = { { "TANK", "T" }, { "HEALER", "H" }, { "DPS", "D" } }
-- The member's roles as letters in order ("TD"), or "" when none are known.
function T.RolesOf(key)
    local Org = AmazingHub.Org
    local o = Org and Org.DB and Org.DB()
    local e = o and o.signups and o.signups[key]
    if type(e) == "table" and type(e.rec) == "table" and not e.rec.off and type(e.rec.r) == "string" then return e.rec.r end
    local roles
    if key == myKey() then
        roles = AmazingHub.GetMyRoles and AmazingHub:GetMyRoles()
    else
        local m = AmazingHub.db and AmazingHub.db.members and AmazingHub.db.members[key]
        roles = type(m) == "table" and m.prefRoles
    end
    local out = ""
    if type(roles) == "table" then
        for _, p in ipairs(PREF) do if roles[p[1]] then out = out .. p[2] end end
    end
    return out
end

function T.RoleIconsOn() return AmazingHub:GetSetting("chatRoleIcons") == true end

function T.RolePrefix(key)
    local r = T.RolesOf(key)
    if r == "" then return "" end
    local parts = {}
    for i = 1, #r do parts[i] = T.RoleIcon(r:sub(i, i)) end
    return table.concat(parts)
end

do
    local CT = AmazingHub.ChatTweaks
    if CT and CT._BuildPrefix then
        local build = CT._BuildPrefix
        function CT:_BuildPrefix(info, cfg, ...)
            local base = build(self, info, cfg, ...)
            if type(info) ~= "table" or not info.fullKey or not T.RoleIconsOn() then return base end
            local ok, icons = pcall(T.RolePrefix, info.fullKey)
            if not ok or icons == "" then return base end
            return base ~= "" and (icons .. " " .. base) or icons
        end
    end
end

-- Settings > Chat > Guild chat, under the alt tag switches (patched into UI/SettingsPanel.lua's chat page).
-- F is upstream's Form; indent = its sub-option indent; enabled() = whether annotations are on.
function T.BuildForm(F, indent, enabled)
    local ok, err = pcall(function()
        -- Short label and no hint beside the box: the label column is at most 40 % of the page and cuts the rest
        -- (U3, 2026-11-24); the explanation is a note of its own that wraps.
        F:Field("My own tag", {
            w = 150, max = 40, indent = indent,
            get = function() return (T.Mine()) end,
            save = function(box)
                local _, off = T.Mine()
                T.Set(box:GetText(), off)
                box:SetText((T.Mine()))
            end,
        })
        F:Note("What others see in the brackets in front of your guild chat messages, e.g. Floy. Leave it empty for the usual tag"
            .. " (\"alt of\" and the main's name).", { indent = indent })
        F:Check("Role icons (tank, healer, damage) in front of guild chat lines",
            "From each member's raid sign-up, else the roles they set in Amazing Hub.",
            function() return T.RoleIconsOn() end,
            function(on) AmazingHub:SetSetting("chatRoleIcons", on and true or false) end,
            { indent = indent, enabled = enabled })
        F:Check("No tag at all in front of my guild chat messages",
            "Others see your choice when they use Amazing Hub 0.5.4 or newer with \"Annotate guild chat\" on.",
            function() local _, off = T.Mine(); return off end,
            function(on) T.Set((T.Mine()), on and true or false) end,
            { indent = indent, enabled = enabled })
    end)
    if not ok and AmazingHub.Debug then AmazingHub:Debug("Chat tag setting: " .. tostring(err)) end
end
