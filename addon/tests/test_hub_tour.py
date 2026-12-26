"""Amazing Hub, Features/Tour: the "Start here" list, its lessons, the "?" on every page.
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

from pathlib import Path

from test_hub import HUB, _luajit, _run_lua


def test_the_lesson_player():
    """Features/Tour/Tour.lua, with a made-up lesson."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_tour.lua"), HUB) == "ok"


def _whole_hub_with(check_file: str):
    """The whole hub loaded in TOC order, then hub_frames.lua and the check file run as one chunk (the loader takes
    dofile away)."""
    from test_toc_load import load

    lua, errors = load("AmazingHub")
    assert errors == []
    here = Path(__file__).parent
    text = (here / "hub_frames.lua").read_text("utf-8") + "\n" + (here / check_file).read_text("utf-8")
    return lua.execute(text)


def test_start_here_on_the_whole_hub():
    """The list and its ticks, the texts, the practice roll that sends nothing, the welcome and /amazing tour [skip]."""
    assert _whole_hub_with("hub_tour_hooks.lua") == "ok"


def test_tour_wraps_no_function_of_another_file():
    """Cleanup C4b: the window's steps go through UI:OnMainWindow, and the /amazing command asks PackTour.Command."""
    from test_hub_pack import wrappers_in

    assert wrappers_in("Tour") == []
