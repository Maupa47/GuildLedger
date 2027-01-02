"""Run the real GuildLedger and Amazing Hub files against the preview client and list what the screen shows.

`render_scene(Options(...))` loads the addons in TOC order under Lua 5.1 (lupa, as the tests do), fires the login
events, opens the hub's window on a tab through its own `UI:OpenWindow`, lets time pass, and returns a Scene: every
visible texture, font string and backdrop with its place on the screen, plus the Lua errors met on the way.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path

import ttf

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
ADDONS = ROOT / "addon"
FONT_DIR = ADDONS / "AmazingHub" / "Media" / "Fonts"
# The hub's looks, as AmazingHubDB keeps them: style, and look for one of the three trial looks (UI/Style/Looks.lua)
STYLES = {"classic": ("forever", None), "modern": ("amazinghub", None), "bronze": ("forever", "bronze"),
          "wartable": ("forever", "wartable"), "book": ("forever", "book")}


@dataclass
class Options:
    tab: str | None = "home"           # a feature id (home, roster, raids, loot, recipes, guild, ...); None: closed
    sub: str | None = None             # a sub-tab, as UI:OpenWindow(tab, sub) takes it
    width: int | None = None           # the window's size; None: the hub's default (1000 x 620)
    height: int | None = None
    screen: tuple[int, int] = (1600, 900)
    style: str = "classic"             # the hub's look: classic (its default) or modern
    scale: float = ttf.SCALE           # screen pixels per unit: the game rounds letters to whole pixels, so it matters
    gamma: float = 1.2                 # the game's Gamma setting (the admin's PC: 1.2); 1 leaves the colours as written
    member: bool = False               # a plain member instead of an officer
    dev: bool = False                  # also load the admin's AmazingHubDev addon
    before: list[str] = field(default_factory=list)   # Lua run after login, before the window opens
    after: list[str] = field(default_factory=list)    # Lua run after it opened (clicks, scrolling)


@dataclass
class Scene:
    items: list[dict]
    window: dict | None                # the hub window's rectangle, screen coordinates from the top left
    errors: list[str]
    chat: list[str]
    missing: dict[str, int]
    screen: tuple[int, int]
    scale: float = ttf.SCALE
    gamma: float = 1.0


def font_file(game_path: str | None) -> Path | str:
    """The file behind a font path the addon gave the game; ttf.GAME_FONT for the game's own fonts."""
    if game_path and "AddOns" in game_path:
        rel = game_path.replace("\\", "/").split("AddOns/", 1)[1]
        p = ADDONS / rel
        if p.is_file():
            return p
    return ttf.GAME_FONT


def toc_files(addon: str) -> list[Path]:
    lines = (ADDONS / addon / f"{addon}.toc").read_text("utf-8-sig").splitlines()
    return [ADDONS / addon / line.strip().replace("\\", "/") for line in lines
            if line.strip() and not line.startswith("#") and line.strip().endswith(".lua")]


def _lua_str(s: str) -> str:
    return "[==[" + s + "]==]"


DUMP = r"""
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7,
                 TOOLTIP = 8 }
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local REGION = { Texture = true, FontString = true, Line = true }
local window = AmazingHub and AmazingHub.RosterFrame
local H = select(2, PREVIEW.rect(UIParent)) + select(4, PREVIEW.rect(UIParent))

local paths = {}
local function path(r)
  if paths[r] then return paths[r] end
  local p
  if r.__name then p = r.__name
  elseif not r.__parent then p = "<" .. r.__kind .. ">"
  else
    local key
    for k, v in pairs(r.__parent) do
      if v == r and type(k) == "string" and k:sub(1, 2) ~= "__" then key = k break end
    end
    p = path(r.__parent) .. (key and ("." .. key) or ("/" .. r.__kind))
  end
  paths[r] = p
  return p
end

local levels = {}
local function level(f)            -- the game keeps a child at least one level above its parent
  if levels[f] then return levels[f] end
  local l = f.__level or 0
  if f.__parent then l = math.max(l, level(f.__parent) + 1) end
  levels[f] = l
  return l
end

local function clip(r)              -- the scroll frames and clipping frames around r, as one rectangle
  local l, b, rr, t = -1e9, -1e9, 1e9, 1e9
  local f = r.__parent
  while f do
    if f.__kind == "ScrollFrame" or f.__clips then
      local L, B, R, T = PREVIEW.rect(f)
      if L then l, b, rr, t = math.max(l, L), math.max(b, B), math.min(rr, R), math.min(t, T) end
    end
    f = f.__parent
  end
  return { l, H - t, rr, H - b }
end

local function inWindow(r)
  local f = r
  while f do if f == window then return true end f = f.__parent end
  return false
end

local function col(c) if c then return { c[1] or 1, c[2] or 1, c[3] or 1, c[4] or 1 } end end

local out = {}
for _, r in ipairs(PREVIEW.all()) do
  if r ~= UIParent and r:IsVisible() and not r.__stateHidden and r.__layer ~= "HIGHLIGHT" then
    local l, b, rr, t = PREVIEW.rect(r)
    if l then
      local owner = REGION[r.__kind] and r.__parent or r
      local e = { id = r.__id, kind = r.__kind, path = path(r), x = l, y = H - t, w = rr - l, h = t - b,
        clip = clip(r), strata = STRATA[owner:GetFrameStrata()] or 3, level = level(owner),
        layer = LAYER[r.__layer or "ARTWORK"] or 3, sub = r.__sublayer or 0, alpha = r:GetEffectiveAlpha(),
        window = inWindow(r) }
      if r.__kind == "FontString" then
        local file, size = r:GetFont()
        e.text = r.__text; e.font = file; e.size = size or 12; e.color = col({ r:GetTextColor() })
        e.jh = r.__jh or "CENTER"; e.jv = r.__jv or "MIDDLE"; e.wrap = r.__wrap ~= false
        e.fixed = (#r.__points >= 2) or (r.__w ~= nil and r.__w > 0)
        e.need = r:GetStringWidth(); e.lines = r:GetNumLines(); e.lineH = r:GetLineHeight()
        e.maxLines = r.__maxLines
        e.broken = e.wrap and e.fixed and (r:__broken()) or nil
        if not e.text or e.text == "" or e.w <= 0 and not e.fixed then e = nil end
      elseif REGION[r.__kind] then
        e.tex = r.__tex ~= nil and tostring(r.__tex) or nil
        e.atlas = r.__atlas; e.color = col(r.__color); e.vertex = col(r.__vertex); e.coord = r.__coord
        e.desat = r.__desat; e.slice = r.__slice; e.tiled = r.__repeat; e.blend = r.__blend; e.gradient = r.__gradient
        if r.__bar then        -- a status bar's fill covers its value's share of the bar
          local lo, hi = r.__bar:GetMinMaxValues()
          local share = hi > lo and math.max(0, math.min(1, (r.__bar:GetValue() - lo) / (hi - lo))) or 0
          e.w = e.w * share
        end
        if not (e.tex or e.atlas or e.color) or e.w < 0.01 or e.h < 0.01 then e = nil end
      elseif r.__backdrop and e.w > 0.01 and e.h > 0.01 then
        local bd = r.__backdrop
        e.bg = bd.bgFile; e.edge = bd.edgeFile; e.edgeSize = bd.edgeSize
        e.insets = bd.insets
        e.bdColor = col(r.__bdColor) or { 1, 1, 1, 1 }; e.bdBorder = col(r.__bdBorder) or { 1, 1, 1, 1 }
      else
        e = nil
      end
      if e then out[#out + 1] = e end
      if r.__kind == "EditBox" and (r.__text or "") ~= "" then       -- what is typed into a field
        local file, size = r:GetFont()
        local ins = r.__textInsets or { 0, 0, 0, 0 }
        local many = r.__multiLine
        out[#out + 1] = { id = r.__id, kind = "FontString", path = path(r) .. ".text", x = l + ins[1], y = H - t + ins[3],
          w = rr - l - ins[1] - ins[2], h = t - b - ins[3] - ins[4], clip = clip(r), strata = STRATA[r:GetFrameStrata()] or 3,
          level = level(r), layer = 4, sub = 0, alpha = r:GetEffectiveAlpha(), window = inWindow(r), text = r.__text,
          font = file, size = size or 12, color = col({ r:GetTextColor() }), jh = r.__jh or "LEFT",
          jv = many and "TOP" or "MIDDLE", wrap = many or false, fixed = true, need = __measure(file, size, r.__text),
          lines = 1, lineH = __lineheight(size or 12) }
      end
    end
  end
end
local win
if window and window:IsVisible() then
  local l, b, rr, t = PREVIEW.rect(window)
  if l then win = { x = l, y = H - t, w = rr - l, h = t - b } end
end
return out, win
"""


def _plain(v):
    import lupa.lua51 as lupa
    if lupa.lua_type(v) == "table":
        keys = list(v.keys())
        if keys and all(isinstance(k, int) for k in keys):
            return [_plain(v[k]) for k in sorted(keys)]
        return {k: _plain(x) for k, x in v.items()}
    return v


def render_scene(opt: Options) -> Scene:
    import lupa.lua51 as lupa

    errors: list[str] = []
    chat: list[str] = []
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    g = lua.globals()
    g.__measure = lambda file, size, text: ttf.measure(str(font_file(file)), size, str(text or ""), opt.scale)
    g.__lineheight = lambda size: ttf.line_height(size, opt.scale)

    def wrap(file, size, text, width, most):
        lines = ttf.wrap(str(font_file(file)), size, str(text), width, opt.scale)
        if most and len(lines) > most:
            lines = lines[:int(most)]
            lines[-1] += "..."
        return len(lines), "\n".join(lines)
    g.__wrap = wrap
    g.__err = lambda m: errors.append(str(m))
    g.__chat = lambda m: chat.append(str(m))
    g.PREVIEW_SCREEN_W, g.PREVIEW_SCREEN_H = opt.screen
    run_file = lua.execute("""
      local loadfile, traceback = loadfile, debug.traceback
      return function(path, addon, ns)
        local chunk, e = loadfile(path)
        if not chunk then return e end
        local ok, trace = xpcall(function() chunk(addon, ns) end, function(m) return traceback(tostring(m), 2) end)
        if not ok then return trace end
      end""")
    run_code = lua.execute("""
      local loadstring, traceback = loadstring, debug.traceback
      return function(src)
        local fn, e = loadstring(src)
        if not fn then return e end
        local ok, trace = xpcall(fn, function(m) return traceback(tostring(m), 2) end)
        if not ok then return trace end
      end""")
    lua.execute((HERE / "client.lua").read_text("utf-8"))
    lua.execute((HERE / "world.lua").read_text("utf-8"))
    # What plain Lua has and the game does not (as addon/tests/toc_stub.lua takes away)
    lua.execute("os, io, require, package, module, dofile, loadfile, python = nil")

    def step(code: str, what: str | None = None):
        err = run_code(code)
        if err:
            errors.append(f"{what or code}: {err}")

    if opt.member:
        step("PREVIEW_WORLD.rankIndex = 5")
    addons = ["GuildLedger"] + (["AmazingHubDev"] if opt.dev else []) + ["AmazingHub"]
    for addon in addons:
        ns = lua.table()
        for p in toc_files(addon):
            err = run_file(p.as_posix(), addon, ns)
            if err:
                errors.append(f"loading {p.relative_to(ROOT).as_posix()}: {err}")

    # A returning player: the first-run welcome is done (Features/Tour/).
    style, look = STYLES[opt.style]
    step(f"AmazingHubDB = AmazingHubDB or {{}}; AmazingHubDB.style = '{style}'")
    if look:
        step(f"AmazingHubDB.look = '{look}'")
    for addon in addons:
        step(f"PREVIEW.fire('ADDON_LOADED', '{addon}')")
    step("PREVIEW.fire('PLAYER_LOGIN')")
    step("PREVIEW.fire('PLAYER_ENTERING_WORLD', true, false)")
    step("PREVIEW.fire('GUILD_ROSTER_UPDATE')")
    step("AmazingHub:SetSetting('onboarded', true)")
    step("PREVIEW.advance(30)")
    for code in opt.before:
        step(code, "--before")
    if opt.tab:
        # As a player does: the window opens (on Now) and lays itself out over a frame, then the tab is clicked.
        # Opening straight onto a tab on the very first open is a path of its own (/amazing points); --before
        # code can still take it.
        # The raid news card (the weekly sign-up question) is answered first: it would lie over the window.
        step("if AmazingHubRaidNews and AmazingHubRaidNews:IsShown() then AmazingHubRaidNews.ok:Click() end")
        step("AmazingHub.UI:ToggleMain()")
        if opt.width or opt.height:                # the size a player left it at; a drag while a tab is open: --after
            step(f"AmazingHub.RosterFrame:SetSize({opt.width or 1000}, {opt.height or 620})")
        step("PREVIEW.advance(11)")                # past the title bar's first 10-second refresh
        step("PREVIEW.sizePass()")
        step("PREVIEW.advance(1)")
        sub = _lua_str(opt.sub) if opt.sub else "nil"
        step(f"if not AmazingHub.UI:OpenWindow({_lua_str(opt.tab)}, {sub}) then "
             f"error('the hub refused to open tab {opt.tab} (see chat)') end", f"opening tab {opt.tab}")
        step("PREVIEW.advance(2)")
        step("PREVIEW.sizePass()")
        for code in opt.after:
            step(code, "--after")
        step("PREVIEW.advance(1)")
        step("PREVIEW.sizePass()")
        step("PREVIEW.advance(1)")
    startup = lua.execute("local o = {} for k, v in pairs(AmazingHub and AmazingHub.State.startup.failed or {}) "
                          "do o[#o + 1] = k .. ': ' .. tostring(v) end table.sort(o) return o")
    errors += [f"hub start-up failed: {line}" for line in _plain(startup) or []]
    items, win = lua.execute(DUMP)
    items = _plain(items) or []
    for e in items:
        if e["kind"] == "FontString":       # the width its widest line takes in game: page.py draws it that wide
            e["drawn"] = ttf.measure(str(font_file(e.get("font"))), e["size"], e.get("broken") or e["text"], opt.scale)
    missing = {k: int(v) for k, v in (_plain(lua.eval("PREVIEW.missing()")) or {}).items()}
    return Scene(items=items, window=_plain(win), errors=errors, chat=chat, missing=missing,
                 screen=opt.screen, scale=opt.scale, gamma=opt.gamma)
