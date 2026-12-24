----------------------------------------------------------------------
-- Amazing Hub - your own tag in guild chat (Amazing Forever Guild Pack 0.5.4; our own file, not upstream)
-- With "Annotate guild chat" on, the hub writes a tag in front of each guild line, e.g. "[11] (alt of Floyd
-- Mainchar)". Here a player picks what the others see in the brackets for their own lines: their own short text
-- ("Floy"), nothing at all, or the usual alt tag (the default). Their own text is made of the letters of the main's
-- name, in their order (admin, 2026-12-15: T.Fits).
-- The choice travels with the player's data that the hub already sends to the guild (DataCollector
-- GetBroadcastData: fields chatTag and chatTagOff; a patch adds them, docs/dev/archive/HUB_PATCHES.md), and each reader's
-- ChatTweaks uses it in place of the alt tag. A reader with an older hub keeps seeing the alt tag.
-- Text off the network is cleaned again before it reaches a chat line: no "|" codes, no brackets, at most
-- 16 characters.
--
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

-- Which tags are allowed (admin, 2026-12-15): only letters of the main's first and second name, in the order they
-- have there ("Floyd Mainchar": "Flom", "Dain"). An alt's tag stands for its main, so the main's name counts on every
-- character. Upper and lower case are the same, accented Latin letters too.
local function fold(s)
    s = s:gsub("\195([\128-\158])", function(c)
        return c == "\151" and "\195\151" or "\195" .. string.char(c:byte() + 32)
    end)
    return (s:lower():gsub("[%s%-]+", " "))
end

function T.Fits(tag, name)
    if type(tag) ~= "string" or type(name) ~= "string" then return false end
    tag, name = fold(tag), fold(name)
    local at = 1
    for ch in tag:gmatch("[^\128-\191][\128-\191]*") do
        local _, e = name:find(ch, at, true)
        if not e then return false end
        at = e + 1
    end
    return true
end

-- The whole name of the main behind the member `key`: the members' own alt link, else the officers' points alt list,
-- else the character itself.
function T.MainName(key)
    if type(key) ~= "string" then return nil end
    local db = AmazingHub.db
    local main = db and type(db.altLinks) == "table" and db.altLinks[key]
    if type(main) ~= "string" then
        local owner = AmazingHub.PackOwner and AmazingHub.PackOwner(key)
        if owner then return owner end
        main = key
    end
    local m = db and db.members and db.members[main]
    local name = type(m) == "table" and type(m.name) == "string" and m.name or main
    return name:match("^([^-]+)") or name   -- what follows a hyphen is a realm, never a part of a Forever name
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

-- The tag the member `key` chose for their lines: text, false (no tag), or nil (the usual alt tag). A tag that does
-- not fit the main's name (an older hub let any text through) counts as none chosen.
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
    if tag ~= "" and T.Fits(tag, T.MainName(key)) then return tag end
    return nil
end

-- Save a new choice and tell the guild at once (the normal broadcast would follow only later). A tag that does not
-- fit the main's name is refused: false and the sentence for the player.
function T.Set(tag, off)
    local oldTag, oldOff = T.Mine()
    tag, off = T.Clean(tag), off == true
    if tag == oldTag and off == oldOff then return false end
    local main = T.MainName(myKey())
    if tag ~= oldTag and tag ~= "" and main and not T.Fits(tag, main) then
        return false, string.format("Your tag can only use letters of your main's name (%s), in the same order.", main)
    end
    AmazingHub:SetSetting("chatTag", tag)
    AmazingHub:SetSetting("chatTagOff", off)
    local cs = AmazingHub.CommSystem
    if cs and cs.BroadcastMyData then pcall(cs.BroadcastMyData, cs, true) end
    return true
end

----------------------------------------------------------------------
-- Role icons in front of guild chat lines (0.9.0, admin 2026-12-04): the roles from the member's raid sign-up
-- in their order (Org.lua), else the roles the member set in the hub (prefRoles). The game's own LFG role
-- icons (an atlas where the client lists it, the LFG sheet otherwise, as Features/Groups/GroupsPanel.lua finds them),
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

-- ChatTweaks:_BuildPrefix hands its prefix to this: the role icons in front (cleanup C4b, Roster; wrapped before).
function T.Prefix(info, base)
    if type(info) ~= "table" or not info.fullKey or not T.RoleIconsOn() then return base end
    local ok, icons = pcall(T.RolePrefix, info.fullKey)
    if not ok or icons == "" then return base end
    return base ~= "" and (icons .. " " .. base) or icons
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
                local ok, why = T.Set(box:GetText(), off)
                if not ok and why then AmazingHub:Print(why) end
                box:SetText((T.Mine()))
            end,
        })
        F:Note("What others see in the brackets in front of your guild chat messages: letters of your main's first and second"
            .. " name, in the same order (Floyd Mainchar could be Flom). Leave it empty for the usual tag: [M] on your main,"
            .. " [the main's name] on an alt.", { indent = indent })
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
