----------------------------------------------------------------------
-- Amazing Hub - whispers without the game's chat box (Amazing Forever Guild Pack 0.9.2; our own file, not upstream)
--
-- Admin's report of 2026-12-05: after using the hub, a /ginvite typed by the player was blocked ("blocked from an
-- action only available to the Blizzard UI"). Cause: every Whisper / Ask them button of the hub wrote "/w Name ..."
-- into the game's chat box (ChatFrame_OpenChat, ChatFrame_SendTell). Text an addon writes there leaves the chat box
-- tainted until a /reload, and the game then blocks the protected commands typed into it, /ginvite first of all
-- (measured upstream on Forever, 2026-11-04, Compat.GuildInvite).
-- So the hub never touches the chat box: AmazingHub:OpenWhisper hands over to PackOpenWhisper, which opens this small
-- box of the hub's own instead.
-- The player writes (or keeps) the text and presses Enter or Send; the whisper leaves from that key press or click
-- through Compat.SendWhisper (guild members only). Answers arrive in chat as usual; R replies there.
-- File-locals in front of every hub file that calls ChatFrame_OpenChat or
-- ChatFrame_SendTell, which bring those calls here (AmazingHub.PackWhisperOpenChat / PackWhisperSendTell).
-- Someone outside the guild cannot be whispered by the hub: the box shows the line to type in chat instead.
----------------------------------------------------------------------
local W = {}
AmazingHub.PackWhisper = W

W.MAX = 255   -- a chat line's length

local function surnames() return AmazingHub.Client and AmazingHub.Client.has and AmazingHub.Client.has.surnames end

-- The name as people read it ("Ana Lima"), from either spelling; a realm part is dropped on Forever.
function W.Display(name)
    if type(name) ~= "string" then return nil end
    if surnames() then
        name = name:gsub("%-", " ")
    end
    name = name:match("^%s*(.-)%s*$")
    return name ~= "" and name or nil
end

-- The whisper's target as the game takes it.
function W.Target(name)
    local shown = W.Display(name)
    if not shown then return nil end
    if AmazingHub.WhisperTarget then return AmazingHub:WhisperTarget(shown) end
    return shown
end

-- Whether the hub may whisper `name` (Compat.SendWhisper lets whispers reach guild members only).
function W.IsMember(name)
    local Compat = AmazingHub.Compat
    if not (Compat and Compat.InOurGuild) then return false end
    local shown = W.Display(name)
    return shown ~= nil and (Compat.InOurGuild(shown) or Compat.InOurGuild(W.Target(shown))) and true or false
end

-- Sends `text` to `name` now (from the player's key press or click). Returns true, or false and why.
function W.Send(name, text)
    local target = W.Target(name)
    if not target then return false, "no name" end
    text = type(text) == "string" and text:gsub("[%c]", " "):match("^%s*(.-)%s*$") or ""
    if text == "" then return false, "empty" end
    if #text > W.MAX then text = text:sub(1, W.MAX) end
    local Compat = AmazingHub.Compat
    if not W.IsMember(name) then return false, "not in the guild" end
    if Compat.InChatLockdown and Compat.InChatLockdown() then return false, "chat is locked right now (boss fight)" end
    if AmazingHub.NoteWhisper then AmazingHub:NoteWhisper(target) end
    local queue = AmazingHub.WhisperQueue
    local ok
    if queue and queue.SendNow then ok = queue:SendNow(target, text) else ok = Compat.SendWhisper(text, target) end
    if not ok then return false, "the game did not send it" end
    return true
end

local function say(msg)
    if AmazingHub.Print then AmazingHub:Print(msg) elseif DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(msg) end
end

local function send(box, data)
    if type(data) ~= "table" or not data.name then return end
    local ok, why = W.Send(data.name, box:GetText())
    if ok then
        box:GetParent():Hide()
    elseif why ~= "empty" then
        say("Whisper to " .. tostring(W.Display(data.name)) .. " not sent: " .. tostring(why) .. ".")
    end
end

if AmazingHub.Dialogs then
    AmazingHub.Dialogs.PACK_WHISPER = {
        text = "Whisper to %s",
        button1 = "Send",
        hasEditBox = true,
        maxLetters = W.MAX,
        OnShow = function(f, data)
            f.editBox:SetWidth(320)
            f.editBox:SetText(type(data) == "table" and data.text or "")
            f.editBox:SetCursorPosition(#f.editBox:GetText())
        end,
        OnHide = function(f) f.editBox:SetWidth(240) end,
        OnAccept = function(f, data) send(f.editBox, data) end,
        EditBoxOnEnterPressed = function(box, data) send(box, data) end,
    }
    -- Outside the guild: the line to type, ready to copy (Ctrl+C), never written into the chat box.
    AmazingHub.Dialogs.PACK_WHISPER_TYPE = {
        text = "%s is not in the guild: the hub cannot whisper them.\nCopy this line (Ctrl+C) into chat:",
        button1 = OKAY or "OK",
        hasEditBox = true,
        OnShow = function(f, data)
            f.editBox:SetWidth(320)
            f.editBox:SetText(type(data) == "table" and data.line or "")
            f.editBox:HighlightText()
        end,
        OnHide = function(f) f.editBox:SetWidth(240) end,
        EditBoxOnEnterPressed = function(box) box:GetParent():Hide() end,
    }
end

-- The hub's whisper button: the box, `text` typed in. Returns whether it opened.
function W.Open(name, text)
    local shown = W.Display(name)
    if not shown or not AmazingHub.ShowDialog then return false end
    if W.IsMember(shown) then
        return AmazingHub:ShowDialog("PACK_WHISPER", shown, nil, { name = shown, text = text or "" }) ~= nil
    end
    local line = "/w " .. W.Target(name) .. " " .. (text or "")
    return AmazingHub:ShowDialog("PACK_WHISPER_TYPE", shown, nil, { line = line }) ~= nil
end

-- Asked first by AmazingHub:OpenWhisper (Core/Utils.lua), which then never writes into the chat box itself.
function AmazingHub.PackOpenWhisper(name, text)
    if type(name) ~= "string" or name == "" then return false end
    -- A member key may carry a realm ("First Surname-Realm"); Forever names never hold a hyphen.
    if surnames() then name = name:match("^([^-]+)") or name end
    return W.Open(name, text)
end

-- What the file-locals call in place of the game's functions (the guard lines, addon/tests/test_hub_guard.py SHADOW_LINES).
function AmazingHub.PackWhisperOpenChat(line)
    if type(line) ~= "string" then return end
    local target, rest = line:match("^/[wW]%s+(%S+)%s?(.*)$")
    if not target then target, rest = line:match("^/whisper%s+(%S+)%s?(.*)$") end
    -- the line holds the name as /w takes it ("Ana-Lima" for "Ana Lima" on Forever): read it back first
    if target then return W.Open(target, rest) end
    -- Anything else would be text for the chat box: never written there.
    return false
end
function AmazingHub.PackWhisperSendTell(name)
    return AmazingHub.PackOpenWhisper(name)
end

return W
