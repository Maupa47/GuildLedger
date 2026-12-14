-- Cleanup C4b, Search: what the search feature adds to other files' functions, through the real functions, with the
-- whole hub loaded in TOC order. Joined after hub_frames.lua (check, CreateFrame, A, UI) by test_hub_search.py.
--   1. every one-line search field gets the "×" (Features/Search/ClearBox.lua), others do not;
--   2. in the Classic look a "Search…" field gets the magnifier after the "×" (UI/Style/StyleWire.lua);
--   3. the main window gets the title-row search box once, when it is made (Features/Search/SearchBox.lua);
--   4. Search:Show with text (the /amazing search command) types it into that box; without text it opens the
--      original hub's search window, and the main window is made either way.
-- These steps used to wrap UI:CreateInput, UI:GetMainWindow and Search:Show from outside; the checks hold before and
-- after they moved inside those functions.

-- ── 1. The "×" on one-line search fields ──
local p = CreateFrame("Frame")
local s = UI:CreateInput(p, 120, 20, { placeholder = "Search members", max = 30 })
check(s.packClear ~= nil, "a search field gets the ×")
check(s.insets and s.insets[1] == 6 and s.insets[2] == 22, "room for the × on the right (6, 22)")
check(not s.packClear.shown, "no × while the field is empty")
s:SetText("ma"); s:Fire("OnTextChanged")
check(s.packClear.shown, "the × shows while the field holds text")
s.packClear.scripts.OnClick(s.packClear)
check(s:GetText() == "" and not s.packClear.shown, "a click on the × empties the field")
check(UI:CreateInput(p, 120, 20, { max = 5 }).packClear == nil, "a field without a hint gets no ×")
check(UI:CreateInput(p, 40, 20, { numeric = true, placeholder = "0" }).packClear == nil, "a number field gets no ×")
check(UI:CreateInput(p, 200, 80, { multiline = true, placeholder = "Notes" }).packClear == nil,
  "a multi-line field gets no ×")
check(UI:CreateInput(p, 120, 20, { placeholder = "Search members" }).glass == nil, "no magnifier in the Modern look")

-- ── 2. The Classic look: the magnifier, set after the × ──
local Style = A.Style
local was = { current = rawget(Style, "current"), FOREVER = rawget(Style, "FOREVER"), _HasArt = rawget(Style, "_HasArt") }
rawset(Style, "current", "forever")
rawset(Style, "FOREVER", { window = {} })
rawset(Style, "_HasArt", function() return true end)
NineSliceUtil = { GetLayout = function() return {} end, ApplyLayout = function() end }
C_Texture = { GetAtlasInfo = function() return {} end }
check(A.StyleForever.Active(), "the Classic look is drawn for this section")
local c = UI:CreateInput(p, 120, 20, { placeholder = "Search members" })
check(c.glass ~= nil and c.packClear ~= nil, "a Classic search field has the magnifier and the ×")
check(c.insets[1] == 22, "the text starts after the magnifier (left 22)")
check(c.insets[2] == 22, "and keeps room for the × on the right (22; it was 6 before cleanup C4b, Search)")
local f = UI:CreateInput(p, 120, 20, { placeholder = "Find an item" })
check(f.glass == nil and f.packClear ~= nil and f.insets[1] == 6 and f.insets[2] == 22,
  "a hint without 'search': the × only")
rawset(Style, "current", was.current)
rawset(Style, "FOREVER", was.FOREVER)
rawset(Style, "_HasArt", was._HasArt)
NineSliceUtil, C_Texture = nil, nil

-- ── 3. The title-row search box, once, when the window is made ──
check(A.RosterFrame == nil, "no window before the first call")
local win = UI:GetMainWindow()
local box = win and win.packSearchBox
check(win and win.__packSearch and box ~= nil, "the window is made with the search box in its title row")
check(box.packClear ~= nil, "the title search box has the ×")
local before = #(box.hooks.OnTextChanged or {})
UI:GetMainWindow()
check(win.packSearchBox == box and #(box.hooks.OnTextChanged or {}) == before, "a second call attaches nothing again")

-- ── 4. Search:Show and /amazing search ──
win:Hide()
A.Search:Show("thunder")
check(win.shown and box:GetText() == "thunder" and box.focus, "with text: the window opens with it in the search box")
check(rawget(_G, "AmazingHubSearchFrame") == nil, "and the original hub's search window is not made")
win:Hide()
SlashCmdList.AMAZINGHUB("search ashbringer")
check(win.shown and box:GetText() == "ashbringer", "/amazing search text: the same")
A.Search:Show("")
local old = rawget(_G, "AmazingHubSearchFrame")
check(old ~= nil and old.shown, "without text: the original hub's search window")

-- Without the window made first: Search:Show makes it, and text goes into its box.
A.RosterFrame = nil
A.Search:Show("")
check(A.RosterFrame ~= nil and A.RosterFrame.packSearchBox ~= nil, "Search:Show makes the window and its search box")
A.RosterFrame = nil
A.Search:Show("bloodfang")
local w2 = A.RosterFrame
check(w2 and w2.packSearchBox and w2.packSearchBox:GetText() == "bloodfang", "and fills a new window's box")

return "ok"
