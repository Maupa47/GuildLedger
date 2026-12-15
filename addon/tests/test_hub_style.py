"""Amazing Hub, UI/Style: the interface styles, the Forever look and the style probe.
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

from pathlib import Path

from test_hub import HUB, _luajit, _run_lua


def test_classic_style_is_the_default():
    style = (HUB / "Core" / "Style.lua").read_text("utf-8")
    assert 'Style.DEFAULT = "forever"' in style and 'Style.ORDER = { "forever", "amazinghub" }' in style
    assert 'name = "Classic"' in style and 'name = "Modern"' in style
    assert 'Style.ALIASES = { classic = "forever", modern = "amazinghub" }' in style


def test_style_probe_lists_each_candidate_once_and_marks_what_is_missing():
    """Redesign R0 (docs/dev/archive/ui-redesign-instructions.md): addon/AmazingHubDev/StyleProbe.lua (in the hub, as
    UI/Style/StyleProbe.lua, until cleanup C4b Style). The developer addon loads before the hub: the file needs
    nothing of it at load, and without it the probe says so."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        function GetBuildInfo() return "1.60.1", "71139" end
        C_Texture = { GetAtlasInfo = function(name)
            if name == "common-insideframe" then error("no such atlas") end
            if name == "bank-divider" then return nil end
            return { width = 64.4, height = 32, tilesHorizontally = name:sub(1, 1) == "_", tilesVertically = false,
                     sliceData = name == "Profession-overview-Card" and {} or nil }
        end }
    """)
    lua.execute((HUB.parent / "AmazingHubDev" / "StyleProbe.lua").read_text("utf-8"))   # no AmazingHub yet
    out = lua.eval("""(function()
        local P = AmazingHubDevStyleProbe
        local alone, why = P.Run()
        local settings = {}
        AmazingHub = {}
        function AmazingHub:SetSetting(k, v) settings[k] = v end
        local rows, missing = P.Rows()
        local seen, twice = {}, {}
        for _, r in ipairs(rows) do
            if seen[r.name] then twice[#twice + 1] = r.name end
            seen[r.name] = true
        end
        for _, name in ipairs(P.SLICED) do if not seen[name] then twice[#twice + 1] = "unlisted " .. name end end
        P.Save(rows, missing)
        local s = settings.styleProbe
        table.sort(missing)
        return table.concat({ #rows, table.concat(twice, ","), table.concat(missing, ","), s.build,
            s.sizes["_UI-Frame-Metal-EdgeTop"], s.sizes["Profession-overview-Card"],
            tostring(s.sizes["Interface\\\\FrameGeneral\\\\UI-Background-Rock"]), tostring(alone), tostring(why) }, "#")
    end)()""")
    count, twice, missing, build, edge, card, rock, alone, why = out.split("#")
    assert int(count) > 100 and twice == ""
    assert missing == "bank-divider,common-insideframe"       # nil and an error both read as missing
    assert build == "1.60.1.71139"
    assert edge == "64x32 tilesH" and card == "64x32 ownSlices"
    assert rock == "nil"                                      # a texture file has no atlas size
    assert alone == "false" and why == "Amazing Hub is not loaded"


def test_style_command_hands_probe_and_kit_to_the_developer_addon():
    """Core/Style.lua, Style:Apply: "/amazing style probe" and "/amazing style kit" run the developer addon's tools
    (AmazingHubDevStyleProbe.Run, AmazingHubDevKit) and say so when it is not installed; any other word is a style
    (cleanup C4b, Style: before, StyleProbe.lua wrapped Style:Apply)."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        printed, dialogs = {}, {}
        AmazingHub = { Dialogs = {}, L = setmetatable({}, { __index = function(_, k) return k end }) }
        function AmazingHub:Print(m) printed[#printed + 1] = m end
        function AmazingHub:ShowDialog(name, text) dialogs[#dialogs + 1] = name end
        C_Texture = { GetAtlasInfo = function() return { width = 64, height = 32 } end }
    """)
    lua.execute((HUB / "Core" / "Style.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local S, out = AmazingHub.Style, {}
        local function run(word)
            printed = {}
            local r = S:Apply(word)
            out[#out + 1] = tostring(r) .. ":" .. table.concat(printed, "|")
        end
        run("probe")
        run("kit")
        local probed = 0
        AmazingHubDevStyleProbe = { Run = function() probed = probed + 1; return true end }
        AmazingHubDevKit = function() return false, "the Forever look is not loaded" end
        run("probe")
        run("kit")
        run("modern")
        out[#out + 1] = tostring(probed) .. ":" .. table.concat(dialogs, ",")
        return table.concat(out, "#")
    end)()""")
    assert out.split("#") == [
        "false:The style probe is part of the developer addon, which is not installed.",
        "false:The style kit is part of the developer addon, which is not installed.",
        "true:",
        "false:Style kit: the Forever look is not loaded",
        "true:",
        "1:AMAZINGHUB_STYLE_RELOAD",
    ]


def test_forever_chrome_stock_frame_parchment_emblem_and_folded_bar():
    """Redesign R1 (docs/dev/archive/ui-redesign-instructions.md): UI/Style/StyleForever.lua."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_chrome.lua"), HUB) == "ok"


def test_forever_components_states_fallbacks_and_the_kit_page():
    """Redesign R2 (docs/dev/archive/ui-redesign-instructions.md 5): UI/Style/StyleKit.lua, AmazingHubDev/Kit.lua."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_kit.lua"), HUB) == "ok"


def test_forever_look_reaches_every_screen_through_the_factories():
    """Redesign R3 to R5 (docs/dev/archive/ui-redesign-instructions.md 6.1): UI/Style/StyleWire.lua."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_wire.lua"), HUB) == "ok"


def test_classic_look_on_the_real_widgets():
    """The Classic look on the real factories (UI/Helpers.lua), paint and palette (Core/Style.lua, Core/Data.lua), with
    the search field's × (Features/Search/ClearBox.lua), loaded in the TOC's order: the Modern style untouched, the
    Classic style's own step run after everything the factory does (hub_classic.lua; cleanup C4b, Style)."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_classic.lua"), HUB) == "ok"


def test_modern_looks_colours_can_be_chosen_and_stay_readable():
    """Admin, 2026-12-15 (hub_colours.lua): UI/Style/ModernColours.lua."""
    assert _run_lua(_luajit(), Path(__file__).with_name("hub_colours.lua"), HUB) == "ok"
