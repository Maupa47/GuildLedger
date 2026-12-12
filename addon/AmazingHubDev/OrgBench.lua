-- Amazing Hub developer features: time the raid solver in the game (docs/dev/archive/organisation-instructions.md O1).
-- /amzorg [players] [tries]: makes up a guild (default 60 raiders, as tools/roster-sim/sim.py does, roughly),
-- runs the plain solve and the tries one per frame through OrgSolver.Start, and prints the time of each frame's
-- work: the longest must stay under 50 ms. Nothing is saved or sent. Developer addon only, never packed.
local function say(s) print("|cff33ff99Amazing Hub org bench|r: " .. s) end

local CLASSES = { "Warrior", "Mage", "Hunter", "Priest", "Paladin", "Rogue", "Shaman", "Warlock", "Druid" }
local P_AVAIL = { 0.55, 0.60, 0.30, 0.30, 0.60, 0.50, 0.45 }   -- Wed .. Tue

local function makeGuild(n, rnd)
    local players = {}
    for i = 1, n do
        local cls = CLASSES[math.floor(rnd() * #CLASSES) + 1]
        local x = rnd()
        local roles = { "D" }
        if cls == "Warrior" or cls == "Druid" or cls == "Paladin" then
            roles = x < 0.35 and { "T", "D" } or (x < 0.5 and { "D", "T" } or { "D" })
        elseif cls == "Priest" or cls == "Shaman" then
            roles = x < 0.5 and { "H", "D" } or (x < 0.75 and { "D", "H" } or { "D" })
        end
        local keen, w = 0.6 + rnd() * 0.8, ""
        for d = 1, 7 do
            if rnd() < math.min(0.95, P_AVAIL[d] * keen) then
                w = w .. (rnd() < 0.5 and "W" or "C")
            else
                w = w .. (rnd() < 0.12 and "B" or "N")
            end
        end
        x = rnd()
        players[i] = { id = "P" .. i, cls = cls, roles = roles, lead = rnd() < 0.12, sizes = { 10, 20, 40 },
            max_nights = x < 0.3 and 2 or (x < 0.8 and 3 or 4), avail = w, ilvl = 55 + rnd() * 10, level = 60,
            satout = rnd() < 0.2 }
    end
    return players
end

local function ms() return debugprofilestop and debugprofilestop() or 0 end

SLASH_AMAZINGHUBORGBENCH1 = "/amzorg"
SlashCmdList.AMAZINGHUBORGBENCH = function(msg)
    local S = AmazingHub and AmazingHub.OrgSolver
    if not S then say("the solver is not loaded (Amazing Hub missing or older than 0.9.0)."); return end
    if not C_Timer or not C_Timer.After then say("C_Timer.After is missing."); return end
    local n, tries = (msg or ""):match("^%s*(%d*)%s*(%d*)")
    n, tries = tonumber(n) or 60, tonumber(tries) or 30
    local rnd = S.NewRandom(12345)
    local run = S.Start({ players = makeGuild(n, rnd), tries = tries, seed = 7 })
    local BUDGET = 15   -- ms of solving per frame; a solve that needs more pauses and goes on next frame
    local frames, total, longest = 0, 0, 0
    local function step()
        local t = ms()
        local done = run:Step(function() return ms() - t > BUDGET end)
        local dt = ms() - t
        frames, total = frames + 1, total + dt
        if dt > longest then longest = dt end
        if not done then C_Timer.After(0, step); return end
        local res = run:Result()
        local seats = 0
        for _, r in ipairs(res.raids) do seats = seats + #r.seats end
        say(string.format("%d raiders, %d solves over %d frames: %.1f ms a solve, longest frame %.1f ms (%s). %d raids, %d seats, value %d.",
            n, run.done, frames, total / run.done, longest, longest < 50 and "under 50 ms" or "TOO SLOW", #res.raids, seats, res.value))
    end
    say(string.format("solving a made-up guild of %d with %d tries, one per frame ...", n, tries))
    C_Timer.After(0, step)
end
