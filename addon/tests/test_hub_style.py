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
    """Redesign R0 (docs/dev/archive/ui-redesign-instructions.md): UI/Style/StyleProbe.lua."""
    lua = _luajit().LuaRuntime()
    lua.execute("""
        local settings, applied = {}, nil
        AmazingHub = { Style = { Apply = function(_, id) applied = id; return "applied" end } }
        function AmazingHub:SetSetting(k, v) settings[k] = v end
        function AmazingHub:GetSetting(k) return settings[k] end
        function APPLIED() return applied end
        function GetBuildInfo() return "1.60.1", "71139" end
        C_Texture = { GetAtlasInfo = function(name)
            if name == "common-insideframe" then error("no such atlas") end
            if name == "bank-divider" then return nil end
            return { width = 64.4, height = 32, tilesHorizontally = name:sub(1, 1) == "_", tilesVertically = false,
                     sliceData = name == "Profession-overview-Card" and {} or nil }
        end }
    """)
    lua.execute((HUB / "UI/Style/StyleProbe.lua").read_text("utf-8"))
    out = lua.eval("""(function()
        local P = AmazingHub.StyleProbe
        local rows, missing = P.Rows()
        local seen, twice = {}, {}
        for _, r in ipairs(rows) do
            if seen[r.name] then twice[#twice + 1] = r.name end
            seen[r.name] = true
        end
        for _, name in ipairs(P.SLICED) do if not seen[name] then twice[#twice + 1] = "unlisted " .. name end end
        P.Save(rows, missing)
        local s = AmazingHub:GetSetting("styleProbe")
        table.sort(missing)
        local passed = AmazingHub.Style:Apply("forever")
        return table.concat({ #rows, table.concat(twice, ","), table.concat(missing, ","), s.build,
            s.sizes["_UI-Frame-Metal-EdgeTop"], s.sizes["Profession-overview-Card"],
            tostring(s.sizes["Interface\\\\FrameGeneral\\\\UI-Background-Rock"]), tostring(passed), APPLIED() }, "#")
    end)()""")
    count, twice, missing, build, edge, card, rock, passed, applied = out.split("#")
    assert int(count) > 100 and twice == ""
    assert missing == "bank-divider,common-insideframe"       # nil and an error both read as missing
    assert build == "1.60.1.71139"
    assert edge == "64x32 tilesH" and card == "64x32 ownSlices"
    assert rock == "nil"                                      # a texture file has no atlas size
    assert passed == "applied" and applied == "forever"       # any other word still switches the style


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
