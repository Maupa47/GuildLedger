----------------------------------------------------------------------
-- Amazing Hub - /amazing style probe
-- (Amazing Forever Guild Pack 0.8.0; our own file, not upstream. Redesign phase R0,
-- docs/dev/ui-redesign-instructions.md section 6.4.)
--
-- Every piece of game art the redesign may use, each at its own size with its name and pixel size, the
-- ones this client lacks marked. The names were read from Blizzard's UI source (branch forever, build
-- 1.60.1.71139); what each looks like is what this page is for. The four pieces a card or a header bar
-- would be stretched from are also shown stretched (SetTextureSliceMargins), to see whether their corners
-- survive. The result is kept in the saved settings (styleProbe) so it can be read after a /reload.
--
-- Copied in by tools/rebrand-hub.py from addon/hub-extra/; edit it there.
----------------------------------------------------------------------
local Style = AmazingHub.Style
if not Style then return end

local Probe = {}
AmazingHub.StyleProbe = Probe

-- { heading, { names } }: an atlas by its name; a texture file by its path (it has a backslash).
Probe.GROUPS = {
    { "Window frame (metal)", {
        "UI-Frame-Metal-CornerTopLeft", "UI-Frame-PortraitMetal-CornerTopLeft", "UI-Frame-Metal-CornerTopRight",
        "UI-Frame-Metal-CornerBottomLeft", "UI-Frame-Metal-CornerBottomRight", "_UI-Frame-Metal-EdgeTop",
        "_UI-Frame-Metal-EdgeBottom", "!UI-Frame-Metal-EdgeLeft", "!UI-Frame-Metal-EdgeRight",
        "RedButton-Exit", "128-RedButton-Exit", "128-RedButton-Minus" } },
    { "Window background", {
        "Interface\\FrameGeneral\\UI-Background-Rock", "Interface\\FrameGeneral\\UI-Background-Marble",
        "groupfinder-background", "groupfinder-background-classic", "QuestLog-main-background" } },
    { "Parchment (to be darkened)", {
        "QuestBG-Parchment", "spellbook-Page-Left-C60", "spellbook-Page-Right-C60", "Spellbook-Page-1", "Spellbook-Page-2",
        "Interface\\LFGFrame\\UI-LFG-BACKGROUND-QUESTPAPER" } },
    { "Inset (well)", {
        "common-insideframe", "UI-Frame-InnerTopLeft", "UI-Frame-InnerTopRight", "UI-Frame-InnerBotLeftCorner",
        "UI-Frame-InnerBotRight", "_UI-Frame-InnerTopTile", "_UI-Frame-InnerBotTile", "!UI-Frame-InnerLeftTile",
        "!UI-Frame-InnerRightTile", "UI-Character-Info-Stat-BG", "UI-Character-Info-Stat-StoneBG3",
        "groupfinder-Stat-StoneBG" } },
    { "Header bars", {
        "UI-Character-Info-Title", "Options_CategoryHeader_1", "Options_CategoryHeader_2", "Options_CategoryHeader_3",
        "Options_ListExpand_Left", "_Options_ListExpand_Middle", "Options_ListExpand_Right",
        "Options_ListExpand_Right_Expanded", "common-button-list-collapseExpand", "common-button-list-plus",
        "common-button-list-minus" } },
    { "Rows and selection", {
        "UI-Character-Info-Line-Bounce", "UI-Character-Info-Line-Bounce2", "Options_List_Active", "Options_List_Hover",
        "groupfinder-highlightbar-yellow", "common-button-list-large", "common-button-list-large-hover",
        "common-button-list-large-selected", "common-button-list-mid2", "common-button-list-mid2-hover",
        "common-button-list-mid2-selected" } },
    { "Cards and tiles", {
        "groupfinder-button-cover", "groupfinder-button-cover-hover", "groupfinder-button-cover-down",
        "Profession-overview-Card", "UI-Character-Info-OutfitCard", "UI-Character-Info-OutfitCard-Hover",
        "UI-Character-Info-OutfitCard-Selected" } },
    { "Dividers", {
        "UI-Character-Info-ScrollLine", "UI-Character-Info-ScrollLine-Long", "common-framedivider",
        "Options_HorizontalDivider", "groupfinder-ScrollLine", "bank-divider", "QuestLog-frame-devider" } },
    { "Tabs", {
        "Options_Tab_Left", "Options_Tab_Middle", "Options_Tab_Right", "Options_Tab_Active_Left",
        "Options_Tab_Active_Middle", "Options_Tab_Active_Right", "uiframe-tab-left", "_uiframe-tab-center",
        "uiframe-tab-right", "uiframe-activetab-left", "_uiframe-activetab-center", "uiframe-activetab-right",
        "common-sidetab", "common-sidetab-selected", "common-sidetab-hover", "UI-Character-Info-StatTab",
        "UI-Character-Info-StatTab-Selected" } },
    { "Buttons", {
        "common-button-tertiary-normal", "common-button-tertiary-hover", "common-button-tertiary-pressed",
        "common-button-tertiary-disabled", "common-button-tertiary-square-normal",
        "common-button-tertiary-square-pressed", "common-button-square-gray-up", "common-button-square-gray-down" } },
    { "Inputs", {
        "checkbox-minimal", "checkmark-minimal", "checkmark-minimal-disabled", "common-search-border-left",
        "common-search-border-middle", "common-search-border-right", "common-search-magnifyingglass",
        "common-search-clearbutton", "common-dropdown-a-button", "common-dropdown-a-button-pressed" } },
    { "Bars, slots, scroll bar", {
        "common-stat-bar-BG", "common-stat-bar-white", "common-stat-bar-red", "common-stat-bar-green",
        "common-stat-bar-blue", "Professions-Slot-Frame", "bank-frame-item-slotframe",
        "!minimal-scrollbar-track-middle", "minimal-scrollbar-thumb-middle", "minimal-scrollbar-arrow-top",
        "minimal-scrollbar-arrow-bottom" } },
}

-- Shown a second time stretched to SLICED_W x SLICED_H with sliced corners.
Probe.SLICED = { "common-insideframe", "UI-Character-Info-Title", "groupfinder-button-cover",
    "Profession-overview-Card", "UI-Character-Info-OutfitCard", "common-button-tertiary-normal" }

local COL_W, MAX_W, MAX_H = 350, 150, 70
local SLICED_W, SLICED_H = 260, 90

local function isFile(name) return name:find("\\", 1, true) ~= nil end

-- What the client says of an atlas: its size and whether it tiles; nil when it has no such atlas.
function Probe.Info(name)
    if isFile(name) then return { file = true } end
    local get = C_Texture and C_Texture.GetAtlasInfo
    if not get then return nil end
    local ok, info = pcall(get, name)
    if not ok or type(info) ~= "table" then return nil end
    return { w = info.width, h = info.height, tilesH = info.tilesHorizontally, tilesV = info.tilesVertically,
             ownSlices = info.sliceData ~= nil }
end

-- Every candidate once: { group, name, info } each, and the names this client lacks.
function Probe.Rows()
    local rows, missing = {}, {}
    for _, g in ipairs(Probe.GROUPS) do
        for _, name in ipairs(g[2]) do
            local info = Probe.Info(name)
            rows[#rows + 1] = { group = g[1], name = name, info = info }
            if not info then missing[#missing + 1] = name end
        end
    end
    return rows, missing
end

-- Kept for reading after a /reload: the game build, the sizes, what is missing.
function Probe.Save(rows, missing)
    local sizes = {}
    for _, r in ipairs(rows) do
        if r.info and r.info.w then
            sizes[r.name] = math.floor(r.info.w + 0.5) .. "x" .. math.floor(r.info.h + 0.5)
                .. (r.info.tilesH and " tilesH" or "") .. (r.info.tilesV and " tilesV" or "")
                .. (r.info.ownSlices and " ownSlices" or "")
        end
    end
    local build
    if GetBuildInfo then
        local v, b = GetBuildInfo()
        build = tostring(v) .. "." .. tostring(b)
    end
    AmazingHub:SetSetting("styleProbe", { build = build, at = GetServerTime and GetServerTime() or nil,
        sizes = sizes, missing = missing })
end

local function fitted(w, h)
    w, h = w or 64, h or 32
    local k = math.min(1, MAX_W / w, MAX_H / h)
    return math.max(4, w * k), math.max(4, h * k)
end

local function sliced(tex, name, info)
    if not (tex.SetTextureSliceMargins and tex.SetTextureSliceMode and Enum and Enum.UITextureSliceMode) then
        return false
    end
    local m = math.floor(math.min(info.w, info.h) / 3)
    tex:SetAtlas(name)
    local ok = pcall(function()
        tex:SetTextureSliceMargins(m, m, m, m)
        tex:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
    end)
    return ok
end

function Probe.Show()
    local UI, C = AmazingHub.UI, AmazingHub.Colors
    local rows, missing = Probe.Rows()
    Probe.Save(rows, missing)
    AmazingHub:Print(string.format("Style probe: %d of %d pieces of art found.", #rows - #missing, #rows))
    local f = Probe.frame
    if not f then
        f = UI:CreatePanel(UIParent, "AmazingHubStyleProbe")
        f:SetSize(2 * COL_W + 44, 640)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", function(frame) frame:StartMoving() end)
        f:SetScript("OnDragStop", function(frame) frame:StopMovingOrSizing() end)
        local title = UI:CreateText(f, "Style probe: game art for the redesign (scroll for more)", 13,
            C.gold.r, C.gold.g, C.gold.b)
        title:SetPoint("TOPLEFT", 12, -10)
        local close = UI:CreateCloseButton(f)
        close:SetPoint("TOPRIGHT", -6, -6)
        close:SetScript("OnClick", function() f:Hide() end)
        local scroll, child = UI:CreateScrollFrame(f, "AmazingHubStyleProbeScroll")
        scroll:SetPoint("TOPLEFT", 10, -34)
        scroll:SetPoint("BOTTOMRIGHT", -14, 10)
        child:SetWidth(2 * COL_W)

        local y, col, rowH, group = 0, 0, 0, nil
        local function newLine()
            if col > 0 then y, col, rowH = y + rowH + 10, 0, 0 end
        end
        local function label(text, x, yy, w)
            local fs = UI:CreateText(child, text, 9, C.text.r, C.text.g, C.text.b)
            fs:SetPoint("TOPLEFT", x, -yy)
            fs:SetWidth(w)
            fs:SetJustifyH("LEFT")
            return fs
        end
        for _, r in ipairs(rows) do
            if r.group ~= group then
                newLine()
                group = r.group
                local head = UI:CreateText(child, group, 12, C.gold.r, C.gold.g, C.gold.b)
                head:SetPoint("TOPLEFT", 0, -(y + 6))
                y = y + 28
            end
            local x = col * COL_W
            local tex = child:CreateTexture(nil, "ARTWORK")
            tex:SetPoint("TOPLEFT", x, -y)
            local w, h = MAX_W, 40
            local note
            if not r.info then
                tex:SetColorTexture(0.4, 0, 0, 0.6)
                w, h = 40, 20
                note = "|cffFF4444missing|r"
            elseif r.info.file then
                tex:SetTexture(r.name)
                w, h = 128, 64
                note = "texture file (shown 128x64)"
            else
                tex:SetAtlas(r.name)
                w, h = fitted(r.info.w, r.info.h)
                note = math.floor(r.info.w + 0.5) .. " x " .. math.floor(r.info.h + 0.5)
                    .. (r.info.tilesH and ", tiles across" or "") .. (r.info.tilesV and ", tiles down" or "")
                    .. (r.info.ownSlices and ", has its own slices" or "")
            end
            tex:SetSize(w, h)
            label(r.name .. "\n" .. note, x + MAX_W + 8, y, COL_W - MAX_W - 16)
            rowH = math.max(rowH, h, 34)
            col = col + 1
            if col == 2 then y, col, rowH = y + rowH + 10, 0, 0 end
        end

        -- The same art stretched: do the corners survive?
        newLine()
        local head = UI:CreateText(child, "Stretched to " .. SLICED_W .. " x " .. SLICED_H
            .. " with sliced corners (a card, a header bar, a button)", 12, C.gold.r, C.gold.g, C.gold.b)
        head:SetPoint("TOPLEFT", 0, -(y + 6))
        y = y + 28
        for i, name in ipairs(Probe.SLICED) do
            local info = Probe.Info(name)
            local x = ((i - 1) % 2) * COL_W
            local tex = child:CreateTexture(nil, "ARTWORK")
            tex:SetPoint("TOPLEFT", x, -y)
            tex:SetSize(SLICED_W, SLICED_H)
            local note = name
            if not info then
                tex:SetColorTexture(0.4, 0, 0, 0.6)
                note = note .. "  |cffFF4444missing|r"
            elseif not sliced(tex, name, info) then
                tex:SetAtlas(name)
                note = note .. "  |cffFF4444slicing not available: plain stretch|r"
            end
            label(note, x, y + SLICED_H + 2, COL_W - 10)
            if i % 2 == 0 or i == #Probe.SLICED then y = y + SLICED_H + 28 end
        end
        child:SetHeight(y + 20)
        Probe.frame = f
    end
    f:Show()
end

-- "/amazing style probe": upstream's command hands any word after "style" to Style:Apply.
local apply = Style.Apply
function Style:Apply(id, ...)
    if id == "probe" then return Probe.Show() end
    if id == "kit" then   -- the component kit: in the developer addon only (addon/AmazingHubDev/Kit.lua)
        if type(AmazingHubDevKit) ~= "function" then
            return AmazingHub:Print("The style kit is part of the developer addon, which is not installed.")
        end
        local ok, why = AmazingHubDevKit()
        if not ok then AmazingHub:Print("Style kit: " .. tostring(why)) end
        return ok
    end
    return apply(self, id, ...)
end
