-- Wishlists (addon/AmazingHub/Features/Wishes/Wishes.lua with the real ItemDB.lua): my list, what other members say,
-- an officer passing lists on, the website's lists. Two clients share this file: `client(name)` makes one, `carry`
-- hands a message over. Synthetic names. Run by test_hub_wishes.py.
local function check(cond, what) if not cond then error("FAIL: " .. tostring(what), 0) end end
local function eq(a, b, what) check(a == b, what .. ": " .. tostring(a) .. " instead of " .. tostring(b)) end

local clock = 1797000000
function GetServerTime() return clock end
CreateFrame = nil
local OFFICERS = { ["Offi Cer"] = true, ["Second Cer"] = true }
local GUILD = { "Offi Cer", "Second Cer", "Ann Brook", "Bob Dale", "Offi Alt" }
local boxed = false

local function client(name, visible)
  local timers, sent = {}, {}
  AmazingHubItemSources = {
    instances = { [1] = { "Open Raid", "raid" }, [2] = { "Cave", "dungeon" } },
    bosses = { [11] = { "First", 1, 1 }, [12] = { "Second", 1, 2 }, [21] = { "Rat", 2, 1 } },
    items = { [101] = { { 1, 12, 0, 0, 0 } }, [102] = { { 1, 11, 3, 5, 1 } }, [103] = { { 1, 0, 0, 0, 0 } }, [104] = { { 1, 0, 2, 5, 1 } }, [105] = { { 1, 0, 0, 0, 0 } }, [201] = { { 2, 21, 1, 5, 1 } } },
    names = { [101] = "Axe", [102] = "Bow", [103] = "Coin", [104] = "Water", [105] = "Book", [201] = "Tail" },
    quality = { [101] = 4, [104] = 2, [105] = 2 }, greens = { [105] = 1 } }
  local roster = {}
  for _, n in ipairs(GUILD) do roster[n .. "-Realm"] = { class = "MAGE", level = 60 } end
  local A = { Client = { game = "FOREVER" }, db = { packSeen = { drops = {} } }, UI = {}, Colors = {}, name = name,
    SafeCall = function(_, fn, ...) return fn(...) end,
    GetPlayerKey = function(_, n) return n .. "-Realm" end,
    KeyOfRosterName = function(_, n) return (n:match("^([^-]+)") or n) .. "-Realm" end,
    LocalMemberKey = function(_, k) return (k:match("^([^-]+)") or k) .. "-Realm" end,
    IsGuildmate = function(_, k) return roster[k] ~= nil end,
    IsOfficer = function() return OFFICERS[name] == true end,
    IsOfficerByName = function(_, n) return OFFICERS[n:match("^([^-]+)")] == true end,
    Org = { Roster = function() return roster end, DB = function() return { mine = {} } end },
    Compat = { PlayerName = function() return name end, GetItemInfo = function() end,
      InChatLockdown = function() return boxed end,
      After = function(s, fn) timers[#timers + 1] = { clock + s, fn } end },
    SyncService = { GUILD_ONLY_DOMAINS = {}, On = function(self, dom, fn) self[dom] = fn end,
      Publish = function(_, dom, act, data, opt) check(dom == "wish" and opt.target == nil and opt.priority == "BULK", "only the guild channel")
        sent[#sent + 1] = { act = act, data = data }; return "id" end } }
  AmazingHub = A
  dofile(ADDON .. "/Features/Crafts/ItemDB.lua")
  A.W = dofile(ADDON .. "/Features/Wishes/Wishes.lua")
  if visible then A.W.VISIBLE = visible end
  check(A.SyncService.GUILD_ONLY_DOMAINS.wish, "taken from the guild channel only")
  function A.use() AmazingHub = A end
  function A.run(seconds)          -- lets time pass for this client
    clock = clock + seconds
    local again = true
    while again do
      again = false
      for i, t in ipairs(timers) do
        if t[1] <= clock then table.remove(timers, i); t[2](); again = true; break end
      end
    end
    local out = sent
    sent = {}
    return out
  end
  function A.hear(from, msgs) for _, m in ipairs(msgs) do A.SyncService.wish(m, from .. "-Realm") end end
  return A
end
local function names(list) local o = {} for i, r in ipairs(list) do o[i] = r.name end return table.concat(o, ",") end

-- 1. The open raids: only raids with drops, bosses in their order, trash last.
local ann = client("Ann Brook")
local raids = ann.W.Raids()
eq(#raids, 1, "a dungeon is no raid")
eq(names(raids[1].bosses), "First,Second,Trash and other drops", "bosses in the raid's order")
eq(raids[1].bosses[2].items[1], 101, "the boss's item")
check(ann.W.InRaids(105) and not ann.W.InRaids(104), "a green book the lists name, no green material")
eq(ann.ItemDB.Facts(101).quality, 4, "an item outside the catalogue has its colour")

-- 2. My list.
check(ann.W.Add(102) and ann.W.Add(101), "two wishes")
check(ann.W.Add(201) == false and ann.W.Add(999) == false, "no dungeon item, no unknown item")
check(ann.W.On(101) and ann.W.On(102) and not ann.W.On(103), "on my list")
eq(table.concat(ann.W.Sort({ 103, 101, 102 }, { [101] = 1 }), ","), "101,102,103", "shown: the reserved one, then by boss")
local out = ann.run(10)
eq(#out, 1, "many clicks are one message")
eq(table.concat(out[1].data.w, ","), "102,101", "in the order of the wish")
local mine = out
ann.W.Book().lists["Ann Brook-Realm"].w = { -102, 101 }   -- an off-spec wish of before 0.16.1 is a wish like any other
eq(table.concat(ann.W.Mine(), ","), "102,101", "read")

-- 3. Another member hears it; nobody can speak for somebody else.
local bob = client("Bob Dale")
bob.hear("Ann Brook", mine)
eq(#bob.W.Raiders(), 1, "the list arrived")
eq(bob.W.Wanted()[102][1].name, "Ann Brook", "who wishes for it")
bob.hear("Stranger", mine)
eq(#bob.W.Raiders(), 1, "nothing from outside the guild")
bob.hear("Ann Brook", { { act = "mine", data = { at = clock + 9999, w = { 101 } } }, { act = "mine", data = { at = clock, w = { "x" } } },
  { act = "lists", data = { l = { { k = "Ann Brook-Realm", at = clock + 9999, w = {} }, 7 } } },
  { act = "mine", data = { at = 5, w = {} } }, { act = "mine", data = 7 } })
eq(#bob.W.Of("Ann Brook-Realm"), 2, "a list from the future, a damaged and an old one are not taken")

-- 4. Who was offline asks; one officer answers, and only when the books differ.
local offi, second = client("Offi Cer"), client("Second Cer")
offi.use(); offi.hear("Ann Brook", mine)
second.use(); second.hear("Ann Brook", mine)
local late = client("Offi Alt")
late.W.Ask()
local ask = late.run(0)
eq(ask[1].act, "ask", "asks")
offi.use(); offi.hear("Offi Alt", ask); offi.hear("Bob Dale", ask)
second.use(); second.hear("Offi Alt", ask)
offi.use(); local answer = offi.run(10)
eq(#answer, 1, "one answer for two askers")
second.use(); second.hear("Offi Cer", answer)
eq(#second.run(0), 0, "the other officer stands down")
late.use(); late.hear("Offi Cer", answer)
eq(#late.W.Of("Ann Brook-Realm"), 2, "the late one has the list")
late.W.Ask(); ask = late.run(0)
offi.use(); offi.hear("Offi Alt", { ask[1] })
eq(#offi.run(1000), 0, "no answer when both hold the same")
bob.use(); bob.hear("Offi Alt", { { act = "ask", data = { n = 0, h = 0 } } })
eq(#bob.run(20), 0, "a member waits for the officers")
bob.hear("Offi Cer", answer)
eq(#bob.run(100), 0, "and says nothing when one said it all")

-- 5. The website's lists: an officer takes and passes on what is new; the member's own client takes it from the officer.
offi.use()
local web = { { k = "Ann Brook-Realm", at = clock + 1, w = { 103 } }, { k = "Gone Away-Realm", at = clock, w = { 101 } }, "junk" }
eq(offi.W.FromWebsite(web, true), 1, "one new list, nobody outside the guild")
eq(offi.W.FromWebsite(web, true), 0, "not a second time")
local pass = offi.run(0)
ann.use(); ann.hear("Offi Cer", pass)
eq(ann.W.Mine()[1], 103, "changed on the website, shown in the game")
eq(#ann.run(100), 0, "and not sent again")
check(ann.W.FromWebsite({ { k = "Bob Dale-Realm", at = clock, w = { 101 } } }, false) == 0 and #ann.W.Of("Bob Dale-Realm") == 0, "a member takes only their own")
-- an officer with an older list of mine hears the newer one
clock = clock + 1000
ann.W.Add(101); ann.run(10)
ann.hear("Offi Cer", { { act = "lists", data = { l = { { k = "Ann Brook-Realm", at = clock - 900, w = { 103 } } } } } })
eq(#ann.run(400), 0, "just sent: not again")
clock = clock + 1000
ann.hear("Offi Cer", { { act = "lists", data = { l = { { k = "Ann Brook-Realm", at = clock - 2500, w = { 103 } } } } } })
eq(#ann.run(20), 1, "an officer is behind: once more")

-- 6. Removing the last wish reaches the others; whoever leaves the guild leaves the book.
ann.W.Remove(101); ann.W.Remove(103)
out = ann.run(10)
bob.use(); bob.hear("Ann Brook", out)
eq(#bob.W.Raiders(), 0, "an empty list is no list")
offi.use(); offi.W.Departed({ ["Offi Cer-Realm"] = true })
eq(select(1, offi.W.Sum()), 0, "gone from the guild, gone from the book")

-- 7. Nothing goes out in a boss fight's lockdown; it goes out afterwards.
ann.use(); boxed = true
ann.W.Add(101)
eq(#ann.run(10), 0, "nothing in the lockdown")
boxed = false
eq(#ann.run(40), 1, "after it")

-- 8. At most 60; officers only when the guild decides so.
for i = 1, 70 do ann.db.packSeen.drops[i] = { i = 1, n = "Open Raid", k = "raid", e = 11, b = "First", x = 1, t = clock, items = { { 500 + i, 4, "Thing " .. i } } } end
for i = 1, 70 do ann.W.Add(500 + i) end
eq(#ann.W.Mine(), 60, "the list is full")
check(ann.W.SaveReserves({ 555, clock }), "reserved")
eq(ann.W.Book().lists["Ann Brook-Realm"].w[1], 555, "the reserved one is sent first: a client until 0.16.0 keeps 30")
local shy = client("Bob Dale", "officers")
shy.hear("Ann Brook", mine)
eq(#shy.W.Raiders(), 0, "a member does not see the others' lists then")

-- 9. What is reserved travels with the list (admin, 2026-12-29).
do
  local T = clock
  local ed, flo, old = client("Bob Dale"), client("Offi Alt"), client("Offi Cer")
  ed.use()
  ed.W.Add(101); ed.W.Add(102)
  check(ed.W.SaveReserves({ 101, T, 999, T }), "saved")
  local msg = ed.run(10)
  eq(table.concat(msg[1].data.r, ","), "101," .. T, "sent, without what is not on the list")
  flo.use(); flo.hear("Bob Dale", msg)
  eq(#flo.W.ReservesOf("Bob Dale-Realm"), 2, "heard")
  -- a list that says nothing of reserves (an older client, the website) keeps them for what is still on it
  flo.hear("Offi Cer", { { act = "lists", data = { l = { { k = "Bob Dale-Realm", at = clock + 5, w = { 101 } } } } } })
  eq(table.concat(flo.W.ReservesOf("Bob Dale-Realm"), ","), "101," .. T, "kept")
  local book = flo.W.Book().lists["Bob Dale-Realm"]
  eq(book.o, 1, "and marked as worked out")
  flo.hear("Offi Cer", { { act = "lists", data = { l = { { k = "Bob Dale-Realm", at = clock + 5, w = { 101 }, r = {} } } } } })
  eq(#flo.W.ReservesOf("Bob Dale-Realm"), 0, "the player's own word at the same time counts more")
  flo.hear("Offi Cer", { { act = "lists", data = { l = { { k = "Bob Dale-Realm", at = clock + 5, w = { 101 }, r = { 101, T }, o = 1 } } } } })
  eq(#flo.W.ReservesOf("Bob Dale-Realm"), 0, "and is not worked over again")
  -- books that differ in the reserves only: the officer answers; one who asks without that number is not answered for it
  old.use(); old.hear("Bob Dale", { { act = "mine", data = { at = clock + 5, w = { 101 }, r = { 101, T } } } })
  local n, h, hr = old.W.Sum()
  check(hr ~= 0, "a number for the reserves")
  old.hear("Offi Alt", { { act = "ask", data = { n = n, h = h } } })
  eq(#old.run(20), 0, "an older client asks: the same book")
  old.hear("Offi Alt", { { act = "ask", data = { n = n, h = h, hr = 0 } } })
  local a = old.run(20)
  eq(#a, 1, "a newer one: the reserves differ")
  eq(a[1].data.l[1].sr, hr, "and says what they add up to")
end

-- 10. Members pass lists on too, and everybody asks again and again (admin, 2026-12-31: "maybe do a more regular ask").
do
  local KEY = "Ann Brook-Realm"
  local function row(at, w, r, o) return { { act = "lists", data = { l = { { k = KEY, at = at, w = w, r = r, o = o } } } } } end
  local function held(c) return table.concat(c.W.Of(KEY), ",") end
  local T = clock
  local bob2, new, off2, ann2 = client("Bob Dale"), client("Offi Alt"), client("Second Cer"), client("Ann Brook")
  bob2.use(); bob2.hear("Ann Brook", { { act = "mine", data = { at = T, w = { 101, 102 }, r = { 101, T } } } })
  new.use(); new.W.Start()
  local asks = 0
  for _ = 1, 60 do for _, m in ipairs(new.run(60)) do if m.act == "ask" then asks = asks + 1 end end end
  check(asks >= 3 and asks <= 7, "asks about every quarter of an hour: " .. asks)
  -- no officer is there: the member answers
  new.W.Ask(); local ask2 = new.run(0)
  bob2.use(); bob2.hear("Offi Alt", ask2)
  local said = bob2.run(70)
  eq(#said, 1, "a member answers")
  new.use(); new.hear("Bob Dale", said)
  eq(held(new), "101,102", "heard from a member")
  eq(new.W.Book().lists[KEY].m, 1, "marked as passed on")
  eq(#new.W.ReservesOf(KEY), 2, "with what is reserved")
  -- an officer who holds less: the member adds what was missing only
  off2.use(); off2.hear("Bob Dale", { { act = "mine", data = { at = T, w = { 102 } } } })
  bob2.use(); clock = clock + 2000
  bob2.hear("Offi Alt", { { act = "ask", data = { n = 9, h = 9 } } })
  bob2.hear("Second Cer", { { act = "lists", data = { l = { { k = "Bob Dale-Realm", at = T, w = { 102 }, s = "1:5" } } } } })
  said = bob2.run(70)
  eq(#said, 1, "still something to say")
  eq(#said[1].data.l, 1, "only what was not said"); eq(said[1].data.l[1].k, KEY, "that one")
  check(said[1].data.l[1].s == nil, "and it is not the whole book")
  bob2.hear("Offi Alt", { { act = "ask", data = { n = 9, h = 9 } } })
  eq(#bob2.run(300), 0, "not again within a quarter of an hour")
  -- the player's word and an officer's beat a member's
  new.use()
  new.hear("Bob Dale", row(T + 50, {}))
  eq(held(new), "", "a newer list from a member is taken")
  new.hear("Ann Brook", { { act = "mine", data = { at = T, w = { 101, 102 }, r = { 101, T } } } })
  eq(held(new), "101,102", "but the player's own word sets it right")
  check(new.W.Book().lists[KEY].m == nil, "said by the player")
  new.hear("Bob Dale", row(T, { 101, 102, 103 }))
  eq(held(new), "101,102", "of the same time a member's word does not count more")
  -- my own list: a member's newer one is taken, but never one without what I reserved
  ann2.use()
  ann2.hear("Bob Dale", row(T, { 101, 102 }, { 101, T }))
  eq(held(ann2), "101,102", "a new computer: my list comes back from a member")
  ann2.hear("Bob Dale", row(T + 60, { 102 }, {}))
  eq(held(ann2), "101,102", "nobody takes away what I reserved")
  local again = ann2.run(20)
  eq(#again, 1, "and I say it once more"); eq(again[1].act, "mine", "my list")
  ann2.hear("Bob Dale", row(T + 70, { 102, 101, 103 }, { 101, T }, 1))
  eq(held(ann2), "102,101,103", "a change on the website, passed on by a member")
  ann2.hear("Offi Cer", row(T + 80, { 102 }, {}))
  eq(held(ann2), "102", "an officer's word counts")
  -- a list a client until 0.16.0 cut after 30 has the same time: the longer one stays, and is asked for
  local long, short = {}, {}
  for i = 1, 45 do long[i] = 500 + i; if i <= 30 then short[i] = 500 + i end end
  new.use(); clock = clock + 100
  new.hear("Offi Cer", row(clock, short)); eq(#new.W.Of(KEY), 30, "cut")
  local n, h, hr, c = new.W.Sum()
  new.hear("Offi Cer", row(clock, long)); eq(#new.W.Of(KEY), 45, "whole")
  local n2, h2, hr2, c2 = new.W.Sum()
  check(n == n2 and h == h2 and hr == hr2 and c2 == c + 15, "only the number of wishes tells them apart")
  new.hear("Offi Cer", row(clock, short)); eq(#new.W.Of(KEY), 45, "stays whole")
end
shy.use()   -- test_hub_wishes.py reads its book
return "ok"
