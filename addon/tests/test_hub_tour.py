"""Amazing Hub, Features/Tour: the tour.
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

from pathlib import Path

from test_hub import HUB, _luajit, _run_lua


def test_the_tour_once_per_account_and_on_command():
    """0.9.0: Features/Tour/Tour.lua."""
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


def test_tour_steps_through_the_real_functions():
    """Cleanup C4b, Tour: the window and the first-run wizard hand over to the tour, and /amazing tour [skip] reaches
    it first, on the whole hub loaded in TOC order."""
    assert _whole_hub_with("hub_tour_hooks.lua") == "ok"


def test_tour_wraps_no_function_of_another_file():
    """Cleanup C4b, Tour: the window's step through UI:OnMainWindow, AmazingHub:ShowOnboarding calls
    PackTour.FollowWizard, and the /amazing command asks PackTour.Command first."""
    from test_hub_pack import wrappers_in

    assert wrappers_in("Tour") == []
