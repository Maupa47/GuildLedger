-- Raid organisation O1 (addon/hub-extra/OrgSolver.lua as built into addon/AmazingHub/UI): hand-made cases with
-- the expected plan spelled out. Synthetic names only. Run by addon/tests/test_hub.py with ADDON = the hub folder.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

local S = dofile(ADDON .. "/UI/OrgSolver.lua")
check(type(S) == "table" and S.Solve, "solver loaded")

-- A player: id, class, roles, avail; one raid size (10) and one night a week unless said otherwise.
local function P(id, cls, roles, avail, extra)
  local p = { id = id, cls = cls, roles = roles, avail = avail or "WNNNNNN", sizes = { 10 }, max_nights = 1,
              ilvl = 60, level = 60 }
  for k, v in pairs(extra or {}) do p[k] = v end
  return p
end

local function ten(avail)
  return {
    P("Lead", "Warrior", { "T", "D" }, avail, { lead = true }),
    P("Tank", "Druid", { "T", "D" }, avail),
    P("HealA", "Priest", { "H", "D" }, avail),
    P("HealB", "Shaman", { "H", "D" }, avail),
    P("DpsA", "Mage", { "D" }, avail), P("DpsB", "Rogue", { "D" }, avail), P("DpsC", "Hunter", { "D" }, avail),
    P("DpsD", "Warlock", { "D" }, avail), P("DpsE", "Paladin", { "D" }, avail), P("DpsF", "Mage", { "D" }, avail),
  }
end

local function seatsOf(raid)
  local m = {}
  for _, s in ipairs(raid.seats) do m[s.id] = s.role end
  return m
end
local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end; return n end

-- 1. One 10 that fills exactly.
local res = S.Solve({ players = ten(), seed = 3 })
check(#res.raids == 1, "one raid")
local r = res.raids[1]
check(r.size == 10 and r.night == 1 and r.gid == 0 and r.full and r.lead == "Lead", "a full 10 on Wednesday led by Lead")
check(r.open.T == 0 and r.open.H == 0 and r.open.D == 0, "no open seat")
local m = seatsOf(r)
check(count(m) == 10 and m.Lead == "T" and m.Tank == "T" and m.HealA == "H" and m.HealB == "H" and m.DpsF == "D", "seats and roles")
check(next(res.reasons) == nil, "nobody without a raid")
check(r.classes == 9, "classes counted")

-- 2. A second tank missing: the seat stays open and is not given away.
local list = ten()
table.remove(list, 2)
res = S.Solve({ players = list })
check(#res.raids == 1, "still a raid with 9 of 10")
r = res.raids[1]
check(#r.seats == 9 and r.open.T == 1 and r.open.H == 0 and r.open.D == 0 and not r.full, "the tank seat stays open")

-- 3. A healer whose first role is taken plays their second.
list = ten()
list[9] = P("HealC", "Druid", { "H", "D" })
res = S.Solve({ players = list })
m = seatsOf(res.raids[1])
local heals, healFirstAsDps = 0, 0
for _, p in ipairs(list) do
  if m[p.id] == "H" then heals = heals + 1 end
  if p.roles[1] == "H" and m[p.id] == "D" then healFirstAsDps = healFirstAsDps + 1 end
end
check(count(m) == 10 and heals == 2 and healFirstAsDps == 1, "two healers, the third heals-first raider plays damage")

-- 4. The minimum not met: no raid, and each says why.
list = ten()
for _ = 1, 3 do table.remove(list) end
res = S.Solve({ players = list })
check(#res.raids == 0, "7 of 10 is under 90 %: no raid")
check(res.reasons.Lead[10] == "no raid on your nights" and count(res.reasons) == 7, "reasons for all seven")

-- 5. A pinned night: only that night is tried.
res = S.Solve({ players = ten("WNCNNNN"), pins = { nights = { [10] = { [0] = 3 } } } })
check(#res.raids == 1 and res.raids[1].night == 3 and res.raids[1].gid == 0, "the raid sits on the pinned Friday")
res = S.Solve({ players = ten("WNCNNNN") })
check(res.raids[1].night == 1, "unpinned it takes the want night")

-- 6. A pinned raider, and one kept out.
list = ten()
list[#list + 1] = P("DpsG", "Warlock", { "D" })
res = S.Solve({ players = list })
check(seatsOf(res.raids[1]).DpsG == nil and res.reasons.DpsG[10] == "no seat in your roles", "the eleventh sits out")
res = S.Solve({ players = list, pins = { seats = { { id = "DpsG", size = 10, gid = 0, role = "D" } } } })
m = seatsOf(res.raids[1])
check(m.DpsG == "D" and count(m) == 10 and res.raids[1].gid == 0, "pinned to the raid: seated")
res = S.Solve({ players = list, pins = { out = { { id = "DpsA", size = 10, gid = 0 } } } })
m = seatsOf(res.raids[1])
check(res.raids[1].gid == 0 and m.DpsA == nil and m.DpsG == "D", "kept out of the raid: not seated, the next one is")
res = S.Solve({ players = list, pins = { seats = { { id = "DpsG", size = 10, gid = 0, role = "T" } } } })
check(seatsOf(res.raids[1]).DpsG ~= "T", "a pin to a role the raider did not name is ignored")

-- 7. Keep groups with one member gone.
local last = { [10] = { { gid = 0, night = 1, members = {} } } }
for _, p in ipairs(ten()) do
  local role = (p.id == "Lead" or p.id == "Tank") and "T" or ((p.id == "HealA" or p.id == "HealB") and "H" or "D")
  table.insert(last[10][1].members, { p.id, role })
end
list = ten()
list[6].avail = "NWNNNNN"            -- DpsB cannot come on Wednesday this week
list[#list + 1] = P("DpsG", "Warlock", { "D" }, "WWNNNNN")
res = S.Solve({ players = list, mode = "keep", last = last })
check(#res.raids == 1 and res.raids[1].gid == 0 and res.raids[1].night == 1, "same raid, same night")
m = seatsOf(res.raids[1])
check(m.DpsB == nil and m.DpsG == "D" and m.Lead == "T" and m.HealA == "H" and count(m) == 10, "only the hole is filled")

-- 8. Level: a raider below 60 is not seated and is told why.
list = ten()
list[#list + 1] = P("Young", "Rogue", { "D" }, "WNNNNNN", { level = 59 })
res = S.Solve({ players = list })
check(seatsOf(res.raids[1]).Young == nil and res.reasons.Young[10] == "not level 60 yet", "not level 60 yet")

-- 9. Maximum nights, no free night: two sizes, one night each.
list = ten("WWNNNNN")
for _, p in ipairs(list) do p.sizes = { 10, 20 } end
res = S.Solve({ players = list })
check(res.reasons.Lead and res.reasons.Lead[20] == "maximum nights reached", "maximum nights reached")
for _, p in ipairs(list) do p.max_nights = 2; p.avail = "WNNNNNN" end
res = S.Solve({ players = list })
check(res.reasons.Lead[20] == "no free night left", "no free night left")

-- 10. Backups per night: free and not seated that night, want before can before backup only.
list = ten()
list[#list + 1] = P("Spare", "Rogue", { "D" }, "BNNNNNN")
list[#list + 1] = P("Spare2", "Hunter", { "H", "D" }, "CNNNNNN", { sizes = { 20 } })
res = S.Solve({ players = list })
local b = res.backups[1]
check(#b == 2 and b[1].id == "Spare2" and b[2].id == "Spare" and b[2].state == "B", "backups for Wednesday")

-- 11. The same seed gives the same week; stepping gives what Solve gives.
local function key(res2)
  local parts = {}
  for _, raid in ipairs(res2.raids) do
    local s = {}
    for _, seat in ipairs(raid.seats) do s[#s + 1] = seat.id .. ":" .. seat.role end
    parts[#parts + 1] = raid.size .. "/" .. raid.night .. "/" .. table.concat(s, ",")
  end
  return table.concat(parts, " | ") .. " = " .. res2.value
end
list = ten("WCCNWNN")
for i = 1, 14 do list[#list + 1] = P("X" .. i, ({ "Mage", "Rogue", "Hunter", "Priest" })[i % 4 + 1],
  i % 5 == 0 and { "H", "D" } or { "D" }, ({ "WCCNWNN", "CWNNWCN", "NCWWNNC" })[i % 3 + 1], { max_nights = 2 }) end
list[12].lead = true
local a1 = key(S.Solve({ players = list, seed = 42 }))
local a2 = key(S.Solve({ players = list, seed = 42 }))
check(a1 == a2, "same seed, same plan")
local run = S.Start({ players = list, seed = 42 })
local steps = 0
while not run:Step() do steps = steps + 1 end
check(steps == 30 and key(run:Result()) == a1, "one try per step, same result")
-- Pausing inside a solve (a frame's time is up) changes nothing but the number of steps.
run = S.Start({ players = list, seed = 42 })
local calls, steps2 = 0, 0
local function timeUp() calls = calls + 1; return calls % 5 == 0 end
while not run:Step(timeUp) do steps2 = steps2 + 1 end
check(steps2 > 30 and key(run:Result()) == a1, "paused solves give the same week: " .. steps2 .. " steps")
check(S.Solve({ players = list, seed = 42 }).value >= S.SolvePlain({ players = list }).value, "best of tries is at least the plain solve")
check(S.pyround(2.5) == 2 and S.pyround(3.5) == 4 and S.pyround(2.6) == 3, "Python's rounding")

print("ok")
