-- Cleanup C4b, Now: the server clock on the main window and the pack's Now page, through the real functions, with the
-- whole hub loaded in TOC order. Joined after hub_frames.lua (check, CreateFrame, A, UI) by test_hub_now.py. ServerClock
-- wrapped UI:GetMainWindow and NowWidgets replaced AmazingHub:CreateNowPanel before; the checks hold either way.
GetServerTime = GetServerTime or function() return 1796900000 end
C_DateAndTime = C_DateAndTime or { GetServerTimeLocal = function() return 1796900000 end }

local win = UI:GetMainWindow()
check(win and win.versionText, "the window is made with its version line")
check(win.__packClock ~= nil, "the server clock sits beside the version line")
local clock = win.__packClock
UI:GetMainWindow()
check(win.__packClock == clock, "a second call adds no second clock")

local panel = CreateFrame("Frame")
local built = pcall(A.CreateNowPanel, A, panel, win)
check(panel.home ~= nil and panel.column == nil and type(panel.home.Layout) == "function",
  "the Now page is the pack's grid of widgets, not the hub's column")

return "ok"
