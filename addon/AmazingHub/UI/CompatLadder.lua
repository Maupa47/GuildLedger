----------------------------------------------------------------------
-- Amazing Hub - self-repair (other addons; docs/dev/compat-instructions.md 9.3, phase K4)
-- (Amazing Forever Guild Pack 0.8.0; our own file, not upstream.)
--
-- The features that touch what other addons also touch each have a ladder of steps (normal first). A feature
-- steps down one rung for the rest of the session when
--   - its check fails up front: the native gamepad UI is on, or a known addon owns the same job (REGISTRY,
--     decision D2, 2026-11-30), or
--   - the breaker trips: 3 recorded errors in that feature within 60 s, or 10 in a session (CompatGuard.lua
--     hands every record to Strike).
-- A trip is saved with the pack version, the client build and the addon set. Next session the feature starts
-- normally again (probation); if it tripped in the two sessions before with the same version, build and addon
-- set, it starts stepped down until one of those changes or the player presses "Try every feature again"
-- (/amazing compat, or /amazing compat reset).
-- Silent (decision D3): no chat line when it happens; the window's footer says "N off", /amazing compat says
-- which and why, and the first time the player opens the hub afterwards one line says so.
-- Never: disable or change another addon, retry in a loop, hide a step-back from /amazing compat.
--
-- Copied in by tools/rebrand-hub.py from addon/hub-extra/; edit it there.
----------------------------------------------------------------------
local L = {}
AmazingHub.Ladder = L

-- feature = { steps (normal first), label }. Code that a step switches off asks L:On(feature).
L.FEATURES = {
    guildkey   = { steps = { "swap", "off" }, label = "Guild key opens Amazing Hub" },
    chattag    = { steps = { "on", "off" }, label = "Tag in front of guild chat lines" },
    minimap    = { steps = { "button", "hidden" }, label = "Minimap button" },
    shiftclick = { steps = { "on", "off" }, label = "Shift + click on items into the hub" },
}
-- Errors in these hub files count against a feature (a guard that knows its feature says so itself).
L.FILES = { Minimap = "minimap", ChatTweaks = "chattag", ChatTag = "chattag" }
L.BURST, L.BURST_WINDOW, L.SESSION_MAX = 3, 60, 10

-- Known addons (from the corpus scan, docs/dev/COMPAT_REPORT.md part 3). folder = { feature, reason, version the
-- adapter was written against }. Each only chooses one of our own steps: nothing of theirs is touched.
-- Optional: active = function returning false when the player has switched that part of the other addon off
-- (read through the addon's own public getter, never its saved tables; any doubt counts as on), and fix = where
-- the player switches it off in that addon, shown by /amazing compat. We never switch it off ourselves.
L.REGISTRY = {
    ClassicUIForever = { "guildkey", "ClassicUI Forever opens its own guild window on the guild key", "0.65.2" },
    EllesmereUIBlizzardSkin = { "guildkey",
        "EllesmereUI restyles Blizzard's guild window: it is left alone instead of being swapped", "9.9.6",
        -- EllesmereUIBlizzardSkin.lua: EllesmereUI.GetBlizzWindowStyle(winKey) -> "off" | "eui" | "modern" | "blizzard"
        active = function()
            local E = EllesmereUI
            local get = type(E) == "table" and E.GetBlizzWindowStyle
            if type(get) ~= "function" then return true end
            local ok, style = pcall(get, "guild")
            return not (ok and style == "off")
        end,
        fix = "type /eui, open Blizzard Skins+ > Blizzard Window Skins, switch Guild & Communities off, then type /reload",
    },
}
-- The hub's upstream, which does the same swap (2.9.7). Its name is never shown in game (decision 2026-11-14), so
-- the folder name is put together here and the reason does not say it.
L.REGISTRY["Guild" .. "OS"] = { "guildkey", "another guild manager addon takes the guild key as well", "2.9.7" }

local state = { step = {}, why = {}, times = {}, count = {}, told = false }
L.state = state

local function now() return (GetServerTime and GetServerTime()) or time() end

local function store()
    local db = AmazingHubDB
    if type(db) ~= "table" then return nil end
    db.compat = type(db.compat) == "table" and db.compat or {}
    db.compat.strikes = type(db.compat.strikes) == "table" and db.compat.strikes or {}
    return db.compat
end

local function context()
    local G = AmazingHub.CompatGuard
    local set = G and G.AddonSet and G.AddonSet() or "?"
    local build = "?"
    if GetBuildInfo then
        local v, b = GetBuildInfo()
        build = tostring(v) .. "." .. tostring(b)
    end
    return { set = set, ver = AmazingHub.VERSION, build = build }
end

local function loaded(name)
    local A = C_AddOns
    return A and A.IsAddOnLoaded and A.IsAddOnLoaded(name) and true or false
end

-- The checks made up front, by feature: a reason when the feature must not run now.
function L.Check(feature)
    if feature == "guildkey" then
        if InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() then
            return "the native gamepad interface is on (closing Blizzard's guild window from an addon can stop the controller)"
        end
        for name, entry in pairs(L.REGISTRY) do
            if entry[1] == feature and loaded(name) then
                local on = true
                if type(entry.active) == "function" then
                    local ok, res = pcall(entry.active)
                    on = not ok or res ~= false
                end
                if on then
                    return entry.fix and (entry[2] .. ". To give the guild key back to the hub: " .. entry.fix) or entry[2]
                end
            end
        end
    elseif feature == "minimap" then
        if not Minimap then return "this interface has no minimap" end
    end
    return nil
end

-- Whether a feature runs at its normal step now. An unknown or nil feature is always on.
function L:On(feature)
    local def = feature and L.FEATURES[feature]
    if not def then return true end
    if (state.step[feature] or 1) > 1 then return false end
    local why = L.Check(feature)
    if why then
        self:Down(feature, why, true)
        return false
    end
    return true
end

-- One rung down. `check` = a check failed (not an error): nothing is saved for it.
function L:Down(feature, why, check, sig)
    local def = L.FEATURES[feature]
    if not def then return end
    local step = math.min((state.step[feature] or 1) + 1, #def.steps)
    if state.step[feature] == step then return end
    state.step[feature], state.why[feature] = step, why
    state.told = false
    if not check then
        local db = store()
        if db then
            local s = db.strikes[feature] or {}
            local c = context()
            s[#s + 1] = { session = db.session or 0, set = c.set, ver = c.ver, build = c.build, sig = sig, at = now() }
            while #s > 5 do table.remove(s, 1) end
            db.strikes[feature] = s
        end
    end
    L.Apply(feature)
    L.UpdateMark()
end

-- An error in `feature` (CompatGuard.Note): the breaker.
function L:Strike(feature, sig)
    feature = L.FILES[feature] or feature
    if not L.FEATURES[feature] or (state.step[feature] or 1) > 1 then return end
    local t, list = now(), state.times[feature] or {}
    list[#list + 1] = t
    while list[1] and t - list[1] > L.BURST_WINDOW do table.remove(list, 1) end
    state.times[feature] = list
    state.count[feature] = (state.count[feature] or 0) + 1
    if #list >= L.BURST or state.count[feature] >= L.SESSION_MAX then
        self:Down(feature, string.format("it failed %d times (error %s)", state.count[feature], tostring(sig)), false, sig)
    end
end

-- What a step means in the game.
function L.Apply(feature)
    if feature == "minimap" then
        local btn = AmazingHub.minimapButton
        local on = (state.step.minimap or 1) == 1 and (not AmazingHub.IsMinimapShown or AmazingHub:IsMinimapShown())
        if btn then btn:SetShown(on and true or false) end
    end
end

-- At start: a feature that tripped in the two sessions before, with the same version, build and addon set, starts
-- stepped down (held). Otherwise it starts normally (probation).
function L.Start()
    local db = store()
    if not db then return end
    db.session = (db.session or 0) + 1
    local c = context()
    for feature, s in pairs(db.strikes) do
        local a, b = s[#s], s[#s - 1]
        local same = function(x) return x and x.set == c.set and x.ver == c.ver and x.build == c.build end
        if L.FEATURES[feature] and same(a) and same(b) and a.session == db.session - 1 and b.session == db.session - 2 then
            state.step[feature] = 2
            state.why[feature] = "it failed in the last two sessions with the same addons (error " .. tostring(a.sig) .. ")"
            L.Apply(feature)
        end
    end
    L.UpdateMark()
end

-- "Try every feature again": back to normal, the saved trips forgotten.
function L:Reset()
    state.step, state.why, state.times, state.count = {}, {}, {}, {}
    local db = store()
    if db then db.strikes = {} end
    for feature in pairs(L.FEATURES) do L.Apply(feature) end
    L.UpdateMark()
end

function L.Off()
    local out = {}
    for feature, def in pairs(L.FEATURES) do
        if (state.step[feature] or 1) > 1 then
            out[#out + 1] = { feature = feature, label = def.label, step = def.steps[state.step[feature]], why = state.why[feature] }
        end
    end
    table.sort(out, function(a, b) return a.feature < b.feature end)
    return out
end

-- A reason and what the player can do about it, apart (the reason may carry the fix after FIX_SEP).
L.FIX_SEP = ". To give the guild key back to the hub: "
function L.SplitWhy(why)
    why = tostring(why)
    local at = why:find(L.FIX_SEP, 1, true)
    if not at then return why, nil end
    return why:sub(1, at - 1), why:sub(at + #L.FIX_SEP)
end

-- What the player can do, one sentence per stepped-back feature that has a fix (shown apart, in gold).
function L.Fixes()
    local out = {}
    for _, o in ipairs(L.Off()) do
        local _, fix = L.SplitWhy(o.why)
        if fix then out[#out + 1] = string.format("%s: %s.", o.label, fix) end
    end
    return out
end

function L:ReportLines()
    local lines = {}
    for feature in pairs(L.FEATURES) do L:On(feature) end   -- run the checks, so the report is current
    for _, o in ipairs(L.Off()) do
        local because, fix = L.SplitWhy(o.why)
        lines[#lines + 1] = string.format("Stepped back: %s (now: %s), because %s.", o.label, o.step, because)
        if fix then lines[#lines + 1] = "    WHAT TO DO: " .. fix .. "." end
    end
    if #lines == 0 then lines[1] = "Stepped back: nothing, every feature runs normally" end
    return lines
end

-- The quiet mark: the footer says how many features are off; the first open afterwards says it once.
function L.UpdateMark()
    local f = AmazingHub.RosterFrame
    local v = f and f.versionText
    if not v then return end
    local off = #L.Off()
    v:SetText("v" .. tostring(AmazingHub.VERSION or "") .. (off > 0 and string.format("  ·  %d off (/amazing compat)", off) or ""))
end

function L.OnOpen()
    L.UpdateMark()
    local off = L.Off()
    if #off == 0 or state.told then return end
    state.told = true
    local names = {}
    for _, o in ipairs(off) do names[#names + 1] = o.label end
    AmazingHub:Print("Switched off because of other addons: " .. table.concat(names, "; ") .. ". /amazing compat shows why.")
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    pcall(L.Start)
    for feature in pairs(L.FEATURES) do pcall(L.On, L, feature) end
end)

-- The window: the mark, and the line the first time it opens.
local UI = AmazingHub.UI
local getWindow = UI and UI.GetMainWindow
if getWindow then
    function UI:GetMainWindow(...)
        local win = getWindow(self, ...)
        if win and not win.__amzLadder then
            win.__amzLadder = true
            win:HookScript("OnShow", function() pcall(L.OnOpen) end)
            pcall(L.UpdateMark)
        end
        return win
    end
end
