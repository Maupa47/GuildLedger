-- "Since your last login" (Features/Now/Digest.lua; admin, 2026-12-15: it showed yesterday's things again). What
-- happened while the player was online was seen then: the next login tells only what came after the logout.
-- Run by test_hub_now.py (ADDON = the hub).
local HUB = ADDON
local function check(cond, what) if not cond then error("FAIL: " .. what, 0) end end

local now, prompt = 1000000, false
local db = { lootHistory = {}, firstSeen = {} }
function GetServerTime() return now end
function GetRealmName() return "Realm" end

-- A session: the file is loaded anew, the saved data stays. Returns the module, its frame events and the window's lines.
local function login()
  local on, shown = {}, {}
  function CreateFrame()
    return { SetScript = function(_, _, fn) on.fn = fn end }
  end
  AmazingHub = { db = db, L = setmetatable({}, { __index = function(_, k) return k end }), UI = {}, Colors = {},
    IsOfficer = function() return false end, GetPlayerKey = function(_, n) return n end,
    RaidStart = { PromptedAtLogin = function() return prompt end },
    Compat = { PlayerName = function() return "Me" end, RegisterEvent = function(_, e) on[e] = true end } }
  dofile(HUB .. "/Features/Now/Digest.lua")
  local D = AmazingHub.Digest
  D.Show = function(_, lines) shown[#shown + 1] = lines end
  D:Initialize()
  local function logout()
    if on.PLAYER_LOGOUT and on.fn then on.fn(nil, "PLAYER_LOGOUT") end
  end
  return D, shown, logout
end
local function loot(at) table.insert(db.lootHistory, 1, { timestamp = at }) end

-- 1. The first login only starts the clock; an item looted while online is not told at the next login.
local D, shown, logout = login()
D:ShowOnLogin()
check(#shown == 0, "the first login shows nothing")
now = now + 3600; loot(now)
now = now + 60; logout()
now = now + 80000
D, shown, logout = login()
D:ShowOnLogin()
check(#shown == 0, "what was looted while you were online is not told again a day later")

-- 2. What happened while the player was away is told once, and /amazing digest lists it for the rest of the session.
now = now + 600; logout()
loot(now + 3000)
now = now + 90000
D, shown, logout = login()
D:ShowOnLogin()
check(#shown == 1 and shown[1][1] == "1 item(s) looted", "what happened while you were away is told")
now = now + 300; loot(now)
check(D:Build()[1] == "2 item(s) looted", "asked for later: since the logout before this login")
logout()
now = now + 500
D, shown, logout = login()
D:ShowOnLogin()
check(#shown == 0, "and not a second time")

-- 3. A logout before the window had its turn (the first seconds, or a raid's prompt took the login) loses nothing.
now = now + 100; logout()
loot(now + 50)
now = now + 5000
D, shown, logout = login()
now = now + 3; logout()
prompt = true
D, shown, logout = login()
D:ShowOnLogin()
now = now + 900; logout()
prompt = false
D, shown, logout = login()
D:ShowOnLogin()
check(#shown == 1 and shown[1][1] == "1 item(s) looted", "still told when the window never had its turn")

-- 4. Switched off: the clock goes on, so switching it on later does not bring up weeks of old lines.
db.digest.enabled = false
D, shown, logout = login()
D:ShowOnLogin()
now = now + 700; loot(now)
now = now + 10; logout()
db.digest.enabled = true
D, shown, logout = login()
D:ShowOnLogin()
check(#shown == 0, "nothing old after switching it on again")
return "ok"
