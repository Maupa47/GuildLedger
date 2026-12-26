"""Amazing Hub: the window's tabs after the admin's wish of 2026-12-26 (one level of sub-tabs under Raids, Calendar at the
top, Sync under Leadership), "Call /roll" and Shift + click in the loot windows (hub_tabs.lua)."""

from __future__ import annotations

from test_hub import HUB, _luajit


def test_tabs_and_loot_buttons():
    _luajit()
    from test_hub_tour import _whole_hub_with

    assert _whole_hub_with("hub_tabs.lua") == "ok"


def test_sync_is_a_leadership_sub_tab():
    text = (HUB / "Features/Leadership/ManagementPanel.lua").read_text(encoding="utf-8")
    assert '{ key = "sync",     label = L["Sync"] }' in text and "AmazingHub:BuildSyncSub(p)" in text
