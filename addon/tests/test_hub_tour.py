"""Amazing Hub, Features/Tour: the tour.
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

from pathlib import Path

from test_hub import HUB, _luajit, _run_lua


def test_the_tour_once_per_account_and_on_command():
    """0.9.0: Features/Tour/Tour.lua."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_tour.lua"), HUB) == "ok"
