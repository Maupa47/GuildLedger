-- Raid organisation, phase O2 (addon/AmazingHub/Features/Raids/Org.lua): the sign-up's
-- checks, dates, merging, relays and receipts, against a fake hub. Synthetic names only.
-- Run by addon/tests/test_hub_raids.py with ADDON = the AmazingHub folder.
ADDON = ADDON or "."

local function check(cond, what)
  if not cond then error("FAIL: " .. what, 0) end
end

local NOW = 1796900000            -- 2026-12-10 (a Thursday), UTC
local clock = NOW
function GetServerTime() return clock end
function GetTime() return clock end
function time() return clock end
local myLevel = 60
function UnitLevel() return myLevel end
function GetRealmName() return "Realm" end
function IsInGuild() return true end

local roster = {   -- name, level, class
  { "Ann Tester", 60, "WARRIOR" }, { "Bob Low", 57, "MAGE" }, { "Cid Officer", 60, "PRIEST" }, { "Me Myself", 60, "DRUID" },
}
function GetNumGuildMembers() return #roster end
function GetGuildRosterInfo(i)
  local r = roster[i]
  return r[1], "Member", 3, r[2], nil, nil, nil, nil, true, nil, r[3]
end

local timers, published, broadcasts, roles = {}, {}, 0, nil
local officer = false
local features = { raids = { subs = { "sessions", "raiders", "cores" } } }
local handlers = {}
AmazingHub = {
  db = { profile = {}, members = {} },
  UI = { GetFeature = function(_, id) return features[id] end },
  Compat = {
    PlayerName = function() return "Me Myself" end,
    RealmOffset = function() return 3600 end,
    After = function(_, fn) timers[#timers + 1] = fn end,
  },
  SyncService = {
    OFFICER_DOMAINS = {}, MEMBER_ACTIONS = {},
    On = function(_, dom, fn) handlers[dom] = fn end,
    Publish = function(_, dom, act, data) published[#published + 1] = { dom = dom, act = act, data = data }; return "id" end,
  },
  -- fakes that call Org's steps as the real functions do (Core/DataCollector.lua, Core/CommSystem.lua; cleanup C4b)
  DataCollector = {
    GetBroadcastData = function()
      local clean = { name = "Me Myself", class = "DRUID", level = myLevel }
      if AmazingHub.Org and AmazingHub.Org.Broadcasting then clean = AmazingHub.Org.Broadcasting(clean) end
      return clean
    end,
    StoreReceivedData = function(self, key, data)
      local function store(_, k, d)
        AmazingHub.db.members[k] = AmazingHub.db.members[k] or {}
        for x, v in pairs(d) do AmazingHub.db.members[k][x] = v end
        return true
      end
      if AmazingHub.Org and AmazingHub.Org.Storing then return AmazingHub.Org.Storing(store, self, key, data) end
      return store(self, key, data)
    end,
  },
  CommSystem = {
    _Answer = function() if AmazingHub.Org and AmazingHub.Org.Answered then AmazingHub.Org.Answered() end return "answered" end,
    BroadcastMyData = function() broadcasts = broadcasts + 1 end,
  },
}
function AmazingHub:GetPlayerKey(name) return name .. "-Realm" end
function AmazingHub:KeyOfRosterName(full) return full .. "-Realm" end
function AmazingHub:LocalMemberKey(key) return (key:match("^([^-]+)") or key) .. "-Realm" end
function AmazingHub:WholeRoster() return roster end
function AmazingHub:IsOfficer() return officer end
function AmazingHub:SafeCall(fn, ...) return pcall(fn, ...) end
function AmazingHub:SetMyRoles(r) roles = r; broadcasts = broadcasts + 1 end

dofile(ADDON .. "/Features/Raids/Org.lua")
local Org = AmazingHub.Org
check(Org, "Org loaded")

-- Wiring: the domain, member actions, handler; its five screens first, Cores and Raiders gone.
check(AmazingHub.SyncService.OFFICER_DOMAINS.org == true, "org is an officer domain")
check(AmazingHub.SyncService.MEMBER_ACTIONS.org.answer and AmazingHub.SyncService.MEMBER_ACTIONS.org.want, "member actions")
check(handlers.org == Org.OnSync, "handler registered")
check(table.concat(features.raids.subs, ",") == "mine,week,wishes,planning,draft,night", "subs: " .. table.concat(features.raids.subs, ","))
local hidden = AmazingHub.RaidSubsHidden()
check(hidden.cores and hidden.raiders and hidden.signup and hidden.sessions, "hidden sub-tabs")
local eRec = { v = 1, at = 1796900000, r = "D", s = 1, n = 1, w = "WNNNNNN", e = true }
check(Org.Validate(eRec).e == true, "a reserve lead"); eRec.l = true; check(Org.Validate(eRec).e == nil, "not both"); eRec.l = nil; eRec.e = "x"; check(Org.Validate(eRec).e == nil, "nonsense dropped")

-- Dates.
check(Org.KeyOfDays(Org.DaysFromCivil(2026, 12, 9)) == "20261209", "civil round trip")
check(Org.DaysOfKey("20260231") == nil and Org.DaysOfKey("2026129") == nil and Org.DaysOfKey("20261209"), "date keys")
check(Org.WeekdayName(Org.DaysFromCivil(2026, 12, 9)) == "Wed", "2026-12-09 is a Wednesday")
local keys, first = Org.WeekKeys(Org.WeekNum(NOW))
check(keys[1] == "20261209" and keys[7] == "20261215", "the week runs Wednesday to Tuesday: " .. keys[1] .. ".." .. keys[7])
check(Org.WeekdayName(first) == "Wed", "first day is the reset day")
check(Org.WeekNum(Org.WeekStart(1093) + 1) == 1093 and keys[1] == Org.KeyOfDays(Org.WeekFirstDay(1093)), "week 1093 is the first raid week")
check(Org.ServerClock(NOW) == string.format("%02d:%02d", math.floor((NOW + 3600) % 86400 / 3600), math.floor((NOW + 3600) % 3600 / 60)), "server clock")

-- Validation: in and out of range.
local function rec(t)
  local r = { v = 1, at = NOW, ok = NOW, r = "TD", s = 7, n = 3, w = "WCNNWCB" }
  for k, v in pairs(t or {}) do r[k] = v end
  return r
end
check(Org.Validate(rec()), "a good sign-up")
local bad = {
  { v = 2 }, { at = "x" }, { at = 12 }, { r = "" }, { r = "TX" }, { r = "TT" }, { r = "THDT" }, { s = 0 }, { s = 8 },
  { n = 0 }, { n = 1.5 }, { w = "WCNNWC" }, { w = "WCNNWCX" }, { l = "yes" }, { d = { ["20261301"] = "W" } },
  { d = { ["20261210"] = "Z" } }, { b = "a|cffname" }, { b = string.rep("x", 49) }, { off = "yes" },
}
bad[1] = { v = 0 }
for i, t in ipairs(bad) do check(Org.Validate(rec(t)) == nil, "out of range #" .. i) end
local many = {}
for i = 1, 21 do many[Org.KeyOfDays(Org.Today() + i)] = "N" end
check(Org.Validate(rec({ d = many })) == nil, "more than 20 dates")
-- 60 single dates (admin, 2027-01-02): the nearest 20 in `d`, the later ones in `d2` and `d3`, so that a client up to
-- 0.16.1, which refuses more than 20 and keeps unknown text up to 60 characters, still takes the sign-up.
do
  local all, n, today, state = {}, 0, Org.Today(), { "W", "C", "B", "N" }
  for i = 0, 83 do if i % 7 < 5 then n = n + 1; all[Org.KeyOfDays(today + i)] = state[i % 4 + 1] end end
  check(n == 60, "sixty dates over twelve weeks")
  local d, d2, d3 = Org.SplitDates(all)
  local near = 0
  for _ in pairs(d) do near = near + 1 end
  check(near == 20 and #d2 <= Org.FUTURE_TEXT and #d3 <= Org.FUTURE_TEXT and not (d2 .. d3):find("[%c|]"), "an older client takes and keeps it")
  local clean = Org.Validate(rec({ d = d, d2 = d2, d3 = d3 }))
  check(clean and clean.d2 == d2 and clean.d3 == d3, "they travel")
  local same, back = true, Org.Dates(clean)
  for i = 0, 83 do
    local key = Org.KeyOfDays(today + i)
    if back[key] ~= all[key] or Org.StateOn(clean, 1, key) ~= (all[key] or "W") then same = false end
  end
  check(same and Org.Dates(rec()) == nil, "every date comes back")
  check(select(2, Org.SplitDates(d)) == nil and Org.SplitDates(nil) == nil, "up to 20 dates look as before")
  local odd = Org.Validate(rec({ d2 = "20261301W", d3 = "hello" }))
  check(odd and odd.d2 == nil and odd.d3 == nil and Org.Validate(rec({ d2 = { 1 } })).d2 == nil, "odd ones are dropped")
  local built = Org.Build({ r = "D", s = 1, n = 2, w = "WWWWWWW", d = all }, "Ann-Test", nil, NOW)
  check(built and built.d2 == d2 and built.d3 == d3, "saved like this: " .. tostring(d2))
  all[Org.KeyOfDays(today + 5)] = "N"
  check(not select(2, Org.StepDate(all, Org.KeyOfDays(today + 6))), "the 62nd is refused")
end
check(Org.Validate(rec({ r = "T" })), "a tank alone is fine since 2026-12-15 (the form warns)")
check(Org.Validate(rec({ r = "H" })), "a healer alone is fine")
check(Org.Validate(rec({ r = "D" })), "damage alone is fine")
-- Raid hours (admin, 2026-12-15): "FFTT" server time, past midnight allowed; odd ones are dropped, the sign-up stays.
check(Org.Validate(rec({ h = "1823" })).h == "1823" and Org.Validate(rec({ h = "2002" })).h == "2002", "hours kept")
local hf, hl = Org.HoursOf("2002")
check(hf == 20 and hl == 6 and Org.HoursOf("1818") == nil and Org.HoursOf("2500") == nil and Org.HoursOf(18) == nil, "hours read")
check(Org.Validate(rec({ h = "2500" })) and Org.Validate(rec({ h = "2500" })).h == nil, "odd hours dropped, the sign-up stays")
check(Org.HoursKey(22, 25) == "2201" and Org.DEFAULTS.hours == 3, "a key past midnight; raids last 3 hours")
local clean = Org.Validate(rec({ extra = "x", later = 3, nested = { 1 }, bad = "a|cff", d = { ["20261212"] = "N" } }))
check(clean.extra == "x" and clean.later == 3 and clean.nested == nil and clean.bad == nil and clean.d["20261212"] == "N",
  "plain fields of a later version are kept, tables and codes are not")
check(Org.Validate(rec({ v = 2, r = "HD" })).r == "HD", "a later version is read by its version-1 fields")
check(Org.Validate({ v = 1, at = NOW, off = true }).off == true, "a withdrawal is valid on its own")

-- A single date beats the weekday, either way.
local r1 = rec({ w = "NNNNNNN", d = { [keys[3]] = "W" } })
check(Org.StateOn(r1, 3, keys[3]) == "W" and Org.StateOn(r1, 4, keys[4]) == "N", "free on one date although the weekday says no")
local r2 = rec({ w = "WWWWWWW", d = { [keys[2]] = "N" } })
check(Org.StateOn(r2, 2, keys[2]) == "N" and Org.GoodNights(r2, keys) == 6, "blocked on one date")

-- Past dates are dropped.
local d = { [Org.KeyOfDays(Org.Today() - 1)] = "N", [Org.KeyOfDays(Org.Today())] = "W", [Org.KeyOfDays(Org.Today() + 3)] = "C" }
local kept = Org.DropPast(d, Org.Today())
local n = 0
for _ in pairs(kept) do n = n + 1 end
check(n == 2 and kept[Org.KeyOfDays(Org.Today() - 1)] == nil, "past dates dropped")

-- Form steps.
check(Org.ToggleRole("", "H") == "H" and Org.ToggleRole("HD", "H") == "D" and Org.ToggleRole("HD", "T") == "HDT", "roles in order")
check(Org.StepDay("WCBNNNN", 1) == "CCBNNNN" and Org.StepDay("WCBNNNN", 4) == "WCBWNNN", "weekday steps")
local sd = nil
local seq = {}
for _ = 1, 5 do sd = Org.StepDate(sd, "20261224"); seq[#seq + 1] = sd and sd["20261224"] or "-" end
check(table.concat(seq) == "WCBN-", "date steps: " .. table.concat(seq))

-- Saving: below level 58 refused on this end; tank alone refused; buddy must be on the roster.
myLevel = 57
local ok, why = Org.Save({ r = "TD", s = 1, n = 2, w = "WWNNNNN" })
check(ok == nil and why:find("Sign%-up opens at level 58"), "level 57 cannot save")
myLevel = 60
ok, why = Org.Save({ r = "T", s = 1, n = 2, w = "WWNNNNN", b = "Nobody Here" })
check(ok == nil and why:find("not on the guild"), "a tank alone may save (refused here only for the buddy)")
ok, why = Org.Save({ r = "TD", s = 1, n = 2, w = "WWNNNNN", b = "Nobody Here" })
check(ok == nil and why:find("not on the guild"), "unknown buddy")
check(Org.StatusLine() == "Not signed up yet.", "status before saving")
ok = Org.Save({ r = "HD", l = true, s = 5, n = 2, w = "WWNNCNN", b = "ann tester",
  d = { [Org.KeyOfDays(Org.Today() - 2)] = "W", [keys[5]] = "N" } })
check(ok and ok.b == "Ann Tester" and ok.d[keys[5]] == "N" and ok.d[Org.KeyOfDays(Org.Today() - 2)] == nil, "saved, buddy as on the roster")
-- up to three members to raid with (admin, 2026-12-15)
local three = { r = "HD", l = true, s = 5, n = 2, w = "WWNNCNN", b = " ", b2 = "Nobody Here" }
check(select(2, Org.Save(three)):find("\"Nobody Here\" is not on the guild", 1, true), "an unknown second name is named")
three.b2, three.b3 = "ann tester", "ANN TESTER"
ok = Org.Save(three)
check(ok.b == "Ann Tester" and ok.b2 == nil and ok.b3 == nil, "no gaps, and nobody twice")
check(table.concat(Org.Buddies({ b = "A a", b3 = "C c" }), ",") == "A a,C c" and #Org.Buddies(nil) == 0, "the list of names")
do
  local v = { v = 1, at = NOW, r = "D", s = 1, n = 1, w = "WNNNNNN", b = "Ann Tester", b2 = "Bob|Bad", b3 = "Cy Third" }
  local c = Org.Validate(v)
  check(c and c.b == "Ann Tester" and c.b2 == nil and c.b3 == "Cy Third", "an odd further name is dropped, the sign-up stays")
end
check(ok.f == NOW, "the first save is the sign-up time")
do   -- the place in line survives changes, not a withdrawal
  local t0 = NOW
  local db0 = AmazingHub.db.org
  local k0
  for k in pairs(db0.mine) do k0 = k end
  local keep0 = db0.mine[k0]
  local old = {}
  for k, v in pairs(keep0) do old[k] = v end
  old.f, old.at = t0 - 500, t0 - 100
  db0.mine[k0] = old
  check(Org.StillRight().f == t0 - 500, "still right keeps the place")
  old.f = nil
  db0.mine[k0] = old
  check(Org.Save({ r = "HD", s = 5, n = 2, w = "WWNNCNN" }).f == t0 - 100, "an old sign-up counts from its last save")
  db0.mine[k0] = { v = 1, at = t0 - 50, off = true }
  check(Org.Save({ r = "HD", s = 5, n = 2, w = "WWNNCNN" }).f == t0, "after a withdrawal at the end of the line")
  check(Org.Validate(rec({ f = NOW + 999999 })).f == nil and Org.Validate(rec({ f = "x" })).f == nil, "odd times dropped")
  db0.mine[k0] = keep0
  Org.Save({ r = keep0.r, l = keep0.l, s = keep0.s, n = keep0.n, w = keep0.w, d = keep0.d, b = keep0.b })
end
check(roles and roles.HEALER and roles.DPS and not roles.TANK, "the hub's own roles follow the sign-up")
check(Org.StatusLine():find("Not received by an officer yet"), "status after saving: " .. Org.StatusLine())
local out = AmazingHub.DataCollector:GetBroadcastData()
check(out.org and out.org.r == "HD" and out.org.at == NOW, "the sign-up rides in the member data")

-- Receiving another member's sign-up from their member data.
local DC = AmazingHub.DataCollector
local function bc(name, level, org)
  return DC:StoreReceivedData(name .. "-Realm", { name = name, class = "X", level = level, org = org })
end
officer = true
bc("Ann Tester", 60, rec({ at = NOW - 100 }))
local s = AmazingHub.db.org.signups["Ann Tester-Realm"]
check(s and s.src == "own" and s.rec.at == NOW - 100, "stored from the member's own data")
check(AmazingHub.db.members["Ann Tester-Realm"].org == nil, "the field is not kept in the member record")
bc("Bob Low", 57, rec())
check(AmazingHub.db.org.signups["Bob Low-Realm"] == nil, "below level 58 refused on the receiving end")
bc("Ann Tester", 60, rec({ at = NOW - 500, r = "D" }))
check(AmazingHub.db.org.signups["Ann Tester-Realm"].rec.r == "TD", "an older sign-up does not replace a newer one")
bc("Ann Tester", 60, rec({ at = NOW - 50, r = "D" }))
check(AmazingHub.db.org.signups["Ann Tester-Realm"].rec.r == "D", "the newest wins")
bc("Ann Tester", 60, rec({ r = "TT" }))
check(AmazingHub.db.org.signups["Ann Tester-Realm"].rec.r == "D", "an invalid sign-up changes nothing")

-- A 0.8.0-shaped record without org changes nothing.
local before = AmazingHub.db.org.signups["Ann Tester-Realm"].rec.at
check(DC:StoreReceivedData("Ann Tester-Realm", { name = "Ann Tester", class = "X", level = 60 }) == true, "old record stored")
check(AmazingHub.db.org.signups["Ann Tester-Realm"].rec.at == before, "a record without org leaves the sign-up")

-- Officers confirm once a minute: one "seen" with the new keys.
check(#timers >= 1, "a receipt is queued")
published = {}
local t = table.remove(timers, 1); t()
check(#published == 1 and published[1].act == "seen", "one receipt")
local seenKeys = {}
for _, e in ipairs(published[1].data.l) do seenKeys[e.k] = e.a end
check(seenKeys["Ann Tester-Realm"] == NOW - 50 and seenKeys["Me Myself-Realm"] == nil, "the receipt names new sign-ups, not my own")

-- A relay never replaces a newer own one; a newer relay does replace; members ignore relays.
handlers.org({ act = "relay", data = { l = { { k = "Ann Tester-Other", r = rec({ at = NOW - 60, r = "HD" }) } } } }, "Cid Officer-Realm")
check(AmazingHub.db.org.signups["Ann Tester-Realm"].rec.r == "D", "an older relay does not replace the own sign-up")
handlers.org({ act = "relay", data = { l = { { k = "Ann Tester-Other", r = rec({ at = NOW - 50, r = "HD" }) } } } }, "Cid Officer-Realm")
check(AmazingHub.db.org.signups["Ann Tester-Realm"].src == "own", "a relay of the same time does not replace the own one")
handlers.org({ act = "relay", data = { l = { { k = "Ann Tester-Other", r = rec({ at = NOW - 10, r = "HD" }) } } } }, "Cid Officer-Realm")
local a = AmazingHub.db.org.signups["Ann Tester-Realm"]
check(a.rec.r == "HD" and a.src == "relay" and a.by == "Cid Officer", "a newer relay is taken, and says who passed it on")
bc("Ann Tester", 60, rec({ at = NOW - 10, r = "HD" }))
check(AmazingHub.db.org.signups["Ann Tester-Realm"].src == "own", "the own copy of the same time takes over from the relay")
-- raid hours travel the whole way (admin, 2026-12-15): member data, an officer's copy, a relay
bc("Ann Tester", 60, rec({ at = NOW - 9, r = "HD", h = "1823" }))
check(AmazingHub.db.org.signups["Ann Tester-Realm"].rec.h == "1823", "the hours arrive with the member data")
handlers.org({ act = "relay", data = { l = { { k = "Dee Hours-Realm", r = rec({ at = NOW - 9, h = "2002" }) } } } }, "Cid Officer-Realm")
check(AmazingHub.db.org.signups["Dee Hours-Realm"] == nil or AmazingHub.db.org.signups["Dee Hours-Realm"].rec.h == "2002", "and with a relay")
handlers.org({ act = "relay", data = { l = { { k = "Bob Low-Realm", r = rec() } } } }, "Cid Officer-Realm")
check(AmazingHub.db.org.signups["Bob Low-Realm"] == nil, "a relayed sign-up below level 58 is refused")
officer = false
handlers.org({ act = "relay", data = { l = { { k = "Cid Officer-Realm", r = rec() } } } }, "Cid Officer-Realm")
check(AmazingHub.db.org.signups["Cid Officer-Realm"] == nil, "members ignore relays until O3")

-- The receipt reaches the member: "Received by".
handlers.org({ act = "seen", data = { l = { { k = "Me Myself-Elsewhere", a = NOW - 1 } } } }, "Cid Officer-Realm")
check(Org.StatusLine():find("Not received"), "a receipt for another time is not mine")
handlers.org({ act = "seen", data = { l = { { k = "Me Myself-Elsewhere", a = NOW } } } }, "Cid Officer-Realm")
check(Org.StatusLine():find("^Saved%. Received by Cid Officer, %d%d:%d%d server time%.$"), "received: " .. Org.StatusLine())

-- Officers relay what changed in the last 3 days, at most every 10 minutes, from their answer to a request.
officer = true
published, timers = {}, {}
check(AmazingHub.CommSystem:_Answer() == "answered", "the hub's answer still runs")
check(#timers == 1, "relay scheduled after the answer")
timers[1]()
check(#published == 2 and published[1].act == "relay" and #published[1].data.l >= 2 and published[2].act == "digest", "relay and digest sent")
local relayedH
for _, e in ipairs(published[1].data.l) do if e.k == "Ann Tester-Realm" then relayedH = e.r and e.r.h end end
check(relayedH == "1823", "an officer's relay passes the hours on")
check(Org.SendRelay() == 0, "not again within 10 minutes")
clock = NOW + 4 * 86400
check(Org.SendRelay() == 0, "nothing stored in the last 3 days: nothing to relay")
clock = NOW

-- Stale after 21 days unconfirmed, or 14 days unseen.
check(not Org.IsStale(rec(), NOW + 20 * 86400), "20 days is fine")
check(Org.IsStale(rec(), NOW + 22 * 86400), "stale after 21 days")
check(Org.IsStale(rec(), NOW, NOW - 15 * 86400), "stale when unseen for 15 days")
check(Org.IsStale({ v = 1, at = NOW, off = true }, NOW), "withdrawn counts as gone")

-- Still right and withdraw; the withdrawal travels as its own record.
clock = NOW + 15 * 86400
local again = Org.StillRight()
check(again and again.at == clock and again.ok == clock and again.r == "HD", "still right renews the times")
local w = Org.Withdraw()
check(w and w.off and AmazingHub.DataCollector:GetBroadcastData().org.off == true, "withdrawal is sent")
check(Org.StatusLine():find("^Withdrawn"), "status after withdrawing")

-- The own sign-ups are kept outside the guild's data too: a reset of the guild's data brings them back.
AmazingHubDB = { ["Test Guild-Realm"] = AmazingHub.db }
Org.Save({ r = "TD", s = 1, n = 2, w = "WWNNNNN" })
local savedAt = Org.Mine().at
check(Org.Save({ r = "TD", s = 1, n = 2, w = "WWNNNNN", h = "1923" }).h == "1923"
  and AmazingHub.DataCollector:GetBroadcastData().org.h == "1923", "my own hours ride in the member data")
check(Org.StillRight().h == "1923", "Still right keeps the hours")
savedAt = Org.Mine().at
check(AmazingHubDB.orgMine["Test Guild-Realm"]["Me Myself-Realm"].at == savedAt, "mirrored account-wide")
AmazingHub.db = { profile = {}, members = {} }          -- /amazing reset: the guild's data starts empty
AmazingHubDB["Test Guild-Realm"] = AmazingHub.db
check(Org.Mine() and Org.Mine().at == savedAt and Org.Mine().r == "TD", "restored after a reset")

-- Per character: another character of the account has no sign-up of its own yet.
AmazingHub.Compat.PlayerName = function() return "Alt Character" end
check(AmazingHub.DataCollector:GetBroadcastData().org == nil, "an alt without a sign-up sends none")
check(Org.StatusLine() == "Not signed up yet.", "each character has its own sign-up")

print("ok")
