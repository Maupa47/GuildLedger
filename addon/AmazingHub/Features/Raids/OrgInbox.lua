----------------------------------------------------------------------
-- Amazing Hub - raid organisation, what comes from the guild website (Amazing Forever Guild Pack 0.14.0; our own file)
--   Admin, 2026-12-25: sign-ups, published raid weeks and seat answers of the website go into the game (wishlists
--   since 2026-12-26: Features/Wishes/Wishes.lua takes them). An officer's
--   companion writes them into Inbox.lua (`AmazingHubInbox`, shared/schema.md 10); the game loads that file at login and
--   /reload. Nothing here reads a file.
--   Each entry takes the way a message from another officer takes: the newest sign-up counts (Org.Store), the higher
--   revision of a week (Plan.FromWebsite). An officer's hub then passes on what was new to it, once. A member's hub
--   takes only this account's own sign-ups. It waits 45 to 90 seconds after login: what another officer already passed
--   on has arrived by then and is not sent a second time.
--   Nothing is written in chat. "My sign-up" says "Changed on the website" (Org.StatusLine).
----------------------------------------------------------------------
local Org = AmazingHub.Org
local In = {}
AmazingHub.OrgInbox = In

In.WAIT_MIN, In.WAIT_MAX = 45, 90   -- seconds after login
In.AGAIN, In.TRIES = 30, 6          -- the guild's data was not there yet: again after so many seconds, so often
In.GAP = 30                         -- seconds between two relays of a full drop box
In.MAX_SIGNUPS, In.MAX_PLANS, In.MAX_ANSWERS = 400, 9, 1000
In.AHEAD = 600                      -- an entry dated further ahead than this is not taken

local function now() return type(GetServerTime) == "function" and GetServerTime() or time() end
local function officer() return AmazingHub.IsOfficer and AmazingHub:IsOfficer() or false end
local function list(t) return type(t) == "table" and t or {} end

-- The drop box when it is ours, of a version this hub reads, and this character's guild's; else nil. The second
-- result: the guild's data is not loaded yet, so asking again later is worth it.
function In.Read()
    local box = _G.AmazingHubInbox
    if type(box) ~= "table" or box.v ~= 1 or type(box.guild) ~= "string" then return nil, false end
    if type(IsInGuild) == "function" and not IsInGuild() then return nil, false end
    local G = AmazingHub.Guest
    if G and G.Is and G.Is() then return nil, false end
    local guild = type(GetGuildInfo) == "function" and GetGuildInfo("player") or nil
    local C = AmazingHub.Compat or {}
    if guild and C.IsSecret and C.IsSecret(guild) then return nil, true end
    if not guild or not Org.DB() or not Org.MyKey() or not next(Org.Roster()) then return nil, true end
    if not AmazingHub.SameGuildName(guild, box.guild) then return nil, false end
    return box, false
end

-- One sign-up of the drop box. Returns the row to pass on, or nil when there is nothing to pass on.
local function takeSignup(e, isOfficer)
    if type(e) ~= "table" or type(e.k) ~= "string" then return nil end
    local rec = Org.Validate(e.r)
    if not rec or rec.at > now() + In.AHEAD then return nil end
    rec.web = true
    local key, db = AmazingHub:LocalMemberKey(e.k), Org.DB()
    local m = Org.Roster()[key]
    if not rec.off and m and type(m.level) == "number" and m.level < Org.Cfg().minLevel then return nil end
    local mine = db.mine[key]
    local own = mine ~= nil or key == Org.MyKey()
    if own and (not mine or (mine.at or 0) < rec.at) then
        Org.Store(key, rec, "own", "website")
        AmazingHub.OrgFix.Adopt(key, rec)
        return isOfficer and { k = key, r = rec } or nil
    end
    if isOfficer and not own and Org.Store(key, rec, "relay", "website") then return { k = key, r = rec } end
end

local function relay(rows)
    local C, SS = AmazingHub.Compat or {}, AmazingHub.SyncService
    if #rows == 0 or not (SS and SS.Publish) then return end
    local part = {}
    for i = 1, math.min(#rows, Org.RELAY_MAX) do part[i] = rows[i] end
    pcall(SS.Publish, SS, "org", "relay", { l = part }, { priority = "BULK" })
    local rest = {}
    for i = #part + 1, #rows do rest[#rest + 1] = rows[i] end
    if #rest > 0 and C.After then C.After(In.GAP, function() AmazingHub:SafeCall(relay, rest) end) end
end

-- Takes what is new. Returns how many sign-ups were passed on and how many weeks changed, or nil and whether to ask again.
function In.Take()
    local box, later = In.Read()
    if not box then return nil, later end
    local isOfficer = officer()
    local rows, weeks = {}, 0
    local signups = list(box.signups)
    for i = 1, math.min(#signups, In.MAX_SIGNUPS) do rows[#rows + 1] = takeSignup(signups[i], isOfficer) end
    relay(rows)
    local Wishes = AmazingHub.Wishes
    if Wishes and Wishes.FromWebsite then Wishes.FromWebsite(box.wishes, isOfficer) end
    local Plan = AmazingHub.OrgPlan
    if isOfficer and Plan and Plan.FromWebsite then
        local this = Org.WeekNum(now())
        local docs, answers, order = {}, {}, {}
        local function note(week)
            if type(week) ~= "number" or week < this or week > this + 8 then return false end
            if not answers[week] then answers[week] = {}; order[#order + 1] = week end
            return true
        end
        local plans, given = list(box.plans), list(box.answers)
        for i = 1, math.min(#plans, In.MAX_PLANS) do
            local d = plans[i]
            if type(d) == "table" and type(d.v) == "table" and type(d.at) == "number" and d.at <= now() + In.AHEAD
                and note(d.v.week) then
                docs[d.v.week] = In.Sizes(d)
            end
        end
        for i = 1, math.min(#given, In.MAX_ANSWERS) do
            local a = given[i]
            if type(a) == "table" and type(a.t) == "number" and a.t <= now() + In.AHEAD and note(a.w) then
                table.insert(answers[a.w], a)
            end
        end
        table.sort(order)
        for _, week in ipairs(order) do
            if Plan.FromWebsite(week, docs[week], answers[week]) then weeks = weeks + 1 end
        end
    end
    if Org.OnChanged then pcall(Org.OnChanged) end
    return #rows, weeks
end

-- The website names a raid size in `reasons` as text ("20"); the hub's plans count in numbers.
function In.Sizes(doc)
    for _, bySize in pairs(list(doc.v.reasons)) do
        if type(bySize) == "table" then
            for _, size in ipairs({ 10, 20, 40 }) do
                local text = tostring(size)
                if bySize[text] ~= nil then bySize[size], bySize[text] = bySize[text], nil end
            end
        end
    end
    return doc
end

function In.Try(left)
    local done, later = In.Take()
    local C = AmazingHub.Compat or {}
    if done == nil and later and left > 1 and C.After then
        C.After(In.AGAIN, function() AmazingHub:SafeCall(In.Try, left - 1) end)
    end
end

if type(CreateFrame) == "function" then
    local C = AmazingHub.Compat or {}
    local f, started = CreateFrame("Frame"), false
    if C.RegisterEvent then C.RegisterEvent(f, "PLAYER_ENTERING_WORLD") else f:RegisterEvent("PLAYER_ENTERING_WORLD") end
    f:SetScript("OnEvent", function()
        if started or not C.After then return end
        started = true
        C.After(In.WAIT_MIN + math.random() * (In.WAIT_MAX - In.WAIT_MIN), function()
            AmazingHub:SafeCall(In.Try, In.TRIES)
        end)
    end)
end

return In
