"""Amazing Hub, Features/Compat: the other addons' black box, self-repair and the compat lab.
Split from test_hub.py in cleanup C4a; shared helpers and the hub-wide tests stay there."""

from __future__ import annotations

from pathlib import Path

from test_hub import HUB, _luajit, _run_lua


def test_other_addons_guards_black_box_self_repair_and_launcher():
    """K3/K4 (docs/dev/archive/compat-instructions.md 9): Core guards, CompatGuard, CompatLadder, CompatLauncher."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_compat.lua"), HUB) == "ok"


def test_compat_lab_switches_sets_records_steps_bisects_and_restores():
    """K5 (docs/dev/archive/compat-instructions.md 10): addon/AmazingHubDev/Lab.lua on a fake addon list."""
    lj = _luajit()
    assert _run_lua(lj, Path(__file__).with_name("hub_lab.lua"), HUB) == "ok"
