-- Cleanup C4b, Tour: what the tour adds to other files' functions, through the real functions, with the whole hub
-- loaded in TOC order. Joined after hub_frames.lua (check, CreateFrame, A, UI) by test_hub_tour.py.
--   1. the main window, once made, looks for the tour each time it opens (Features/Tour/Tour.lua);
--   2. the hub's first-run wizard (Features/Tour/Onboarding.lua) hands over to the tour when it closes, hooked once;
--   3. /amazing tour starts it from the first step and /amazing tour skip ends it, before the hub's own commands.
-- Each step looks up PackTour's function when it runs (guest mode, Features/Roster/Guest.lua, replaces them for a
-- guest), so the checks swap in a recorder. These steps used to wrap UI:GetMainWindow, AmazingHub:ShowOnboarding and
-- the /amazing command from outside; the checks hold before and after they moved inside those functions.

local Tour = A.PackTour
check(Tour ~= nil, "the tour is loaded")
local calls = {}
local function record(name) return function() calls[#calls + 1] = name end end
local real = { MaybeStart = Tour.MaybeStart, Restart = Tour.Restart, Stop = Tour.Stop }
Tour.MaybeStart, Tour.Restart, Tour.Stop = record("maybe"), record("restart"), record("stop")
local function took(...)
  local want = { ... }
  local same = #calls == #want
  for i = 1, #want do same = same and calls[i] == want[i] end
  local got = table.concat(calls, ",")
  calls = {}
  return same, got
end

-- ── 1. The window looks for the tour each time it opens ──
local win = UI:GetMainWindow()
check(win ~= nil, "the window is made")
check(took(), "making the window starts nothing")
win:Hide(); win:Show()
local ok, got = took("maybe")
check(ok, "opening the window asks the tour once: " .. got)
UI:GetMainWindow(); win:Hide(); win:Show()
ok, got = took("maybe")
check(ok, "a later call hooks nothing more: " .. got)

-- ── 2. The first-run wizard hands over to the tour when it closes ──
A:ShowOnboarding()
local wiz = A.onboardingFrame
check(wiz ~= nil and wiz.shown, "the wizard shows")
check(took(), "showing it starts nothing")
wiz:Hide()
ok, got = took("maybe")
check(ok, "closing the wizard asks the tour: " .. got)
A:ShowOnboarding()
wiz:Hide()
ok, got = took("maybe")
check(ok, "shown and closed again: asked once, not twice: " .. got)

-- ── 3. /amazing tour and /amazing tour skip ──
-- (A command the tour does not take goes on to the hub's own; one of those opens the window, which asks the tour.)
Tour.MaybeStart = function() end
local cmd = SlashCmdList.AMAZINGHUB
cmd("tour")
ok, got = took("restart")
check(ok, "/amazing tour restarts it: " .. got)
cmd("  Tour  ")
ok, got = took("restart")
check(ok, "in any case and with spaces: " .. got)
cmd("tour skip")
ok, got = took("stop")
check(ok, "/amazing tour skip ends it: " .. got)
cmd("TOUR SKIP")
ok, got = took("stop")
check(ok, "also in capitals: " .. got)
cmd("tour later")
ok, got = took()
check(ok, "another word after tour is not the tour's: " .. got)
cmd("tours")
ok, got = took()
check(ok, "nor a longer word: " .. got)

Tour.MaybeStart, Tour.Restart, Tour.Stop = real.MaybeStart, real.Restart, real.Stop
return "ok"
