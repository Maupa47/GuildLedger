-- Amazing Hub developer features: /amazing style kit (docs/dev/archive/ui-redesign-instructions.md 6.4, phase R2).
-- Every component of the Forever look once, in every state, at real size, on the window's own paper, each
-- labelled: one screenshot checks the whole kit. This addon loads before Amazing Hub, so the page is built
-- when the command runs (addon/AmazingHub/Core/Style.lua, Style:Apply, calls AmazingHubDevKit). Never in the CurseForge
-- pack.

local frame

local function build()
    local UI, C, SF = AmazingHub.UI, AmazingHub.Colors, AmazingHub.StyleForever
    local f = UI:CreatePanel(UIParent, "AmazingHubStyleKit")
    f:SetSize(940, 700)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(s) s:StartMoving() end)
    f:SetScript("OnDragStop", function(s) s:StopMovingOrSizing() end)
    SF.Material(f, SF.PARCHMENT, { tint = SF.DEPTH.page, sub = 1, left = 2, right = 2, top = 2, bottom = 2 })
    local close = UI:CreateCloseButton(f)
    close:SetPoint("TOPRIGHT", -6, -6)
    close:SetScript("OnClick", function() f:Hide() end)

    local function text(parent, s, fontName, x, y)
        local fs = SF.Font(parent:CreateFontString(nil, "OVERLAY"), fontName, 11, C.text)
        fs:SetPoint("TOPLEFT", x, -y)
        fs:SetText(s)
        return fs
    end
    local function caption(s, x, y) return text(f, s, "GameFontDisableSmall", x, y) end
    local function heading(s, x, y) return text(f, s, "GameFontNormal", x, y) end

    heading("Style kit: the components of the Forever look (phase R2)", 16, 12)

    ------------------------------------------------------------------ surfaces
    heading("Well, with table rows", 16, 44)
    local well = CreateFrame("Frame", nil, f)
    well:SetSize(330, 138)
    well:SetPoint("TOPLEFT", 16, -64)
    SF.Well(well)
    local names = { "A row at rest", "Every second row has a band", "A hovered row", "The selected row", "Another row" }
    for i, name in ipairs(names) do
        local row = CreateFrame("Frame", nil, well)
        row:SetHeight(22)
        row:SetPoint("TOPLEFT", 8, -(8 + (i - 1) * 24))
        row:SetPoint("TOPRIGHT", -8, -(8 + (i - 1) * 24))
        SF.Row(row)
        row:SetRowState(i, i == 3, i == 4)
        local l = SF.Font(row:CreateFontString(nil, "OVERLAY"), i == 4 and "GameFontHighlightSmall" or "GameFontNormalSmall", 11, C.gold)
        l:SetPoint("LEFT", 6, 0)
        l:SetText(name)
        local v = SF.Font(row:CreateFontString(nil, "OVERLAY"), "GameFontHighlightSmall", 11, C.text)
        v:SetPoint("RIGHT", -6, 0)
        v:SetText(tostring(i * 12))
    end
    caption("gold label, white value; no lines between rows", 16, 206)

    heading("Cards: rest, hover, selected", 370, 44)
    for i, state in ipairs({ "rest", "hover", "selected" }) do
        local card = CreateFrame("Frame", nil, f)
        card:SetSize(170, 84)
        card:SetPoint("TOPLEFT", 370 + (i - 1) * 182, -64)
        SF.Card(card)
        card:SetCardState(state)
        local t = SF.Font(card:CreateFontString(nil, "OVERLAY"), "GameFontNormal", 12, C.gold)
        t:SetPoint("TOPLEFT", 12, -10)
        t:SetText("Guild pulse")
        local b = SF.Font(card:CreateFontString(nil, "OVERLAY"), "GameFontHighlightSmall", 11, C.text)
        b:SetPoint("TOPLEFT", 12, -32)
        b:SetText("567 members, 89 online")
        local s = SF.Font(card:CreateFontString(nil, "OVERLAY"), "GameFontDisableSmall", 10, C.label)
        s:SetPoint("BOTTOMLEFT", 12, 10)
        s:SetText(state)
    end

    heading("Number chips", 370, 160)
    local stats = { { "567", "members" }, { "89", "online" }, { "28", "avg item level" } }
    for i, st in ipairs(stats) do
        local chip = SF.Chip(f, st[1], st[2], 120)
        chip:SetPoint("TOPLEFT", 370 + (i - 1) * 130, -180)
    end

    ------------------------------------------------------------------ headings and dividers
    heading("Section header bar", 16, 240)
    local bar = SF.HeaderBar(f, "Ranks", 240)
    bar:SetPoint("TOPLEFT", 16, -260)
    local bar2 = SF.HeaderBar(f, "Primary Attributes", 330)
    bar2:SetPoint("TOPLEFT", 270, -260)

    heading("Dividers: section, hairline, vertical", 620, 240)
    local d1 = SF.Divider(f, "section")
    d1:SetPoint("TOPLEFT", 620, -266)
    d1:SetWidth(240)
    local d2 = SF.Divider(f, "hair")
    d2:SetPoint("TOPLEFT", 620, -284)
    d2:SetWidth(240)
    local d3 = SF.Divider(f, "vertical")
    d3:SetPoint("TOPLEFT", 880, -244)
    d3:SetHeight(50)

    ------------------------------------------------------------------ buttons
    heading("Buttons", 16, 310)
    local x = 16
    local function place(b, label, w)
        b:SetPoint("TOPLEFT", x, -332)
        caption(label, x, 360)
        x = x + (w or b:GetWidth()) + 14
    end
    local primary = UI:SetButtonVariant(UI:CreateButton(f, "Send order", 110, 24), "primary")
    place(primary, "primary", 110)
    place(SF.Button(f, "Analytics", 100, 24), "secondary", 100)
    local hov = SF.Button(f, "Analytics", 100, 24)
    hov:ShowState("hover")
    place(hov, "hover", 100)
    local pressed = SF.Button(f, "Analytics", 100, 24)
    pressed:ShowState("down")
    place(pressed, "pressed", 100)
    local off = SF.Button(f, "Analytics", 100, 24)
    off:Disable()
    place(off, "disabled", 100)
    local danger = SF.Button(f, "Remove", 90, 24)
    danger.label:SetTextColor(C.danger.r, C.danger.g, C.danger.b)
    place(danger, "danger", 90)
    local ghost = UI:SetButtonVariant(UI:CreateButton(f, "Open calendar", 110, 24), "ghost")
    place(ghost, "link", 110)
    local small = SF.Button(f, "+", 24, 24)
    place(small, "icon", 24)

    ------------------------------------------------------------------ toggles, tabs, inputs
    heading("Segmented toggle (filters and modes)", 16, 390)
    local toggle = SF.Toggle(f, { { id = "all", text = "All", w = 70 }, { id = "guild", text = "In the guild", w = 110 },
        { id = "none", text = "Nobody crafts", w = 120 } })
    toggle:SetPoint("TOPLEFT", 16, -412)
    toggle:Pick("guild")
    caption("click one: the chosen stays pressed, white, with a gold line", 16, 440)

    heading("Tabs (as today)", 370, 390)
    local t1 = UI:CreateTab(f, "Inventory", 90)
    t1:SetPoint("TOPLEFT", 370, -410)
    if t1.SetActive then t1:SetActive(true) end
    local t2 = UI:CreateTab(f, "Ledger", 80)
    t2:SetPoint("LEFT", t1, "RIGHT", 2, 0)

    heading("Search field, checkbox", 620, 390)
    local search = SF.Search(f, 220, "Search members")
    search:SetPoint("TOPLEFT", 620, -412)
    local check = UI:CreateCheckbox(f, "Online only", 20)
    check:SetPoint("TOPLEFT", 620, -442)
    check.checkbox:SetChecked(true)
    caption("type in the field: the grey hint goes, a clear button comes", 620, 468)

    ------------------------------------------------------------------ bars, slots, leather
    heading("Status bars", 16, 480)
    local bars = { { 0.82, 0.2, 0.7, 0.2, "246 / 300" }, { 0.45, 0.9, 0.7, 0.1, "135 / 300" }, { 0.12, 0.8, 0.15, 0.15, "36 / 300" } }
    for i, b in ipairs(bars) do
        local sb = SF.Bar(f, 200, 18)
        sb:SetPoint("TOPLEFT", 16, -(502 + (i - 1) * 24))
        sb:SetProgress(b[1], b[2], b[3], b[4])
        sb:SetLabel(b[5])
    end

    heading("Item slots", 370, 480)
    for i = 1, 4 do
        local slot = SF.Slot(f, 40)
        slot:SetPoint("TOPLEFT", 370 + (i - 1) * 44, -502)
    end

    heading("Leather strip, paper depths", 620, 480)
    local strip = CreateFrame("Frame", nil, f)
    strip:SetSize(280, 22)
    strip:SetPoint("TOPLEFT", 620, -502)
    SF.Material(strip, SF.LEATHER, { tint = 0.85 })
    for i, d in ipairs({ { "page", SF.DEPTH.page }, { "well", SF.DEPTH.well }, { "card", SF.DEPTH.card } }) do
        local sw = CreateFrame("Frame", nil, f)
        sw:SetSize(88, 40)
        sw:SetPoint("TOPLEFT", 620 + (i - 1) * 96, -532)
        SF.Material(sw, SF.PARCHMENT, { tint = d[2] })
        local l = SF.Font(sw:CreateFontString(nil, "OVERLAY"), "GameFontHighlightSmall", 10, C.text)
        l:SetPoint("CENTER")
        l:SetText(d[1])
    end

    caption("Open the Character window (C) and the Options beside this page, and take one screenshot of all.", 16, 600)
    return f
end

function AmazingHubDevKit()
    local SF = AmazingHub and AmazingHub.StyleForever
    if not (SF and SF.Card) then return false, "the Forever look is not loaded" end
    if not frame then
        local ok, made = pcall(build)
        if not ok then return false, tostring(made) end
        frame = made
    end
    frame:Show()
    return true
end
