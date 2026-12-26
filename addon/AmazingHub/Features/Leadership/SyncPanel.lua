----------------------------------------------------------------------
-- Amazing Hub - Leadership > Sync: who has the addon, which version, when each member last sent data, and what
-- became of the guild's messages this session. Until 2026-12-26 it was Raids > Audit > Sync, for everybody.
----------------------------------------------------------------------
local UI = AmazingHub.UI
local C = AmazingHub.Colors
local L = AmazingHub.L
local WHITE = "Interface\\Buttons\\WHITE8x8"

local ROW_H = 24
local GAP = UI.GAP
-- A scroll child stops UI.SCROLL_GUTTER short of its frame, so a scroll frame's right edge sits SCROLL_R from the panel's.
local SCROLL_R = UI.SCROLL_GUTTER - UI.GAP
local HEAD_ABOVE = 20   -- room over a later section title for its rule (UI:CreateSectionTitle)
local HEAD_H = 26       -- a section title's line and the space under it
local LINE_H = 16       -- a line of secondary text

-- Ready-check icons render reliably inside FontStrings (no font-glyph risk).
local ICON_DONE = "|TInterface\\RAIDFRAME\\ReadyCheck-Ready:14:14|t"

-- The shared scroll frame (#371), anchored here: its child keeps the frame's width less the gutter,
-- so it ends GAP short of the panel's right edge with the scroll bar past it.
local function MakeScrollList(panel, name, topInset)
    local scroll, content = UI:CreateScrollFrame(panel, name)
    scroll:SetPoint("TOPLEFT", 0, -(topInset or 0))
    scroll:SetPoint("BOTTOMRIGHT", SCROLL_R, 0)
    UI:BindScrollChildWidth(scroll, content)
    return scroll, content
end

-- A row hung by both top corners: a width read at refresh time is 0 on a hidden tab (#371).
local function MakeRow(content, yOff, index)
    local row = CreateFrame("Frame", nil, content, "BackdropTemplate")
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", 0, -yOff)
    row:SetPoint("TOPRIGHT", 0, -yOff)
    row:SetBackdrop({ bgFile = WHITE })
    local alt = (index % 2 == 0) and C.row1 or C.row2
    row:SetBackdropColor(alt.r, alt.g, alt.b, alt.a)
    return row
end

-- What a refresh drew goes before the next one: the rows, and the lines and titles drawn straight on
-- the content (they stayed on, under the next drawing).
local function ClearContent(content)
    for _, child in pairs({ content:GetChildren() }) do child:Hide() end
    for _, region in pairs({ content:GetRegions() }) do region:Hide() end
end

-- A section title on a list (#371): the list's first has no rule; a later one leaves HEAD_ABOVE over
-- itself for it. Returns the y under it.
local function SectionTitle(content, text, yOff)
    local first = yOff == 0
    if not first then yOff = yOff + HEAD_ABOVE end
    local t = UI:CreateSectionTitle(content, text, first)
    t:SetPoint("TOPLEFT", 0, -yOff)
    return yOff + HEAD_H
end

function AmazingHub:BuildSyncSub(panel)
    local summary = UI:CreateText(panel, "", 11, C.text.r, C.text.g, C.text.b)
    summary:SetPoint("TOPLEFT", 0, -4)

    local refresh  -- forward declaration so the Sync button can refresh post-sync

    local exportBtn = UI:CreateButton(panel, L["Export Roster"], 110, 20)
    exportBtn:SetPoint("TOPRIGHT", -GAP, -2)
    exportBtn:SetScript("OnClick", function()
        AmazingHub:ShowExportPopup(L["Roster Export"], AmazingHub:ExportRoster())
    end)

    -- Manual sync: broadcast our data + re-request everyone's, then refresh the
    -- list once responses have had a moment to arrive.
    local syncBtn = UI:CreateButton(panel, L["Sync now"], 90, 20)
    syncBtn:SetPoint("TOPRIGHT", exportBtn, "TOPLEFT", -6, 0)
    syncBtn:SetScript("OnClick", function()
        if AmazingHub.CommSystem then AmazingHub.CommSystem:FullSync() end
        C_Timer.After(2.5, function() if refresh then refresh() end end)
    end)

    -- /amazing mergeraids: the same night recorded twice becomes one (#142).
    local mergeBtn = UI:CreateButton(panel, L["Merge duplicate sessions"], 170, 20)
    mergeBtn:SetPoint("TOPRIGHT", syncBtn, "TOPLEFT", -6, 0)
    mergeBtn:SetScript("OnClick", function() AmazingHub:MergeRaidSessions() end)
    summary:SetPoint("TOPRIGHT", mergeBtn, "TOPLEFT", -8, -4)
    summary:SetWordWrap(false)
    summary:SetJustifyH("LEFT")

    local listHolder = CreateFrame("Frame", nil, panel)
    listHolder:SetPoint("TOPLEFT", 0, -(38 + GAP))
    listHolder:SetPoint("BOTTOMRIGHT", 0, 0)
    local _, content = MakeScrollList(listHolder, "AmazingHubSyncScroll")

    -- /amazing perf and /amazing perf reset (issue #324). Made once; the list clears its children and the
    -- refresh puts them back.
    local perfPrintBtn = UI:CreateButton(content, L["Print to chat"], 110, 20)
    perfPrintBtn:SetScript("OnClick", function() AmazingHub.Perf:Print() end)
    local perfResetBtn = UI:CreateButton(content, L["Zero the counters"], 130, 20)
    perfResetBtn:SetScript("OnClick", function()
        AmazingHub.Perf:Reset()
        if refresh then refresh() end
    end)

    refresh = function()
        ClearContent(content)

        local rows, withAddon, outdated = AmazingHub.CommSystem:GetSyncHealth()
        summary:SetText(string.format(L["%d/%d have Amazing Hub  |  %d outdated"], withAddon, #rows, outdated))

        local yOff = 0

        ------------------------------------------------------------------
        -- Amazing Hub messages this session (issue #312): what the guildmates' broadcasts became, so a
        -- sync that stores nothing shows where it was lost.
        ------------------------------------------------------------------
        local cs = AmazingHub.CommSystem
        if cs.SyncCounters then
            local n = cs:SyncCounters()
            local line = string.format(L["Amazing Hub messages this session: received %d  -  stored %d  -  dropped %d"],
                n.received, n.stored, n.dropped)
            if n.topReason then
                line = line .. "  -  " .. string.format(L["top drop reason: %s"],
                    (cs.DROP_REASON_TEXT or {})[n.topReason] or n.topReason)
            end
            local fs = UI:CreateText(content, line, 11, C.textSoft.r, C.textSoft.g, C.textSoft.b)
            fs:SetPoint("TOPLEFT", 0, -yOff)
            yOff = yOff + LINE_H + 2
        end

        ------------------------------------------------------------------
        -- Where the time goes (issue #324): what /amazing perf prints. A section, under the shared title.
        ------------------------------------------------------------------
        yOff = SectionTitle(content, L["Performance"], yOff)
        for _, line in ipairs(AmazingHub.Perf:Lines()) do
            local fs = UI:CreateText(content, line, 11, C.textSoft.r, C.textSoft.g, C.textSoft.b)
            fs:SetPoint("TOPLEFT", 0, -yOff)
            yOff = yOff + LINE_H
        end
        perfPrintBtn:ClearAllPoints()
        perfPrintBtn:SetPoint("TOPLEFT", 0, -(yOff + 2))
        perfPrintBtn:Show()
        perfResetBtn:ClearAllPoints()
        perfResetBtn:SetPoint("LEFT", perfPrintBtn, "RIGHT", 6, 0)
        perfResetBtn:Show()
        yOff = yOff + 32

        for idx, r in ipairs(rows) do
            local row = MakeRow(content, yOff, idx)
            local cr, cg, cb = AmazingHub:GetClassColor(r.class)
            local nameFS = UI:CreateText(row, r.name, 11, cr, cg, cb)
            nameFS:SetPoint("LEFT", 8, 0)

            if not r.hasAddon then
                local st = UI:CreateText(row, L["no addon"], 11, C.danger.r, C.danger.g, C.danger.b)
                st:SetPoint("LEFT", 180, 0)
            else
                local st = UI:CreateText(row, ICON_DONE, 11, C.text.r, C.text.g, C.text.b)
                st:SetPoint("LEFT", 180, 0)
                -- An outdated version is a warning: gold is not a status (#371).
                local verColor = r.outdated and C.warn or C.textSoft
                local verStr = r.version and ("v" .. r.version) or "?"
                if r.outdated then verStr = verStr .. L[" (outdated)"] end
                local ver = UI:CreateText(row, verStr, 11, verColor.r, verColor.g, verColor.b)
                ver:SetPoint("LEFT", 220, 0)

                local last = UI:CreateText(row, AmazingHub:TimeAgo(r.lastUpdate), 11, C.label.r, C.label.g, C.label.b)
                last:SetPoint("LEFT", 420, 0)
            end

            yOff = yOff + ROW_H + 2
        end

        if #rows == 0 then
            local empty = UI:CreateText(content, L["No roster data yet."], 11, C.textSoft.r, C.textSoft.g, C.textSoft.b)
            empty:SetPoint("TOPLEFT", 8, -(yOff + 4))
        end
        content:SetHeight(math.max(1, yOff))
    end

    return refresh
end
