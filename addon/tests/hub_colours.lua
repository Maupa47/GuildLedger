-- The Modern look's own colours (addon/AmazingHub/UI/Style/ModernColours.lua) on the real Core/Data.lua palette.
-- Run by test_hub_style.py; returns "ok" or raises.
local function check(cond, what) if not cond then error("FAIL: " .. what, 0) end end
AmazingHub = { L = setmetatable({}, { __index = function(_, k) return k end }), Style = { Current = function() return "amazinghub" end } }
AmazingHubDB = {}
dofile(ADDON .. "/Core/Data.lua")
local T, C = dofile(ADDON .. "/UI/Style/ModernColours.lua"), AmazingHub.Colors
local function flat()
  local out = {}
  for k, c in pairs(C) do out[#out + 1] = string.format("%s=%.4f,%.4f,%.4f,%.4f", k, c.r, c.g, c.b, c.a) end
  table.sort(out)
  return table.concat(out, " ")
end

-- nothing chosen: not one colour changes
local before = flat()
T.Apply()
check(flat() == before and not T.Waiting(), "the look's own colours stay")

-- the steps are the look's own: its background as the base gives back its palette, nearly
local own = T.Tokens(T.OWN.bg, nil, T.OWN)
for _, k in ipairs({ "bg", "panel", "popup", "well", "line", "lineHi", "label" }) do
  for _, x in ipairs({ "r", "g", "b" }) do check(math.abs(own[k][x] - T.OWN[k][x]) < 0.02, "near the original: " .. k) end
end

-- any colour of the wheel: the texts stay readable, the accent too
for h = 0, 11 do
  for _, s in ipairs({ 0, 0.5, 1 }) do
    for _, v in ipairs({ 0, 0.5, 1 }) do
      local r, g, b = T.FromHSV(h / 12, s, v)
      local t = T.Tokens({ r = r, g = g, b = b }, { r = r, g = g, b = b }, T.OWN)
      for k, c in pairs(t) do for _, x in ipairs({ "r", "g", "b" }) do check(c[x] >= 0 and c[x] <= 1, "a colour: " .. k) end end
      for _, on in ipairs({ "bg", "panel", "popup", "well" }) do
        check(T.Contrast(T.OWN.text, t[on]) >= 7, "text on " .. on)
        check(T.Contrast(t.textSoft, t[on]) >= 4.5, "soft text on " .. on)
        check(T.Contrast(t.label, t[on]) >= 3, "labels on " .. on)
        check(T.Contrast(t.gold, t[on]) >= 4.4, "the accent on " .. on)
      end
      check(T.Contrast(t.onGold, t.gold) >= 4, "a main button's text")
    end
  end
end

-- chosen: kept for the account, used at the next load, the legacy names follow; then back
T.Set("base", 0, 0.4, 0.1); T.Set("accent", 0.2, 0.6, 1); T.Set("evil", 1, 1, 1)
check(T.Waiting() and flat() == before, "waits for the reload")
T.Apply()
check(not T.Waiting() and C.bg.g > C.bg.r and C.bg.g > C.bg.b, "a green window")
check(C.accent.b > C.accent.r and C.row1.g == C.well.g and C.accentSoft.b == C.gold.b and C.dialog.g > C.dialog.r, "every name follows")
check(AmazingHubDB.modern.evil == nil, "only the two")
T.Set("base"); T.Set("accent")
check(AmazingHubDB.modern == nil and T.Waiting(), "back to the original, after a reload")

-- a broken save is no colour
AmazingHubDB.modern = { base = { r = 2, g = 0, b = 0 }, accent = "red" }
check(T.Get("base") == nil and T.Get("accent") == nil, "checked when read")
AmazingHubDB.modern = 7
check(T.Get("base") == nil, "not a table")

-- the real way at login: the saved look and colours, Core/Style.lua's Resolve (Core.lua calls it), no Apply by hand
local function login(saved)
  AmazingHub = { L = setmetatable({}, { __index = function(_, k) return k end }), Dialogs = {}, Print = function() end }
  function AmazingHub:RecordError() end
  C_Texture = { GetAtlasInfo = function() return {} end }   -- the client has the Classic art
  AmazingHubDB = saved
  dofile(ADDON .. "/Core/Data.lua")
  dofile(ADDON .. "/Core/Style.lua")
  dofile(ADDON .. "/UI/Style/ModernColours.lua")
  AmazingHub.Style:Resolve()
  return AmazingHub.Colors, AmazingHub.Style
end
local mine = { base = { r = 0, g = 0.4, b = 0.1 }, accent = { r = 0.2, g = 0.6, b = 1 } }
local M, S = login({ style = "amazinghub", modern = mine })
check(S:Current() == "amazinghub" and M.bg.g > M.bg.r and M.gold.b > M.gold.r and not S.Tint.Waiting(), "Modern: used at login")
local K, SK = login({ style = "forever", modern = mine })
check(SK:Current() == "forever" and K.gold.r == 1 and K.gold.b == 0 and K.bg.r > K.bg.b, "Classic: not touched")
return "ok"
