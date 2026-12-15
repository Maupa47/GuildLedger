"""Faults of the hub's window that the admin saw in game (2026-12-15), each looked at in the whole hub as the UI preview
opens it (tools/ui-preview/hub.py): no stand-in for a single screen would have shown them."""

from __future__ import annotations

import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "ui-preview"))
pytest.importorskip("lupa")
import checks  # noqa: E402
import hub  # noqa: E402


def say(code: str) -> str:
    """Lua that says the value of `code` in chat a moment later, when the layout of the next frame is done."""
    return f'C_Timer.After(0.2, function() __chat("SAID " .. tostring({code})) end)'


def said(scene) -> list[str]:
    assert scene.errors == []
    return [line.split("SAID ", 1)[1] for line in scene.chat if "SAID " in line]


@pytest.mark.parametrize("style", ["classic", "modern"])
def test_the_loot_rules_follow_the_window(style):
    """MakeResponsive replaced the handler that keeps the page's width: dragged narrower, it ran past the edge."""
    gap = "math.floor(AmazingHubLootRuleScroll:GetWidth() - AmazingHubLootRuleScrollChild:GetWidth() + 0.5)"
    scene = hub.render_scene(hub.Options(tab="loot", style=style,
                                         after=["AmazingHub.RosterFrame:SetSize(800, 600)", say(gap)]))
    assert said(scene) == ["12"]


@pytest.mark.parametrize("style", ["classic", "modern"])
@pytest.mark.parametrize("state", ["W", "C", "B", "N"])
def test_the_sign_up_fits_the_narrowest_window(style, state):
    """560 units: the narrowest window that still shows the tab. Saturday and the lead box were cut at 632."""
    seed = f"""
        local O = AmazingHub.Org
        local db, key = O.DB(), O.MyKey()
        db.mine[key] = {{ r = "TH", s = 7, n = 3, w = "{state * 7}", d = {{}}, at = GetServerTime(), v = 1 }}"""
    scene = hub.render_scene(hub.Options(tab="raids", style=style, width=560, height=812, before=[seed]))
    assert scene.errors == []
    assert [p for p in checks.find_problems(scene) if "online" not in str(p)] == []   # the title's count may be cut


def test_a_question_stands_on_its_own_background_in_the_modern_look():
    """The dialog had a border colour and no backdrop: its text floated over the page."""
    scene = hub.render_scene(hub.Options(tab="settings", style="modern", after=["""
        AmazingHub:ShowDialog("AMAZINGHUB_STYLE_RELOAD", "Reload?")
        local f, C = AmazingHubDialog1, AmazingHub.Colors
        local r, _, _, a = f:GetBackdropColor()
        C_Timer.After(0.2, function()
            __chat("SAID " .. tostring(f.backdropInfo ~= nil or f.__backdrop ~= nil) .. tostring(r == C.popup.r and r ~= C.bg.r) .. a)
        end)"""]))
    assert said(scene) == ["truetrue1"]


def test_the_footer_links_and_settings_tabs_stand_clear_when_a_font_is_new():
    """The preview's client answers with another font's width in the frame a font is first set, as the game did."""
    scene = hub.render_scene(hub.Options(tab="settings", style="modern"))
    assert scene.errors == [] and checks.find_problems(scene) == []


def test_the_answers_colours_can_be_told_apart():
    """Want green, Can yellow, Backup orange, No red (admin, 2026-12-15): neighbours at least 25 apart in CIE Lab, for
    an eye that mixes up red and green by their lightness too."""
    code = """(function() local t = {} for _, s in ipairs({ "W", "C", "B", "N" }) do
        local c = AmazingHub.UI.STATE_COLOURS[s]; t[#t + 1] = c.r .. "," .. c.g .. "," .. c.b end
        return table.concat(t, ";") end)()"""
    (line,) = said(hub.render_scene(hub.Options(tab="raids", after=[say(code)])))

    def lab(rgb):
        r, g, b = (((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in rgb)
        xyz = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.9505, 0.2126 * r + 0.7152 * g + 0.0722 * b, \
            (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.089
        x, y, z = (v ** (1 / 3) if v > 0.008856 else 7.787 * v + 16 / 116 for v in xyz)
        return 116 * y - 16, 500 * (x - y), 200 * (y - z)
    want, can, backup, no = (lab([float(v) for v in c.split(",")]) for c in line.split(";"))
    for a, b in ((want, can), (can, backup), (backup, no), (want, no), (want, backup), (can, no)):
        assert sum((p - q) ** 2 for p, q in zip(a, b)) ** 0.5 > 25
    assert can[0] - 10 > backup[0] > no[0] + 10
