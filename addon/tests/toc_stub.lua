-- Just enough of the game for test_toc_load.py to load every file of an addon, in the order of its .toc.
--
-- Strict where it matters: a global this file does not define is nil, as in the game, so a file that uses another
-- of our files before it is loaded raises an error. Lenient elsewhere: a frame answers every call and does nothing.
-- It runs no events, timers or clicks; for behaviour see wowstub.lua and the hub checks' own stubs.

local function noop() end
local function zero() return 0 end

local function widget()
    return setmetatable({}, { __index = function(_, k)
        if type(k) ~= "string" or not k:match("^%u") then return nil end -- a field: not set
        if k:match("^Create") then return widget end
        if k:match("^Get.*Width$") or k:match("^Get.*Height$") then return zero end -- the hub computes with sizes
        return noop
    end })
end

UIParent = widget()
CreateFrame = widget
hooksecurefunc = noop
C_Timer = { After = noop, NewTicker = noop, NewTimer = noop }
SlashCmdList, UISpecialFrames = {}, {}
-- Any Enum.<Name> exists; its values are not known here, so they are nil.
Enum = setmetatable({}, { __index = function() return {} end })

function GetTime() return 1000 end
function GetServerTime() return 1794420000 end
function GetLocale() return "enUS" end
function GetBuildInfo() return "1.60.1", "71309", "", 16001 end
date, time = os.date, os.time

-- WoW's own names for parts of the Lua library
format, gsub, strfind, strmatch, strsub, strlen = string.format, string.gsub, string.find, string.match, string.sub, string.len
strlower, strupper, strbyte, strchar, strrep = string.lower, string.upper, string.byte, string.char, string.rep
tinsert, tremove, sort = table.insert, table.remove, table.sort
floor, ceil, abs, min, max, mod = math.floor, math.ceil, math.abs, math.min, math.max, math.fmod
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
-- What plain Lua has and the game does not
os, io, require, package, module, dofile, loadfile, debug, python = nil
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
