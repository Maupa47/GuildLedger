-- Amazing Hub developer features: the data editor's window (/amzfix). Logic and what reaches other players:
-- Fix.lua. Never in the CurseForge pack; only the admin's install. Built from the hub's own widgets once the hub
-- has loaded (this addon loads first).

local F = AmazingHubDevFix
local WIDTH, HEIGHT, ROW_H, MAX_ROWS = 860, 560, 22, 600
local frame, refresh
local current, message = "orders", ""
local inputs = {}   -- key -> edit box

local function say(s) print("|cff33ff99Amazing Hub fix|r: " .. s) end

local function build()
    local UI, C = AmazingHub.UI, AmazingHub.Colors or {}
    local f = CreateFrame("Frame", "AmazingHubDevFixFrame", UIParent, "BackdropTemplate")
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER")
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    f:SetBackdropColor(0.058, 0.058, 0.075, 0.98)
    if UI.StylePopup then UI:StylePopup(f) end
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    table.insert(UISpecialFrames, "AmazingHubDevFixFrame")

    local title = UI:CreateText(f, "Fix data (developer only)", 14, 1, 0.82, 0)
    title:SetPoint("TOPLEFT", 12, -10)
    local close = UI:CreateButton(f, "Close", 70, 20)
    close:SetPoint("TOPRIGHT", -8, -8)
    close:SetScript("OnClick", function() f:Hide() end)

    -- the views
    local x = 12
    f.viewBtns = {}
    for _, v in ipairs(F.Views) do
        local b = UI:CreateButton(f, v.title, 0, 20)
        local w = math.max(70, (b.label and b.label:GetStringWidth() or 60) + 20)
        b:SetWidth(w)
        b:SetPoint("TOPLEFT", x, -34)
        b:SetScript("OnClick", function() current = v.id; message = ""; refresh() end)
        f.viewBtns[v.id] = b
        x = x + w + 4
    end

    f.note = UI:CreateText(f, "", 11, 0.75, 0.75, 0.75)
    f.note:SetPoint("TOPLEFT", 12, -60)
    f.note:SetWidth(WIDTH - 24)
    f.note:SetJustifyH("LEFT")

    -- inputs and top actions: one bar per view (showBar)

    f.msg = UI:CreateText(f, "", 12, 1, 0.82, 0)
    f.msg:SetPoint("TOPLEFT", 12, -120)
    f.msg:SetWidth(WIDTH - 24)
    f.msg:SetJustifyH("LEFT")

    local scroll, content = UI:CreateScrollFrame(f, "AmazingHubDevFixScroll")
    scroll:SetPoint("TOPLEFT", 8, -140)
    scroll:SetPoint("BOTTOMRIGHT", -(UI.SCROLL_GUTTER or 26), 10)
    content:SetWidth(WIDTH - 50)
    f.content = content
    f.rows = {}
    return f
end

local function input(key)
    local box = inputs[key]
    return box and (box:GetText() or "") or ""
end
local function setInput(key, text)
    if inputs[key] then inputs[key]:SetText(text or "") end
end

local function values()
    local out = {}
    for k in pairs(inputs) do out[k] = input(k) end
    return out
end

local function run(action)
    local ok, msg, switch = pcall(action.run, values(), setInput)
    if not ok then message = "|cffff4040Error: " .. tostring(msg) .. "|r"
    else
        message = msg or ""
        if switch then current = switch end
    end
    refresh()
end

-- Each view's bar (its inputs and top buttons) is made once and shown while the view is.
local bars = {}
local function showBar(v)
    local UI = AmazingHub.UI
    for id, bar in pairs(bars) do bar:SetShown(id == v.id) end
    local bar = bars[v.id]
    if not bar then
        bar = CreateFrame("Frame", nil, frame)
        bar:SetPoint("TOPLEFT", 12, -92)
        bar:SetSize(WIDTH - 24, 24)
        bar.inputs = {}
        local x = 0
        for _, spec in ipairs(v.inputs or {}) do
            local label = UI:CreateText(bar, spec.label .. ":", 11)
            label:SetPoint("LEFT", x, 0)
            x = x + (label:GetStringWidth() or 40) + 4
            local box = UI:CreateInput(bar, spec.w, 22, { max = 200 })
            box:SetPoint("LEFT", x, 0)
            bar.inputs[spec.key] = box
            x = x + spec.w + 10
        end
        for _, a in ipairs(v.top or {}) do
            local b = UI:CreateButton(bar, a.label, 0, 22)
            local w = math.max(60, (b.label and b.label:GetStringWidth() or 60) + 20)
            b:SetWidth(w); b:SetPoint("LEFT", x, 0)
            b:SetScript("OnClick", function() run(a) end)
            x = x + w + 6
        end
        bars[v.id] = bar
    end
    bar:Show()
    inputs = bar.inputs
end

local function rowWidgets(i)
    local UI = AmazingHub.UI
    local r = frame.rows[i]
    if r then return r end
    r = { btns = {} }
    r.text = UI:CreateText(frame.content, "", 11)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    frame.rows[i] = r
    return r
end

function refresh()
    if not frame or not frame:IsShown() then return end
    local v = F.Views[current] or F.Views[1]
    current = v.id
    for id, b in pairs(frame.viewBtns) do AmazingHub.UI:SetSelected(b, id == current) end
    local note = v.note or ""
    if v.title2 then note = v.title2() .. "\n" .. note end
    frame.note:SetText(note)
    showBar(v)
    frame.msg:SetText(message)
    local ok, rows = pcall(v.rows)
    if not ok then rows = { { text = "|cffff4040" .. tostring(rows) .. "|r", actions = {} } } end
    local y = 0
    local n = math.min(#rows, MAX_ROWS)
    for i = 1, n do
        local row, w = rows[i], rowWidgets(i)
        local bx = WIDTH - 60
        for j = #row.actions, 1, -1 do
            local a = row.actions[j]
            local b = w.btns[j]
            if not b then b = AmazingHub.UI:CreateButton(frame.content, "", 80, 18); w.btns[j] = b end
            b.label:SetText(a.label)
            local bw = math.max(50, (b.label:GetStringWidth() or 40) + 16)
            bx = bx - bw - 4
            b:SetWidth(bw); b:ClearAllPoints(); b:SetPoint("TOPLEFT", bx, -y); b:Show()
            b:SetScript("OnClick", function() run(a) end)
        end
        for j = #row.actions + 1, #w.btns do w.btns[j]:Hide() end
        w.text:ClearAllPoints(); w.text:SetPoint("TOPLEFT", 4, -y - 3); w.text:SetWidth(math.max(100, bx - 10))
        w.text:SetText(row.text); w.text:Show()
        y = y + ROW_H
    end
    for i = n + 1, #frame.rows do
        frame.rows[i].text:Hide()
        for _, b in ipairs(frame.rows[i].btns) do b:Hide() end
    end
    if #rows > MAX_ROWS then message = message .. " (" .. (#rows - MAX_ROWS) .. " rows not shown)" end
    frame.content:SetHeight(y + 10)
end

function F.Show(view)
    if not (AmazingHub and AmazingHub.UI and AmazingHub.db) then say("Amazing Hub is not loaded yet."); return end
    if not frame then frame = build() end
    if view and F.Views[view] then current = view end
    frame:Show()
    refresh()
end

SLASH_AMAZINGHUBFIX1 = "/amzfix"
SlashCmdList.AMAZINGHUBFIX = function(msg)
    msg = (msg or ""):match("^%s*(%S*)")
    F.Show(msg ~= "" and msg or nil)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function() pcall(F.HookDrops) end)
