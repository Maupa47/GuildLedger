"""Modern's own colours are worked out as the addon does it (addon/AmazingHub/UI/Style/ModernColours.lua):
the same two colours give the same window in the game and on the website."""

from __future__ import annotations

import colorsys

import pytest
from site_helpers import REPO

from amazing_web import looks

HUB = REPO / "addon" / "AmazingHub"
WHEEL = [colorsys.hsv_to_rgb(h / 12, s, v) for h in range(12) for s in (0, 0.5, 1) for v in (0, 0.5, 1)]


def test_every_colour_of_the_wheel_stays_readable():
    """The hub's own cases (addon/tests/hub_colours.lua)."""
    text = looks.rgb(looks.MODERN["text"])
    for c in WHEEL:
        t = {k: looks.rgb(v) for k, v in looks.tokens(looks.to_hex(c), looks.to_hex(c)).items()}
        for on in ("bg", "panel", "popup", "well"):
            assert looks.contrast(text, t[on]) >= 7
            assert looks.contrast(t["textSoft"], t[on]) >= 4.5
            assert looks.contrast(t["label"], t[on]) >= 3
            assert looks.contrast(t["gold"], t[on]) >= 4.3
        assert looks.contrast(t["onGold"], t["gold"]) >= 4


def test_the_looks_own_background_gives_back_its_palette():
    own = looks.tokens(looks.MODERN["bg"], None)
    for k in ("bg", "panel", "popup", "well", "line", "lineHi", "label"):
        for a, b in zip(looks.rgb(own[k]), looks.rgb(looks.MODERN[k])):
            assert abs(a - b) < 0.02, k


def test_only_real_colours_reach_the_page():
    assert looks.valid("#A0b1C2") == "#a0b1c2"
    for bad in ("red", "#12345", "#12345g", "#123456;x", None, 7, "url(x)"):
        assert looks.valid(bad) is None
    assert looks.style("classic", "#203050", "#40c0ff") == ""            # Classic takes no colours
    assert looks.style("modern", None, None) == ""
    style = looks.style("modern", "#203050", "x")
    assert "--bg:#" in style and "--gold" not in style and all(p.split(":")[1].startswith("#") for p in style.split(";"))


def test_the_same_numbers_as_the_addon():
    lupa = pytest.importorskip("lupa.luajit21")
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.execute('AmazingHub = { L = setmetatable({}, { __index = function(_, k) return k end }),'
                ' Style = { Current = function() return "amazinghub" end } }; AmazingHubDB = {}')
    lua.execute(f"dofile([[{(HUB / 'Core' / 'Data.lua').as_posix()}]])")
    lua.execute(f"T = dofile([[{(HUB / 'UI' / 'Style' / 'ModernColours.lua').as_posix()}]])")
    own = lua.eval("T.OWN")
    for key, hex_colour in looks.MODERN.items():
        if key in own:
            assert max(abs(a - b) for a, b in zip(looks.rgb(hex_colour), (own[key].r, own[key].g, own[key].b))) < 0.006, \
                f"the website's Modern palette follows the hub's: {key}"
    tokens = lua.eval("function(br, bg, bb, ar, ag, ab) return T.Tokens({ r = br, g = bg, b = bb }, { r = ar, g = ag, b = ab }, T.OWN) end")
    for i, c in enumerate(WHEEL):
        a = WHEEL[(i * 7 + 3) % len(WHEEL)]
        base, accent = looks.to_hex(c), looks.to_hex(a)          # a browser's colour field gives eight bits a channel
        hub = tokens(*looks.rgb(base), *looks.rgb(accent))
        web = looks.tokens(base, accent)
        assert set(web) == set(hub.keys()) - {"dialog"}        # the hub's small dialogs: the website has no such surface
        for k, v in web.items():
            diff = max(abs(x - y) for x, y in zip(looks.rgb(v), (hub[k].r, hub[k].g, hub[k].b)))
            assert diff < 0.012, f"{k} for base {looks.to_hex(c)} accent {looks.to_hex(a)}: {diff:.3f}"
