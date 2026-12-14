"""Amazing Hub, Features/Compat: the other addons' black box, self-repair and the compat lab.
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

from pathlib import Path

from test_hub import HUB, _luajit, _run_lua

# Stock Lua 5.1 keeps only the last 52 characters of a file path in an error message (luaO_chunkid, LUA_IDSIZE 60).
# CompatGuard.FeatureOf finds our files by the "AmazingHub/" in it, so every hub path with that prefix must fit.
CHUNK_PATH_MAX = 52


def test_other_addons_guards_black_box_self_repair_and_launcher():
    """K3/K4 (docs/dev/archive/compat-instructions.md 9): Core guards, CompatGuard, CompatLadder, CompatLauncher."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_compat.lua"), HUB) == "ok"


def test_the_window_shows_what_stepped_back():
    """The real UI/Window.lua and CompatLadder.lua: when the window is made, its footer says "N off" and its first
    open says once what is off (hub_window.lua; cleanup C4b, Compat). Its section 4: the Classic frame and the search
    field on the same window, and the title row they leave (cleanup C4b, Style)."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_window.lua"), HUB) == "ok"


def test_every_hub_path_fits_in_an_error_message():
    """An error in a file with a longer path would lose "AmazingHub/" and be logged as feature "unknown"."""
    toc = (HUB / "AmazingHub.toc").read_text(encoding="utf-8")
    paths = ["AmazingHub/" + line.strip().replace("\\", "/") for line in toc.splitlines()
             if line.strip().endswith(".lua") and not line.startswith("#")]
    assert len(paths) > 150
    too_long = [p for p in paths if len(p) > CHUNK_PATH_MAX]
    assert not too_long, f"shorten these paths (at most {CHUNK_PATH_MAX} characters with AmazingHub/): {too_long}"


def test_compat_lab_switches_sets_records_steps_bisects_and_restores():
    """K5 (docs/dev/archive/compat-instructions.md 10): addon/AmazingHubDev/Lab.lua on a fake addon list."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_lab.lua"), HUB) == "ok"
