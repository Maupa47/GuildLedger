-- Raid organisation O1 (addon/AmazingHub/Features/Raids/OrgSolver.lua): hand-made cases with
-- the expected plan spelled out. Synthetic names only. Run by addon/tests/test_hub_raids.py with ADDON = the hub folder.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

AmazingHub = {}
local S = dofile(ADDON .. "/Features/Raids/OrgSolver.lua")
dofile(ADDON .. "/Features/Raids/OrgSeats.lua")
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

-- 6b. Declines and no-shows (admin, 2026-12-26): the last seat goes to whoever has fewer strikes, before the earlier
-- sign-up and before "sat out last week"; a clean raider who sat out still comes first; an empty seat still goes to anybody.
do
  local function last(a, b)   -- eleven for a 10: two mages alike but for a and b; who is seated?
    local l = ten()
    for i, p in ipairs(l) do p.signed = 100 + i end
    l[10] = P("MageA", "Mage", { "D" }, nil, a)
    l[11] = P("MageB", "Mage", { "D" }, nil, b)
    local s = seatsOf(S.Solve({ players = l, seed = 1 }).raids[1])
    check((s.MageA == nil) ~= (s.MageB == nil), "one of the two is seated")
    return s.MageA and "A" or "B"
  end
  check(last({ signed = 200 }, { signed = 300 }) == "A", "no strikes: the earlier sign-up")
  check(last({ signed = 200, strikes = 3 }, { signed = 300 }) == "B", "strikes: the later sign-up without any")
  check(last({ signed = 200, strikes = 4 }, { signed = 300, strikes = 1 }) == "B", "the fewer strikes")
  check(last({ signed = 200, strikes = 4, satout = true }, { signed = 300 }) == "B", "sat out, but with strikes: no turn first")
  check(last({ signed = 200 }, { signed = 300, satout = true }) == "B", "sat out without strikes: first")
  local l = ten()
  for _, p in ipairs(l) do p.strikes = 60 end
  local all = S.Solve({ players = l }).raids[1]
  check(all and #all.seats == 10, "nobody else signed up: everybody with strikes still raids")
end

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

-- 10b. Up to three members to raid with (admin, 2026-12-15): each counts its share, all three are worth one name.
do
  local roster = { ids = { Lead = true, Tank = true, DpsC = true } }
  check(S.friends({ buddies = { "Lead" } }, roster) == 1 and S.friends({ buddies = { "Away" } }, roster) == 0, "one name: all or nothing")
  check(S.friends({ buddies = { "Lead", "Tank", "DpsC" } }, roster) == 1, "three names, all there: worth what one is")
  check(math.abs(S.friends({ buddies = { "Lead", "Away", "Gone" } }, roster) - 1 / 3) < 1e-9, "one of three there: a third")
  check(S.friends({ buddies = {} }, roster) == 0, "no name")
  -- who gets the last seat: eleven raiders for a 10, two mages alike but for the friend
  local function last(friend, friends)
    local l = ten()
    l[#l + 1] = P("DpsG", "Mage", { "D" })
    l[5].signed, l[10].signed, l[11].signed = 1, 1, 1
    l[11].buddy, l[11].buddies = friend, friends
    return seatsOf(S.Solve({ players = l, seed = 3 }).raids[1]).DpsG
  end
  check(last() == nil, "without a friend the eleventh sits out")
  check(last("Lead") == "D", "a friend in the raid tips it")
  check(last(nil, { "Away", "Lead", "Gone" }) == "D", "the second of three names counts too")
  check(last("DpsG") == nil, "the own name counts nothing")
end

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
check(S.Solve({ players = list, seed = 42 }).value >= S.Solve({ players = list, tries = 0 }).value, "best of tries is at least the plain solve")
check(S.pyround(2.5) == 2 and S.pyround(3.5) == 4 and S.pyround(2.6) == 3, "Python's rounding")

-- First come, first served: one damage dealer too many.
local function firstCase(change)
  local l = ten()
  for i, p in ipairs(l) do p.signed = 1000 + i end
  l[11] = P("Extra", "Mage", { "D" }, nil, { signed = 2000 })
  change(l)
  local rr = S.Solve({ players = l, seed = 3, pins = l.pins })
  check(#rr.raids == 1 and #rr.raids[1].seats == 10, "first come: one full 10")
  return seatsOf(rr.raids[1]), rr
end
local f1, r1 = firstCase(function() end)
check(not f1.Extra and r1.reasons.Extra, "the last to sign up sits out")
f1 = firstCase(function(l) l[11].signed = 500; l[8].signed = 3000; l[11].avail = "CNNNNNN" end)
check(f1.Extra == "D" and not f1.DpsD, "the first to sign up has a seat, the last one none")
f1 = firstCase(function(l) l[11].satout = true end)
check(f1.Extra == "D" and not f1.DpsF, "sat out last week goes before the time")
f1 = firstCase(function(l) for i = 1, 4 do l[i].signed = 9000 end end)
check(f1.Lead and f1.Tank == "T" and f1.HealA == "H" and f1.HealB == "H" and not f1.Extra, "late tanks, healers and the lead keep their seats")
f1 = firstCase(function(l) l.pins = { seats = { { id = "Extra", size = 10, gid = 0, role = "D" } } } end)
check(f1.Extra == "D", "a raider an officer put in stays")
-- A raid without a lead (admin, 2026-12-09): planned all the same; a reserve lead leads it when there is one; a night
-- with an approved lead comes first.
list = ten(); list[1].lead = nil
r = S.Solve({ players = list }).raids
check(#r == 1 and #r[1].seats == 10 and r[1].lead == nil, "no lead, still a raid")
list[6].reserve = true
check(S.Solve({ players = list }).raids[1].lead == "DpsB", "the reserve leads")
list[1].lead = true
check(S.Solve({ players = list }).raids[1].lead == "Lead", "an approved lead goes first")
list = ten("WCNNNNN"); list[1].avail = "NCNNNNN"; list[2].roles = { "T", "D" }; list[6].reserve = true
list[#list + 1] = P("Tank3", "Warrior", { "T", "D" }, "WCNNNNN")
r = S.Solve({ players = list }).raids
check(#r == 1 and r[1].night == 2 and r[1].lead == "Lead", "the night the lead can come")
f1, r1 = firstCase(function(l) l[1].lead = nil; l[6].reserve = true; l[6].signed = 9000 end)
check(f1.DpsB and r1.raids[1].lead == "DpsB", "a late reserve lead keeps the seat when nobody else leads")
-- Sizes side by side (admin, 2026-12-09): a 40 on one night, two 20s on another, four 10s on a third; and on one
-- night a 20 and a 10 when that is what the players allow.
do
  local CL = { "Warrior", "Priest", "Mage", "Rogue", "Hunter", "Warlock", "Druid", "Paladin", "Shaman" }
  local function group(tag, n, avail, sizes, tanks, heals)
    local out = {}
    for i = 1, n do
      local roles = i <= tanks and { "T", "D" } or (i <= tanks + heals and { "H", "D" } or { "D" })
      out[i] = P(tag .. i, CL[i % #CL + 1], roles, avail, { sizes = sizes })
    end
    return out
  end
  local all = {}
  for _, g in ipairs({ group("A", 40, "WNNNNNN", { 40 }, 5, 8), group("B", 40, "NWNNNNN", { 20 }, 6, 8),
    group("C", 40, "NNWNNNN", { 10 }, 8, 8) }) do for _, p in ipairs(g) do all[#all + 1] = p end end
  local per = {}
  for _, raid in ipairs(S.Solve({ players = all, seed = 5 }).raids) do
    per[raid.night .. "/" .. raid.size] = (per[raid.night .. "/" .. raid.size] or 0) + 1
    check(raid.full, "every raid full: " .. raid.size .. " on " .. raid.night)
  end
  check(per["1/40"] == 1 and per["2/20"] == 2 and per["3/10"] == 4, "a 40, two 20s and four 10s")
  local one = group("D", 30, "WNNNNNN", { 10, 20 }, 6, 6)
  for _, p in ipairs(one) do p.max_nights = 1 end
  local sizes = {}
  for _, raid in ipairs(S.Solve({ players = one, seed = 5 }).raids) do sizes[#sizes + 1] = raid.size .. "@" .. raid.night end
  table.sort(sizes)
  check(table.concat(sizes, ",") == "10@1,20@1", "a 20 and a 10 on the same night: " .. table.concat(sizes, ","))
end

-- Tanks first: two tanks in one 10, none in the other, is worse than one each (an empty tank seat costs more).
do
  local W = {}
  for k, v in pairs(S.WEIGHTS) do W[k] = v end
  W.tank_missing = 40
  local l = ten("WNNNNNN")
  l[2].avail = "NWNNNNN"
  local r1 = S.Solve({ players = l, weights = W }).raids[1]
  check(r1.open.T == 1, "one tank seat open")
  local plain = S.Solve({ players = l }).value
  check(S.Solve({ players = l, weights = W }).value < plain, "an empty tank seat costs more with tank_missing")
end

-- Five classes are enough for a 10 (admin, 2026-12-09).
check(S.Solve({ players = ten(), classCut = 5 }).raids[1].full and S.CLASS_CUT == 5, "the cut is five")

-- The displaced raider is the same whoever asks twice.
local again = S.Start({ players = list, seed = 42 })
while not again:Step() do end
check(key(again:Result()) == key(again:Result()), "the result can be read twice")

-- Keep groups keeps a new raid's pinned night too (it was dropped before 2026-12-15).
do
  local a, b = {}, {}
  for i, p in ipairs(ten("WWCNNNN")) do p.id = "K" .. p.id; a[i] = p end
  for i, p in ipairs(ten("WWCNNNN")) do p.id = "N" .. p.id; b[i] = p end
  local all, members = {}, {}
  for _, p in ipairs(a) do all[#all + 1] = p; members[#members + 1] = { p.id, p.roles[1] } end
  for _, p in ipairs(b) do all[#all + 1] = p end
  local res = S.Solve({ players = all, mode = "keep", last = { [10] = { { gid = 0, night = 1, members = members } } },
    pins = { nights = { [10] = { [1] = 3 } } } })
  local nights = {}
  for _, r in ipairs(res.raids) do nights[r.gid] = r.night end
  check(nights[0] == 1 and nights[1] == 3, "last week's group on Wednesday, the new pinned one on Friday: " .. tostring(nights[1]))
end

-- Pinned raiders stay where they were pinned: evening out the gear never swaps them away.
do
  local function twenty()
    local l = {}
    for _, g in ipairs({ "X", "Y" }) do
      for _, p in ipairs(ten("WNNNNNN")) do p.id = g .. p.id; l[#l + 1] = p end
    end
    return l
  end
  local l = twenty()
  for _, p in ipairs(l) do if p.id == "XDpsA" or p.id == "XDpsB" then p.ilvl = 100 end end
  local pins = { seats = { { id = "XDpsA", size = 10, gid = 0, role = "D" }, { id = "XDpsB", size = 10, gid = 0, role = "D" } } }
  local res = S.Solve({ players = l, pins = pins, seed = 2, tries = 0 })
  local where = {}
  for _, r in ipairs(res.raids) do for _, s in ipairs(r.seats) do where[s.id] = r.gid end end
  check(where.XDpsA == 0 and where.XDpsB == 0, "both pinned raiders stay in group 1: " .. tostring(where.XDpsA) .. "/" .. tostring(where.XDpsB))
end

-- Competitive and relaxed players (admin, 2026-12-16): the weight puts the same kind together, never empties a seat,
-- and changes nothing where nobody said.
do
  local function guild(styles)
    local list = {}
    for g = 1, 2 do
      for i, p in ipairs(ten("WWNNNNN")) do
        p.id = g .. p.id
        p.style = styles and ((i + g) % 2 == 0 and "C" or "R") or nil
        p.ilvl = 50 + (i * 7 + g * 3) % 11
        list[#list + 1] = p
      end
    end
    return list
  end
  local function weights(style)
    local w = {}
    for k, v in pairs(S.WEIGHTS) do w[k] = v end
    w.style = style
    return w
  end
  local styleOf = {}
  for _, p in ipairs(guild(true)) do styleOf[p.id] = p.style end
  local function mixed(res)   -- how many sit with the other kind: 0 = sorted, 10 = half and half
    local n = 0
    for _, r in ipairs(res.raids) do
      local c = 0
      for _, s in ipairs(r.seats) do if styleOf[s.id] == "C" then c = c + 1 end end
      n = n + math.min(c, #r.seats - c)
    end
    return n
  end
  local function seats(res) local n = 0; for _, r in ipairs(res.raids) do n = n + #r.seats end; return n end
  local function text(res)
    local out = {}
    for _, r in ipairs(res.raids) do for _, s in ipairs(r.seats) do out[#out + 1] = r.gid .. s.id .. s.role end end
    return table.concat(out, " ")
  end
  local off = S.Solve({ players = guild(true), seed = 5, weights = weights(0) })
  local on = S.Solve({ players = guild(true), seed = 5, weights = weights(6) })
  check(seats(on) == 20 and #on.raids == 2, "both raids full with the weight: " .. seats(on))
  check(mixed(on) < mixed(off) and mixed(on) <= 4, "the same kind together: " .. mixed(on) .. " instead of " .. mixed(off) .. " in the other kind's raid")
  local apart = S.Solve({ players = guild(true), seed = 5, weights = weights(-20) })
  check(mixed(apart) >= mixed(on) and seats(apart) == 20, "a weight below zero mixes them")
  check(text(S.Solve({ players = guild(), seed = 5, weights = weights(6) })) == text(S.Solve({ players = guild(), seed = 5, weights = weights(0) })),
    "nobody said: the same plan")
  local one = ten()
  for i, p in ipairs(one) do p.style = i % 2 == 0 and "C" or "R" end
  check(seats(S.Solve({ players = one, seed = 1, weights = weights(50) })) == 10, "one mixed raid stays full, whatever the weight")
end

print("ok")
