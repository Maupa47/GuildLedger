"""tools/ui-preview: the hub's window drawn without the game (fonts, art, layout, checks, the page).

The browser screenshot is not tested here (CI has no need for one); everything up to the HTML page is.
"""
from __future__ import annotations

import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "ui-preview"))

import checks  # noqa: E402
import hub  # noqa: E402
import page  # noqa: E402
import tga  # noqa: E402
import ttf  # noqa: E402

SANS = str(hub.FONT_DIR / "IBMPlexSans-Regular.ttf")
MONO = str(hub.FONT_DIR / "IBMPlexMono-Regular.ttf")


# ── fonts ─────────────────────────────────────────────────────────────────
def test_widths_come_from_the_font_file():
    assert ttf.measure(SANS, 12, "") == 0
    assert ttf.measure(SANS, 12, "MMMM") > ttf.measure(SANS, 12, "iiii") > 0
    # a monospaced font: every letter as wide as the next
    assert ttf.measure(MONO, 10, "iiii") == pytest.approx(ttf.measure(MONO, 10, "MMMM"))


def test_colour_codes_and_links_take_no_room():
    plain = ttf.measure(SANS, 12, "Molten Core")
    assert ttf.measure(SANS, 12, "|cffFFD700Molten Core|r") == pytest.approx(plain)
    assert ttf.measure(SANS, 12, "|Hitem:1234|hMolten Core|h") == pytest.approx(plain)
    assert ttf.measure(SANS, 12, "a\nlonger line") == pytest.approx(ttf.measure(SANS, 12, "longer line"))


def test_a_font_path_the_game_was_given_finds_the_file():
    assert hub.font_file("Interface\\AddOns\\AmazingHub\\Media\\Fonts\\IBMPlexMono-Medium.ttf").name == \
        "IBMPlexMono-Medium.ttf"
    assert hub.font_file("Fonts\\FRIZQT__.TTF") == ttf.GAME_FONT
    assert ttf.measure(ttf.GAME_FONT, 12, "Roster") > 0


# The rules below were measured on the game's own screenshots on 2026-12-15 (tools/ui-preview/README.md).
def test_every_letter_takes_whole_pixels_and_one_more():
    px = ttf.pixel_size(12, 1.98)
    assert px == 24
    letter = int(ttf.load(SANS).share("M") * px) + 1
    assert ttf.measure(SANS, 12, "MMMM", 1.98) == pytest.approx((4 * letter - 1) / 1.98)
    # so a small screen gets wider text: the pixel added is a larger share of the letter
    assert ttf.measure(SANS, 11, "Server time", 1.0) > ttf.measure(SANS, 11, "Server time", 1.98)


def test_a_line_is_as_high_as_its_font_size():
    assert ttf.line_height(12, 1.0) == 12
    assert ttf.line_height(11, 1.98) == pytest.approx(22 / 1.98)


def test_text_breaks_at_spaces_and_keeps_its_colour_codes():
    width = ttf.measure(SANS, 12, "Molten Core")
    assert ttf.wrap(SANS, 12, "|cffFFD700Molten Core Friday|r", width) == ["|cffFFD700Molten Core", "Friday|r"]
    assert ttf.wrap(SANS, 12, "a|nb", 500) == ["a", "b"]
    assert len(ttf.wrap(SANS, 12, "M" * 40, width)) > 1        # a word too long for a line breaks inside


def test_an_inline_texture_takes_the_size_it_asks_for():
    arrow = "|TInterface\\BUTTONS\\Arrow-Up-Up:14:20|t"
    assert ttf.icon_size(arrow, 10) == (20, 14)
    assert ttf.icon_size("|TInterface\\x|t", 10) == (10, 10)
    assert ttf.measure(SANS, 10, arrow, 1.0) == pytest.approx(19)


# ── art ───────────────────────────────────────────────────────────────────
def test_the_hubs_tga_art_becomes_png(tmp_path):
    src = ROOT / "addon" / "AmazingHub" / "Media" / "minimap-logo.tga"
    w, h, rgba = tga.read_tga(src)
    assert (w, h) == (64, 64) and len(rgba) == w * h * 4
    png = tga.to_png(src, tmp_path / "logo.png")
    assert png.read_bytes()[:8] == b"\x89PNG\r\n\x1a\n"


def test_tga_rows_come_out_top_first(tmp_path):
    import struct
    # 1 x 2, bottom-left origin: the file's first pixel (red) is the bottom one
    head = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, 1, 2, 32, 8)
    body = bytes((0, 0, 255, 255)) + bytes((255, 0, 0, 255))   # BGRA: red, then blue
    (tmp_path / "t.tga").write_bytes(head + body)
    _, _, rgba = tga.read_tga(tmp_path / "t.tga")
    assert rgba[:4] == bytes((0, 0, 255, 255)) and rgba[4:] == bytes((255, 0, 0, 255))


# ── layout checks, on made-up scenes ─────────────────────────────────────
def _text(path, x, y, w, h, text, need, fixed=True, wrap=False, clip=None):
    return {"id": 1, "kind": "FontString", "path": path, "x": x, "y": y, "w": w, "h": h, "text": text,
            "need": need, "fixed": fixed, "wrap": wrap, "lines": 1, "lineH": 14, "maxLines": None,
            "jh": "LEFT", "jv": "MIDDLE", "clip": clip or [-1e9, -1e9, 1e9, 1e9], "strata": 3, "level": 1,
            "layer": 3, "sub": 0, "alpha": 1, "window": True, "font": None, "size": 12, "color": [1, 1, 1, 1]}


def _scene(*items):
    return hub.Scene(items=list(items), window={"x": 0, "y": 0, "w": 500, "h": 300}, errors=[], chat=[],
                     missing={}, screen=(800, 600))


def test_a_label_too_long_for_its_box_is_cut():
    found = checks.find_problems(_scene(_text("A.label", 10, 10, 100, 14, "Reserve raid lead", 140)))
    assert [p["kind"] for p in found] == ["cut"]


def test_texts_on_top_of_each_other_are_found_and_neighbours_are_not():
    a = _text("A", 10, 10, 120, 14, "Classic Guild UI", 110, fixed=False)
    b = _text("B", 100, 10, 120, 14, "Server time 20:00", 110, fixed=False)
    c = _text("C", 300, 10, 120, 14, "v0.11.0", 60, fixed=False)
    found = checks.find_problems(_scene(a, b, c))
    assert [(p["kind"], p["path"], p["other"]) for p in found] == [("overlap", "A", "B")]


def test_text_scrolled_out_of_view_is_no_problem_and_text_past_the_side_is():
    clip = [0, 50, 200, 150]
    below = _text("Below", 10, 400, 100, 14, "row 40", 40, clip=clip)
    wide = _text("Wide", 150, 60, 120, 14, "I can lead a raid", 120, clip=clip)
    kinds = sorted(p["kind"] for p in checks.find_problems(_scene(below, wide)))
    assert kinds == ["clipped"]


def test_a_part_outside_the_window_is_found():
    box = {"id": 2, "kind": "Frame", "path": "Win.button", "x": 480, "y": 100, "w": 60, "h": 20,
           "clip": [-1e9, -1e9, 1e9, 1e9], "strata": 3, "level": 2, "layer": 3, "sub": 0, "alpha": 1,
           "window": True, "bdColor": [0, 0, 0, 1], "bdBorder": [1, 1, 1, 1], "bg": "x", "edge": "x"}
    assert [p["kind"] for p in checks.find_problems(_scene(box))] == ["outside"]


def test_the_summary_says_a_repeated_problem_once():
    found = [{"kind": "cut", "say": "x is cut off", "path": f"row{i}"} for i in range(5)]
    assert checks.summary(found) == ["cut: x is cut off  [row0]  (x5)"]


# ── the page ──────────────────────────────────────────────────────────────
def test_game_text_codes_become_html():
    assert page.text_html("|cffFFD700Amazing|r <b>") == '<span style="color:#FFD700">Amazing</span> &lt;b&gt;'
    assert page.text_html("a\nb") == "a<br>b"
    assert page.text_html("|cff00ff00open") == '<span style="color:#00ff00">open</span>'


# ── the real hub ──────────────────────────────────────────────────────────
@pytest.fixture(scope="module")
def roster():
    pytest.importorskip("lupa.lua51")
    return hub.render_scene(hub.Options(tab="roster"))


def test_the_hub_opens_a_tab_without_an_error(roster):
    assert roster.errors == []
    assert roster.window and roster.window["w"] == pytest.approx(1000) and roster.window["h"] == pytest.approx(620)
    texts = {e["text"] for e in roster.items if e["kind"] == "FontString"}
    assert "Roster" in texts                       # the tab rule
    assert any("Member" in t for t in texts)       # rows of the made-up guild


def test_every_part_has_a_place_and_a_path(roster):
    for e in roster.items:
        assert e["path"] and e["w"] >= 0 and e["h"] >= 0, e


def test_the_page_draws_the_scene(roster, tmp_path):
    html = page.build(roster, page.Art(tmp_path / "art"))
    assert html.startswith("<!doctype html>") and "IBMPlexSans-Regular" in html
    assert html.count('class="fs"') == sum(1 for e in roster.items if e["kind"] == "FontString")


@pytest.mark.parametrize("tab", ["home", "raids", "loot", "settings"])
def test_other_tabs_open_too(tab):
    pytest.importorskip("lupa.lua51")
    scene = hub.render_scene(hub.Options(tab=tab))
    assert scene.errors == []
    assert len(scene.items) > 50


def test_a_narrow_window_and_a_member_view():
    pytest.importorskip("lupa.lua51")
    scene = hub.render_scene(hub.Options(tab="raids", width=600, member=True))
    assert scene.errors == []
    assert scene.window["w"] == pytest.approx(600)
    tabs = {e["text"] for e in scene.items if e["kind"] == "FontString"}
    assert "Leadership" not in tabs                # officer-only tab hidden for a member


def test_the_made_up_guild_uses_no_real_names():
    """CLAUDE.md hard rule 8: synthetic data only."""
    world = (ROOT / "tools" / "ui-preview" / "world.lua").read_text("utf-8")
    assert 'name = "Testa"' in world and "Member%02d-Forever" in world


# ── both looks, and what the game's screenshots showed (2026-12-15) ───────
def _open(**opt):
    pytest.importorskip("lupa.lua51")
    return hub.render_scene(hub.Options(**opt))


def _label(scene, text):
    return next(e for e in scene.items if e["kind"] == "FontString" and e["text"] == text)


@pytest.mark.parametrize("style", ["classic", "modern"])
def test_both_looks_open_every_tab(style):
    import preview
    for tab in preview.ALL_TABS:
        scene = _open(tab=tab, style=style)
        assert scene.errors == [], (style, tab)
    metal = [e for e in scene.items if str(e.get("atlas")).startswith("preview:metal")]
    assert bool(metal) == (style == "classic")


def test_a_text_measured_right_after_it_got_an_addon_font_has_the_game_fonts_width():
    lua = pytest.importorskip("lupa.lua51").LuaRuntime(unpack_returned_tuples=True)
    g = lua.globals()
    g.__measure = lambda file, size, text: ttf.measure(str(hub.font_file(file)), size, str(text or ""))
    g.__lineheight = ttf.line_height
    g.__err = g.__chat = lambda m: pytest.fail(str(m))
    g.PREVIEW_SCREEN_W, g.PREVIEW_SCREEN_H = 1600, 900
    lua.execute((ROOT / "tools" / "ui-preview" / "client.lua").read_text("utf-8"))
    first, later = lua.execute("""
        local fs = CreateFrame("Frame", nil, UIParent):CreateFontString()
        fs:SetFont("Interface\\\\AddOns\\\\AmazingHub\\\\Media\\\\Fonts\\\\IBMPlexMono-Regular.ttf", 11, "")
        fs:SetText("Classic Guild UI")
        local first = fs:GetStringWidth()
        PREVIEW.advance(1)
        return first, fs:GetStringWidth()""")
    assert first == pytest.approx(ttf.measure(ttf.GAME_FONT, 11, "Classic Guild UI"))
    assert later == pytest.approx(ttf.measure(MONO, 11, "Classic Guild UI"))


def test_of_two_anchors_that_ask_for_two_middles_the_first_counts():
    """The Classic look's section bars: LEFT on their title, RIGHT on the page; in game they lie behind the title."""
    scene = _open(tab="raids")
    title = _label(scene, "Would you lead a raid?")
    bars = [e for e in scene.items if str(e.get("tex")).endswith("piece-bar.tga")]
    assert any(abs((b["y"] + b["h"] / 2) - (title["y"] + title["h"] / 2)) < 1 for b in bars)


def test_sliced_art_gets_smaller_in_a_box_smaller_than_its_picture(tmp_path):
    art = page.Art(tmp_path / "art")
    tex = "Interface\\AddOns\\AmazingHub\\Media\\piece-card.tga"      # 128 x 128, 12 px kept at each side
    part = {"w": 300, "h": 32, "tex": tex, "slice": [12, 12, 12, 12], "alpha": 1}
    assert "border-width:3.000px 3.000px 3.000px 3.000px" in page._texture(part, "", "", art)
    part["h"] = 200
    assert "border-width:12.000px" in page._texture(part, "", "", art)


def test_what_is_typed_in_a_field_is_drawn():
    scene = _open(tab="loot", height=839)
    assert any(e["path"].endswith(".text") and e["text"] == "30" for e in scene.items)


def test_the_window_opens_at_the_size_asked_for():
    wide = [e for e in _open(tab="loot", width=1168).items if str(e.get("tex")).endswith("piece-bar.tga")]
    assert wide and max(b["w"] for b in wide) > 1050


def test_the_picture_shows_the_window_and_the_colours_the_game_makes(roster, tmp_path):
    left, top, w, h = page.view(roster)
    assert 1000 <= w < 1080 and 620 <= h < 700          # the window and a margin, not the whole screen
    assert left <= roster.window["x"] and top <= roster.window["y"]
    html = page.build(roster, page.Art(tmp_path / "art"))
    assert f'exponent="{1 / 1.2:.4f}"' in html


def test_a_screenshot_is_cut_to_size(tmp_path):
    import struct
    import zlib

    import browser

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    rows = b"".join(b"\0" + bytes([y, 0, 0]) * 4 for y in range(3))        # 4 x 3 pixels, RGB
    png = tmp_path / "shot.png"
    png.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 4, 3, 8, 2, 0, 0, 0))
                    + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))
    browser.crop(png, 2, 2)
    assert struct.unpack(">II", png.read_bytes()[16:24]) == (2, 2)
