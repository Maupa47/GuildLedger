----------------------------------------------------------------------
-- Amazing Hub - the server time in the footer, left of the version (Amazing Forever Guild Pack 0.8.0; our own
-- file, not upstream). Everyone in the guild sees the same clock, with the server's offset from UTC, so
-- "raid at 20:00" means the same moment for all.
-- C_DateAndTime.GetServerTimeLocal (the server's wall clock as a timestamp) and GetServerTime (UTC):
-- DateAndTimeDocumentation.lua, forever branch. Without the first, GetGameTime (SystemTimeDocumentation.lua)
-- gives hours and minutes, without the offset.
--
-- Copied in by tools/rebrand-hub.py from addon/hub-extra/; edit it there.
----------------------------------------------------------------------
local UI = AmazingHub.UI
local Clock = {}
AmazingHub.ServerClock = Clock

-- "21:34" and "UTC+1" (or "UTC+5:30"); nil for the zone when the client cannot tell.
function Clock.Read()
    local D = C_DateAndTime
    local localTs = D and D.GetServerTimeLocal and D.GetServerTimeLocal()
    local utc = GetServerTime and GetServerTime()
    if type(localTs) == "number" and type(utc) == "number" then
        local off = math.floor((localTs - utc) / 60 + 0.5)          -- minutes
        off = math.floor(off / 15 + 0.5) * 15                        -- zones are whole quarter hours
        local sign = off < 0 and "-" or "+"
        local h, m = math.floor(math.abs(off) / 60), math.abs(off) % 60
        local zone = off == 0 and "UTC" or ("UTC" .. sign .. h .. (m > 0 and string.format(":%02d", m) or ""))
        return date("!%H:%M", localTs), zone
    end
    if GetGameTime then
        local h, m = GetGameTime()
        if type(h) == "number" and type(m) == "number" then return string.format("%02d:%02d", h, m), nil end
    end
    return nil, nil
end

function Clock.Text()
    local t, zone = Clock.Read()
    if not t then return "" end
    return "Server time " .. t .. (zone and (" (" .. zone .. ")") or "")
end

local function attach(f)
    if f.__packClock or not f.versionText then return end
    local v = f.versionText
    local fs = v:GetParent():CreateFontString(nil, "OVERLAY")
    AmazingHub:ApplyFont(fs, 10, "caption")
    fs:SetShadowOffset(0, 0)
    local C = AmazingHub.Colors
    fs:SetTextColor(C.label.r, C.label.g, C.label.b)
    fs:SetPoint("RIGHT", v, "LEFT", -12, 0)
    f.__packClock = fs
    local function tick() fs:SetText(Clock.Text()) end
    tick()
    local ticker
    f:HookScript("OnShow", function()
        tick()
        if not ticker and C_Timer and C_Timer.NewTicker then ticker = C_Timer.NewTicker(15, function() if f:IsShown() then tick() end end) end
    end)
    if f:IsShown() and C_Timer and C_Timer.NewTicker then ticker = C_Timer.NewTicker(15, function() if f:IsShown() then tick() end end) end
end

local getMain = UI.GetMainWindow
if getMain then
    function UI:GetMainWindow(...)
        local f = getMain(self, ...)
        if f and not f.__packClock then AmazingHub:SafeCall(attach, f) end
        return f
    end
end
