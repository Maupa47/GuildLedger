-- Amazing Hub developer features: the compatibility lab (docs/dev/archive/compat-instructions.md 10, phase K5).
-- One in-game session, one addon set per reload, a file Claude Code can read afterwards
-- (tools/compat-collect.py). Never in the CurseForge pack; only on the admin's own install.
--
--   /amazing lab sets              the sets, and which of their addons are installed
--   /amazing lab run <set> [style] remember the addon list once, switch on exactly the pack, BugSack and the set
--                                  (with their dependencies), reload; after the reload a smoke run clicks
--                                  through the hub by itself, then lists the manual steps
--   /amazing lab done [good|bad]   the manual steps are done: closes the run (good/bad overrides the verdict)
--   /amazing lab next              the next set in the list (the same as run <next set>)
--   /amazing lab bisect            the last bad set, halved over reloads until one or two addons are left
--   /amazing lab restore           the addon list (and style) exactly as before the first run, reload
--   /amazing lab status            where the round stands
--
-- Only this tool may switch other addons on and off (compat-instructions.md rule 3), and only for the character
-- that is logged in (the same per-character list the game's AddOns button edits). Results in
-- AmazingHubDevDB.lab: no chat text and no other players' names (errors keep their first line, quoted text blanked).
-- Every C_AddOns call is in Blizzard's AddOnsDocumentation.lua (forever branch); BugGrabber is read through its
-- public BugGrabber:GetDB() / GetSessionId() (!BugGrabber/BugGrabber.lua).

local Lab = {}
AmazingHubDevLab = Lab

-- Always on during a run: the pack, this addon and the error catcher.
Lab.BASE = { "GuildLedger", "AmazingHub", "AmazingHubDev", "!BugGrabber", "BugSack" }

-- The manual steps (compat-instructions.md 11), numbered as there; each set names the ones it needs.
Lab.MANUAL = {
    "Shift-click an item from your bags into chat and into the hub's craft search; click an item link in chat.",
    "Open the world map, change zone and continent, hover a guild dot, click a quest pin and a flight point.",
    "Left-click, right-click and drag the minimap button; open the hub with the guild key and with its key binding.",
    "Write a guild chat line and read one from somebody else (the tag); whisper someone from the member menu.",
    "At a bank and at the guild bank: open, change tab, close with ESC. At a mailbox: open, close.",
    "Open a profession window; open the hub's Crafts tab.",
    "In combat with a mob: open and close the hub, the map, the guild key; type /gl status.",
    "With a controller or the game's gamepad mode on: steps 2, 3 and 5, then press ESC twice.",
    "Press ESC with the hub open: it closes.",
}
local ALL = { 1, 2, 3, 4, 5, 6, 7, 9 }

-- The sets (compat-instructions.md 11, with the folder names of the corpus, docs/dev/compat/COMPAT_CORPUS.md). A name
-- ending in * takes every installed folder that starts with it. Addons doing the same job run in separate sets.
Lab.SETS = {
    { id = "S0", label = "baseline: the pack alone", addons = {}, manual = ALL },
    { id = "S1a", label = "EllesmereUI", addons = { "EllesmereUI*" }, manual = { 1, 2, 3, 4, 5, 9 } },
    { id = "S1b", label = "ClassicUI Forever", addons = { "ClassicUIForever" }, manual = { 2, 3, 5, 9 } },
    { id = "S1c", label = "ForeverUI", addons = { "ForeverUI" }, manual = { 2, 3, 5, 9 } },
    { id = "S1d", label = "NDui", addons = { "NDui*" }, manual = { 1, 3, 4, 5, 9 } },
    { id = "S1e", label = "DaylightUI", addons = { "DaylightUI*", "DaylightAddonSkins", "DaylightEssentials" }, manual = { 1, 3, 4, 5, 9 } },
    { id = "S1f", label = "FlareUI", addons = { "FlareUI" }, manual = { 3, 5, 9 } },
    { id = "S1g", label = "GW2 UI", addons = { "GW2_UI" }, manual = { 1, 3, 4, 5, 9 } },
    { id = "S1h", label = "SpartanUI", addons = { "SpartanUI" }, manual = { 3, 5, 9 } },
    { id = "S1i", label = "LUI", addons = { "LUI", "LUIOptions" }, manual = { 3, 5, 9 } },
    { id = "S1j", label = "frame movers and dark mode", addons = { "DarkMode", "MoveAny", "ForeverMove", "BetterBlizzFrames", "BlizzMove" }, manual = { 3, 5, 9 } },
    { id = "S2a", label = "OpenMap", addons = { "OpenMap*" }, manual = { 2 } },
    { id = "S2b", label = "Leatrix Maps", addons = { "Leatrix_Maps" }, manual = { 2 } },
    { id = "S2c", label = "Mapster", addons = { "Mapster" }, manual = { 2 } },
    { id = "S2d", label = "MapUtils", addons = { "MapUtils" }, manual = { 2 } },
    { id = "S2e", label = "BetterMaps", addons = { "BetterMaps" }, manual = { 2 } },
    { id = "S2f", label = "DandyMap", addons = { "DandyMap" }, manual = { 2 } },
    { id = "S2g", label = "High Fidelity World Map", addons = { "HighFidelityWorldMap*" }, manual = { 2 } },
    { id = "S2h", label = "map pins: Questie, HandyNotes, TomTom and friends", addons = { "Questie", "QuestieDB", "HandyNotes*",
        "TomTom", "TomTomTargetArrow", "RareScanner", "GatherLite", "ShortestPathForever", "MapCoords" }, manual = { 2 } },
    { id = "S3a", label = "square minimap and button collector", addons = { "BasicMinimap*", "MinimapButtonButton" }, manual = { 3 } },
    { id = "S3b", label = "SexyMap and HidingBar", addons = { "SexyMap", "HidingBar*" }, manual = { 3 } },
    { id = "S3c", label = "Mappy and MBB", addons = { "Mappy", "MBB" }, manual = { 3 } },
    { id = "S3d", label = "FarmHud, Node Sight, Leatrix Plus", addons = { "FarmHud", "NodeSight*", "Leatrix_Plus" }, manual = { 2, 3, 4 } },
    { id = "S4a", label = "Chattynator", addons = { "Chattynator" }, manual = { 1, 4 } },
    { id = "S4b", label = "Better Forever Chat", addons = { "BetterForeverChat" }, manual = { 1, 4 } },
    { id = "S4c", label = "Prat, TwitchEmotes, ChatCopyPaste", addons = { "Prat-3.0", "TwitchEmotes", "ChatCopyPaste" }, manual = { 1, 4 } },
    { id = "S4d", label = "WIM", addons = { "WIM" }, manual = { 4 } },
    { id = "S5a", label = "Baganator, Auctionator and the trade helpers", addons = { "Baganator", "Syndicator", "Auctionator",
        "SkillUpForever", "CraftProfit", "Mastercraft", "OneForAll", "ForeverMail", "ExtendedVendorForever", "Pawn", "KeepOrToss" },
        manual = { 1, 5, 6 } },
    { id = "S5b", label = "Bagnon", addons = { "Bagnon*" }, manual = { 1, 5 } },
    { id = "S5c", label = "BetterBags", addons = { "BetterBags*" }, manual = { 1, 5 } },
    { id = "S5d", label = "ArkInventory, TradeSkillMaster, Altoholic", addons = { "ArkInventory*", "TradeSkillMaster",
        "Altoholic*", "DataStore*" }, manual = { 1, 5, 6 } },
    { id = "S6a", label = "DBM, Details, Plater and combat helpers", addons = { "DBM-*", "Details*", "Plater", "ThreatClassic2",
        "GTFO", "ForeverAuras*", "TellMeWhen*", "GlowingBars" }, manual = { 7 } },
    { id = "S6b", label = "BigWigs, WeakAuras, Platynator", addons = { "BigWigs*", "LittleWigs*", "WeakAuras*", "Platynator", "Recount" },
        manual = { 7 } },
    { id = "S7", label = "the typical levelling member", addons = { "Questie", "QuestieDB", "RXPGuides", "GuideLime_TUGs_Forever",
        "Guidelime", "Leatrix_Plus", "ForeverQuestTint", "ForeverLootSparkles*", "GearQuestForever*", "ForeverDungeonJournal",
        "NaowhForever*", "TalentsForeverBook", "Immersion*", "DynamicCam", "Spy" }, manual = ALL },
    { id = "S8a", label = "another guild manager (the hub's upstream)", addons = { "Guild" .. "OS" }, manual = { 3, 4 } },
    { id = "S8b", label = "GuildRoster", addons = { "GuildRoster" }, manual = { 3, 4 } },
    { id = "S8c", label = "Guild Roster Manager", addons = { "Guild_Roster_Manager" }, manual = { 3, 4 } },
    { id = "S8d", label = "Attune and Total RP 3", addons = { "Attune", "totalRP3*" }, manual = { 4 } },
    { id = "S9a", label = "the game's gamepad mode alone (switch it on first)", addons = {}, manual = { 8 } },
    { id = "S9b", label = "ConsolePort", addons = { "ConsolePort*" }, manual = { 8 } },
    { id = "S9c", label = "Improved Forever", addons = { "ImprovedForever" }, manual = { 8 } },
    { id = "S10", label = "kitchen sink: the most common ones together", addons = { "Questie", "QuestieDB", "Leatrix_Plus",
        "Details*", "DBM-Core", "DBM-StatusBarTimers", "Baganator", "Syndicator", "Auctionator", "Chattynator", "WeakAuras",
        "Plater", "TomTom", "HandyNotes", "SexyMap", "MinimapButtonButton", "Pawn", "AtlasLootClassic*", "Altoholic*",
        "DataStore*", "GatherMate2*", "TradeSkillMaster", "RareScanner", "Spy", "DynamicCam" }, manual = ALL },
}

------------------------------------------------------------------------------------------------ pure helpers
-- (no game calls: addon/tests/hub_lab.lua runs them under plain Lua)

-- The installed folders a set names: exact names, and NAME* as a prefix.
function Lab.Resolve(patterns, installed)
    local out, seen = {}, {}
    for _, p in ipairs(patterns or {}) do
        local prefix = p:match("^(.-)%*$")
        for _, name in ipairs(installed) do
            local hit = prefix and name:sub(1, #prefix) == prefix or name == p
            if hit and not seen[name] then seen[name] = true; out[#out + 1] = name end
        end
    end
    return out
end

-- Everything `names` needs: the names themselves and their dependencies, recursively.
function Lab.Closure(names, depsOf)
    local out, seen = {}, {}
    local function add(n)
        if seen[n] then return end
        seen[n] = true
        out[#out + 1] = n
        for _, d in ipairs(depsOf(n) or {}) do add(d) end
    end
    for _, n in ipairs(names) do add(n) end
    return out
end

-- Bisect: the half to try next, and what is left when it fails or passes.
function Lab.Halves(list)
    local a, b = {}, {}
    local mid = math.ceil(#list / 2)
    for i, n in ipairs(list) do if i <= mid then a[#a + 1] = n else b[#b + 1] = n end end
    return a, b
end

-- One line of an error, safe to keep: first line, quoted text blanked, numbers in GUIDs dropped.
function Lab.Clean(msg)
    msg = tostring(msg or ""):match("^[^\n]*") or ""
    msg = msg:gsub("\"[^\"]*\"", "\"…\""):gsub("Player%-[%x%-]+", "Player-…")
    return msg:sub(1, 240)
end

-- A run is bad when a step or the manual part left anything: errors, blocked actions, step-backs.
function Lab.Verdict(run)
    local n = 0
    for _, s in ipairs(run.steps or {}) do n = n + #(s.records or {}) end
    n = n + #((run.manual and run.manual.records) or {})
    return n == 0 and "good" or "bad", n
end

------------------------------------------------------------------------------------------------ saved state
local function db()
    if type(AmazingHubDevDB) ~= "table" then AmazingHubDevDB = {} end
    local d = AmazingHubDevDB
    d.lab = type(d.lab) == "table" and d.lab or {}
    d.lab.runs = type(d.lab.runs) == "table" and d.lab.runs or {}
    return d.lab
end

local function say(s) print("|cff33ff99Amazing Hub lab|r: " .. s) end

------------------------------------------------------------------------------------------------ the addon list
local A = C_AddOns

local function me() return UnitGUID and UnitGUID("player") or nil end

-- Folder names of every addon in the list, Blizzard's own left out (the list's "secure" entries).
function Lab.Installed()
    local out = {}
    if not (A and A.GetNumAddOns and A.GetAddOnInfo) then return out end
    for i = 1, A.GetNumAddOns() do
        local name, _, _, _, _, security = A.GetAddOnInfo(i)
        if type(name) == "string" and security ~= "SECURE" and not name:find("^Blizzard_") then out[#out + 1] = name end
    end
    table.sort(out)
    return out
end

local function deps(name)
    if not (A and A.GetAddOnDependencies) then return {} end
    local t = { A.GetAddOnDependencies(name) }
    local out = {}
    for _, d in ipairs(t) do if type(d) == "string" and A.DoesAddOnExist and A.DoesAddOnExist(d) then out[#out + 1] = d end end
    return out
end

local function enabled(name)
    local s = A.GetAddOnEnableState(name, me())
    return type(s) == "number" and s > 0
end

local function version(name)
    local v = A.GetAddOnMetadata and A.GetAddOnMetadata(name, "Version")
    return type(v) == "string" and v:sub(1, 32) or "?"
end

-- Exactly `want` (a set of folder names) on, every other addon off, for this character.
local function apply(want)
    local guid = me()
    for _, name in ipairs(Lab.Installed()) do
        if want[name] then A.EnableAddOn(name, guid) else A.DisableAddOn(name, guid) end
    end
    if A.SaveAddOns then A.SaveAddOns() end
end

local function canReload()
    if InCombatLockdown and InCombatLockdown() then
        say("not in combat: try again once the fight is over.")
        return false
    end
    if not (A and A.EnableAddOn and A.DisableAddOn and A.GetAddOnEnableState and A.GetNumAddOns) then
        say("this client has no addon list functions; the lab cannot switch addons.")
        return false
    end
    return true
end

local function findSet(id)
    id = (id or ""):upper()
    for i, s in ipairs(Lab.SETS) do if s.id:upper() == id then return s, i end end
end

------------------------------------------------------------------------------------------------ starting a run
-- `names` = explicit folder list (bisect); otherwise the set's patterns.
local function start(set, style, names, bisect)
    if not canReload() then return end
    local L = db()
    if not L.saved then   -- the admin's own list, once, before anything changes
        local saved = {}
        for _, name in ipairs(Lab.Installed()) do saved[name] = enabled(name) end
        L.saved = saved
        L.savedStyle = type(AmazingHubDB) == "table" and AmazingHubDB.style or nil
        L.char = me()
    end
    local installed = Lab.Installed()
    local chosen = names or Lab.Resolve(set.addons, installed)
    if #set.addons > 0 and #chosen == 0 then
        return say(set.id .. ": none of its addons is installed. /amazing lab next skips it.")
    end
    local want = {}
    for _, n in ipairs(Lab.Closure(chosen, deps)) do want[n] = true end
    local base = {}
    for _, n in ipairs(Lab.BASE) do
        if A.DoesAddOnExist == nil or A.DoesAddOnExist(n) then base[#base + 1] = n end
    end
    for _, n in ipairs(Lab.Closure(base, deps)) do want[n] = true end
    local list = {}
    for n in pairs(want) do list[#list + 1] = n end
    table.sort(list)
    L.pending = { set = set.id, style = style, addons = list, chosen = chosen, bisect = bisect, at = time() }
    L.lastSet = set.id
    if style and AmazingHub and AmazingHub.Style and AmazingHub.Style.Choose then
        local ok, why = AmazingHub.Style:Choose(style)
        if not ok then return say("unknown style " .. tostring(style) .. " (" .. tostring(why) .. ").") end
    end
    apply(want)
    say(string.format("%s (%s): %d addons on, reloading.", set.id, set.label, #list))
    ReloadUI()
end

------------------------------------------------------------------------------------------------ recording
local blocked = {}   -- ADDON_ACTION_BLOCKED / _FORBIDDEN this session: { who, what }

local function sumN(t)
    local n = 0
    if type(t) == "table" then for _, r in pairs(t) do if type(r) == "table" then n = n + (tonumber(r.n) or 1) end end end
    return n
end

local function bugs()
    local B = BugGrabber
    if not (B and B.GetDB and B.GetSessionId) then return {} end
    local ok, list = pcall(B.GetDB, B)
    local ok2, sid = pcall(B.GetSessionId, B)
    local out = {}
    if ok and ok2 and type(list) == "table" then
        for _, e in ipairs(list) do
            if type(e) == "table" and e.session == sid then out[#out + 1] = e end
        end
    end
    return out
end

local function snapshot()
    local hubErr = type(AmazingHubDB) == "table" and type(AmazingHubDB.compat) == "table" and AmazingHubDB.compat.errors
    local glErr = type(GuildLedgerDB) == "table" and GuildLedgerDB.errs
    local counts = {}
    for _, e in ipairs(bugs()) do counts[e] = e.counter or 1 end
    local Ladder = AmazingHub and AmazingHub.Ladder
    return { hub = sumN(hubErr), gl = sumN(glErr), bugs = counts, blocked = #blocked,
        off = Ladder and Ladder.Off and #Ladder.Off() or 0 }
end

-- What happened between two snapshots, as plain records.
local function diff(a, b)
    local recs = {}
    if b.hub > a.hub then recs[#recs + 1] = { kind = "hub", n = b.hub - a.hub } end
    if b.gl > a.gl then recs[#recs + 1] = { kind = "guildledger", n = b.gl - a.gl } end
    for e, c in pairs(b.bugs) do
        local before = a.bugs[e] or 0
        if c > before then recs[#recs + 1] = { kind = "error", n = c - before, msg = Lab.Clean(e.message),
            stack = Lab.Clean(e.stack) } end
    end
    for i = a.blocked + 1, b.blocked do
        recs[#recs + 1] = { kind = "blocked", who = blocked[i][1], what = blocked[i][2] }
    end
    if b.off > a.off then recs[#recs + 1] = { kind = "stepback", n = b.off - a.off } end
    return recs
end

------------------------------------------------------------------------------------------------ the smoke run
local function window() return AmazingHub and AmazingHub.UI and AmazingHub.UI:GetMainWindow() end

local function anyMember()
    local f = window()
    if not f then return nil end
    local function walk(frame, depth)
        if depth > 5 or not frame then return nil end
        if type(frame.rows) == "table" then
            for _, r in pairs(frame.rows) do if type(r) == "table" and type(r.memberData) == "table" then return r.memberData end end
        end
        if frame.GetChildren then
            for _, c in ipairs({ frame:GetChildren() }) do
                local m = walk(c, depth + 1)
                if m then return m end
            end
        end
    end
    return walk(f.tabPanels and f.tabPanels.roster, 0)
end

local SETTINGS_PAGES = { "profile", "interface", "chat", "modules", "rules", "data" }

-- The steps, built when the run starts (the tabs depend on rank and settings).
function Lab.Steps()
    local UI = AmazingHub and AmazingHub.UI
    local steps = {}
    local function add(name, fn) steps[#steps + 1] = { name = name, fn = fn } end
    add("open the hub", function() local f = window(); if f then f:Show() end end)
    if UI and UI.VisibleFeatures then
        for _, def in ipairs(UI:VisibleFeatures("tab")) do
            add("tab " .. def.id, function() UI:OpenWindow(def.id) end)
            local subs = def.id == "settings" and SETTINGS_PAGES or def.subs
            for _, sub in ipairs(subs or {}) do
                add("tab " .. def.id .. " > " .. sub, function() UI:OpenWindow(def.id, sub) end)
            end
        end
    end
    add("title-bar search", function()
        if AmazingHub.Search then AmazingHub.Search:Show("e") end
    end)
    add("clear the search", function()
        if AmazingHub.PackSearch and AmazingHub.PackSearch.Fill then AmazingHub.PackSearch.Fill("") end
    end)
    add("member menu", function()
        if UI then UI:OpenWindow("roster") end
        local m = anyMember()
        if m then AmazingHub:ShowMemberContextMenu(nil, m) end
    end)
    add("close the menu", function() if CloseDropDownMenus then CloseDropDownMenus() end end)
    add("member detail", function()
        local m = anyMember()
        if m then AmazingHub:ShowMemberDetail(m) end
    end)
    add("close the detail", function() if AmazingHub.DetailFrame then AmazingHub.DetailFrame:Hide() end end)
    add("world map open", function() if ToggleWorldMap and not (WorldMapFrame and WorldMapFrame:IsShown()) then ToggleWorldMap() end end)
    add("world map close", function() if ToggleWorldMap and WorldMapFrame and WorldMapFrame:IsShown() then ToggleWorldMap() end end)
    add("/gl status", function() if SlashCmdList and SlashCmdList.GUILDLEDGER then SlashCmdList.GUILDLEDGER("status") end end)
    add("/amazing selftest", function() if AmazingHub.SelfTest then AmazingHub.SelfTest:Run() end end)
    add("close the hub", function() local f = window(); if f then f:Hide() end end)
    return steps
end

local STEP_GAP = 1.5

local function finishSmoke(run, set)
    run.smokeDone = time()
    local bad = 0
    for _, s in ipairs(run.steps) do if #s.records > 0 then bad = bad + 1 end end
    say(string.format("smoke run done: %d steps, %d with records. Now the manual steps:", #run.steps, bad))
    for _, i in ipairs((set and set.manual) or ALL) do say(string.format("  %d. %s", i, Lab.MANUAL[i])) end
    run.manualFrom = snapshot()
    say("then type /amazing lab done (or done bad, if you saw something the lab did not).")
end

local function smoke(run, set)
    local steps = Lab.Steps()
    local i = 0
    local function nextStep()
        i = i + 1
        local step = steps[i]
        if not step then return finishSmoke(run, set) end
        if InCombatLockdown and InCombatLockdown() then   -- wait the fight out; never act in combat
            i = i - 1
            return C_Timer.After(3, nextStep)
        end
        local before = snapshot()
        local ok, err = pcall(step.fn)
        C_Timer.After(STEP_GAP, function()
            local rec = { name = step.name, records = diff(before, snapshot()) }
            if not ok then table.insert(rec.records, 1, { kind = "lab", msg = Lab.Clean(err) }) end
            run.steps[#run.steps + 1] = rec
            nextStep()
        end)
    end
    say(string.format("%s: smoke run starts (%d steps, about %d seconds). Hands off for a moment.", run.set, #steps,
        math.ceil(#steps * STEP_GAP)))
    nextStep()
end

local function begin()
    local L = db()
    local p = L.pending
    if not p then return end
    L.pending = nil
    if C_CVar and C_CVar.SetCVar then pcall(C_CVar.SetCVar, "taintLog", "1") end   -- AllTheThings sets it to 0 at load
    local set = findSet(p.set) or { id = p.set, label = "?", manual = ALL }
    local versions = {}
    for _, n in ipairs(p.addons) do
        if A.IsAddOnLoaded and A.IsAddOnLoaded(n) then versions[n] = version(n) else versions[n] = "not loaded" end
    end
    local build = GetBuildInfo and (select(1, GetBuildInfo()) .. "." .. select(2, GetBuildInfo())) or "?"
    L.seq = (tonumber(L.seq) or 0) + 1   -- runs in the same second stay apart and in order
    local id = string.format("%s-%s", date("%Y%m%d-%H%M%S"), p.set)
    if L.runs[id] then id = id .. "-" .. L.seq end
    local run = { id = id, seq = L.seq, set = p.set, label = set.label, style = (AmazingHub and AmazingHub.Style and AmazingHub.Style.current) or p.style,
        bisect = p.bisect, chosen = p.chosen, addons = versions, build = build, started = time(), steps = {},
        gamepad = (InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled()) and true or false }
    L.runs[id] = run
    L.current = id
    C_Timer.After(8, function() smoke(run, set) end)   -- the hub's own login work settles first
end

------------------------------------------------------------------------------------------------ closing a run
local function bisectStep(L, run, verdict)
    local b = L.bisectState
    if not (b and run.bisect) then return end
    -- run.chosen was the half under test.
    if verdict == "bad" then b.left = run.chosen else
        local tested = {}
        for _, n in ipairs(run.chosen) do tested[n] = true end
        local rest = {}
        for _, n in ipairs(b.left) do if not tested[n] then rest[#rest + 1] = n end end
        b.left = rest
    end
    if #b.left <= 2 then
        say("bisect finished: " .. (#b.left > 0 and table.concat(b.left, " + ") or "nothing left (the error needs the whole set)")
            .. ". /amazing lab restore when you are done.")
        run.bisectResult = b.left
        L.bisectState = nil
        return
    end
    local half = Lab.Halves(b.left)
    say(string.format("bisect: %d addons left, next try %d of them.", #b.left, #half))
    start(findSet(b.set) or { id = b.set, label = "bisect" }, nil, half, true)
end

function Lab.Done(arg)
    local L = db()
    local run = L.current and L.runs[L.current]
    if not run then return say("no run is open. /amazing lab run <set> starts one.") end
    if not run.smokeDone then return say("the smoke run is still going; wait for its last line.") end
    run.manual = { records = diff(run.manualFrom or snapshot(), snapshot()) }
    run.manualFrom = nil
    local verdict, n = Lab.Verdict(run)
    if arg == "good" or arg == "bad" then verdict = arg end
    run.verdict, run.finished = verdict, time()
    L.current = nil
    say(string.format("%s closed: %s (%d records). Next: /amazing lab next, /amazing lab bisect or /amazing lab restore.",
        run.set, verdict, n))
    bisectStep(L, run, verdict)
end

function Lab.Bisect()
    local L = db()
    local last
    for _, r in pairs(L.runs) do
        if r.verdict == "bad" and not r.bisect and (not last or (r.seq or 0) > (last.seq or 0)) then last = r end
    end
    if not last then return say("no bad run to bisect yet.") end
    if not last.chosen or #last.chosen < 2 then return say(last.set .. " has only one addon: it is the one.") end
    L.bisectState = { set = last.set, left = last.chosen }
    local half = Lab.Halves(last.chosen)
    say(string.format("bisect %s: %d addons, trying %d first.", last.set, #last.chosen, #half))
    start(findSet(last.set), nil, half, true)
end

function Lab.Restore()
    if not canReload() then return end
    local L = db()
    if not L.saved then return say("nothing to restore: the lab has not changed your addon list.") end
    local want = {}
    for name, on in pairs(L.saved) do if on then want[name] = true end end
    -- folders installed since are left as they are now
    local guid = me()
    for _, name in ipairs(Lab.Installed()) do
        if L.saved[name] ~= nil then
            if want[name] then A.EnableAddOn(name, guid) else A.DisableAddOn(name, guid) end
        end
    end
    if A.SaveAddOns then A.SaveAddOns() end
    if type(AmazingHubDB) == "table" then AmazingHubDB.style = L.savedStyle end
    L.saved, L.savedStyle, L.pending, L.bisectState, L.current = nil, nil, nil, nil, nil
    say("your addon list is back as it was; reloading.")
    ReloadUI()
end

function Lab.Next()
    local L = db()
    local _, i = findSet(L.lastSet)
    local installed = Lab.Installed()
    for j = (i or 0) + 1, #Lab.SETS do
        local s = Lab.SETS[j]
        if #s.addons == 0 or #Lab.Resolve(s.addons, installed) > 0 then return start(s) end
    end
    say("that was the last set. /amazing lab restore brings your addons back.")
end

function Lab.ListSets()
    local installed = Lab.Installed()
    for _, s in ipairs(Lab.SETS) do
        local have = Lab.Resolve(s.addons, installed)
        say(string.format("%s  %s: %s", s.id, s.label, #s.addons == 0 and "pack only"
            or (#have == 0 and "|cff888888not installed|r" or (#have .. " addons"))))
    end
end

function Lab.Status()
    local L = db()
    local n = 0
    for _ in pairs(L.runs) do n = n + 1 end
    say(string.format("%d runs recorded; open run: %s; last set: %s; your list saved: %s.", n, tostring(L.current or "none"),
        tostring(L.lastSet or "none"), L.saved and "yes (restore brings it back)" or "no"))
end

function Lab.Command(arg)
    arg = (arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local verb, rest = arg:match("^(%S*)%s*(.-)$")
    verb = (verb or ""):lower()
    if verb == "run" then
        local id, style = rest:match("^(%S+)%s*(%S*)$")
        local set = findSet(id)
        if not set then return say("which set? /amazing lab sets lists them.") end
        return start(set, style ~= "" and style:lower() or nil)
    elseif verb == "done" then return Lab.Done(rest:lower())
    elseif verb == "next" then return Lab.Next()
    elseif verb == "bisect" then return Lab.Bisect()
    elseif verb == "restore" then return Lab.Restore()
    elseif verb == "sets" then return Lab.ListSets()
    elseif verb == "status" then return Lab.Status()
    end
    say("/amazing lab sets | run <set> [classic|forever|modern] | done [good|bad] | next | bisect | restore | status")
end

------------------------------------------------------------------------------------------------ events
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("ADDON_ACTION_BLOCKED")
f:RegisterEvent("ADDON_ACTION_FORBIDDEN")
f:SetScript("OnEvent", function(_, event, who, what)
    if event == "PLAYER_LOGIN" then
        local ok, err = pcall(begin)
        if not ok then say("could not start the run: " .. Lab.Clean(err)) end
    else
        blocked[#blocked + 1] = { tostring(who), tostring(what) }
    end
end)
