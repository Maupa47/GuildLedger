----------------------------------------------------------------------
-- Amazing Hub - one loot system for the guild (Amazing Forever Guild Pack; our own file, not upstream)
-- docs/dev/loot-instructions.md phase L1; the hub's side in docs/addon/LOOT_AUDIT.md.
--   Points with a fixed price per item (the hub's "dkp") on every client, whatever a player saved: the system,
--   the guild's or a raid team's rule, the night's rule, wishlists and priority lists are bypassed by wrapping
--   the functions that read them, never by rewriting saved values. Without this file the hub is upstream again.
--   Every charge and award goes to the guild's points pool (a raid team's own pool is never chosen).
--   The numbers officers may change travel in the guild pool's config with the points snapshot.
-- Copied in by tools/rebrand-hub.py from addon/hub-extra/; edit it there.
----------------------------------------------------------------------
local LP = {}
AmazingHub.LootPack = LP

-- The pack's numbers (decisions of 2026-12-01, DECISIONS.md "Loot"). Nowhere else.
LP.DEFAULTS = {
    system = "dkp",
    osPercent = 67,          -- off spec pays 20 of 30 (answer A): floor(30 * 0.67 + 0.5) = 20
    floor = -30,             -- a guild member may go down to -30, never below (question 1, 2026-12-08)
    floorOutside = 0,        -- a player outside the guild down to 0 (answer B)
    itemCost = 30,
    cap = 90,
    bossAward = 10,
    autoAward = true,
    raidAward = 20,          -- per raid night (answer C)
    standby = 10,            -- the ready-made reason "Standby" (answer D)
    startingPoints = 30,     -- everybody starts at 30 (answer B)
    decayPct = 0,
    minAttendancePct = 0,
}
-- Pack keys in the guild pool's config: they travel with the points snapshot (LOOT_AUDIT section 8).
LP.KEYS = { osPercent = "packOsPct", floor = "packFloor", floorOutside = "packFloorOut", minAttendancePct = "packAtt" }
LP.RANGE = { osPercent = { 0, 200 }, floor = { -1000, 0 }, floorOutside = { -1000, 1000 }, minAttendancePct = { 0, 100 } }
LP.LABEL_MAX = 24        -- a response's label on the wire (LootRule:Encode)

local function points() return AmazingHub.Points end

-- The guild pool's config (db.points.config), or nil before the hub's data is there.
local function guildConfig()
    local db = AmazingHub.db
    local p = db and db.points
    return type(p) == "table" and type(p.config) == "table" and p.config or nil
end

-- A number in force: the guild pool's shared value, else the pack's default.
function LP.Get(name)
    local key = LP.KEYS[name]
    local cfg = guildConfig()
    if key then
        local v = cfg and cfg[key]
        if type(v) == "number" then return v end
        return LP.DEFAULTS[name]
    end
    local v = cfg and cfg[name]
    if v ~= nil then return v end
    return LP.DEFAULTS[name]
end

-- Officers: change a pack number; it travels with the next points snapshot, sent at once.
function LP.Set(name, value)
    if not (AmazingHub.IsOfficer and AmazingHub:IsOfficer()) then return nil, "Only officers can change the loot numbers." end
    local key, range = LP.KEYS[name], LP.RANGE[name]
    if not key then return nil, "unknown" end
    if value ~= nil then
        if type(value) ~= "number" or value ~= math.floor(value) or value < range[1] or value > range[2] then
            return nil, "out of range"
        end
    end
    local cfg = guildConfig()
    if not cfg then return nil, "The points are not loaded yet." end
    cfg[key] = value
    local P = points()
    if P and P.BroadcastSnapshot then pcall(P.BroadcastSnapshot, P, "") end
    return true
end

-- The officers' special items: { { id, to = "bank"|"de" }, ... }, in the guild pool's config (packItems), so they
-- travel with the points snapshot. Read checked: it came over the network.
LP.ITEMS_MAX = 40
function LP.Items()
    local cfg, out, seen = guildConfig(), {}, {}
    for _, e in ipairs(cfg and type(cfg.packItems) == "table" and cfg.packItems or {}) do
        local id = type(e) == "table" and e.id
        if type(id) == "number" and id == math.floor(id) and id >= 1 and id <= 9999999 and (e.to == "bank" or e.to == "de")
            and not seen[id] and #out < LP.ITEMS_MAX then
            seen[id] = true
            out[#out + 1] = { id = id, to = e.to }
        end
    end
    return out
end

-- Officers: add an item, change where it goes, or (to = nil) take it off the list.
function LP.SetItem(id, to)
    if not (AmazingHub.IsOfficer and AmazingHub:IsOfficer()) then return nil, "Only officers can change the loot numbers." end
    if type(id) ~= "number" or id < 1 or id > 9999999 or id ~= math.floor(id) then return nil, "That is not an item." end
    if to ~= nil and to ~= "bank" and to ~= "de" then return nil, "unknown" end
    local cfg = guildConfig()
    if not cfg then return nil, "The points are not loaded yet." end
    local list = {}
    for _, e in ipairs(LP.Items()) do if e.id ~= id then list[#list + 1] = e end end
    if to then
        if #list >= LP.ITEMS_MAX then return nil, "The list is full: remove an item first." end
        list[#list + 1] = { id = id, to = to }
    end
    cfg.packItems = list
    local P = points()
    if P and P.BroadcastSnapshot then pcall(P.BroadcastSnapshot, P, "") end
    return true
end

-- The price of an item in force: the guild's fixed price (no price by slot or by item).
function LP.Price()
    local c = guildConfig()
    local v = c and tonumber(c.itemCost)
    return v or LP.DEFAULTS.itemCost
end

function LP.OsPrice()
    return math.floor(LP.Price() * LP.Get("osPercent") / 100 + 0.5)
end

----------------------------------------------------------------------
-- The rule in force (pure but for the numbers above): FromLegacy("dkp") with the off-spec price, the labels
-- with the prices, and the floor. `rule.pack = true` marks it.
----------------------------------------------------------------------
local function label(text)
    text = text:gsub("[|;]", "")
    if #text > LP.LABEL_MAX then text = text:sub(1, LP.LABEL_MAX) end
    return text
end

function LP.Rule()
    local LR = AmazingHub.LootRule
    local rule = LR:FromLegacy("dkp", { entryCost = 0, minAttendancePct = LP.Get("minAttendancePct") })
    local price = LP.Price()
    for _, r in ipairs(rule.responses or {}) do
        if r.key == "MS" then
            r.cost = 1
            r.label = label("MS \194\183 " .. price)
        elseif r.key == "OS" then
            r.cost = LP.Get("osPercent") / 100
            r.label = label("OS \194\183 " .. LP.OsPrice())
        end
    end
    -- The floor depends on what the answer costs: the wrap of AnswerFor below (LP.Least).
    -- Recipes go to the bank character; officers hand them out (answer F).
    rule.exceptions = { { name = "Recipes to the guild bank", on = { cat = "recipe" }, to = "bank" } }
    for _, to in ipairs({ "bank", "de" }) do
        local ids = {}
        for _, e in ipairs(LP.Items()) do if e.to == to then ids[#ids + 1] = e.id end end
        if #ids > 0 then table.insert(rule.exceptions, 1, { name = "Special item", on = { items = ids }, to = to }) end
    end
    rule.pack = true
    return rule
end

-- The least points `name` needs for `answer`, so that paying does not take them below the floor (a hard limit: admin,
-- question 1, 2026-12-08), or nil without a limit. Outsiders have their own floor (answer B).
LP.NO_FLOOR = -1000
function LP.Least(name, answer, rule)
    local floor = LP.Get(LP.InGuild(name) and "floor" or "floorOutside")
    if type(floor) ~= "number" or floor <= LP.NO_FLOOR then return nil end
    return floor + AmazingHub.LootRule:PriceFor({ rollType = answer }, {}, LP.Price(), rule)
end

-- Is `name` (as a candidate is named) on the guild roster? Unknown while the roster loads: then treated as a
-- member (the milder floor never blocks a member wrongly).
function LP.InGuild(name)
    if type(name) ~= "string" or name == "" then return true end
    local Org = AmazingHub.Org
    local roster = Org and Org.Roster and Org.Roster()
    if type(roster) ~= "table" or next(roster) == nil then return true end
    local key = AmazingHub:GetPlayerKey(name:match("^([^-]+)") or name)
    return roster[key] ~= nil
end

----------------------------------------------------------------------
-- The wraps. Each checks that what it wraps exists; a missing piece leaves the hub as upstream has it.
----------------------------------------------------------------------
local function wrap(tbl, name, make)
    if type(tbl) == "table" and type(tbl[name]) == "function" then
        tbl[name] = make(tbl[name])
        return true
    end
    return false
end
LP.wrapped = {}

-- 1. Every client answers "dkp" (L1 item 2).
LP.wrapped.base = wrap(AmazingHub, "BaseLootSystem", function() return function() return LP.DEFAULTS.system end end)
LP.wrapped.here = wrap(AmazingHub, "LootSystemsHere", function(base)
    return function(self, ...)
        local list = base(self, ...)
        local out = {}
        for _, s in ipairs(type(list) == "table" and list or {}) do
            local id = type(s) == "table" and (s.id or s.key or s[1]) or s
            if id == LP.DEFAULTS.system then out[#out + 1] = s end
        end
        return #out > 0 and out or list
    end
end)

local LR = AmazingHub.LootRule
-- 2. The rule in force is the pack's, for the guild and for every raid team; no night's rule.
LP.wrapped.night = wrap(LR, "Night", function() return function() return nil end end)
LP.wrapped.rule = wrap(LR, "For", function() return function() return LP.Rule() end end)
-- 3. Nobody asked: no automatic destination (it would send a chat line and give the item away with no click);
--    the master looter decides (answer E: bind-on-equip to the bank, bound to the disenchanter).
LP.wrapped.unclaimed = wrap(LR, "ExceptionFor", function(base)
    return function(self, rule, item, unclaimed, ...)
        if unclaimed then return nil end
        return base(self, rule, item, unclaimed, ...)
    end
end)

-- 4. The floor (LP.Least), for members and outsiders, by what the answer costs. RegisterRollNow names the candidate for AnswerFor.
local current
local LM = AmazingHub.LootMaster
LP.wrapped.register = wrap(LM, "RegisterRollNow", function(base)
    return function(self, name, ...)
        current = name
        local ok, a, b, c = pcall(base, self, name, ...)
        current = nil
        if not ok then error(a, 0) end
        return a, b, c
    end
end)
LP.wrapped.answer = wrap(LR, "AnswerFor", function(base)
    return function(self, c, response, rule, ...)
        local answer, f = base(self, c, response, rule, ...)
        local r = rule or (self.Active and self:Active())
        local who = (type(c) == "table" and c.name) or current
        if answer and answer ~= "PASS" and type(r) == "table" and r.pack then
            local min = LP.Least(who, answer, r)
            if min and (c.dkp or 0) < min then
                return nil, { k = "points", min = min, act = "block" }
            end
        end
        return answer, f
    end
end)

--    And at the award: the points may have changed since the answer. Only where points are charged (an officer's click).
function LP.Refusal(name)
    local loot, P = LM.activeLoot, AmazingHub.Points
    local rule = loot and LM:Rule()
    if not (rule and rule.pack and P and AmazingHub.IsOfficer and AmazingHub:IsOfficer()) then return nil end
    local key = AmazingHub:GetPlayerKey(name)
    local row, has = LM.rolls and LM.rolls[key], P:Get(key) or 0
    local min = LP.Least(name, row and row.rollType, rule)
    if not min or has >= min then return nil end
    return string.format("%s has %d points and needs %d for this item: pick somebody else.", name, has, min)
end
LP.wrapped.award = wrap(LM, "AwardLoot", function(base)
    return function(self, name, silent, free, ...)
        local no = not free and type(name) == "string" and LP.Refusal(name)
        if no then
            self.packRefused = no   -- LootScreens.lua shows it in the loot table
            if AmazingHub.UserActed then AmazingHub.UserActed() end
            AmazingHub:Print(no)
            return
        end
        return base(self, name, silent, free, ...)
    end
end)

-- 5. No wishlist or priority shortcuts at announce (decision 4), whatever is saved.
LP.wrapped.prio = wrap(LM, "ResolvePrioList", function() return function() return nil end end)
LP.wrapped.council = wrap(LM, "ResolveWishlistCouncil", function() return function() return nil end end)
LP.wrapped.prioFor = wrap(LM, "PrioListFor", function() return function() return nil end end)

-- 6. One pool: the guild's (L1 item 8). Points.GetDBForCore stays: a snapshot for a team routes through it.
local P, CM = AmazingHub.Points, AmazingHub.CoreManager
LP.wrapped.pActive = wrap(P, "ActiveCore", function() return function() return "" end end)
LP.wrapped.pPool = wrap(P, "PoolOf", function() return function() return "" end end)
LP.wrapped.pDB = wrap(P, "GetDB", function(base)
    return function(self, ...)
        if CM and CM.GetPointsDB then
            local ok, db = pcall(CM.GetPointsDB, CM, "")
            if ok and db then return db end
        end
        return base(self, ...)
    end
end)
LP.wrapped.lmActive = wrap(LM, "ActiveCore", function() return function() return "" end end)
LP.wrapped.lmPool = wrap(LM, "LootPool", function() return function() return "" end end)
LP.wrapped.cfg = wrap(LM, "GetCfg", function(base)
    return function(self, ...)
        local cfg
        if CM and CM.GetLootConfig then
            local ok, c = pcall(CM.GetLootConfig, CM, "")
            if ok then cfg = c end
        end
        cfg = cfg or base(self, ...)
        if type(cfg) == "table" then
            -- what must not differ between master looters: no wishlist-only mode, the shared attendance minimum
            local out = {}
            for k, v in pairs(cfg) do out[k] = v end
            out.wishlistOnlyMode = false
            out.minAttendancePct = LP.Get("minAttendancePct")
            return out
        end
        return cfg
    end
end)

-- 7. One price: the guild's fixed price per item; no cost to enter a roll (LOOT_AUDIT finding 8).
LP.wrapped.price = wrap(P, "PriceOf", function() return function() return LP.Price() end end)
LP.wrapped.entry = wrap(P, "ChargeEntry", function() return function() return {} end end)

-- 8. The loot table opens by itself, and Alt + click starts a roll, only for an officer (L1 item 7).
local function officer() return AmazingHub.IsOfficer and AmazingHub:IsOfficer() or false end
LP.wrapped.opened = wrap(LM, "OnLootOpened", function(base)
    return function(self, ...)
        if not officer() then return end
        return base(self, ...)
    end
end)
LP.wrapped.bag = wrap(LM, "RollFromBagClick", function(base)
    return function(self, ...)
        if not officer() then return end
        return base(self, ...)
    end
end)

----------------------------------------------------------------------
-- Once per account (marker settings.packLoot = 1): Loot Master on (its old default was off and is saved in
-- every install), and the pack's numbers where the guild pool still holds the hub's own defaults. No
-- broadcast from this: an officer's next change sends the whole config.
----------------------------------------------------------------------
LP.MARKER = 1

function LP.ApplyDefaults(db)
    if type(db) ~= "table" or type(db.settings) ~= "table" then return false end
    if db.settings.packLoot == LP.MARKER then return false end
    db.settings.modules = db.settings.modules or {}
    db.settings.modules.lootMaster = true
    db.points = db.points or {}
    db.points.config = db.points.config or {}
    local c = db.points.config
    local function upstream(key, ...)
        local v = c[key]
        if v == nil then return true end
        for _, d in ipairs({ ... }) do if v == d then return true end end
        return false
    end
    if upstream("itemCost", 0) then c.itemCost = LP.DEFAULTS.itemCost end
    if upstream("cap", 0) then c.cap = LP.DEFAULTS.cap end
    if upstream("autoAward", false) then c.autoAward = LP.DEFAULTS.autoAward end
    if upstream("bossAward", 10) then c.bossAward = LP.DEFAULTS.bossAward end
    if upstream("raidAward", 0) then c.raidAward = LP.DEFAULTS.raidAward end
    if upstream("startingPoints", 0) then c.startingPoints = LP.DEFAULTS.startingPoints end
    if upstream("decayPct", 0) then c.decayPct = LP.DEFAULTS.decayPct end
    c.entryCost, c.gpRefIlvl = 0, 0
    c.reasons = type(c.reasons) == "table" and c.reasons or {}
    local has = false
    for _, r in ipairs(c.reasons) do if type(r) == "table" and r.key == "standby" then has = true end end
    if not has then table.insert(c.reasons, { key = "standby", name = "Standby", value = LP.DEFAULTS.standby }) end
    db.settings.packLoot = LP.MARKER
    return true
end

-- The hub starts its modules in order; CoreManager comes before LootMaster and Points (Core/Core.lua's list),
-- so the switch is on before LootMaster is asked whether to start.
LP.wrapped.init = wrap(CM, "Initialize", function(base)
    return function(self, ...)
        pcall(LP.ApplyDefaults, AmazingHub.db)
        return base(self, ...)
    end
end)

----------------------------------------------------------------------
-- L2: hide what does not belong (docs/dev/loot-instructions.md L2, docs/addon/LOOT_AUDIT.md section 1).
-- Hidden, not deleted: the code and the saved data stay; only screens, commands and lookups change.
-- AmazingHub.LootHidden(key) is asked by the patches of tools/rebrand-hub.py section 11.
----------------------------------------------------------------------
LP.HIDDEN = {
    ["sub:lists"] = true,                           -- Loot > Lists: wishlists, priorities, soft reserves
    scope = true, models = true, editor = true,     -- Loot > Rule: the core choice, the model picker, the rule editor
    autoAnnounce = true, wishlistOnlyMode = true, attTiebreaker = true, recvPenalty = true,
    core = true, mode = true, decayPct = true, decayRound = true, entryCost = true, refundPct = true,   -- Points
    equity = true,                                  -- Loot > History: the Equity page (admin, 2026-12-09)
    lists = true,                                   -- the popup's "Not on your lists"
}
function AmazingHub.LootHidden(key)
    if key == "att" then return (LP.Get("minAttendancePct") or 0) <= 0 end   -- shown while a minimum is set
    return LP.HIDDEN[key] == true
end

LP.SUB_LABELS = { rule = "Rules", accounts = "Points" }
function AmazingHub.LootSubLabel(key) return LP.SUB_LABELS[key] end

LP.NOT_HERE = "Not part of this guild's loot rules."
local function say(text)
    if AmazingHub.UserActed then AmazingHub.UserActed() end   -- the answer to a command is always shown
    if AmazingHub.Print then AmazingHub:Print(text) end
end

-- Wishlists, priority lists and soft reserves give nothing: no tooltip lines, no roster lines, no popup chips,
-- no "lists" mode in the loot table, no [SR] line.
local W, SR = AmazingHub.Wishlist, AmazingHub.SoftRes
LP.wrapped.interest = wrap(W, "GetItemInterest", function() return function() return {} end end)
LP.wrapped.listFor = wrap(W, "ListFor", function() return function() return nil end end)
LP.wrapped.srInRaid = wrap(SR, "GetInRaidReserves", function() return function() return {} end end)
LP.wrapped.srReserves = wrap(SR, "GetReserves", function() return function() return {} end end)
LP.wrapped.lmInterest = wrap(LM, "InterestFor", function() return function() return {} end end)
LP.wrapped.wishFrame = wrap(AmazingHub, "ShowWishlistFrame", function() return function() say(LP.NOT_HERE) end end)

-- The feature "Wishlist" never opens (its screen is the hidden Lists sub-tab).
do
    local UI = AmazingHub.UI
    local def = UI and UI.GetFeature and UI:GetFeature("wishlist")
    if type(def) == "table" then def.condition = function() return false end end
end

-- The loot table opens by itself for officers whatever "auto-announce" was saved (its switch is hidden).
local cfgWrapped = LM and LM.GetCfg
if cfgWrapped then
    LM.GetCfg = function(self, ...)
        local cfg = cfgWrapped(self, ...)
        if type(cfg) == "table" then cfg.autoAnnounce = true end
        return cfg
    end
end

-- /amazing wish..., /amazing softres..., /amazing open wishlist: one line, nothing opens.
function LP.Command(msg)
    local m = (type(msg) == "string" and msg or ""):lower():gsub("^%s+", "")
    if m:match("^wish") or m:match("^softres") or m:match("^open%s+wishlist")
        or m:match("^open%s+loot%s+lists") then
        say(LP.NOT_HERE)
        return true
    end
    return false
end
if type(SlashCmdList) == "table" and type(SlashCmdList.AMAZINGHUB) == "function" then
    local command = SlashCmdList.AMAZINGHUB
    SlashCmdList.AMAZINGHUB = function(msg, ...)
        if LP.Command(msg) then return end
        return command(msg, ...)
    end
end

return LP
