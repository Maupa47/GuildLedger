----------------------------------------------------------------------
-- Amazing Hub - one loot system for the guild (Amazing Forever Guild Pack; our own file, not upstream)
-- docs/dev/archive/loot-instructions.md phase L1; the hub's side in docs/dev/archive/LOOT_AUDIT.md.
--   Points with a fixed price per item (the hub's "dkp") on every client, whatever a player saved: the system,
--   the guild's or a raid team's rule, the night's rule, wishlists and priority lists are bypassed: the functions
--   that read them ask this file first, by name (cleanup C4b; they were wrapped before), never by rewriting saved
--   values. Without this file the hub is upstream again.
--   Every charge and award goes to the guild's points pool (a raid team's own pool is never chosen).
--   The numbers officers may change travel in the guild pool's config with the points snapshot.
----------------------------------------------------------------------
local LP = {}
AmazingHub.LootPack = LP

-- The pack's numbers (decisions of 2026-12-01, DECISIONS.md "Loot"). Nowhere else.
LP.DEFAULTS = {
    system = "dkp",
    osPercent = 67,          -- off spec: 20 of 30, 40 of 60: floor(60 * 0.67 + 0.5) = 40
    floor = -30,             -- a guild member may go down to -30, never below (question 1, 2026-12-08)
    floorOutside = 0,        -- a player outside the guild down to 0 (answer B)
    itemCost = 30,           -- main spec where the highest roll wins; off spec 20 of it
    bids = 1,                -- 1: from LP.START on the highest bid wins and pays it; 0: the highest roll, at itemCost
    reserves = 1,            -- 1: from LP.START on two wishes a raid can be reserved (LootReserves.lua); 0: they cannot
    bidMin = 60,             -- the least main spec bid; off spec 40 of it (admin, 2026-12-28)
    cap = 90,
    bossAward = 10,
    autoAward = true,
    raidAward = 20,          -- per raid night (answer C)
    standby = 10,            -- the ready-made reason "Standby" (answer D)
    startingPoints = 30,     -- every member starts at 30 (answer B)
    startOutside = 60,       -- where bids decide, a player outside the guild at 60: one main spec item (admin, 2026-12-28)
    decayPct = 0,
    minAttendancePct = 0,
}
-- Pack keys in the guild pool's config: they travel with the points snapshot (LOOT_AUDIT section 8).
LP.KEYS = { osPercent = "packOsPct", floor = "packFloor", floorOutside = "packFloorOut", minAttendancePct = "packAtt",
    bids = "packBids", reserves = "packReserves", bidMin = "packBidMin", startOutside = "packStartOut" }
LP.RANGE = { osPercent = { 0, 200 }, floor = { -1000, 0 }, floorOutside = { -1000, 1000 }, minAttendancePct = { 0, 100 },
    bids = { 0, 1 }, reserves = { 0, 1 }, bidMin = { 0, 1000 }, startOutside = { 0, 1000 } }
LP.LABEL_MAX = 24        -- a response's label on the wire (LootRule:Encode)

-- The new loot rules start on Wednesday 6 January 2027, 00:00 on the EU realms (CET), for everybody at once (admin,
-- 2026-12-29); officers have a switch for each in Loot > Rules. LP.TEST: `/run AmazingHub.LootPack.TEST = true` on the
-- developer's PC tries them before that day, until the next /reload.
LP.START, LP.START_TEXT = 1799190000, "6 January"
function LP.Started() return GetServerTime() >= LP.START or (AmazingHubDevFeatures and LP.TEST and true) or false end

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

-- Disenchanters and bank characters (admin, 2026-12-15): one list each for the whole guild, set by officers, in the
-- guild pool's config (packDE, packBank: names, at most NAMES_MAX), sent with the points snapshot like packItems.
-- An item for them goes to the first one on the list who is in the raid group, else the first one on the list.
LP.NAMES_MAX = 10
LP.NAME_KEYS = { de = "packDE", bank = "packBank" }
local function goodName(n) return type(n) == "string" and #n >= 2 and #n <= 48 and not n:find("[%c|]") end
function LP.Names(kind)
    local key, cfg, out, seen = LP.NAME_KEYS[kind], guildConfig(), {}, {}
    for _, n in ipairs(key and cfg and type(cfg[key]) == "table" and cfg[key] or {}) do
        if goodName(n) and not seen[n:lower()] and #out < LP.NAMES_MAX then
            seen[n:lower()] = true
            out[#out + 1] = n
        end
    end
    return out
end

-- Officers: add a name to a list (at its end) or (add = false) take it off.
function LP.SetName(kind, name, add)
    if not (AmazingHub.IsOfficer and AmazingHub:IsOfficer()) then return nil, "Only officers can change the loot numbers." end
    local key = LP.NAME_KEYS[kind]
    if not key then return nil, "unknown" end
    name = type(name) == "string" and name:match("^%s*(.-)%s*$") or ""
    if not goodName(name) then return nil, "Type a character's name." end
    local cfg = guildConfig()
    if not cfg then return nil, "The points are not loaded yet." end
    local list = {}
    for _, n in ipairs(LP.Names(kind)) do if n:lower() ~= name:lower() then list[#list + 1] = n end end
    if add ~= false then
        if #list >= LP.NAMES_MAX then return nil, "The list is full: remove a name first." end
        list[#list + 1] = name
    end
    cfg[key] = list
    local P = points()
    if P and P.BroadcastSnapshot then pcall(P.BroadcastSnapshot, P, "") end
    return true
end

-- Who gets an item for the disenchanter ("de") or the bank ("bank"): the first on the list in the raid group (this
-- client's player counts). Nobody of the list in the raid: the bank's first name (the item waits for a trade); for
-- the disenchanter false, nothing is given (admin, 2026-12-15: they must be in the raid). nil when the list is empty.
function LP.Pick(kind)
    local names = LP.Names(kind)
    if #names == 0 then return nil end
    local C = AmazingHub.Compat
    local members = C and C.GroupRoster and (C.GroupRoster()) or {}
    local me = C and C.PlayerName and C.PlayerName()
    for _, n in ipairs(names) do
        if n == me then return n end
        local key = AmazingHub.GetPlayerKey and AmazingHub:GetPlayerKey(n)
        if key and ((C and C.InGroup and C.InGroup(members, key)) or members[key]) then return n end
    end
    if kind == "de" then return false end
    return names[1]
end

-- The loot master's line when a list has names but none fits (LootMaster's "No disenchanter set."), or nil.
function LP.Missing(kind)
    if kind == "de" and #LP.Names("de") > 0 and LP.Pick("de") == false then
        return "Nobody on the guild's disenchanter list is in the raid: nothing was given."
    end
    return nil
end

-- The price of an item in force: the guild's fixed price (no price by slot or by item); the least bid where bids decide.
function LP.Price()
    if LP.Bids() then return LP.Get("bidMin") end
    local c = guildConfig()
    local v = c and tonumber(c.itemCost)
    return v or LP.DEFAULTS.itemCost
end

function LP.OsOf(price) return math.floor(price * LP.Get("osPercent") / 100 + 0.5) end   -- off spec's share of it
function LP.OsPrice() return LP.OsOf(LP.Price()) end

-- Do bids decide now (admin, 2026-12-28 and 29)? Are they switched on? And the least one may bid with an answer: its price.
function LP.BidsOn() return LP.Get("bids") == 1 end
function LP.Bids() return LP.BidsOn() and LP.Started() end
function LP.MinBid(answer) return answer == "OS" and LP.OsPrice() or LP.Price() end

-- What a player with no entry yet holds: members and players outside the guild start apart.
function LP.StartOf(key)
    return LP.InGuild(key) and LP.Get("startingPoints") or LP.GuestStart()
end
function LP.GuestStart() return LP.Get(LP.Bids() and "startOutside" or "startingPoints") or 0 end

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
    -- The floor depends on what the answer costs: LP.Floor below, AnswerFor's last step (LP.Least).
    -- Recipes go to the bank character; officers hand them out (answer F).
    rule.exceptions = { { name = "Recipes to the guild bank", on = { cat = "recipe" }, to = "bank" } }
    for _, to in ipairs({ "bank", "de" }) do
        local ids = {}
        for _, e in ipairs(LP.Items()) do if e.to == to then ids[#ids + 1] = e.id end end
        if #ids > 0 then table.insert(rule.exceptions, 1, { name = "Special item", on = { items = ids }, to = to }) end
    end
    -- Who wins (admin, 2026-12-20, replaces Loot 2 of 2026-12-01): the answer (main spec first), then the higher
    -- roll; the points only break a tie on the same roll. They still decide who may ask (LP.Floor).
    -- Before all of it: who reserved the item (admin, 2026-12-29; LootReserves.lua). Nobody did before 2027-01-06.
    rule.order = { { k = "softres" }, { k = "response" }, { k = "roll" }, { k = "points" } }
    rule.pack = true
    -- By bids (admin, 2026-12-28): open ones, the higher bid of the same answer wins and is what the winner pays.
    if LP.Bids() then
        for _, r in ipairs(rule.responses or {}) do r.ask, r.cost, r.min = "bid", 1, LP.MinBid(r.key) end
        rule.bid = { sealed = false, min = math.min(LP.MinBid("MS"), LP.MinBid("OS")), step = 1 }
        rule.order = { { k = "softres" }, { k = "response" }, { k = "bid" }, { k = "roll" }, { k = "points" } }   -- reserved: a roll, no bid
        rule.effects = { { k = "charge", acct = "dkp", price = "bid" } }
    end
    return rule
end

-- The least points `name` needs for `answer`, so that paying does not take them below the floor (a hard limit: admin,
-- question 1, 2026-12-08), or nil without a limit. Outsiders have their own floor (answer B).
-- `bid`: what they bid, where bids decide (nil: the least one). `reserved`: their row's `softRes`.
LP.NO_FLOOR = -1000
function LP.Least(name, answer, rule, bid, reserved)
    local floor = LP.Get(LP.InGuild(name) and "floor" or "floorOutside")
    if type(floor) ~= "number" or floor <= LP.NO_FLOOR then return nil end
    return floor + AmazingHub.LootRule:PriceFor({ rollType = answer, bid = bid, softRes = reserved }, {}, LP.Price(), rule)
end

-- The most `name` may bid with `balance` points: down to their floor. nil without a limit.
function LP.MaxBid(name, balance)
    local floor = LP.Get(LP.InGuild(name) and "floor" or "floorOutside")
    if type(floor) ~= "number" or floor <= LP.NO_FLOOR then return nil end
    return (tonumber(balance) or 0) - floor
end

-- Is `name` (as a candidate is named) on the guild roster? Unknown while the roster loads: then treated as a
-- member (the milder floor never blocks a member wrongly).
function LP.InGuild(name)
    if type(name) ~= "string" or name == "" then return true end
    local Org = AmazingHub.Org
    local roster = Org and Org.Roster and Org.Roster()
    if type(roster) ~= "table" or next(roster) == nil then return true end
    local key = AmazingHub:GetPlayerKey(name:match("^([^-]+)") or name)
    if roster[key] ~= nil then return true end
    -- WoW: Forever (admin, 2026-12-20: a member at 20 points was refused a main spec roll): a roller can be read
    -- with or without the surname ("Ann" or "Ann Smith", LootMaster:RaidRollerName) while the roster always has
    -- it. With the surname on one side only, the first name decides, as it does for the roll itself; a stranger
    -- who shares a member's first name gets the member's floor, which is the milder mistake.
    if AmazingHub:RealmBound() then return false end
    local short = (name:match("^([^-]+)") or name):lower()
    local first, whole = short:match("^(%S+)"), short:find(" ", 1, true) ~= nil
    for _, m in pairs(roster) do
        local rn = type(m) == "table" and type(m.name) == "string" and (m.name:match("^([^-]+)") or m.name):lower()
        if rn and (rn == short or (not (whole and rn:find(" ", 1, true)) and rn:match("^(%S+)") == first)) then
            return true
        end
    end
    return false
end

----------------------------------------------------------------------
-- The steps. The hub's loot functions ask for them by name, each behind `if AmazingHub.LootPack then`, so without
-- this file the hub is upstream again (cleanup C4b, Loot; until then this file wrapped those functions). Where:
-- Features/Loot/README.md "Joined to the rest".
----------------------------------------------------------------------
-- 1. Every client answers "dkp" (L1 item 2): AmazingHub:BaseLootSystem answers LP.DEFAULTS.system, and
--    AmazingHub:LootSystemsHere hands its list to LP.SystemsHere.
function LP.SystemsHere(list)
    local out = {}
    for _, s in ipairs(type(list) == "table" and list or {}) do
        local id = type(s) == "table" and (s.id or s.key or s[1]) or s
        if id == LP.DEFAULTS.system then out[#out + 1] = s end
    end
    return #out > 0 and out or list
end

-- 2. The rule in force is the pack's, for the guild and for every raid team (LootRule:For answers LP.Rule()); no
--    night's rule (LootRule:Night answers nil).
-- 3. Nobody asked: no automatic destination (it would send a chat line and give the item away with no click);
--    the master looter decides (answer E: bind-on-equip to the bank, bound to the disenchanter).
--    LootRule:ExceptionFor answers nil for an unclaimed item.

-- 4. The floor (LP.Least), for members and outsiders, by what the answer costs. LootMaster:RegisterRollNow runs its
--    body through LP.Registering, which names the candidate for LP.Floor (LootRule:AnswerFor's last step).
local current
function LP.Registering(name, body, ...)
    current = name
    local ok, a, b, c = pcall(body, ...)
    current = nil
    if not ok then error(a, 0) end
    return a, b, c
end
function LP.Floor(lr, c, rule, answer, f)
    local r = rule or (lr.Active and lr:Active())
    local who = (type(c) == "table" and c.name) or current
    if answer and answer ~= "PASS" and type(r) == "table" and r.pack then
        local min = LP.Least(who, answer, r, nil, c.softRes)
        if min and (c.dkp or 0) < min then
            return nil, { k = "points", min = min, act = "block" }
        end
    end
    return answer, f
end

--    And at the award: the points may have changed since the answer. Only where points are charged (an officer's click).
local LM = AmazingHub.LootMaster
function LP.Refusal(name)
    local loot, P = LM.activeLoot, AmazingHub.Points
    local rule = loot and LM:Rule()
    if not (rule and rule.pack and P and LP.Officer()) then return nil end
    local key = AmazingHub:GetPlayerKey(name)
    local row, has = LM.rolls and LM.rolls[key], P:Get(key) or 0
    local min = LP.Least(name, row and row.rollType, rule, row and row.bid, row and row.softRes)
    if not min or has >= min then return nil end
    return string.format("%s has %d points and needs %d for this item: pick somebody else.", name, has, min)
end
-- LootMaster:AwardLoot stops when this answers true: the refusal shows in the loot table and in chat.
function LP.RefuseAward(lm, name, free)
    local no = not free and type(name) == "string" and LP.Refusal(name)
    if not no then return false end
    lm.packRefused = no   -- LootScreens.lua shows it in the loot table
    if AmazingHub.UserActed then AmazingHub.UserActed() end
    AmazingHub:Print(no)
    return true
end

-- 5. No wishlist or priority shortcuts at announce (decision 4), whatever is saved: LootMaster:ResolvePrioList,
--    ResolveWishlistCouncil and PrioListFor answer nil.

-- 6. One pool: the guild's (L1 item 8). Points.GetDBForCore stays: a snapshot for a team routes through it.
--    Points:ActiveCore, Points:PoolOf, LootMaster:ActiveCore and LootMaster:LootPool answer ""; Points:GetDB asks
--    LP.GuildPointsDB first; LootMaster:GetCfg runs its body through LP.Cfg.
local CM = AmazingHub.CoreManager
function LP.GuildPointsDB()
    if CM and CM.GetPointsDB then
        local ok, db = pcall(CM.GetPointsDB, CM, "")
        if ok and db then return db end
    end
    return nil
end
-- The guild's loot config, copied, with what must not differ between master looters: no wishlist-only mode, the
-- shared attendance minimum; and the loot table opens by itself for officers whatever "auto-announce" was saved
-- (its switch is hidden).
function LP.Cfg(lm, body)
    local cfg
    if CM and CM.GetLootConfig then
        local ok, c = pcall(CM.GetLootConfig, CM, "")
        if ok then cfg = c end
    end
    cfg = cfg or body(lm)
    if type(cfg) == "table" then
        local out = {}
        for k, v in pairs(cfg) do out[k] = v end
        out.wishlistOnlyMode = false
        out.minAttendancePct = LP.Get("minAttendancePct")
        out.autoAnnounce = true
        return out
    end
    return cfg
end

-- 7. One price: the guild's fixed price per item (Points:PriceOf answers LP.Price()); no cost to enter a roll
--    (Points:ChargeEntry answers {}; LOOT_AUDIT finding 8).

-- 8. The loot table opens by itself, and Alt + click starts a roll, only for an officer (L1 item 7):
--    LootMaster:OnLootOpened and RollFromBagClick stop unless LP.Officer().
function LP.Officer()
    if AmazingHub.LootLead then return AmazingHub.LootLead.Keeper() end   -- or a raid loot leader (admin, 2026-12-28)
    return AmazingHub.IsOfficer and AmazingHub:IsOfficer() or false
end

----------------------------------------------------------------------
-- Once per account (marker settings.packLoot = 1): Loot Master on (its old default was off and is saved in
-- every install), and the pack's numbers where the guild pool still holds the hub's own defaults. No
-- broadcast from this: an officer's next change sends the whole config.
----------------------------------------------------------------------
LP.MARKER = 1

-- The test version of 2026-12-28 (never released) raised the saved price to 60 and marked it `packV = 2`. Bids have their
-- own number since (`packBidMin`), so that an officer on 0.15.0 goes on charging 30: the raised one goes back. Run at
-- login and on every snapshot, which may come from a client that ran that version.
function LP.Upgrade(c)
    if type(c) ~= "table" or c.packV ~= 2 then return false end
    if c.itemCost == 60 then c.itemCost = LP.DEFAULTS.itemCost end
    c.packV = nil
    return true
end

function LP.ApplyDefaults(db)
    if type(db) ~= "table" or type(db.settings) ~= "table" then return false end
    if db.settings.packLoot == LP.MARKER then
        LP.Upgrade(type(db.points) == "table" and db.points.config)
        return false
    end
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
    c.packV = nil
    c.entryCost, c.gpRefIlvl = 0, 0
    c.reasons = type(c.reasons) == "table" and c.reasons or {}
    local has = false
    for _, r in ipairs(c.reasons) do if type(r) == "table" and r.key == "standby" then has = true end end
    if not has then table.insert(c.reasons, { key = "standby", name = "Standby", value = LP.DEFAULTS.standby }) end
    db.settings.packLoot = LP.MARKER
    return true
end

-- The hub starts its modules in order; CoreManager comes before LootMaster and Points (Core/Core.lua's list),
-- so the switch is on before LootMaster is asked whether to start: CoreManager:Initialize calls it first.
----------------------------------------------------------------------
-- L2: hide what does not belong (docs/dev/archive/loot-instructions.md L2, docs/dev/archive/LOOT_AUDIT.md section 1).
-- Hidden, not deleted: the code and the saved data stay; only screens, commands and lookups change.
-- AmazingHub.LootHidden(key) is asked by the patches of docs/dev/archive/HUB_PATCHES.md section 11.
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
    local G = AmazingHub.Guest   -- a guest sees the rules only (Features/Roster/Guest.lua; cleanup C4b)
    if G and G.Is and G.Is() and G.LootSubHidden(key) then return true end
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
-- Wishlist:GetItemInterest, SoftRes:GetInRaidReserves, SoftRes:GetReserves and LootMaster:InterestFor answer {},
-- Wishlist:ListFor nil; AmazingHub:ShowWishlistFrame says LP.NotHere instead.
function LP.NotHere() say(LP.NOT_HERE) end

-- The feature "Wishlist" never opens (its screen is the hidden Lists sub-tab).
do
    local UI = AmazingHub.UI
    local def = UI and UI.GetFeature and UI:GetFeature("wishlist")
    if type(def) == "table" then def.condition = function() return false end end
end

-- /amazing open loot lists and, for members, /amazing softres: one line, nothing opens. The /amazing command
-- (Core/Commands.lua) asks this first.
function LP.Command(msg)
    local m = (type(msg) == "string" and msg or ""):lower():gsub("^%s+", "")
    -- Wishlists are back since 2026-12-26, as information only, in a place of their own (Features/Wishes/).
    if AmazingHub.CreateWishPanel and (m:match("^wish") or m:match("^open%s+wishlist")) then
        AmazingHub.UI:OpenWindow("raids", "wishes")
        return true
    end
    if m:match("^softres") and AmazingHub.LootDesk and LP.Officer() then   -- guests' reserves and what is to hand over (admin, 2026-12-31)
        AmazingHub.LootDesk.Show()
        return true
    end
    if m:match("^wish") or m:match("^softres") or m:match("^open%s+wishlist")
        or m:match("^open%s+loot%s+lists") then
        say(LP.NOT_HERE)
        return true
    end
    return false
end

return LP
