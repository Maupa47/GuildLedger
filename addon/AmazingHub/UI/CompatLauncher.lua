----------------------------------------------------------------------
-- Amazing Hub - other ways to open the hub (other addons; docs/dev/compat-instructions.md 9.1, finding F6)
-- (Amazing Forever Guild Pack 0.8.0; our own file, not upstream.)
--
-- Minimap addons hide, move or re-parent the minimap, and our button goes with it (COMPAT_REPORT part 3). Two ways
-- in that do not depend on the minimap:
--   * a LibDataBroker launcher, registered only when another addon already loaded LibDataBroker-1.1 (we do not ship
--     it): panel and button-collector addons (Titan-style bars, info panels) list it;
--   * the game's addon compartment: the TOC names AmazingHub_OnAddonCompartmentClick (tools/rebrand-hub.py
--     TOC_HEADER), as Forever addons such as Adventure Guide Forever do.
--
-- Copied in by tools/rebrand-hub.py from addon/hub-extra/; edit it there.
----------------------------------------------------------------------
local Launcher = {}
AmazingHub.Launcher = Launcher

Launcher.ICON = "Interface\\AddOns\\AmazingHub\\Media\\minimap-logo"

local function toggle()
    if AmazingHub.ToggleRoster then AmazingHub:SafeCall(AmazingHub.ToggleRoster, AmazingHub) end
end

-- The compartment entry (a global: the TOC field names it). Its only job is to open or close the hub.
function AmazingHub_OnAddonCompartmentClick()
    toggle()
end

function Launcher.Register()
    if Launcher.object or type(LibStub) ~= "table" and type(LibStub) ~= "function" then return Launcher.object end
    local ok, ldb = pcall(LibStub, "LibDataBroker-1.1", true)
    if not (ok and type(ldb) == "table" and type(ldb.NewDataObject) == "function") then return nil end
    local made, obj = pcall(ldb.NewDataObject, ldb, "Amazing Hub", {
        type = "launcher",
        label = "Amazing Hub",
        icon = Launcher.ICON,
        OnClick = function() toggle() end,
        OnTooltipShow = function(tip)
            if tip and tip.AddLine then
                tip:AddLine("Amazing Hub")
                tip:AddLine("Click: open or close", 1, 1, 1)
            end
        end,
    })
    if made then Launcher.object = obj end
    return Launcher.object
end

-- After every addon loaded: whichever of them brings LibDataBroker, it is there by then.
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function() pcall(Launcher.Register) end)
