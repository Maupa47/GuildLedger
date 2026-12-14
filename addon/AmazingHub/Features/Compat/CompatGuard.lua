----------------------------------------------------------------------
-- Amazing Hub - the black box (other addons; docs/dev/archive/compat-instructions.md 9.2, phase K3b)
-- (Amazing Forever Guild Pack 0.8.0; our own file, not upstream.)
--
-- Every error the hub's guards catch (AmazingHub:SafeCall, AmazingHub.GuardFeature, the start-up, the core events
-- and timers: our patches there hand them to AmazingHub:RecordError, which calls Note here) is kept,
-- grouped by signature, in the saved data (AmazingHubDB.compat.errors, at most RING), with:
--   sig      8 hex: the message with numbers and quoted text taken out, and the first line of the stack that is ours
--   msg      the message (shortened), stack (ours and the first frames of other addons, shortened)
--   feature  the feature that failed (given by the guard, else the hub file at the top of the stack)
--   n, first, last, ver (pack), build (client), combat, lockdown, foreign (other addons' folders in the stack or
--   message), set (a short hash of the loaded addon list)
-- Never a secret value (tested before tostring), never chat text, never another player's name: messages are the
-- Lua error texts, cut at MSG_MAX.
--
-- A signature seen for the first time this session goes to GuildLedger (GuildLedgerAPI.ReportError), which may tell
-- the guild's collectors (decision 2026-11-30, shared/schema.md 5, kind E). The breaker (CompatLadder.lua) hears
-- every record. /amazing compat shows it all in one copy box.
--
----------------------------------------------------------------------
local G = {}
AmazingHub.CompatGuard = G

G.RING = 100
G.MSG_MAX, G.STACK_MAX = 240, 900
local OURS = { AmazingHub = true, GuildLedger = true, AmazingHubDev = true }

local session = { seen = {}, pending = {} }   -- signatures told this session; records before the saved data exists
G.session = session

local function now() return (GetServerTime and GetServerTime()) or time() end

local function secret(v)
    local C = AmazingHub.Compat
    return C and C.IsSecret and C.IsSecret(v) or false
end

local function text(v)
    if secret(v) then return "an error with a secret value" end
    local ok, s = pcall(tostring, v)
    return ok and s or "error"
end

-- A short, stable hash: the same text gives the same 8 hex digits on every client.
function G.Hash(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
    return string.format("%08x", h)
end

-- The message without what changes from call to call (numbers, quoted text, addresses), for the signature.
function G.Normalise(msg)
    return (msg:gsub("Interface[/\\]AddOns[/\\]", ""):gsub("0x%x+", "#"):gsub("%d+", "#")
        :gsub("\"[^\"]*\"", "\"\""):gsub("'[^']*'", "''"))
end

-- The other addons named in a stack or message: folder names after AddOns/, ours and Blizzard's left out.
function G.Foreign(...)
    local out, seen = {}, {}
    for i = 1, select("#", ...) do
        local s = select(i, ...)
        if type(s) == "string" then
            for name in s:gmatch("AddOns[/\\]([%w_%-%.!]+)[/\\]") do
                if not OURS[name] and not name:find("^Blizzard_") and not seen[name] then
                    seen[name] = true
                    out[#out + 1] = name
                end
            end
        end
    end
    return out
end

-- The hub file at the top of the stack, as a feature name ("CraftOrders", "Minimap"). Any depth of folders
-- (cleanup C4a: Features/Raids/AuditPanel.lua, Features/Loot/UI/LootCouncil.lua): the file's name, as before.
function G.FeatureOf(stack, msg)
    for _, s in ipairs({ stack or "", msg or "" }) do
        local file = s:match("AmazingHub[/\\][%w_/\\]-([%w_]+)%.lua")
        if file then return file end
    end
    return "unknown"
end

-- The loaded addons, sorted, and a short hash of them (the "addon set").
function G.AddonSet()
    local names, A = {}, C_AddOns
    if A and A.GetNumAddOns and A.GetAddOnInfo and A.IsAddOnLoaded then
        for i = 1, A.GetNumAddOns() or 0 do
            local name = A.GetAddOnInfo(i)
            if type(name) == "string" and A.IsAddOnLoaded(i) then names[#names + 1] = name end
        end
    end
    table.sort(names)
    return G.Hash(table.concat(names, ",")), names
end

local function build()
    if GetBuildInfo then
        local v, b = GetBuildInfo()
        return text(v) .. "." .. text(b)
    end
    return "?"
end

function G.Store()
    local db = AmazingHubDB
    if type(db) ~= "table" then return nil end
    db.compat = type(db.compat) == "table" and db.compat or {}
    db.compat.errors = type(db.compat.errors) == "table" and db.compat.errors or {}
    return db.compat
end

local function firstOurLine(stack)
    for line in (stack or ""):gmatch("[^\n]+") do
        if line:find("AmazingHub[/\\]") then return (line:gsub(":%d+:", ":#:")) end
    end
    return ""
end

-- One error: grouped by signature, saved, handed to the breaker and (first time this session) to GuildLedger.
function G.Note(msg, stack, feature)
    msg, stack = text(msg), stack and text(stack) or nil
    -- Blocked actions are recorded by the hub's probe for every addon: only ours are kept beyond the session.
    local blocked = msg:match("^ADDON_ACTION_%u+: (%S+) tried") or msg:match("^MACRO_ACTION_%u+: (%S+) tried")
    if blocked and not OURS[blocked] then return end
    feature = feature or G.FeatureOf(stack, msg)
    local sig = G.Hash(G.Normalise(msg) .. "|" .. firstOurLine(stack))
    local setHash = G.AddonSet()
    local t = now()
    local rec = {
        -- Lua's own messages quote code names in single quotes ('field', 'method'): kept. Double-quoted text comes
        -- from data (it may be a name or a chat line): blanked before it is saved.
        sig = sig, msg = (msg:gsub("\"[^\"]*\"", "\"…\"")):sub(1, G.MSG_MAX), stack = stack and stack:sub(1, G.STACK_MAX) or nil,
        feature = feature, n = 1, first = t, last = t, ver = AmazingHub.VERSION, build = build(),
        combat = InCombatLockdown and InCombatLockdown() and true or false,
        lockdown = (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()) and true or false,
        foreign = G.Foreign(stack, msg), set = setHash,
    }
    local store = G.Store()
    if store then
        G.Merge(store.errors, rec)
    else
        session.pending[#session.pending + 1] = rec
    end
    local L = AmazingHub.Ladder
    if L and L.Strike then pcall(L.Strike, L, feature, sig) end
    if not session.seen[sig] then
        session.seen[sig] = true
        local api = GuildLedgerAPI
        if type(api) == "table" and type(api.ReportError) == "function" then
            pcall(api.ReportError, sig, feature, rec.foreign)
        end
    end
    return rec
end

-- Into the ring: the same signature counts up, the oldest goes when the ring is full.
function G.Merge(ring, rec)
    for _, r in ipairs(ring) do
        if r.sig == rec.sig then
            r.n, r.last = (r.n or 1) + (rec.n or 1), rec.last
            r.ver, r.build, r.set, r.combat, r.lockdown = rec.ver, rec.build, rec.set, rec.combat, rec.lockdown
            for _, f in ipairs(rec.foreign or {}) do
                local have = false
                for _, g in ipairs(r.foreign or {}) do if g == f then have = true end end
                if not have and #(r.foreign or {}) < 5 then r.foreign = r.foreign or {}; r.foreign[#r.foreign + 1] = f end
            end
            return r
        end
    end
    ring[#ring + 1] = rec
    table.sort(ring, function(a, b) return (a.last or 0) > (b.last or 0) end)
    while #ring > G.RING do table.remove(ring) end
    return rec
end

-- Records made before the saved data was loaded go in once it is.
function G.Flush()
    local store = G.Store()
    if not store then return end
    for _, rec in ipairs(session.pending) do G.Merge(store.errors, rec) end
    session.pending = {}
end

----------------------------------------------------------------------
-- The report (/amazing compat): what a member pastes into Discord.
----------------------------------------------------------------------
function G.Report()
    local lines = {}
    local function add(s) lines[#lines + 1] = s end
    local api = type(GuildLedgerAPI) == "table" and GuildLedgerAPI or nil
    add("Amazing Hub " .. text(AmazingHub.VERSION) .. ", GuildLedger " .. text(api and api.Version and api.Version() or "-")
        .. ", client " .. build() .. ", " .. text(GetLocale and GetLocale() or "?"))
    local setHash, names = G.AddonSet()
    local A = C_AddOns
    local list = {}
    for _, n in ipairs(names) do
        local v = A and A.GetAddOnMetadata and A.GetAddOnMetadata(n, "Version") or nil
        list[#list + 1] = n .. ((type(v) == "string" and v ~= "") and (" " .. v) or "")
    end
    add(string.format("Addons loaded (%d, set %s): %s", #names, setHash, table.concat(list, ", ")))
    local L = AmazingHub.Ladder
    for _, line in ipairs(L and L.ReportLines and L:ReportLines() or {}) do add(line) end
    local store = G.Store()
    local errs = store and store.errors or session.pending
    add(string.format("Errors recorded: %d kinds", #errs))
    for i, r in ipairs(errs) do
        if i > 20 then add("…") break end
        add(string.format("[%s] %s ×%d, %s, last %s%s%s", r.sig, text(r.feature), r.n or 1, text(r.ver),
            date("%Y-%m-%d %H:%M", r.last or 0), r.combat and ", in combat" or "",
            (r.foreign and #r.foreign > 0) and (", with " .. table.concat(r.foreign, ", ")) or ""))
        add("  " .. text(r.msg))
        if r.stack then
            local n = 0
            for line in r.stack:gmatch("[^\n]+") do
                n = n + 1
                if n > 4 then break end
                add("    " .. line)
            end
        end
    end
    if api and api.GetCompat then
        local ok, gl = pcall(api.GetCompat)
        if ok and type(gl) == "table" then
            add(string.format("GuildLedger: %d error(s) this session; heard from members: %d", gl.errors or 0, gl.heard or 0))
            for _, line in ipairs(gl.lines or {}) do add("  " .. text(line)) end
        end
    end
    return table.concat(lines, "\n")
end

local frame
function G.Show()
    local UI, C = AmazingHub.UI, AmazingHub.Colors
    if not frame then
        frame = UI:CreatePanel(UIParent, "AmazingHubCompatReport")
        frame:SetSize(620, 460)
        frame:SetPoint("CENTER")
        frame:SetFrameStrata("DIALOG")
        frame:EnableMouse(true)
        frame:SetMovable(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", function(s) s:StartMoving() end)
        frame:SetScript("OnDragStop", function(s) s:StopMovingOrSizing() end)
        local title = UI:CreateText(frame, "Other addons: report (Ctrl+A, Ctrl+C, paste it in Discord)", 13,
            C.gold.r, C.gold.g, C.gold.b)
        title:SetPoint("TOPLEFT", 12, -10)
        local close = UI:CreateCloseButton(frame)
        close:SetPoint("TOPRIGHT", -6, -6)
        close:SetScript("OnClick", function() frame:Hide() end)
        -- What the player can do, apart and in gold above the report (a member read past it inside the text).
        local todo = UI:CreateText(frame, "", 12, C.gold.r, C.gold.g, C.gold.b)
        todo:SetPoint("TOPLEFT", 12, -34)
        todo:SetWidth(596)
        todo:SetJustifyH("LEFT")
        frame.todo = todo
        local area = UI:CreateTextArea(frame, 596, 360)
        area:SetPoint("TOPLEFT", 12, -34)
        frame.area = area
        local again = UI:CreateButton(frame, "Try every feature again", 190, 24)
        again:SetPoint("BOTTOMLEFT", 12, 12)
        again:SetScript("OnClick", function()
            if AmazingHub.Ladder then AmazingHub.Ladder:Reset() end
            G.Refresh()
        end)
        local clear = UI:CreateButton(frame, "Clear the records", 150, 24)
        clear:SetPoint("LEFT", again, "RIGHT", 8, 0)
        clear:SetScript("OnClick", function()
            local store = G.Store()
            if store then store.errors = {} end
            G.Refresh()
        end)
        table.insert(UISpecialFrames, "AmazingHubCompatReport")
    end
    G.Refresh()
    frame:Show()
end

function G.Refresh()
    if not frame then return end
    local L = AmazingHub.Ladder
    local fixes = (L and L.Fixes) and L.Fixes() or {}
    local shift = 0
    if frame.todo then
        if #fixes > 0 then
            frame.todo:SetText("What to do:\n" .. table.concat(fixes, "\n"))
            shift = (frame.todo.GetStringHeight and frame.todo:GetStringHeight() or 30) + 10
        else
            frame.todo:SetText("")
        end
        frame.area:ClearAllPoints()
        frame.area:SetPoint("TOPLEFT", 12, -34 - shift)
        if frame.area.SetHeight then frame.area:SetHeight(360 - shift) end
    end
    frame.area.edit:SetText(G.Report())
    frame.area.edit:HighlightText()
    frame.area.edit:SetFocus()
end

-- /amazing compat [test <feature> | reset]
function G.Command(arg)
    arg = (arg or ""):lower()
    local feature = arg:match("^test%s+(%S+)")
    if feature then
        if not AmazingHubDevFeatures then
            return AmazingHub:Print("The error test is part of the developer addon.")
        end
        -- A made-up error in that feature, through the same path a real one takes.
        AmazingHub:RecordError("compat test: a made-up error in " .. feature, debugstack and debugstack(1, 4, 0) or nil, feature)
        return AmazingHub:Print("Recorded a test error in " .. feature .. ".")
    end
    if arg == "reset" then
        if AmazingHub.Ladder then AmazingHub.Ladder:Reset() end
        return AmazingHub:Print("Every feature is on again.")
    end
    G.Show()
end

-- The saved data is there after ADDON_LOADED; the login is late enough for the addon list.
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function() pcall(G.Flush) end)
